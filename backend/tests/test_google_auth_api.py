"""Connexion « Continuer avec Google ».

Google n'est jamais appelé : la vérification de signature est remplacée
par une fausse réponse, pour tester notre logique et nos erreurs.
"""

import pytest
from google.auth import exceptions as google_exceptions
from google.oauth2 import id_token

from app.core.config import settings

from tests.helpers import API, PASSWORD, create_account

FAKE_TOKEN = "jeton-google-de-test-assez-long"
CLIENT_ID = "1234-test.apps.googleusercontent.com"


def _claims(sub="google-sub-1", name="Awa Diop", email="awa.diop@gmail.com"):
    return {"sub": sub, "name": name, "email": email, "email_verified": True}


@pytest.fixture
def google(monkeypatch):
    """Active la connexion Google et contrôle ce que « Google » répond."""
    monkeypatch.setattr(settings, "GOOGLE_CLIENT_IDS", [CLIENT_ID])
    answer = {"claims": _claims(), "error": None, "audience": None}

    def fake_verify(token, request, audience=None, clock_skew_in_seconds=0):
        answer["audience"] = audience
        if answer["error"] is not None:
            raise answer["error"]
        return answer["claims"]

    monkeypatch.setattr(id_token, "verify_oauth2_token", fake_verify)
    return answer


def _google_login(client):
    return client.post(f"{API}/auth/google", json={"id_token": FAKE_TOKEN})


def _me(client, response):
    token = response.json()["access_token"]
    return client.get(f"{API}/users/me", headers={"Authorization": f"Bearer {token}"})


def test_first_google_login_creates_account(client, google):
    response = _google_login(client)

    assert response.status_code == 200
    me = _me(client, response).json()
    assert me["full_name"] == "Awa Diop"
    assert me["email"] == "awa.diop@gmail.com"
    assert me["phone_number"] is None
    # Le jeton doit avoir été émis pour notre application
    assert google["audience"] == [CLIENT_ID]


def test_second_google_login_finds_same_account(client, google):
    first = _me(client, _google_login(client)).json()
    second = _me(client, _google_login(client)).json()

    assert first["id"] == second["id"]


def test_two_google_accounts_are_distinct(client, google):
    first = _me(client, _google_login(client)).json()
    google["claims"] = _claims(sub="google-sub-2", name="Moussa Fall", email="moussa@gmail.com")
    second = _me(client, _google_login(client)).json()

    assert first["id"] != second["id"]


def test_unusable_google_name_falls_back_to_email(client, google):
    google["claims"] = _claims(name="🍲 2026", email="binta.sow@gmail.com")

    me = _me(client, _google_login(client)).json()

    assert me["full_name"] == "binta sow"


def test_unverified_google_email_is_not_stored(client, google):
    google["claims"] = {**_claims(), "email_verified": False}

    me = _me(client, _google_login(client)).json()

    assert me["email"] is None


def test_invalid_google_token_is_refused(client, google):
    google["error"] = ValueError("Wrong audience")

    response = _google_login(client)

    assert response.status_code == 401


def test_google_unreachable(client, google):
    google["error"] = google_exceptions.TransportError("Pas de réseau")

    response = _google_login(client)

    assert response.status_code == 503


def test_google_sign_in_disabled_without_client_id(client):
    # Réglage vide par défaut : pas de connexion Google
    response = _google_login(client)

    assert response.status_code == 503


def test_google_account_can_open_a_gargote(client, google):
    headers = {"Authorization": f"Bearer {_google_login(client).json()['access_token']}"}

    response = client.post(
        f"{API}/gargotes",
        json={
            "name": "Chez Awa",
            "quartier": "Keury Kao",
            "phone_number": "771234567",
            "latitude": 14.71,
            "longitude": -17.27,
        },
        headers=headers,
    )

    assert response.status_code == 201


def test_google_account_deletes_itself_without_password(client, google):
    token = _google_login(client).json()["access_token"]

    response = client.request(
        "DELETE",
        f"{API}/users/me",
        json={},
        headers={"Authorization": f"Bearer {token}"},
    )

    assert response.status_code == 204


def test_phone_account_still_needs_password_to_delete(client):
    headers = create_account(client, "771112233")

    without = client.request("DELETE", f"{API}/users/me", json={}, headers=headers)
    with_password = client.request(
        "DELETE", f"{API}/users/me", json={"password": PASSWORD}, headers=headers
    )

    assert without.status_code == 403
    assert with_password.status_code == 204
