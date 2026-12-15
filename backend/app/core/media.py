"""Photos envoyées par les restaurateurs.

Chaque image est décodée puis réencodée en JPEG :
- les métadonnées EXIF disparaissent (une photo de téléphone contient
  souvent la position GPS exacte et le modèle de l'appareil) ;
- un fichier qui se fait passer pour une image est refusé ;
- la taille est plafonnée, pour des pages rapides sur une connexion mobile.
"""

import io
import uuid
from pathlib import Path

from PIL import Image, ImageOps, UnidentifiedImageError

from app.core.config import settings

MAX_DIMENSION = 1280
JPEG_QUALITY = 80
ALLOWED_FORMATS = {"JPEG", "PNG", "WEBP"}

# Une image de 1280 px de côté ne dépasse jamais ce nombre de pixels une
# fois décodée ; au-delà, refus avant décodage complet (bombe de décompression).
MAX_SOURCE_PIXELS = 40_000_000


class InvalidImageError(Exception):
    """Fichier illisible, format refusé ou trop lourd."""


def upload_root() -> Path:
    return Path(settings.UPLOAD_DIR).resolve()


def public_url(relative_path: str | None) -> str | None:
    if not relative_path:
        return None
    return f"{settings.PUBLIC_BASE_URL.rstrip('/')}/media/{relative_path}"


def save_image(data: bytes, folder: str) -> str:
    """Enregistre l'image et retourne son chemin relatif à UPLOAD_DIR."""
    if len(data) > settings.MAX_UPLOAD_SIZE_MB * 1024 * 1024:
        raise InvalidImageError(
            f"L'image dépasse {settings.MAX_UPLOAD_SIZE_MB} Mo"
        )

    try:
        with Image.open(io.BytesIO(data)) as source:
            if source.format not in ALLOWED_FORMATS:
                raise InvalidImageError("Format refusé : JPEG, PNG ou WebP")
            if source.width * source.height > MAX_SOURCE_PIXELS:
                raise InvalidImageError("Image trop grande")

            # Les téléphones enregistrent souvent l'image couchée avec une
            # consigne de rotation dans l'EXIF : on applique la rotation
            # avant de jeter l'EXIF, sinon la photo s'afficherait de travers.
            image = ImageOps.exif_transpose(source)
            image = image.convert("RGB")
            image.thumbnail((MAX_DIMENSION, MAX_DIMENSION))
    except (UnidentifiedImageError, OSError, Image.DecompressionBombError) as exc:
        raise InvalidImageError("Fichier image illisible") from exc

    relative_path = f"{folder}/{uuid.uuid4().hex}.jpg"
    destination = upload_root() / relative_path
    destination.parent.mkdir(parents=True, exist_ok=True)

    buffer = io.BytesIO()
    image.save(buffer, format="JPEG", quality=JPEG_QUALITY, optimize=True)
    destination.write_bytes(buffer.getvalue())

    return relative_path


def delete_image(relative_path: str | None) -> None:
    """Supprime un fichier d'UPLOAD_DIR. Silencieux s'il n'existe plus.

    Le chemin vient de la base, mais on vérifie quand même qu'il reste
    dans UPLOAD_DIR : une valeur altérée ne doit rien effacer d'autre.
    """
    if not relative_path:
        return

    root = upload_root()
    target = (root / relative_path).resolve()
    if not target.is_relative_to(root):
        return

    target.unlink(missing_ok=True)
