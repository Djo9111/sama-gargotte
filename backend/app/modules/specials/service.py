import uuid
from datetime import date, datetime
from zoneinfo import ZoneInfo

from sqlalchemy import delete, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session

from app.core.media import public_url
from app.modules.gargotes.exceptions import GargoteNotFoundError, MenuItemNotFoundError
from app.modules.gargotes.models import Gargote, MenuItem
from app.modules.specials.exceptions import NoSpecialPlannedError
from app.modules.specials.models import DailySpecial, SpecialStatus, WeeklySpecial
from app.modules.specials.schemas import (
    WEEKDAY_NAMES,
    TodaySpecial,
    TodaySpecialSet,
    WeeklySpecialRead,
)

# Pas d'heure d'été au Sénégal, mais passer par le fuseau évite qu'un
# serveur réglé sur un autre fuseau change de jour au mauvais moment.
DAKAR = ZoneInfo("Africa/Dakar")


def today() -> date:
    return datetime.now(DAKAR).date()


def my_gargote_id(db: Session, owner_id: uuid.UUID) -> uuid.UUID:
    gargote_id = db.scalar(select(Gargote.id).where(Gargote.owner_id == owner_id))
    if gargote_id is None:
        raise GargoteNotFoundError()
    return gargote_id


def _check_item(db: Session, gargote_id: uuid.UUID, item_id: uuid.UUID) -> None:
    """Le plat doit être au menu de cette gargote."""
    found = db.scalar(
        select(MenuItem.id).where(MenuItem.id == item_id, MenuItem.gargote_id == gargote_id)
    )
    if found is None:
        raise MenuItemNotFoundError()


# ---------------------------------------------------------------------------
# Programme de la semaine
# ---------------------------------------------------------------------------


def list_weekly(db: Session, gargote_id: uuid.UUID) -> list[WeeklySpecialRead]:
    rows = db.scalars(
        select(WeeklySpecial)
        .where(WeeklySpecial.gargote_id == gargote_id)
        .order_by(WeeklySpecial.weekday)
        .execution_options(populate_existing=True)
    ).all()

    return [
        WeeklySpecialRead(
            weekday=row.weekday,
            weekday_name=WEEKDAY_NAMES[row.weekday],
            menu_item_id=row.menu_item_id,
            name=row.menu_item.name,
            price_fcfa=row.menu_item.price_fcfa,
        )
        for row in rows
    ]


def set_weekly(
    db: Session, owner_id: uuid.UUID, weekday: int, item_id: uuid.UUID
) -> list[WeeklySpecialRead]:
    gargote_id = my_gargote_id(db, owner_id)
    _check_item(db, gargote_id, item_id)

    db.execute(
        insert(WeeklySpecial)
        .values(id=uuid.uuid4(), gargote_id=gargote_id, weekday=weekday, menu_item_id=item_id)
        .on_conflict_do_update(
            index_elements=["gargote_id", "weekday"],
            set_={"menu_item_id": item_id, "updated_at": datetime.now(DAKAR)},
        )
    )
    db.commit()
    return list_weekly(db, gargote_id)


def clear_weekly(db: Session, owner_id: uuid.UUID, weekday: int) -> list[WeeklySpecialRead]:
    gargote_id = my_gargote_id(db, owner_id)
    db.execute(
        delete(WeeklySpecial).where(
            WeeklySpecial.gargote_id == gargote_id, WeeklySpecial.weekday == weekday
        )
    )
    db.commit()
    return list_weekly(db, gargote_id)


# ---------------------------------------------------------------------------
# Plat du jour
# ---------------------------------------------------------------------------


def today_specials(db: Session, gargote_ids: list[uuid.UUID]) -> dict[uuid.UUID, TodaySpecial]:
    """Plat du jour de plusieurs gargotes en deux requêtes, quel que soit
    leur nombre : l'accueil en affiche des dizaines d'un coup.

    Le plat fixé pour aujourd'hui l'emporte ; sinon, celui du programme.
    """
    if not gargote_ids:
        return {}

    day = today()
    result: dict[uuid.UUID, TodaySpecial] = {}

    for daily in db.scalars(
        select(DailySpecial).where(
            DailySpecial.gargote_id.in_(gargote_ids), DailySpecial.day == day
        )
        # Les objets déjà en session ne sont pas rafraîchis après un commit
        # (expire_on_commit=False) : sans cela, un statut juste modifié par
        # un upsert serait relu avec son ancienne valeur.
        .execution_options(populate_existing=True)
    ):
        result[daily.gargote_id] = _to_today(daily.menu_item, daily.status, confirmed=True)

    missing = [gargote_id for gargote_id in gargote_ids if gargote_id not in result]
    if missing:
        for weekly in db.scalars(
            select(WeeklySpecial).where(
                WeeklySpecial.gargote_id.in_(missing),
                WeeklySpecial.weekday == day.weekday(),
            )
            .execution_options(populate_existing=True)
        ):
            result[weekly.gargote_id] = _to_today(
                weekly.menu_item, SpecialStatus.AVAILABLE, confirmed=False
            )

    return result


def _to_today(item: MenuItem, status: SpecialStatus, *, confirmed: bool) -> TodaySpecial:
    return TodaySpecial(
        menu_item_id=item.id,
        name=item.name,
        price_fcfa=item.price_fcfa,
        photo_url=public_url(item.photo),
        status=status,
        is_confirmed=confirmed,
    )


def get_my_today(db: Session, owner_id: uuid.UUID) -> TodaySpecial | None:
    gargote_id = my_gargote_id(db, owner_id)
    return today_specials(db, [gargote_id]).get(gargote_id)


def set_today(db: Session, owner_id: uuid.UUID, data: TodaySpecialSet) -> TodaySpecial:
    gargote_id = my_gargote_id(db, owner_id)
    day = today()

    item_id = data.menu_item_id
    if item_id is None:
        # Plat déjà fixé aujourd'hui, sinon celui du programme
        item_id = db.scalar(
            select(DailySpecial.menu_item_id).where(
                DailySpecial.gargote_id == gargote_id, DailySpecial.day == day
            )
        ) or db.scalar(
            select(WeeklySpecial.menu_item_id).where(
                WeeklySpecial.gargote_id == gargote_id,
                WeeklySpecial.weekday == day.weekday(),
            )
        )
        if item_id is None:
            raise NoSpecialPlannedError()
    else:
        _check_item(db, gargote_id, item_id)

    db.execute(
        insert(DailySpecial)
        .values(
            id=uuid.uuid4(),
            gargote_id=gargote_id,
            day=day,
            menu_item_id=item_id,
            status=data.status,
        )
        .on_conflict_do_update(
            index_elements=["gargote_id", "day"],
            set_={
                "menu_item_id": item_id,
                "status": data.status,
                "updated_at": datetime.now(DAKAR),
            },
        )
    )
    db.commit()

    return today_specials(db, [gargote_id])[gargote_id]


def clear_today(db: Session, owner_id: uuid.UUID) -> TodaySpecial | None:
    """Annule le plat fixé pour aujourd'hui : le programme reprend la main."""
    gargote_id = my_gargote_id(db, owner_id)
    db.execute(
        delete(DailySpecial).where(
            DailySpecial.gargote_id == gargote_id, DailySpecial.day == today()
        )
    )
    db.commit()
    return today_specials(db, [gargote_id]).get(gargote_id)
