import uuid

from pydantic import BaseModel

from app.modules.specials.models import SpecialStatus
from app.shared.schemas import StrictModel

WEEKDAY_NAMES = ("lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi", "dimanche")


class WeeklySpecialSet(StrictModel):
    menu_item_id: uuid.UUID


class TodaySpecialSet(StrictModel):
    """Plat du jour. Sans menu_item_id, on garde le plat déjà choisi pour
    aujourd'hui, ou à défaut celui du programme : changer seulement la
    disponibilité tient alors en un appui."""

    menu_item_id: uuid.UUID | None = None
    status: SpecialStatus = SpecialStatus.AVAILABLE


class WeeklySpecialRead(BaseModel):
    weekday: int
    weekday_name: str
    menu_item_id: uuid.UUID
    name: str
    price_fcfa: int


class TodaySpecial(BaseModel):
    menu_item_id: uuid.UUID
    name: str
    price_fcfa: int
    photo_url: str | None
    status: SpecialStatus
    # Faux : plat tiré du programme, pas encore confirmé ce jour par la
    # gargote. L'appli peut l'afficher « prévu » plutôt que « confirmé ».
    is_confirmed: bool
