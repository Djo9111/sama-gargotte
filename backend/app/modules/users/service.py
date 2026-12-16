from sqlalchemy.orm import Session

from app.core import media
from app.core.security import verify_password
from app.modules.gargotes import service as gargotes_service
from app.modules.users.exceptions import WrongPasswordError
from app.modules.users.models import User


def delete_account(db: Session, user: User, password: str | None) -> None:
    """
    Supprime définitivement le compte après confirmation du mot de passe.

    Partent en cascade : les sessions, la gargote et son menu. Les photos
    sont effacées du disque une fois la suppression validée en base.
    """
    if user.hashed_password is not None:
        if password is None:
            raise WrongPasswordError()
        is_valid, _ = verify_password(password, user.hashed_password)
        if not is_valid:
            raise WrongPasswordError()

    photos = gargotes_service.owner_media_paths(db, user.id)

    db.delete(user)
    db.commit()

    for path in photos:
        media.delete_image(path)
