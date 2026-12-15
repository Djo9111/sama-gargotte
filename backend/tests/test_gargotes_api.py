import io
import os

import pytest
from PIL import Image
from sqlalchemy import select

from app.core import media
from app.modules.gargotes.models import Gargote, MenuItem

from tests.helpers import API, PASSWORD, create_account

# Repères à Rufisque : distances mesurées sur la carte, à quelques mètres près
RUFISQUE = (14.7167, -17.2736)
A_500_M = (14.7212, -17.2736)  # ~500 m au nord
A_4_KM = (14.7527, -17.2736)  # ~4 km au nord


def _gargote_payload(name="Chez Awa", position=RUFISQUE, **extra) -> dict:
    lat, lng = position
    return {
        "name": name,
        "quartier": "Keury Kao",
        "phone_number": "77 123 45 67",
        "latitude": lat,
        "longitude": lng,
        **extra,
    }


def _owner(client, phone="771234567", **gargote) -> dict:
    """Crée un compte et sa gargote. Retourne l'en-tête d'authentification."""
    headers = create_account(client, phone)
    response = client.post(f"{API}/gargotes", json=_gargote_payload(**gargote), headers=headers)
    assert response.status_code == 201, response.text
    return headers


def _image_bytes(fmt="JPEG", size=(2000, 1500), exif_gps=False) -> bytes:
    image = Image.new("RGB", size, (200, 120, 40))
    buffer = io.BytesIO()
    kwargs = {}
    if exif_gps:
        exif = Image.Exif()
        exif[0x010F] = "TelephoneQuiTrahit"  # Make
        exif[0x8825] = {2: (14.0, 43.0, 0.0)}  # GPSInfo : latitude
        kwargs["exif"] = exif
    image.save(buffer, format=fmt, **kwargs)
    return buffer.getvalue()


# ---------------------------------------------------------------------------
# Création et modification
# ---------------------------------------------------------------------------


def test_create_requires_authentication(client):
    response = client.post(f"{API}/gargotes", json=_gargote_payload())

    assert response.status_code == 401


def test_create_gargote(client):
    headers = create_account(client, "771234567")

    response = client.post(
        f"{API}/gargotes",
        json=_gargote_payload(
            name="  Chez   Awa ",
            whatsapp_number="+221 78 111 22 33",
            opening_hours="Lun-Sam 11h-16h",
        ),
        headers=headers,
    )

    assert response.status_code == 201
    body = response.json()
    assert body["name"] == "Chez Awa"
    assert body["phone_number"] == "+221771234567"
    assert body["whatsapp_number"] == "+221781112233"
    assert body["is_published"] is True
    assert body["menu_items"] == []
    assert body["cover_photo_url"] is None
    assert "owner_id" not in body


def test_landline_is_accepted(client):
    headers = create_account(client, "771234567")

    response = client.post(
        f"{API}/gargotes",
        json=_gargote_payload(phone_number="33 836 12 34"),
        headers=headers,
    )

    assert response.status_code == 201
    assert response.json()["phone_number"] == "+221338361234"


def test_one_gargote_per_account(client):
    headers = _owner(client)

    response = client.post(f"{API}/gargotes", json=_gargote_payload(), headers=headers)

    assert response.status_code == 409


@pytest.mark.parametrize(
    "override",
    [
        {"name": "A"},
        {"latitude": 91},
        {"longitude": -181},
        {"phone_number": "+33612345678"},
        {"owner_id": "00000000-0000-0000-0000-000000000000"},
    ],
)
def test_invalid_gargote_is_rejected(client, override):
    headers = create_account(client, "771234567")

    response = client.post(
        f"{API}/gargotes", json={**_gargote_payload(), **override}, headers=headers
    )

    assert response.status_code == 422


def test_my_gargote_is_404_before_creation(client):
    headers = create_account(client, "771234567")

    assert client.get(f"{API}/gargotes/me", headers=headers).status_code == 404


def test_partial_update(client):
    headers = _owner(client)

    response = client.patch(
        f"{API}/gargotes/me",
        json={"opening_hours": "Tous les jours 12h-15h", "description": "   "},
        headers=headers,
    )

    assert response.status_code == 200
    body = response.json()
    assert body["opening_hours"] == "Tous les jours 12h-15h"
    assert body["description"] is None
    assert body["name"] == "Chez Awa"


def test_update_rejects_null_on_required_field(client):
    headers = _owner(client)

    response = client.patch(f"{API}/gargotes/me", json={"name": None}, headers=headers)

    assert response.status_code == 422


# ---------------------------------------------------------------------------
# Recherche par proximité
# ---------------------------------------------------------------------------


def _nearby(client, position=RUFISQUE, **params):
    lat, lng = position
    return client.get(f"{API}/gargotes/nearby", params={"lat": lat, "lng": lng, **params})


def test_nearby_is_public_and_sorted_by_distance(client):
    _owner(client, "771111111", name="Loin", position=A_4_KM)
    _owner(client, "772222222", name="Proche", position=A_500_M)
    _owner(client, "773333333", name="Ici", position=RUFISQUE)

    response = _nearby(client, radius_m=5000)

    assert response.status_code == 200
    results = response.json()
    assert [g["name"] for g in results] == ["Ici", "Proche", "Loin"]
    assert results[0]["distance_m"] == 0
    assert 450 <= results[1]["distance_m"] <= 550
    assert 3800 <= results[2]["distance_m"] <= 4200


def test_nearby_respects_radius(client):
    _owner(client, "771111111", name="Loin", position=A_4_KM)
    _owner(client, "772222222", name="Proche", position=A_500_M)

    names = [g["name"] for g in _nearby(client, radius_m=1000).json()]

    assert names == ["Proche"]


def test_nearby_hides_unpublished(client):
    headers = _owner(client, "771111111", name="Fermée")
    _owner(client, "772222222", name="Ouverte")
    client.patch(f"{API}/gargotes/me", json={"is_published": False}, headers=headers)

    names = [g["name"] for g in _nearby(client).json()]

    assert names == ["Ouverte"]


def test_nearby_limit(client):
    for index, phone in enumerate(["771111111", "772222222", "773333333"]):
        _owner(client, phone, name=f"Gargote {index}")

    assert len(_nearby(client, limit=2).json()) == 2


@pytest.mark.parametrize(
    "params",
    [{"radius_m": 50}, {"radius_m": 50_000}, {"limit": 0}, {"limit": 500}],
)
def test_nearby_rejects_out_of_range_params(client, params):
    assert _nearby(client, **params).status_code == 422


# ---------------------------------------------------------------------------
# Fiche publique
# ---------------------------------------------------------------------------


def test_public_detail_includes_menu(client):
    headers = _owner(client)
    client.post(f"{API}/gargotes/me/menu", json={"name": "Thiéboudiène", "price_fcfa": 1500}, headers=headers)
    gargote_id = client.get(f"{API}/gargotes/me", headers=headers).json()["id"]

    response = client.get(f"{API}/gargotes/{gargote_id}")

    assert response.status_code == 200
    body = response.json()
    assert body["menu_items"][0]["name"] == "Thiéboudiène"
    assert "is_published" not in body


def test_unpublished_gargote_is_hidden(client):
    headers = _owner(client)
    gargote_id = client.get(f"{API}/gargotes/me", headers=headers).json()["id"]
    client.patch(f"{API}/gargotes/me", json={"is_published": False}, headers=headers)

    assert client.get(f"{API}/gargotes/{gargote_id}").status_code == 404


def test_unknown_gargote_is_404(client):
    response = client.get(f"{API}/gargotes/00000000-0000-0000-0000-000000000000")

    assert response.status_code == 404


# ---------------------------------------------------------------------------
# Menu
# ---------------------------------------------------------------------------


def test_menu_crud(client):
    headers = _owner(client)

    created = client.post(
        f"{API}/gargotes/me/menu",
        json={"name": "Yassa poulet", "price_fcfa": 2000, "description": "Avec frites"},
        headers=headers,
    )
    assert created.status_code == 201
    item_id = created.json()["id"]

    updated = client.patch(
        f"{API}/gargotes/me/menu/{item_id}",
        json={"price_fcfa": 1800, "is_available": False},
        headers=headers,
    )
    assert updated.status_code == 200
    assert updated.json()["price_fcfa"] == 1800
    assert updated.json()["is_available"] is False

    deleted = client.delete(f"{API}/gargotes/me/menu/{item_id}", headers=headers)
    assert deleted.status_code == 204
    assert client.get(f"{API}/gargotes/me", headers=headers).json()["menu_items"] == []


def test_menu_requires_a_gargote(client):
    headers = create_account(client, "771234567")

    response = client.post(
        f"{API}/gargotes/me/menu", json={"name": "Mafé", "price_fcfa": 1000}, headers=headers
    )

    assert response.status_code == 404


@pytest.mark.parametrize("price", [0, 49, 50_001, -1000])
def test_menu_rejects_absurd_prices(client, price):
    headers = _owner(client)

    response = client.post(
        f"{API}/gargotes/me/menu", json={"name": "Mafé", "price_fcfa": price}, headers=headers
    )

    assert response.status_code == 422


def test_cannot_touch_another_gargotes_menu(client, db_session):
    awa = _owner(client, "771111111", name="Chez Awa")
    fatou = _owner(client, "772222222", name="Chez Fatou")
    item_id = client.post(
        f"{API}/gargotes/me/menu", json={"name": "Mafé", "price_fcfa": 1000}, headers=awa
    ).json()["id"]

    patch = client.patch(f"{API}/gargotes/me/menu/{item_id}", json={"price_fcfa": 100}, headers=fatou)
    delete = client.delete(f"{API}/gargotes/me/menu/{item_id}", headers=fatou)

    assert patch.status_code == 404
    assert delete.status_code == 404
    assert db_session.scalar(select(MenuItem.price_fcfa)) == 1000


# ---------------------------------------------------------------------------
# Photos
# ---------------------------------------------------------------------------


def _upload(client, url, headers, data, filename="photo.jpg", content_type="image/jpeg"):
    return client.put(url, files={"photo": (filename, data, content_type)}, headers=headers)


def _stored_image(url: str) -> Image.Image:
    relative = url.split("/media/", 1)[1]
    return Image.open(media.upload_root() / relative)


def test_cover_photo_is_resized_and_stripped(client):
    headers = _owner(client)

    response = _upload(
        client, f"{API}/gargotes/me/photo", headers, _image_bytes(exif_gps=True)
    )

    assert response.status_code == 200
    url = response.json()["cover_photo_url"]
    assert url.startswith("http://test.local/media/gargotes/")

    with _stored_image(url) as stored:
        assert stored.format == "JPEG"
        assert max(stored.size) == media.MAX_DIMENSION
        assert len(stored.getexif()) == 0


def test_photo_is_served_with_long_cache(client):
    headers = _owner(client)
    url = _upload(client, f"{API}/gargotes/me/photo", headers, _image_bytes()).json()[
        "cover_photo_url"
    ]

    response = client.get(url.replace("http://test.local", ""))

    assert response.status_code == 200
    assert response.headers["content-type"] == "image/jpeg"
    assert "immutable" in response.headers["cache-control"]


def test_replacing_photo_deletes_old_file(client):
    headers = _owner(client)
    first = _upload(client, f"{API}/gargotes/me/photo", headers, _image_bytes()).json()
    old_file = media.upload_root() / first["cover_photo_url"].split("/media/", 1)[1]
    assert old_file.exists()

    _upload(client, f"{API}/gargotes/me/photo", headers, _image_bytes(fmt="PNG"), "p.png", "image/png")

    assert not old_file.exists()


@pytest.mark.parametrize(
    "data",
    [
        b"%PDF-1.4 pas une image",
        b"<?php echo 'hello'; ?>",
        b"",
    ],
)
def test_non_images_are_rejected(client, data):
    headers = _owner(client)

    response = _upload(client, f"{API}/gargotes/me/photo", headers, data)

    assert response.status_code == 422


def test_oversized_upload_is_rejected(client, monkeypatch):
    from app.core.config import settings

    monkeypatch.setattr(settings, "MAX_UPLOAD_SIZE_MB", 1)
    headers = _owner(client)
    noise = Image.frombytes("RGB", (1200, 1200), os.urandom(1200 * 1200 * 3))
    buffer = io.BytesIO()
    noise.save(buffer, format="PNG")
    assert len(buffer.getvalue()) > 1024 * 1024

    response = _upload(client, f"{API}/gargotes/me/photo", headers, buffer.getvalue(), "big.png", "image/png")

    assert response.status_code == 422


def test_menu_item_photo(client):
    headers = _owner(client)
    item_id = client.post(
        f"{API}/gargotes/me/menu", json={"name": "Mafé", "price_fcfa": 1000}, headers=headers
    ).json()["id"]

    response = _upload(client, f"{API}/gargotes/me/menu/{item_id}/photo", headers, _image_bytes())

    assert response.status_code == 200
    assert "/media/plats/" in response.json()["photo_url"]


# ---------------------------------------------------------------------------
# Suppression du compte
# ---------------------------------------------------------------------------


def test_deleting_account_removes_gargote_and_photos(client, db_session):
    headers = _owner(client)
    url = _upload(client, f"{API}/gargotes/me/photo", headers, _image_bytes()).json()[
        "cover_photo_url"
    ]
    photo = media.upload_root() / url.split("/media/", 1)[1]
    client.post(f"{API}/gargotes/me/menu", json={"name": "Mafé", "price_fcfa": 1000}, headers=headers)

    response = client.request(
        "DELETE", f"{API}/users/me", json={"password": PASSWORD}, headers=headers
    )

    assert response.status_code == 204
    assert db_session.scalars(select(Gargote)).all() == []
    assert db_session.scalars(select(MenuItem)).all() == []
    assert not photo.exists()


def test_delete_image_never_leaves_upload_dir(tmp_path):
    outside = tmp_path / "precieux.txt"
    outside.write_text("ne pas effacer")
    relative_escape = os.path.relpath(outside, media.upload_root())

    media.delete_image(relative_escape)

    assert outside.exists()
