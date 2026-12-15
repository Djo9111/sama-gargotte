class RatingError(Exception):
    """Base des erreurs du module notes."""


class RatingNotAllowedError(RatingError):
    """Le compte ne peut pas noter cette gargote (la sienne, ou numéro non vérifié)."""


class RatingNotFoundError(RatingError):
    """Le compte n'a pas encore noté cette gargote."""
