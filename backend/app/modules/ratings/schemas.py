from datetime import datetime

from pydantic import BaseModel, Field, field_validator

from app.shared.schemas import StrictModel
from app.shared.validators import normalize_text


class RatingSet(StrictModel):
    stars: int = Field(ge=1, le=5)
    comment: str | None = Field(default=None, max_length=500)

    @field_validator("comment")
    @classmethod
    def clean_comment(cls, value: str | None) -> str | None:
        if value is None:
            return None
        return normalize_text(value) or None


class RatingRead(BaseModel):
    # Prénom et initiale seulement : un avis n'a pas à exposer le nom
    # complet, et encore moins le numéro de téléphone.
    author_name: str
    stars: int
    comment: str | None
    created_at: datetime
    updated_at: datetime


class MyRating(BaseModel):
    stars: int
    comment: str | None
    updated_at: datetime


class RatingSummary(BaseModel):
    average: float | None
    count: int


class RatingPage(BaseModel):
    summary: RatingSummary
    items: list[RatingRead]
