import uuid
from datetime import UTC, datetime

from sqlalchemy import delete, func, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session

from app.core.config import settings
from app.modules.gargotes.exceptions import GargoteNotFoundError
from app.modules.gargotes.models import Gargote
from app.modules.ratings.exceptions import RatingNotAllowedError, RatingNotFoundError
from app.modules.ratings.models import Rating
from app.modules.ratings.schemas import (
    MyRating,
    RatingPage,
    RatingRead,
    RatingSet,
    RatingSummary,
)
from app.modules.users.models import User

MAX_PAGE_SIZE = 50


def author_display_name(full_name: str) -> str:
    """« Awa Diop » devient « Awa D. »."""
    parts = full_name.split()
    if len(parts) < 2:
        return parts[0] if parts else "Anonyme"
    return f"{parts[0]} {parts[-1][0].upper()}."


def _published_gargote(db: Session, gargote_id: uuid.UUID) -> Gargote:
    gargote = db.scalar(
        select(Gargote).where(Gargote.id == gargote_id, Gargote.is_published.is_(True))
    )
    if gargote is None:
        raise GargoteNotFoundError()
    return gargote


def summaries(db: Session, gargote_ids: list[uuid.UUID]) -> dict[uuid.UUID, RatingSummary]:
    """Moyenne et nombre d'avis de plusieurs gargotes, en une requête."""
    if not gargote_ids:
        return {}

    rows = db.execute(
        select(Rating.gargote_id, func.avg(Rating.stars), func.count())
        .where(Rating.gargote_id.in_(gargote_ids))
        .group_by(Rating.gargote_id)
    ).all()

    found = {
        gargote_id: RatingSummary(average=round(float(average), 1), count=count)
        for gargote_id, average, count in rows
    }
    empty = RatingSummary(average=None, count=0)
    return {gargote_id: found.get(gargote_id, empty) for gargote_id in gargote_ids}


def rate(db: Session, user: User, gargote_id: uuid.UUID, data: RatingSet) -> MyRating:
    gargote = _published_gargote(db, gargote_id)

    if gargote.owner_id == user.id:
        raise RatingNotAllowedError("Vous ne pouvez pas noter votre propre gargote")
    if settings.OTP_REQUIRED and not user.is_phone_verified:
        # Seulement si la vérification par SMS est réactivée : un compte
        # créé sans code doit alors d'abord vérifier son numéro.
        raise RatingNotAllowedError("Vérifiez votre numéro pour laisser un avis")

    # Une note par compte et par gargote : la seconde remplace la première
    db.execute(
        insert(Rating)
        .values(
            id=uuid.uuid4(),
            user_id=user.id,
            gargote_id=gargote_id,
            stars=data.stars,
            comment=data.comment,
        )
        .on_conflict_do_update(
            index_elements=["user_id", "gargote_id"],
            set_={
                "stars": data.stars,
                "comment": data.comment,
                "updated_at": datetime.now(UTC),
            },
        )
    )
    db.commit()
    return get_mine(db, user.id, gargote_id)


def get_mine(db: Session, user_id: uuid.UUID, gargote_id: uuid.UUID) -> MyRating:
    rating = db.scalar(
        select(Rating)
        .where(Rating.user_id == user_id, Rating.gargote_id == gargote_id)
        .execution_options(populate_existing=True)
    )
    if rating is None:
        raise RatingNotFoundError()
    return MyRating(stars=rating.stars, comment=rating.comment, updated_at=rating.updated_at)


def remove(db: Session, user_id: uuid.UUID, gargote_id: uuid.UUID) -> None:
    db.execute(
        delete(Rating).where(Rating.user_id == user_id, Rating.gargote_id == gargote_id)
    )
    db.commit()


def list_for_gargote(
    db: Session, gargote_id: uuid.UUID, offset: int = 0, limit: int = 20
) -> RatingPage:
    _published_gargote(db, gargote_id)

    ratings = db.scalars(
        select(Rating)
        .where(Rating.gargote_id == gargote_id)
        .order_by(Rating.updated_at.desc(), Rating.id)
        .offset(offset)
        .limit(limit)
    ).all()

    return RatingPage(
        summary=summaries(db, [gargote_id])[gargote_id],
        items=[
            RatingRead(
                author_name=author_display_name(rating.author.full_name),
                stars=rating.stars,
                comment=rating.comment,
                created_at=rating.created_at,
                updated_at=rating.updated_at,
            )
            for rating in ratings
        ],
    )
