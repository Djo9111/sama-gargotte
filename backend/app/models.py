"""Registre des modèles : importe tout pour qu'Alembic les détecte."""

from app.shared.base_model import Base
from app.modules.users import models as users_models  # noqa: F401
from app.modules.auth import models as auth_models  # noqa: F401
from app.modules.otp import models as otp_models  # noqa: F401
from app.modules.gargotes import models as gargotes_models  # noqa: F401
from app.modules.specials import models as specials_models  # noqa: F401
from app.modules.ratings import models as ratings_models  # noqa: F401

__all__ = ["Base"]
