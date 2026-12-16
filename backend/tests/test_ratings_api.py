import pytest

from app.core.config import settings
from app.modules.ratings.service import author_display_name

from tests.helpers import API, create_account

RUFISQUE = {"lat": 14.7167, "lng": -17.2736}


def _gargote(client, phone="771111111") -> tuple[dict, str]:
    headers = create_account(client, phone, name="Awa Diop")
    gargote_id = client.post(
        f"{API}/gargotes",
        json={
            "name": "Chez Awa",
            "quartier": "Keury Kao",
            "phone_number": phone,
            "latitude": RUFISQUE["lat"],
            "longitude": RUFISQUE["lng"],
        },
        headers=headers,
    ).json()["id"]
    return headers, gargote_id


def _rate(client, gargote_id, headers, stars, comment=None):
    return client.put(
        f"{API}/gargotes/{gargote_id}/rating",
        json={"stars": stars, "comment": comment},
        headers=headers,
    )


def test_rate_requires_authentication(client):
    _, gargote_id = _gargote(client)

    response = client.put(f"{API}/gargotes/{gargote_id}/rating", json={"stars": 5})

    assert response.status_code == 401


def test_rate_and_read_summary(client):
    _, gargote_id = _gargote(client)
    moussa = create_account(client, "772222222", name="Moussa Ndiaye Fall")
    binta = create_account(client, "773333333", name="Binta Sow")

    first = _rate(client, gargote_id, moussa, 5, "  Le meilleur   thieb du quartier ")
    _rate(client, gargote_id, binta, 4)

    assert first.status_code == 200
    assert first.json()["comment"] == "Le meilleur thieb du quartier"

    page = client.get(f"{API}/gargotes/{gargote_id}/ratings").json()
    assert page["summary"] == {"average": 4.5, "count": 2}
    authors = {item["author_name"] for item in page["items"]}
    assert authors == {"Moussa F.", "Binta S."}
    assert "phone_number" not in str(page)


def test_second_rating_replaces_the_first(client):
    _, gargote_id = _gargote(client)
    moussa = create_account(client, "772222222")

    _rate(client, gargote_id, moussa, 1, "Froid")
    updated = _rate(client, gargote_id, moussa, 4, "Mieux cette fois")

    assert updated.json()["stars"] == 4
    page = client.get(f"{API}/gargotes/{gargote_id}/ratings").json()
    assert page["summary"]["count"] == 1
    assert page["items"][0]["comment"] == "Mieux cette fois"


def test_owner_cannot_rate_own_gargote(client):
    owner, gargote_id = _gargote(client)

    response = _rate(client, gargote_id, owner, 5)

    assert response.status_code == 403


def test_account_without_sms_code_can_rate(no_verification_client):
    # Inscription sans code SMS : le compte peut noter tout de suite
    client = no_verification_client
    _, gargote_id = _gargote(client)
    moussa = create_account(client, "772222222")

    response = _rate(client, gargote_id, moussa, 5)

    assert response.status_code == 200


def test_unverified_account_cannot_rate_once_sms_is_back(no_verification_client, monkeypatch):
    # Si la vérification par SMS est réactivée, les comptes créés sans code
    # doivent d'abord vérifier leur numéro
    client = no_verification_client
    _, gargote_id = _gargote(client)
    unverified = create_account(client, "772222222")
    monkeypatch.setattr(settings, "OTP_REQUIRED", True)

    response = _rate(client, gargote_id, unverified, 5)

    assert response.status_code == 403


@pytest.mark.parametrize("stars", [0, 6, -1])
def test_stars_out_of_range(client, stars):
    _, gargote_id = _gargote(client)
    moussa = create_account(client, "772222222")

    assert _rate(client, gargote_id, moussa, stars).status_code == 422


def test_cannot_rate_unpublished_gargote(client):
    owner, gargote_id = _gargote(client)
    client.patch(f"{API}/gargotes/me", json={"is_published": False}, headers=owner)
    moussa = create_account(client, "772222222")

    assert _rate(client, gargote_id, moussa, 5).status_code == 404
    assert client.get(f"{API}/gargotes/{gargote_id}/ratings").status_code == 404


def test_my_rating_and_removal(client):
    _, gargote_id = _gargote(client)
    moussa = create_account(client, "772222222")
    url = f"{API}/gargotes/{gargote_id}/rating"

    assert client.get(url, headers=moussa).status_code == 404
    _rate(client, gargote_id, moussa, 3)
    assert client.get(url, headers=moussa).json()["stars"] == 3

    assert client.delete(url, headers=moussa).status_code == 204
    assert client.get(url, headers=moussa).status_code == 404


def test_rating_appears_in_nearby(client):
    _, gargote_id = _gargote(client)
    moussa = create_account(client, "772222222")
    _rate(client, gargote_id, moussa, 4)

    nearby = client.get(f"{API}/gargotes/nearby", params=RUFISQUE).json()

    assert nearby[0]["rating"] == {"average": 4.0, "count": 1}


def test_ratings_pagination(client):
    _, gargote_id = _gargote(client)
    for phone in ["772222222", "773333333", "774444444"]:
        _rate(client, gargote_id, create_account(client, phone), 5)

    page = client.get(f"{API}/gargotes/{gargote_id}/ratings", params={"limit": 2}).json()

    assert len(page["items"]) == 2
    assert page["summary"]["count"] == 3


def test_deleting_rater_account_removes_rating(client):
    from tests.helpers import PASSWORD

    _, gargote_id = _gargote(client)
    moussa = create_account(client, "772222222")
    _rate(client, gargote_id, moussa, 1)

    client.request("DELETE", f"{API}/users/me", json={"password": PASSWORD}, headers=moussa)

    summary = client.get(f"{API}/gargotes/{gargote_id}/ratings").json()["summary"]
    assert summary == {"average": None, "count": 0}


@pytest.mark.parametrize(
    ("full_name", "expected"),
    [("Awa Diop", "Awa D."), ("Moussa Ndiaye Fall", "Moussa F."), ("Fatou", "Fatou")],
)
def test_author_display_name(full_name, expected):
    assert author_display_name(full_name) == expected
