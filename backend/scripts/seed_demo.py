"""Gargotes de démonstration autour d'un point, pour tester l'appli.

    .venv\\Scripts\\python -m scripts.seed_demo
    .venv\\Scripts\\python -m scripts.seed_demo --lat 14.7645 --lng -17.3660

Relancer le script remplace les données de démo précédentes (et seulement
elles : les comptes de démo sont reconnus à leur numéro, 70 000 0x xx).
Établissements et personnes fictifs.

Comptes de démo (mot de passe commun : DEMO_PASSWORD ci-dessous) :
- restaurateurs : 70 000 01 01 à 70 000 01 10
- clients       : 70 000 02 01 à 70 000 02 06
"""

import argparse
import io
import math
import random

from PIL import Image, ImageDraw, ImageFont
from sqlalchemy import delete, select

from app.core import media
from app.core.config import settings
from app.core.database import SessionLocal
from app.core.security import hash_password
from app.modules.gargotes import service as gargotes_service
from app.modules.gargotes.models import Gargote, MenuItem
from app.modules.ratings.models import Rating
from app.modules.specials.models import DailySpecial, SpecialStatus, WeeklySpecial
from app.modules.specials.service import today
from app.modules.users.models import User

DEMO_PASSWORD = "Demo-Gargotte-2026"
RUFISQUE = (14.7167, -17.2736)

# (nom, quartier, distance en m, direction en degrés, couleur, menu, programme lun..sam)
GARGOTES = [
    ("Chez Awa", "Keury Kao", 150, 30, (180, 70, 42),
     [("Thiéboudiène", 1500), ("Yassa poulet", 1500), ("Mafé", 1000), ("Thiou poisson", 1250)],
     ["Thiéboudiène", "Yassa poulet", "Mafé", "Thiéboudiène", "Thiou poisson", "Yassa poulet"]),
    ("La Terrasse", "Centre-ville", 450, 110, (46, 125, 79),
     [("Yassa poulet", 2000), ("Poulet braisé frites", 2500), ("Salade composée", 1500)],
     ["Yassa poulet", "Poulet braisé frites", "Yassa poulet", "Salade composée", "Poulet braisé frites", None]),
    ("Chez Fatou", "Diokoul", 700, 200, (217, 146, 46),
     [("Mafé", 1000), ("Domoda", 1000), ("Soupou kandja", 1250)],
     ["Mafé", "Domoda", "Soupou kandja", "Mafé", "Domoda", "Soupou kandja"]),
    ("Le Baobab", "Colobane", 950, 300, (90, 60, 40),
     [("Thiéboudiène", 1750), ("Caldou", 1500), ("Ceebu yapp", 2000)],
     ["Ceebu yapp", "Thiéboudiène", "Caldou", "Thiéboudiène", "Ceebu yapp", "Thiéboudiène"]),
    ("Dibiterie Baye Fall", "Thiawlène", 1200, 60, (120, 40, 30),
     [("Dibi mouton", 3000), ("Dibi poulet", 2000), ("Frites", 500)],
     ["Dibi mouton", "Dibi poulet", "Dibi mouton", "Dibi poulet", "Dibi mouton", "Dibi mouton"]),
    ("Restaurant Teranga", "Keury Souf", 1500, 160, (30, 90, 120),
     [("Thiéboudiène", 2000), ("Yassa poisson", 2000), ("Vermicelles poulet", 1750), ("Bissap", 300)],
     ["Thiéboudiène", "Yassa poisson", "Vermicelles poulet", "Thiéboudiène", "Yassa poisson", None]),
    ("Chez Ndèye", "Mérina", 1900, 250, (160, 50, 90),
     [("Mbakhal", 1000), ("Thiéré mboum", 1000), ("Lakh", 500)],
     ["Mbakhal", "Thiéré mboum", "Mbakhal", "Thiéré mboum", "Mbakhal", "Thiéré mboum"]),
    ("Gargote du Marché", "Centre-ville", 2300, 340, (70, 110, 50),
     [("Thiéboudiène", 1250), ("Mafé", 1000), ("Riz sauce arachide", 1000)],
     ["Thiéboudiène", "Mafé", "Thiéboudiène", "Riz sauce arachide", "Thiéboudiène", "Mafé"]),
    ("Chez Tata Khady", "Arafat", 2800, 20, (200, 110, 60),
     [("Couscous sénégalais", 1250), ("Yassa poulet", 1500), ("Domoda", 1000)],
     ["Couscous sénégalais", "Yassa poulet", "Domoda", "Yassa poulet", "Couscous sénégalais", None]),
    ("Fast-food Le Ndiaye", "Gouye Mouride", 3400, 140, (40, 40, 40),
     [("Shawarma", 1500), ("Hamburger", 2000), ("Fataya", 200)],
     ["Shawarma", "Hamburger", "Shawarma", "Hamburger", "Shawarma", "Shawarma"]),
]

CLIENTS = ["Moussa Diallo", "Binta Sow", "Ibrahima Ndiaye", "Aïssatou Ba", "Cheikh Fall", "Mariama Cissé"]
COMMENTS = [
    "Très bon, et copieux.",
    "Le thieb était excellent, service rapide.",
    "Bon rapport qualité-prix.",
    "Un peu d'attente à midi, mais ça vaut le coup.",
    "Correct, sans plus.",
    None,
    None,
]


def _owner_phone(index: int) -> str:
    return f"+221{700000101 + index}"


def _client_phone(index: int) -> str:
    return f"+221{700000201 + index}"


def _offset(lat: float, lng: float, distance_m: float, bearing_deg: float) -> tuple[float, float]:
    """Point à distance_m dans la direction donnée (assez précis à cette échelle)."""
    bearing = math.radians(bearing_deg)
    d_lat = distance_m * math.cos(bearing) / 111_320
    d_lng = distance_m * math.sin(bearing) / (111_320 * math.cos(math.radians(lat)))
    return round(lat + d_lat, 6), round(lng + d_lng, 6)


def _placeholder(text: str, color: tuple[int, int, int]) -> bytes:
    """Photo de remplacement : un aplat de couleur et le nom."""
    image = Image.new("RGB", (800, 500), color)
    draw = ImageDraw.Draw(image)
    font = ImageFont.load_default(size=56)
    box = draw.textbbox((0, 0), text, font=font)
    position = ((800 - (box[2] - box[0])) / 2, (500 - (box[3] - box[1])) / 2)
    draw.text(position, text, fill="white", font=font)
    buffer = io.BytesIO()
    image.save(buffer, format="JPEG")
    return buffer.getvalue()


def _clear_previous(db) -> None:
    phones = [_owner_phone(i) for i in range(len(GARGOTES))] + [
        _client_phone(i) for i in range(len(CLIENTS))
    ]
    users = db.scalars(select(User).where(User.phone_number.in_(phones))).all()
    photos = [path for user in users for path in gargotes_service.owner_media_paths(db, user.id)]
    db.execute(delete(User).where(User.phone_number.in_(phones)))
    db.commit()
    for path in photos:
        media.delete_image(path)
    print(f"Anciennes données de démo supprimées ({len(users)} comptes)")


def seed(lat: float, lng: float) -> None:
    if settings.ENVIRONMENT != "development":
        raise SystemExit("Données de démo : uniquement en développement")

    rng = random.Random(2026)
    password_hash = hash_password(DEMO_PASSWORD)
    day = today()
    statuses = [SpecialStatus.AVAILABLE, SpecialStatus.AVAILABLE, SpecialStatus.ALMOST_GONE, SpecialStatus.SOLD_OUT]

    with SessionLocal() as db:
        _clear_previous(db)

        clients = [
            User(phone_number=_client_phone(i), full_name=name, hashed_password=password_hash, is_phone_verified=True)
            for i, name in enumerate(CLIENTS)
        ]
        db.add_all(clients)

        for index, (name, quartier, distance, bearing, color, menu, program) in enumerate(GARGOTES):
            owner = User(
                phone_number=_owner_phone(index),
                full_name=f"Gérant {name}",
                hashed_password=password_hash,
                is_phone_verified=True,
            )
            db.add(owner)
            db.flush()

            g_lat, g_lng = _offset(lat, lng, distance, bearing)
            gargote = Gargote(
                owner_id=owner.id,
                name=name,
                quartier=quartier,
                phone_number=owner.phone_number,
                whatsapp_number=owner.phone_number,
                opening_hours="Lun-Sam 11h-16h",
                latitude=g_lat,
                longitude=g_lng,
                cover_photo=media.save_image(_placeholder(name, color), gargotes_service.GARGOTE_PHOTO_FOLDER),
            )
            db.add(gargote)
            db.flush()

            items = {}
            for dish, price in menu:
                item = MenuItem(gargote_id=gargote.id, name=dish, price_fcfa=price)
                db.add(item)
                items[dish] = item
            db.flush()

            for weekday, dish in enumerate(program):
                if dish is not None:
                    db.add(WeeklySpecial(gargote_id=gargote.id, weekday=weekday, menu_item_id=items[dish].id))

            # Les deux tiers ont confirmé leur plat aujourd'hui, avec un statut varié
            planned = program[day.weekday()] if day.weekday() < len(program) else None
            if planned is not None and index % 3 != 2:
                db.add(DailySpecial(
                    gargote_id=gargote.id,
                    day=day,
                    menu_item_id=items[planned].id,
                    status=statuses[index % len(statuses)],
                ))

            for client in rng.sample(clients, rng.randint(1, len(clients))):
                db.add(Rating(
                    user_id=client.id,
                    gargote_id=gargote.id,
                    stars=rng.choice([3, 4, 4, 5, 5]),
                    comment=rng.choice(COMMENTS),
                ))

        db.commit()

    print(f"{len(GARGOTES)} gargotes créées autour de ({lat}, {lng}), entre 150 m et 3,4 km")
    print(f"{len(CLIENTS)} clients. Mot de passe des comptes de démo : {DEMO_PASSWORD}")
    print(f"Exemple de restaurateur : {_owner_phone(0)} (Chez Awa)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--lat", type=float, default=RUFISQUE[0])
    parser.add_argument("--lng", type=float, default=RUFISQUE[1])
    args = parser.parse_args()
    seed(args.lat, args.lng)
