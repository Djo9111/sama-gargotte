import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI, Request, status
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles
from slowapi.errors import RateLimitExceeded

from app.core.config import settings
from app.core.database import check_database_connection
from app.core.media import InvalidImageError, upload_root
from app.core.rate_limit import limiter
from app.core.schema_check import verify_database_schema
from app.modules.auth.exceptions import (
    GoogleSignInError,
    GoogleSignInUnavailableError,
    InvalidCredentialsError,
    InvalidRefreshTokenError,
    PhoneAlreadyRegisteredError,
)
from app.modules.auth.router import router as auth_router
from app.modules.gargotes.exceptions import (
    GargoteAlreadyExistsError,
    GargoteNotFoundError,
    MenuItemNotFoundError,
)
from app.modules.gargotes.router import router as gargotes_router
from app.modules.ratings.exceptions import RatingNotAllowedError, RatingNotFoundError
from app.modules.ratings.router import router as ratings_router
from app.modules.specials.exceptions import NoSpecialPlannedError
from app.modules.specials.router import router as specials_router
from app.modules.otp.exceptions import InvalidOtpError, OtpThrottledError
from app.modules.users.exceptions import WrongPasswordError
from app.modules.users.router import router as users_router

logger = logging.getLogger("sama_gargotte")


@asynccontextmanager
async def lifespan(app: FastAPI):
    # Échouer au démarrage plutôt que de servir des 500 sur une table manquante
    verify_database_schema()

    yield


app = FastAPI(
    title=settings.APP_NAME,
    lifespan=lifespan,
    docs_url="/docs" if settings.docs_enabled else None,
    redoc_url=None,
    openapi_url="/openapi.json" if settings.docs_enabled else None,
)

app.state.limiter = limiter

if settings.CORS_ORIGINS:
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.CORS_ORIGINS,
        allow_credentials=False,
        allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE"],
        allow_headers=["Authorization", "Content-Type"],
    )


# ---------------------------------------------------------------------------
# En-têtes de sécurité
# ---------------------------------------------------------------------------


@app.middleware("http")
async def security_headers(request: Request, call_next):
    response = await call_next(request)
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["X-Frame-Options"] = "DENY"
    response.headers["Referrer-Policy"] = "no-referrer"
    if request.url.path.startswith("/media/"):
        # Chaque photo a un nom unique, jamais réécrit : le téléphone peut
        # la garder en cache longtemps et économiser les données mobiles.
        response.headers["Cache-Control"] = "public, max-age=604800, immutable"
    else:
        # Aucune mise en cache : les réponses d'auth contiennent des tokens
        response.headers.setdefault("Cache-Control", "no-store")
    return response


# ---------------------------------------------------------------------------
# Gestion des erreurs
# ---------------------------------------------------------------------------


def _error(status_code: int, detail, headers: dict | None = None) -> JSONResponse:
    return JSONResponse(status_code=status_code, content={"detail": detail}, headers=headers)


@app.exception_handler(RequestValidationError)
async def validation_error_handler(request: Request, exc: RequestValidationError):
    """
    Remplace la réponse 422 par défaut de FastAPI, qui renvoie les valeurs
    saisies en clair (mots de passe compris). On ne garde que le champ et le message.
    """
    errors = []
    for error in exc.errors():
        location = [str(part) for part in error.get("loc", ()) if part != "body"]
        message = str(error.get("msg", "Valeur invalide")).removeprefix("Value error, ")
        errors.append({"field": ".".join(location) or None, "message": message})

    return _error(422, errors)


@app.exception_handler(RateLimitExceeded)
async def rate_limit_handler(request: Request, exc: RateLimitExceeded):
    return _error(
        status.HTTP_429_TOO_MANY_REQUESTS,
        "Trop de tentatives. Réessayez dans une minute.",
    )


@app.exception_handler(PhoneAlreadyRegisteredError)
async def phone_already_registered_handler(request: Request, exc: PhoneAlreadyRegisteredError):
    return _error(status.HTTP_409_CONFLICT, "Ce numéro est déjà associé à un compte")


@app.exception_handler(InvalidCredentialsError)
async def invalid_credentials_handler(request: Request, exc: InvalidCredentialsError):
    return _error(
        status.HTTP_401_UNAUTHORIZED,
        "Numéro ou mot de passe incorrect",
        headers={"WWW-Authenticate": "Bearer"},
    )


@app.exception_handler(GoogleSignInError)
async def google_sign_in_handler(request: Request, exc: GoogleSignInError):
    return _error(status.HTTP_401_UNAUTHORIZED, "Connexion Google refusée, réessayez")


@app.exception_handler(GoogleSignInUnavailableError)
async def google_unavailable_handler(request: Request, exc: GoogleSignInUnavailableError):
    return _error(
        status.HTTP_503_SERVICE_UNAVAILABLE,
        "Connexion Google indisponible pour le moment",
    )


@app.exception_handler(InvalidRefreshTokenError)
async def invalid_refresh_token_handler(request: Request, exc: InvalidRefreshTokenError):
    return _error(
        status.HTTP_401_UNAUTHORIZED,
        "Session expirée, veuillez vous reconnecter",
        headers={"WWW-Authenticate": "Bearer"},
    )


@app.exception_handler(WrongPasswordError)
async def wrong_password_handler(request: Request, exc: WrongPasswordError):
    return _error(status.HTTP_403_FORBIDDEN, "Mot de passe incorrect")


@app.exception_handler(InvalidOtpError)
async def invalid_otp_handler(request: Request, exc: InvalidOtpError):
    return _error(
        status.HTTP_400_BAD_REQUEST,
        "Code invalide ou expiré. Demandez un nouveau code.",
    )


@app.exception_handler(OtpThrottledError)
async def otp_throttled_handler(request: Request, exc: OtpThrottledError):
    return _error(
        status.HTTP_429_TOO_MANY_REQUESTS,
        "Un code a déjà été envoyé. Patientez avant d'en demander un autre.",
        headers={"Retry-After": str(exc.retry_after_seconds)},
    )


@app.exception_handler(GargoteNotFoundError)
async def gargote_not_found_handler(request: Request, exc: GargoteNotFoundError):
    return _error(status.HTTP_404_NOT_FOUND, "Gargote introuvable")


@app.exception_handler(GargoteAlreadyExistsError)
async def gargote_already_exists_handler(request: Request, exc: GargoteAlreadyExistsError):
    return _error(status.HTTP_409_CONFLICT, "Ce compte a déjà une gargote")


@app.exception_handler(MenuItemNotFoundError)
async def menu_item_not_found_handler(request: Request, exc: MenuItemNotFoundError):
    return _error(status.HTTP_404_NOT_FOUND, "Plat introuvable")


@app.exception_handler(NoSpecialPlannedError)
async def no_special_planned_handler(request: Request, exc: NoSpecialPlannedError):
    return _error(
        status.HTTP_409_CONFLICT,
        "Aucun plat prévu aujourd'hui : choisissez le plat du jour",
    )


@app.exception_handler(RatingNotAllowedError)
async def rating_not_allowed_handler(request: Request, exc: RatingNotAllowedError):
    return _error(status.HTTP_403_FORBIDDEN, str(exc) or "Action impossible")


@app.exception_handler(RatingNotFoundError)
async def rating_not_found_handler(request: Request, exc: RatingNotFoundError):
    return _error(status.HTTP_404_NOT_FOUND, "Vous n'avez pas encore noté cette gargote")


@app.exception_handler(InvalidImageError)
async def invalid_image_handler(request: Request, exc: InvalidImageError):
    return _error(status.HTTP_422_UNPROCESSABLE_CONTENT, str(exc))


@app.exception_handler(Exception)
async def unhandled_error_handler(request: Request, exc: Exception):
    """Toute erreur imprévue : trace complète dans les logs, message neutre au client."""
    logger.exception("Erreur non gérée sur %s %s", request.method, request.url.path)
    return _error(status.HTTP_500_INTERNAL_SERVER_ERROR, "Erreur interne")


# ---------------------------------------------------------------------------
# Routes
# ---------------------------------------------------------------------------


@app.get("/health", tags=["Supervision"])
def health():
    try:
        check_database_connection()
    except Exception:
        logger.exception("Base de données injoignable")
        return _error(status.HTTP_503_SERVICE_UNAVAILABLE, "Service indisponible")
    return {"status": "ok"}


app.include_router(auth_router, prefix=settings.API_V1_PREFIX)
app.include_router(users_router, prefix=settings.API_V1_PREFIX)
# Les routes /gargotes/me/... du plat du jour avant /gargotes/{gargote_id}
app.include_router(specials_router, prefix=settings.API_V1_PREFIX)
app.include_router(gargotes_router, prefix=settings.API_V1_PREFIX)
app.include_router(ratings_router, prefix=settings.API_V1_PREFIX)

# Photos des gargotes et des plats. En production, un stockage objet
# (S3, Cloudinary) prendra le relais ; en local, le disque suffit.
upload_root().mkdir(parents=True, exist_ok=True)
app.mount("/media", StaticFiles(directory=upload_root()), name="media")
