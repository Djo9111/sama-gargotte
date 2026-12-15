"""Gargotes et menus, avec PostGIS pour la recherche par rayon

Revision ID: 0002_gargotes_menu
Revises: 0001_initial_auth
Create Date: 2026-12-15 09:00:00

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = "0002_gargotes_menu"
down_revision: Union[str, Sequence[str], None] = "0001_initial_auth"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def _timestamps() -> list[sa.Column]:
    return [
        sa.Column("id", sa.UUID(), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False),
    ]


def upgrade() -> None:
    # Jamais supprimée au downgrade : d'autres objets de la base pourraient
    # en dépendre, et la garder ne coûte rien.
    op.execute("CREATE EXTENSION IF NOT EXISTS postgis")

    op.create_table(
        "gargotes",
        sa.Column("owner_id", sa.UUID(), nullable=False),
        sa.Column("name", sa.String(length=80), nullable=False),
        sa.Column("description", sa.String(length=500), nullable=True),
        sa.Column("quartier", sa.String(length=80), nullable=False),
        sa.Column("address", sa.String(length=200), nullable=True),
        sa.Column("phone_number", sa.String(length=20), nullable=False),
        sa.Column("whatsapp_number", sa.String(length=20), nullable=True),
        sa.Column("opening_hours", sa.String(length=100), nullable=True),
        sa.Column("latitude", sa.Float(), nullable=False),
        sa.Column("longitude", sa.Float(), nullable=False),
        sa.Column("cover_photo", sa.String(length=200), nullable=True),
        sa.Column("is_published", sa.Boolean(), server_default=sa.text("true"), nullable=False),
        *_timestamps(),
        sa.CheckConstraint("latitude BETWEEN -90 AND 90", name=op.f("ck_gargotes_latitude_range")),
        sa.CheckConstraint("longitude BETWEEN -180 AND 180", name=op.f("ck_gargotes_longitude_range")),
        sa.ForeignKeyConstraint(
            ["owner_id"], ["users.id"],
            name=op.f("fk_gargotes_owner_id_users"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_gargotes")),
        sa.UniqueConstraint("owner_id", name=op.f("uq_gargotes_owner_id")),
    )

    # Colonne calculée par PostgreSQL à partir de latitude et longitude
    op.execute(
        "ALTER TABLE gargotes ADD COLUMN location geography(Point,4326) "
        "GENERATED ALWAYS AS "
        "((ST_SetSRID(ST_MakePoint(longitude, latitude), 4326))::geography) STORED"
    )
    op.execute("CREATE INDEX ix_gargotes_location ON gargotes USING GIST (location)")

    op.create_table(
        "menu_items",
        sa.Column("gargote_id", sa.UUID(), nullable=False),
        sa.Column("name", sa.String(length=80), nullable=False),
        sa.Column("description", sa.String(length=300), nullable=True),
        sa.Column("price_fcfa", sa.Integer(), nullable=False),
        sa.Column("photo", sa.String(length=200), nullable=True),
        sa.Column("is_available", sa.Boolean(), server_default=sa.text("true"), nullable=False),
        *_timestamps(),
        sa.CheckConstraint("price_fcfa > 0", name=op.f("ck_menu_items_price_positive")),
        sa.ForeignKeyConstraint(
            ["gargote_id"], ["gargotes.id"],
            name=op.f("fk_menu_items_gargote_id_gargotes"),
            ondelete="CASCADE",
        ),
        sa.PrimaryKeyConstraint("id", name=op.f("pk_menu_items")),
    )
    op.create_index(op.f("ix_menu_items_gargote_id"), "menu_items", ["gargote_id"])


def downgrade() -> None:
    op.drop_index(op.f("ix_menu_items_gargote_id"), table_name="menu_items")
    op.drop_table("menu_items")
    op.execute("DROP INDEX IF EXISTS ix_gargotes_location")
    op.drop_table("gargotes")
