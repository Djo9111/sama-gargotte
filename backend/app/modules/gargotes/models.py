import uuid

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    Computed,
    Float,
    ForeignKey,
    Index,
    Integer,
    String,
    text,
)
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship
from sqlalchemy.types import UserDefinedType

from app.shared.base_model import Base, TimestampMixin, UUIDPrimaryKeyMixin


class Geography(UserDefinedType):
    """Point PostGIS en degrés (WGS 84). Les distances calculées sur ce
    type sont en mètres, sur la sphère terrestre."""

    cache_ok = True

    def get_col_spec(self, **kw) -> str:
        return "geography(Point,4326)"


class Gargote(UUIDPrimaryKeyMixin, TimestampMixin, Base):
    __tablename__ = "gargotes"

    # Une seule gargote par compte pour le MVP
    owner_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="CASCADE"),
        unique=True,
    )

    name: Mapped[str] = mapped_column(String(80))
    description: Mapped[str | None] = mapped_column(String(500))
    quartier: Mapped[str] = mapped_column(String(80))
    address: Mapped[str | None] = mapped_column(String(200))
    phone_number: Mapped[str] = mapped_column(String(20))
    whatsapp_number: Mapped[str | None] = mapped_column(String(20))
    opening_hours: Mapped[str | None] = mapped_column(String(100))

    # Latitude et longitude sont la source ; PostgreSQL en déduit le point
    # PostGIS, indexé pour la recherche par rayon. Rien à maintenir à la main.
    latitude: Mapped[float] = mapped_column(Float)
    longitude: Mapped[float] = mapped_column(Float)
    location: Mapped[object] = mapped_column(
        Geography(),
        Computed(
            "(ST_SetSRID(ST_MakePoint(longitude, latitude), 4326))::geography",
            persisted=True,
        ),
        deferred=True,
    )

    # Chemin relatif dans UPLOAD_DIR, jamais une URL : l'adresse publique
    # du serveur peut changer (PC local aujourd'hui, hébergeur demain).
    cover_photo: Mapped[str | None] = mapped_column(String(200))

    is_published: Mapped[bool] = mapped_column(
        Boolean, default=True, server_default=text("true")
    )

    menu_items: Mapped[list["MenuItem"]] = relationship(
        back_populates="gargote",
        cascade="all, delete-orphan",
        order_by="MenuItem.created_at",
    )

    __table_args__ = (
        CheckConstraint("latitude BETWEEN -90 AND 90", name="latitude_range"),
        CheckConstraint("longitude BETWEEN -180 AND 180", name="longitude_range"),
        Index("ix_gargotes_location", "location", postgresql_using="gist"),
    )

    def __repr__(self) -> str:
        return f"<Gargote id={self.id}>"


class MenuItem(UUIDPrimaryKeyMixin, TimestampMixin, Base):
    __tablename__ = "menu_items"

    gargote_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("gargotes.id", ondelete="CASCADE"),
        index=True,
    )
    name: Mapped[str] = mapped_column(String(80))
    description: Mapped[str | None] = mapped_column(String(300))
    price_fcfa: Mapped[int] = mapped_column(Integer)
    photo: Mapped[str | None] = mapped_column(String(200))
    is_available: Mapped[bool] = mapped_column(
        Boolean, default=True, server_default=text("true")
    )

    gargote: Mapped[Gargote] = relationship(back_populates="menu_items")

    __table_args__ = (
        CheckConstraint("price_fcfa > 0", name="price_positive"),
    )

    def __repr__(self) -> str:
        return f"<MenuItem id={self.id}>"
