import uuid
from typing import Annotated

from fastapi import APIRouter, File, Query, Request, UploadFile, status

from app.core.config import settings
from app.core.rate_limit import limiter
from app.modules.auth.dependencies import CurrentUser, DbSession
from app.modules.gargotes import service
from app.modules.gargotes.schemas import (
    GargoteCreate,
    GargoteDetail,
    GargoteNearby,
    GargoteUpdate,
    MenuItemCreate,
    MenuItemRead,
    MenuItemUpdate,
    MyGargote,
)

router = APIRouter(prefix="/gargotes", tags=["Gargotes"])

UPLOAD_RATE_LIMIT = "30/hour"

PhotoFile = Annotated[UploadFile, File(description="JPEG, PNG ou WebP")]


def _read_upload(photo: UploadFile) -> bytes:
    """Lit au plus la taille autorisée plus un octet : un fichier énorme
    n'est jamais chargé entier en mémoire, et l'octet de trop suffit à
    savoir qu'il dépasse."""
    limit = settings.MAX_UPLOAD_SIZE_MB * 1024 * 1024
    return photo.file.read(limit + 1)


# ---------------------------------------------------------------------------
# Consultation publique (sans compte)
# ---------------------------------------------------------------------------


@router.get("/nearby", response_model=list[GargoteNearby])
def nearby(
    db: DbSession,
    lat: Annotated[float, Query(ge=-90, le=90)],
    lng: Annotated[float, Query(ge=-180, le=180)],
    radius_m: Annotated[int, Query(ge=100, le=service.MAX_RADIUS_M)] = service.DEFAULT_RADIUS_M,
    limit: Annotated[int, Query(ge=1, le=service.MAX_NEARBY_RESULTS)] = service.MAX_NEARBY_RESULTS,
):
    return service.find_nearby(db, lat, lng, radius_m, limit)


# ---------------------------------------------------------------------------
# Ma gargote (restaurateur)
# Déclarées avant /{gargote_id} : sinon "me" serait lu comme un identifiant.
# ---------------------------------------------------------------------------


@router.post("", response_model=MyGargote, status_code=status.HTTP_201_CREATED)
def create_my_gargote(data: GargoteCreate, current_user: CurrentUser, db: DbSession):
    return service.create_gargote(db, current_user.id, data)


@router.get("/me", response_model=MyGargote)
def read_my_gargote(current_user: CurrentUser, db: DbSession):
    return service.get_my_gargote(db, current_user.id)


@router.patch("/me", response_model=MyGargote)
def update_my_gargote(data: GargoteUpdate, current_user: CurrentUser, db: DbSession):
    return service.update_gargote(db, current_user.id, data)


@router.put("/me/photo", response_model=MyGargote)
@limiter.limit(UPLOAD_RATE_LIMIT)
def upload_my_cover_photo(
    request: Request, photo: PhotoFile, current_user: CurrentUser, db: DbSession
):
    return service.set_cover_photo(db, current_user.id, _read_upload(photo))


@router.post("/me/menu", response_model=MenuItemRead, status_code=status.HTTP_201_CREATED)
def add_menu_item(data: MenuItemCreate, current_user: CurrentUser, db: DbSession):
    return service.add_menu_item(db, current_user.id, data)


@router.patch("/me/menu/{item_id}", response_model=MenuItemRead)
def update_menu_item(
    item_id: uuid.UUID, data: MenuItemUpdate, current_user: CurrentUser, db: DbSession
):
    return service.update_menu_item(db, current_user.id, item_id, data)


@router.put("/me/menu/{item_id}/photo", response_model=MenuItemRead)
@limiter.limit(UPLOAD_RATE_LIMIT)
def upload_menu_item_photo(
    request: Request,
    item_id: uuid.UUID,
    photo: PhotoFile,
    current_user: CurrentUser,
    db: DbSession,
):
    return service.set_menu_item_photo(db, current_user.id, item_id, _read_upload(photo))


@router.delete("/me/menu/{item_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_menu_item(item_id: uuid.UUID, current_user: CurrentUser, db: DbSession) -> None:
    service.delete_menu_item(db, current_user.id, item_id)


# ---------------------------------------------------------------------------
# Fiche publique
# ---------------------------------------------------------------------------


@router.get("/{gargote_id}", response_model=GargoteDetail)
def read_gargote(gargote_id: uuid.UUID, db: DbSession):
    return service.get_public_gargote(db, gargote_id)
