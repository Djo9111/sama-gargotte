import uuid
from typing import Annotated

from fastapi import APIRouter, Query, Request, status

from app.core.rate_limit import limiter
from app.modules.auth.dependencies import CurrentUser, DbSession
from app.modules.ratings import service
from app.modules.ratings.schemas import MyRating, RatingPage, RatingSet

router = APIRouter(prefix="/gargotes/{gargote_id}", tags=["Notes"])


@router.get("/ratings", response_model=RatingPage)
def list_ratings(
    gargote_id: uuid.UUID,
    db: DbSession,
    offset: Annotated[int, Query(ge=0)] = 0,
    limit: Annotated[int, Query(ge=1, le=service.MAX_PAGE_SIZE)] = 20,
):
    return service.list_for_gargote(db, gargote_id, offset, limit)


@router.get("/rating", response_model=MyRating)
def read_my_rating(gargote_id: uuid.UUID, current_user: CurrentUser, db: DbSession):
    return service.get_mine(db, current_user.id, gargote_id)


@router.put("/rating", response_model=MyRating)
@limiter.limit("30/hour")
def rate(
    request: Request,
    gargote_id: uuid.UUID,
    data: RatingSet,
    current_user: CurrentUser,
    db: DbSession,
):
    return service.rate(db, current_user, gargote_id, data)


@router.delete("/rating", status_code=status.HTTP_204_NO_CONTENT)
def remove_rating(gargote_id: uuid.UUID, current_user: CurrentUser, db: DbSession) -> None:
    service.remove(db, current_user.id, gargote_id)
