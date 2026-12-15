class NoSpecialPlannedError(Exception):
    """Disponibilité envoyée sans plat, alors qu'aucun plat n'est prévu
    aujourd'hui (ni fixé ce jour, ni au programme)."""
