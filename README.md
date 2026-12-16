# Sama Gargotte

*Li ngay lekk, ci sa gox.* Les gargotes autour de toi et leur plat du jour.

- `backend/` : API FastAPI, PostgreSQL + PostGIS, Alembic
- `mobile/` : application Flutter (Android et iOS)

L'authentification (inscription par téléphone avec code SMS, rotation des
refresh tokens avec détection de réutilisation, verrouillage après échecs)
est reprise de Dello, avec ses tests. Le reste est propre à Sama Gargotte.

## Backend

Prérequis : Python 3.12, Docker.

```powershell
cd backend
py -3.12 -m venv .venv
.venv\Scripts\pip install -r requirements.txt
copy .env.example .env
```

Dans `.env`, renseigner `POSTGRES_PASSWORD` et `JWT_SECRET_KEY`. Pour générer la clé :

```powershell
.venv\Scripts\python -c "import secrets; print(secrets.token_urlsafe(64))"
```

Lancer la base (port 5434), depuis la racine du dépôt :

```powershell
docker compose --env-file backend/.env up -d
```

Créer la base de test, puis appliquer les migrations et démarrer l'API :

```powershell
docker exec sama-gargotte-postgres createdb -U sama_gargotte sama_gargotte_test
cd backend
.venv\Scripts\alembic upgrade head
.venv\Scripts\uvicorn app.main:app --reload
```

Gargotes de démonstration (10 gargotes fictives, menus, plats du jour, avis),
autour de Rufisque par défaut ou du point de votre choix. Relancer le script
remplace les données de démo précédentes :

```powershell
.venv\Scripts\python -m scripts.seed_demo --lat 14.7167 --lng -17.2736
```

Tests (sur `sama_gargotte_test`, jamais sur la base de dev) :

```powershell
.venv\Scripts\pytest
```

## Mobile

```powershell
cd mobile
flutter pub get
flutter run
```

Par défaut l'appli appelle `http://10.0.2.2:8000/api/v1` (l'émulateur Android
voit le PC à cette adresse). Sur un téléphone physique :

```powershell
flutter run --dart-define=API_BASE_URL=http://192.168.x.x:8000/api/v1
```

Identifiant de l'application : `sn.samagargotte.app` (Android et iOS).
