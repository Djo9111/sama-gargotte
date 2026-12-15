import uuid

from sqlalchemy import cast, func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session, selectinload

from app.core import media
from app.modules.gargotes.exceptions import (
    GargoteAlreadyExistsError,
    GargoteNotFoundError,
    MenuItemNotFoundError,
)
from app.modules.gargotes.models import Gargote, Geography, MenuItem
from app.modules.gargotes.schemas import (
    GargoteCreate,
    GargoteNearby,
    GargoteUpdate,
    MenuItemCreate,
    MenuItemUpdate,
)

GARGOTE_PHOTO_FOLDER = "gargotes"
MENU_PHOTO_FOLDER = "plats"

DEFAULT_RADIUS_M = 3_000
MAX_RADIUS_M = 20_000
MAX_NEARBY_RESULTS = 50


# ---------------------------------------------------------------------------
# Gargote du restaurateur
# ---------------------------------------------------------------------------


def create_gargote(db: Session, owner_id: uuid.UUID, data: GargoteCreate) -> Gargote:
    if db.scalar(select(Gargote.id).where(Gargote.owner_id == owner_id)) is not None:
        raise GargoteAlreadyExistsError()

    gargote = Gargote(owner_id=owner_id, **data.model_dump())
    db.add(gargote)

    try:
        db.commit()
    except IntegrityError as exc:
        # Deux créations simultanées pour le même compte
        db.rollback()
        raise GargoteAlreadyExistsError() from exc

    return get_my_gargote(db, owner_id)


def get_my_gargote(db: Session, owner_id: uuid.UUID) -> Gargote:
    gargote = db.scalar(
        select(Gargote)
        .where(Gargote.owner_id == owner_id)
        .options(selectinload(Gargote.menu_items))
    )
    if gargote is None:
        raise GargoteNotFoundError()
    return gargote


def update_gargote(db: Session, owner_id: uuid.UUID, data: GargoteUpdate) -> Gargote:
    gargote = get_my_gargote(db, owner_id)

    for field, value in data.model_dump(exclude_unset=True).items():
        setattr(gargote, field, value)

    db.commit()
    db.refresh(gargote)
    return gargote


def set_cover_photo(db: Session, owner_id: uuid.UUID, image: bytes) -> Gargote:
    gargote = get_my_gargote(db, owner_id)

    # Le fichier est écrit avant la mise à jour en base : en cas d'échec de
    # la base, il reste un fichier orphelin, jamais une fiche sans photo.
    new_path = media.save_image(image, GARGOTE_PHOTO_FOLDER)
    old_path = gargote.cover_photo

    gargote.cover_photo = new_path
    db.commit()

    media.delete_image(old_path)
    db.refresh(gargote)
    return gargote


def owner_media_paths(db: Session, owner_id: uuid.UUID) -> list[str]:
    """Photos d'un compte. À la suppression du compte, les lignes partent
    en cascade, mais pas les fichiers : l'appelant les efface après le commit."""
    gargote = db.scalar(
        select(Gargote)
        .where(Gargote.owner_id == owner_id)
        .options(selectinload(Gargote.menu_items))
    )
    if gargote is None:
        return []

    paths = [gargote.cover_photo, *(item.photo for item in gargote.menu_items)]
    return [path for path in paths if path]


# ---------------------------------------------------------------------------
# Menu
# ---------------------------------------------------------------------------


def _get_my_menu_item(db: Session, owner_id: uuid.UUID, item_id: uuid.UUID) -> MenuItem:
    """Le plat doit appartenir à la gargote du compte : un identifiant de
    plat d'une autre gargote répond comme un plat inexistant."""
    item = db.scalar(
        select(MenuItem)
        .join(Gargote, MenuItem.gargote_id == Gargote.id)
        .where(MenuItem.id == item_id, Gargote.owner_id == owner_id)
    )
    if item is None:
        raise MenuItemNotFoundError()
    return item


def add_menu_item(db: Session, owner_id: uuid.UUID, data: MenuItemCreate) -> MenuItem:
    gargote = get_my_gargote(db, owner_id)

    item = MenuItem(gargote_id=gargote.id, **data.model_dump())
    db.add(item)
    db.commit()
    db.refresh(item)
    return item


def update_menu_item(
    db: Session, owner_id: uuid.UUID, item_id: uuid.UUID, data: MenuItemUpdate
) -> MenuItem:
    item = _get_my_menu_item(db, owner_id, item_id)

    for field, value in data.model_dump(exclude_unset=True).items():
        setattr(item, field, value)

    db.commit()
    db.refresh(item)
    return item


def set_menu_item_photo(
    db: Session, owner_id: uuid.UUID, item_id: uuid.UUID, image: bytes
) -> MenuItem:
    item = _get_my_menu_item(db, owner_id, item_id)

    new_path = media.save_image(image, MENU_PHOTO_FOLDER)
    old_path = item.photo

    item.photo = new_path
    db.commit()

    media.delete_image(old_path)
    db.refresh(item)
    return item


def delete_menu_item(db: Session, owner_id: uuid.UUID, item_id: uuid.UUID) -> None:
    item = _get_my_menu_item(db, owner_id, item_id)
    photo = item.photo

    db.delete(item)
    db.commit()

    media.delete_image(photo)


# ---------------------------------------------------------------------------
# Consultation publique
# ---------------------------------------------------------------------------


def get_public_gargote(db: Session, gargote_id: uuid.UUID) -> Gargote:
    gargote = db.scalar(
        select(Gargote)
        .where(Gargote.id == gargote_id, Gargote.is_published.is_(True))
        .options(selectinload(Gargote.menu_items))
    )
    if gargote is None:
        raise GargoteNotFoundError()
    return gargote


def find_nearby(
    db: Session,
    latitude: float,
    longitude: float,
    radius_m: int = DEFAULT_RADIUS_M,
    limit: int = MAX_NEARBY_RESULTS,
) -> list[GargoteNearby]:
    """Gargotes publiées dans le rayon, de la plus proche à la plus éloignée.

    ST_DWithin s'appuie sur l'index GIST : seules les gargotes du secteur
    sont lues, même avec des milliers de fiches.
    """
    here = cast(
        func.ST_SetSRID(func.ST_MakePoint(longitude, latitude), 4326),
        Geography(),
    )
    distance = func.ST_Distance(Gargote.location, here)

    rows = db.execute(
        select(Gargote, distance.label("distance_m"))
        .where(
            Gargote.is_published.is_(True),
            func.ST_DWithin(Gargote.location, here, radius_m),
        )
        .order_by(distance, Gargote.id)
        .limit(limit)
    ).all()

    return [
        GargoteNearby(
            id=gargote.id,
            name=gargote.name,
            quartier=gargote.quartier,
            latitude=gargote.latitude,
            longitude=gargote.longitude,
            distance_m=round(distance_m),
            cover_photo_url=media.public_url(gargote.cover_photo),
        )
        for gargote, distance_m in rows
    ]
