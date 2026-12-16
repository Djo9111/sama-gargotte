"""Vérification des jetons « Continuer avec Google ».

L'appli obtient de Google un jeton d'identité (JWT signé par Google) et
nous l'envoie. On vérifie ici sa signature avec les clés publiques de
Google, son émetteur, son expiration et son destinataire : il doit avoir
été émis pour notre application, pas pour une autre.
"""

from dataclasses import dataclass

from google.auth import exceptions as google_exceptions
from google.auth.transport import requests as google_requests
from google.oauth2 import id_token

from app.core.config import settings
from app.modules.auth.exceptions import GoogleSignInError, GoogleSignInUnavailableError

# Garde en cache les clés publiques de Google entre deux connexions
_transport = google_requests.Request()


@dataclass(frozen=True)
class GoogleIdentity:
    sub: str  # identifiant Google stable du compte
    email: str | None
    name: str | None


def verify_google_id_token(token: str) -> GoogleIdentity:
    if not settings.GOOGLE_CLIENT_IDS:
        raise GoogleSignInUnavailableError()

    try:
        claims = id_token.verify_oauth2_token(
            token,
            _transport,
            audience=settings.GOOGLE_CLIENT_IDS,
            clock_skew_in_seconds=10,
        )
    except google_exceptions.TransportError as exc:
        # Clés de Google injoignables : ce n'est pas la faute de l'utilisateur
        raise GoogleSignInUnavailableError() from exc
    except ValueError as exc:
        raise GoogleSignInError() from exc

    email = claims.get("email") if claims.get("email_verified") else None
    return GoogleIdentity(sub=claims["sub"], email=email, name=claims.get("name"))
