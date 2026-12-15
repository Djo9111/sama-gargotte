import uuid
from datetime import datetime

from pydantic import (
    BaseModel,
    ConfigDict,
    Field,
    computed_field,
    field_validator,
    model_validator,
)

from app.core.media import public_url
from app.modules.ratings.schemas import RatingSummary
from app.modules.specials.schemas import TodaySpecial, WeeklySpecialRead
from app.shared.schemas import StrictModel
from app.shared.validators import normalize_senegal_phone, normalize_text

# ---------------------------------------------------------------------------
# Entrées
# ---------------------------------------------------------------------------


def _reject_null(model: BaseModel, required: tuple[str, ...]) -> None:
    """Dans une modification partielle, un champ absent ne change pas, mais
    un champ obligatoire envoyé à null est une erreur, pas un effacement."""
    for name in required:
        if name in model.model_fields_set and getattr(model, name) is None:
            raise ValueError(f"{name} ne peut pas être vide")


def _clean_optional(value: str | None) -> str | None:
    if value is None:
        return None
    cleaned = normalize_text(value)
    return cleaned or None


class _GargoteFields(StrictModel):
    """Règles communes à la création et à la modification."""

    @field_validator("name", "quartier", check_fields=False)
    @classmethod
    def clean_required_text(cls, value: str | None) -> str | None:
        if value is None:
            return None
        cleaned = normalize_text(value)
        if len(cleaned) < 2:
            raise ValueError("Au moins 2 caractères")
        return cleaned

    @field_validator("description", "address", "opening_hours", check_fields=False)
    @classmethod
    def clean_optional_text(cls, value: str | None) -> str | None:
        return _clean_optional(value)

    @field_validator("phone_number", check_fields=False)
    @classmethod
    def validate_phone(cls, value: str | None) -> str | None:
        return None if value is None else normalize_senegal_phone(value)

    @field_validator("whatsapp_number", check_fields=False)
    @classmethod
    def validate_whatsapp(cls, value: str | None) -> str | None:
        value = _clean_optional(value)
        return None if value is None else normalize_senegal_phone(value)


class GargoteCreate(_GargoteFields):
    name: str = Field(max_length=80)
    quartier: str = Field(max_length=80)
    phone_number: str = Field(max_length=30)
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)
    description: str | None = Field(default=None, max_length=500)
    address: str | None = Field(default=None, max_length=200)
    whatsapp_number: str | None = Field(default=None, max_length=30)
    opening_hours: str | None = Field(default=None, max_length=100)


class GargoteUpdate(_GargoteFields):
    """Modification partielle : seuls les champs envoyés changent."""

    name: str | None = Field(default=None, max_length=80)
    quartier: str | None = Field(default=None, max_length=80)
    phone_number: str | None = Field(default=None, max_length=30)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)
    description: str | None = Field(default=None, max_length=500)
    address: str | None = Field(default=None, max_length=200)
    whatsapp_number: str | None = Field(default=None, max_length=30)
    opening_hours: str | None = Field(default=None, max_length=100)
    is_published: bool | None = None

    @model_validator(mode="after")
    def check_required(self) -> "GargoteUpdate":
        _reject_null(
            self,
            ("name", "quartier", "phone_number", "latitude", "longitude", "is_published"),
        )
        return self


class _MenuItemFields(StrictModel):
    @field_validator("name", check_fields=False)
    @classmethod
    def clean_name(cls, value: str | None) -> str | None:
        if value is None:
            return None
        cleaned = normalize_text(value)
        if len(cleaned) < 2:
            raise ValueError("Au moins 2 caractères")
        return cleaned

    @field_validator("description", check_fields=False)
    @classmethod
    def clean_description(cls, value: str | None) -> str | None:
        return _clean_optional(value)


# Un plat de gargote dépasse rarement quelques milliers de francs : le
# plafond attrape surtout les zéros en trop tapés par erreur.
MIN_PRICE_FCFA = 50
MAX_PRICE_FCFA = 50_000


class MenuItemCreate(_MenuItemFields):
    name: str = Field(max_length=80)
    price_fcfa: int = Field(ge=MIN_PRICE_FCFA, le=MAX_PRICE_FCFA)
    description: str | None = Field(default=None, max_length=300)
    is_available: bool = True


class MenuItemUpdate(_MenuItemFields):
    name: str | None = Field(default=None, max_length=80)
    price_fcfa: int | None = Field(default=None, ge=MIN_PRICE_FCFA, le=MAX_PRICE_FCFA)
    description: str | None = Field(default=None, max_length=300)
    is_available: bool | None = None

    @model_validator(mode="after")
    def check_required(self) -> "MenuItemUpdate":
        _reject_null(self, ("name", "price_fcfa", "is_available"))
        return self


# ---------------------------------------------------------------------------
# Sorties
# ---------------------------------------------------------------------------


class MenuItemRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    name: str
    description: str | None
    price_fcfa: int
    is_available: bool
    photo: str | None = Field(exclude=True)

    @computed_field
    @property
    def photo_url(self) -> str | None:
        return public_url(self.photo)


class GargoteRead(BaseModel):
    """Fiche publique d'une gargote."""

    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    name: str
    description: str | None
    quartier: str
    address: str | None
    phone_number: str
    whatsapp_number: str | None
    opening_hours: str | None
    latitude: float
    longitude: float
    cover_photo: str | None = Field(exclude=True)

    @computed_field
    @property
    def cover_photo_url(self) -> str | None:
        return public_url(self.cover_photo)


_NO_RATING = RatingSummary(average=None, count=0)


class GargoteDetail(GargoteRead):
    menu_items: list[MenuItemRead]
    # Calculés à part (plusieurs tables), complétés par le routeur
    today_special: TodaySpecial | None = None
    rating: RatingSummary = _NO_RATING


class MyGargote(GargoteDetail):
    """Vue du propriétaire : comme la fiche publique, plus l'état de publication."""

    is_published: bool
    created_at: datetime
    weekly_specials: list[WeeklySpecialRead] = []


class GargoteNearby(BaseModel):
    """Résumé pour la liste de l'accueil."""

    id: uuid.UUID
    name: str
    quartier: str
    latitude: float
    longitude: float
    distance_m: int
    cover_photo_url: str | None
    today_special: TodaySpecial | None = None
    rating: RatingSummary = _NO_RATING
