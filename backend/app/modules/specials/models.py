import enum
import uuid
from datetime import date

from sqlalchemy import CheckConstraint, Date, Enum, ForeignKey, SmallInteger, UniqueConstraint
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.modules.gargotes.models import MenuItem
from app.shared.base_model import Base, TimestampMixin, UUIDPrimaryKeyMixin


class SpecialStatus(str, enum.Enum):
    AVAILABLE = "available"
    ALMOST_GONE = "almost_gone"
    SOLD_OUT = "sold_out"


class WeeklySpecial(UUIDPrimaryKeyMixin, TimestampMixin, Base):
    """Programme de la semaine : le plat prévu chaque jour.

    Beaucoup de gargotes tournent sur un cycle fixe (lundi thieb, mardi
    yassa...) : saisi une fois, il sert toutes les semaines.
    """

    __tablename__ = "weekly_specials"

    gargote_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("gargotes.id", ondelete="CASCADE")
    )
    # 0 = lundi ... 6 = dimanche, comme date.weekday()
    weekday: Mapped[int] = mapped_column(SmallInteger)
    menu_item_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("menu_items.id", ondelete="CASCADE")
    )

    menu_item: Mapped[MenuItem] = relationship(lazy="joined")

    __table_args__ = (
        UniqueConstraint("gargote_id", "weekday"),
        CheckConstraint("weekday BETWEEN 0 AND 6", name="weekday_range"),
    )


class DailySpecial(UUIDPrimaryKeyMixin, TimestampMixin, Base):
    """Plat du jour effectif pour une date : confirme ou remplace le
    programme, et porte la disponibilité."""

    __tablename__ = "daily_specials"

    gargote_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("gargotes.id", ondelete="CASCADE")
    )
    day: Mapped[date] = mapped_column(Date)
    menu_item_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("menu_items.id", ondelete="CASCADE")
    )
    status: Mapped[SpecialStatus] = mapped_column(
        Enum(
            SpecialStatus,
            name="special_status",
            native_enum=False,
            create_constraint=True,
            length=20,
            values_callable=lambda members: [member.value for member in members],
        ),
        default=SpecialStatus.AVAILABLE,
        server_default=SpecialStatus.AVAILABLE.value,
    )

    menu_item: Mapped[MenuItem] = relationship(lazy="joined")

    __table_args__ = (UniqueConstraint("gargote_id", "day"),)
