from typing import Annotated

from fastapi import APIRouter, Path

from app.modules.auth.dependencies import CurrentUser, DbSession
from app.modules.specials import service
from app.modules.specials.schemas import (
    TodaySpecial,
    TodaySpecialSet,
    WeeklySpecialRead,
    WeeklySpecialSet,
)

router = APIRouter(prefix="/gargotes/me", tags=["Plat du jour"])

Weekday = Annotated[int, Path(ge=0, le=6, description="0 = lundi ... 6 = dimanche")]


@router.get("/weekly-specials", response_model=list[WeeklySpecialRead])
def read_weekly(current_user: CurrentUser, db: DbSession):
    return service.list_weekly(db, service.my_gargote_id(db, current_user.id))


@router.put("/weekly-specials/{weekday}", response_model=list[WeeklySpecialRead])
def set_weekly(
    weekday: Weekday, data: WeeklySpecialSet, current_user: CurrentUser, db: DbSession
):
    """Fixe le plat d'un jour du programme. Renvoie tout le programme."""
    return service.set_weekly(db, current_user.id, weekday, data.menu_item_id)


@router.delete("/weekly-specials/{weekday}", response_model=list[WeeklySpecialRead])
def clear_weekly(weekday: Weekday, current_user: CurrentUser, db: DbSession):
    return service.clear_weekly(db, current_user.id, weekday)


@router.get("/special/today", response_model=TodaySpecial | None)
def read_today(current_user: CurrentUser, db: DbSession):
    return service.get_my_today(db, current_user.id)


@router.put("/special/today", response_model=TodaySpecial)
def set_today(data: TodaySpecialSet, current_user: CurrentUser, db: DbSession):
    """Confirme ou change le plat du jour, et sa disponibilité."""
    return service.set_today(db, current_user.id, data)


@router.delete("/special/today", response_model=TodaySpecial | None)
def clear_today(current_user: CurrentUser, db: DbSession):
    """Revient au plat du programme."""
    return service.clear_today(db, current_user.id)
