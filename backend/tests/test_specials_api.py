from datetime import date

import pytest

from app.modules.specials import service as specials_service

from tests.helpers import API, create_account

RUFISQUE = {"lat": 14.7167, "lng": -17.2736}
MERCREDI = date(2026, 12, 16)  # weekday() == 2
JEUDI = date(2026, 12, 17)


@pytest.fixture(autouse=True)
def fixed_today(monkeypatch):
    """Les tests choisissent le jour ; par défaut un mercredi."""
    current = {"day": MERCREDI}
    monkeypatch.setattr(specials_service, "today", lambda: current["day"])
    return current


def _gargote_with_menu(client, phone="771234567", name="Chez Awa"):
    headers = create_account(client, phone)
    client.post(
        f"{API}/gargotes",
        json={
            "name": name,
            "quartier": "Keury Kao",
            "phone_number": phone,
            "latitude": RUFISQUE["lat"],
            "longitude": RUFISQUE["lng"],
        },
        headers=headers,
    )
    items = {}
    for dish, price in [("Thiéboudiène", 1500), ("Yassa", 1500), ("Mafé", 1000)]:
        items[dish] = client.post(
            f"{API}/gargotes/me/menu", json={"name": dish, "price_fcfa": price}, headers=headers
        ).json()["id"]
    return headers, items


def _today(client, headers):
    return client.get(f"{API}/gargotes/me/special/today", headers=headers)


# ---------------------------------------------------------------------------
# Programme de la semaine
# ---------------------------------------------------------------------------


def test_weekly_program(client):
    headers, items = _gargote_with_menu(client)

    client.put(f"{API}/gargotes/me/weekly-specials/0", json={"menu_item_id": items["Thiéboudiène"]}, headers=headers)
    response = client.put(
        f"{API}/gargotes/me/weekly-specials/2", json={"menu_item_id": items["Mafé"]}, headers=headers
    )

    assert response.status_code == 200
    assert [(d["weekday_name"], d["name"]) for d in response.json()] == [
        ("lundi", "Thiéboudiène"),
        ("mercredi", "Mafé"),
    ]


def test_weekly_day_can_be_replaced_and_cleared(client):
    headers, items = _gargote_with_menu(client)
    url = f"{API}/gargotes/me/weekly-specials/2"

    client.put(url, json={"menu_item_id": items["Mafé"]}, headers=headers)
    replaced = client.put(url, json={"menu_item_id": items["Yassa"]}, headers=headers).json()
    cleared = client.delete(url, headers=headers).json()

    assert [d["name"] for d in replaced] == ["Yassa"]
    assert cleared == []


@pytest.mark.parametrize("weekday", [-1, 7])
def test_weekday_out_of_range(client, weekday):
    headers, items = _gargote_with_menu(client)

    response = client.put(
        f"{API}/gargotes/me/weekly-specials/{weekday}",
        json={"menu_item_id": items["Mafé"]},
        headers=headers,
    )

    assert response.status_code == 422


def test_cannot_program_another_gargotes_dish(client):
    _, awa_items = _gargote_with_menu(client, "771111111", "Chez Awa")
    fatou, _ = _gargote_with_menu(client, "772222222", "Chez Fatou")

    response = client.put(
        f"{API}/gargotes/me/weekly-specials/2",
        json={"menu_item_id": awa_items["Mafé"]},
        headers=fatou,
    )

    assert response.status_code == 404


# ---------------------------------------------------------------------------
# Plat du jour
# ---------------------------------------------------------------------------


def test_no_special_by_default(client):
    headers, _ = _gargote_with_menu(client)

    response = _today(client, headers)

    assert response.status_code == 200
    assert response.json() is None


def test_program_gives_todays_special(client, fixed_today):
    headers, items = _gargote_with_menu(client)
    client.put(f"{API}/gargotes/me/weekly-specials/2", json={"menu_item_id": items["Mafé"]}, headers=headers)

    special = _today(client, headers).json()
    assert special["name"] == "Mafé"
    assert special["status"] == "available"
    assert special["is_confirmed"] is False

    fixed_today["day"] = JEUDI
    assert _today(client, headers).json() is None


def test_status_only_uses_the_program(client):
    headers, items = _gargote_with_menu(client)
    client.put(f"{API}/gargotes/me/weekly-specials/2", json={"menu_item_id": items["Mafé"]}, headers=headers)

    response = client.put(
        f"{API}/gargotes/me/special/today", json={"status": "almost_gone"}, headers=headers
    )

    assert response.status_code == 200
    assert response.json()["name"] == "Mafé"
    assert response.json()["status"] == "almost_gone"
    assert response.json()["is_confirmed"] is True


def test_status_changes_keep_the_chosen_dish(client):
    headers, items = _gargote_with_menu(client)
    url = f"{API}/gargotes/me/special/today"

    client.put(url, json={"menu_item_id": items["Yassa"]}, headers=headers)
    client.put(url, json={"status": "almost_gone"}, headers=headers)
    last = client.put(url, json={"status": "sold_out"}, headers=headers).json()

    assert last["name"] == "Yassa"
    assert last["status"] == "sold_out"
    assert _today(client, headers).json()["status"] == "sold_out"


def test_status_without_any_dish_is_refused(client):
    headers, _ = _gargote_with_menu(client)

    response = client.put(
        f"{API}/gargotes/me/special/today", json={"status": "sold_out"}, headers=headers
    )

    assert response.status_code == 409


def test_override_only_lasts_one_day(client, fixed_today):
    headers, items = _gargote_with_menu(client)
    for weekday in (2, 3):
        client.put(
            f"{API}/gargotes/me/weekly-specials/{weekday}",
            json={"menu_item_id": items["Thiéboudiène"]},
            headers=headers,
        )
    client.put(
        f"{API}/gargotes/me/special/today",
        json={"menu_item_id": items["Yassa"], "status": "sold_out"},
        headers=headers,
    )

    fixed_today["day"] = JEUDI
    special = _today(client, headers).json()

    assert special["name"] == "Thiéboudiène"
    assert special["status"] == "available"


def test_clearing_today_goes_back_to_program(client):
    headers, items = _gargote_with_menu(client)
    client.put(f"{API}/gargotes/me/weekly-specials/2", json={"menu_item_id": items["Mafé"]}, headers=headers)
    client.put(f"{API}/gargotes/me/special/today", json={"menu_item_id": items["Yassa"]}, headers=headers)

    response = client.delete(f"{API}/gargotes/me/special/today", headers=headers)

    assert response.json()["name"] == "Mafé"
    assert response.json()["is_confirmed"] is False


def test_deleting_dish_removes_it_from_specials(client):
    headers, items = _gargote_with_menu(client)
    client.put(f"{API}/gargotes/me/weekly-specials/2", json={"menu_item_id": items["Mafé"]}, headers=headers)
    client.put(f"{API}/gargotes/me/special/today", json={"status": "available"}, headers=headers)

    client.delete(f"{API}/gargotes/me/menu/{items['Mafé']}", headers=headers)

    assert _today(client, headers).json() is None
    assert client.get(f"{API}/gargotes/me/weekly-specials", headers=headers).json() == []


# ---------------------------------------------------------------------------
# Visible par les clients
# ---------------------------------------------------------------------------


def test_special_appears_in_nearby_and_detail(client):
    headers, items = _gargote_with_menu(client)
    client.put(
        f"{API}/gargotes/me/special/today",
        json={"menu_item_id": items["Thiéboudiène"], "status": "almost_gone"},
        headers=headers,
    )
    _gargote_with_menu(client, "772222222", "Sans plat du jour")

    nearby = client.get(f"{API}/gargotes/nearby", params=RUFISQUE).json()
    by_name = {g["name"]: g for g in nearby}

    assert by_name["Chez Awa"]["today_special"]["name"] == "Thiéboudiène"
    assert by_name["Chez Awa"]["today_special"]["status"] == "almost_gone"
    assert by_name["Sans plat du jour"]["today_special"] is None

    detail = client.get(f"{API}/gargotes/{by_name['Chez Awa']['id']}").json()
    assert detail["today_special"]["price_fcfa"] == 1500


def test_my_gargote_includes_program(client):
    headers, items = _gargote_with_menu(client)
    client.put(f"{API}/gargotes/me/weekly-specials/4", json={"menu_item_id": items["Yassa"]}, headers=headers)

    mine = client.get(f"{API}/gargotes/me", headers=headers).json()

    assert mine["weekly_specials"][0]["weekday_name"] == "vendredi"
    assert mine["rating"] == {"average": None, "count": 0}


def test_specials_routes_require_a_gargote(client):
    headers = create_account(client, "771234567")

    assert _today(client, headers).status_code == 404
    assert client.get(f"{API}/gargotes/me/weekly-specials", headers=headers).status_code == 404
