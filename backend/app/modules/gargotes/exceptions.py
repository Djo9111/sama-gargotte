class GargoteError(Exception):
    """Base des erreurs du module gargotes."""


class GargoteNotFoundError(GargoteError):
    """Gargote inexistante, ou non publiée pour un visiteur."""


class GargoteAlreadyExistsError(GargoteError):
    """Le compte a déjà une gargote (une seule par compte)."""


class MenuItemNotFoundError(GargoteError):
    """Plat inexistant, ou qui n'appartient pas à la gargote du compte."""
