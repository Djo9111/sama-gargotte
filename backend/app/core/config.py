from functools import lru_cache
from typing import Literal
from urllib.parse import quote_plus

from pydantic import Field, SecretStr, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=True,
        extra="ignore",
    )

    # Application
    APP_NAME: str = "Sama Gargotte API"
    ENVIRONMENT: Literal["development", "staging", "production"] = "development"
    DEBUG: bool = False
    API_V1_PREFIX: str = "/api/v1"

    # Base de données.
    # En développement : les champs séparés, partagés avec Docker Compose.
    # En production : l'hébergeur fournit une URL complète, qui prend le pas.
    DATABASE_URL: SecretStr | None = None
    POSTGRES_USER: str = "sama_gargotte"
    POSTGRES_PASSWORD: SecretStr = SecretStr("")
    POSTGRES_DB: str = "sama_gargotte"
    POSTGRES_HOST: str = "127.0.0.1"
    POSTGRES_PORT: int = 5432

    # JWT
    JWT_SECRET_KEY: SecretStr = Field(min_length=64)
    JWT_ALGORITHM: Literal["HS256"] = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = Field(default=15, ge=5, le=60)
    REFRESH_TOKEN_EXPIRE_DAYS: int = Field(default=14, ge=1, le=30)

    # CORS (vide par défaut : l'app mobile n'en a pas besoin)
    CORS_ORIGINS: list[str] = []

    # Uploads (photos des gargotes et des plats)
    MAX_UPLOAD_SIZE_MB: int = Field(default=5, ge=1, le=20)
    UPLOAD_DIR: str = "uploads"

    # Limitation de débit
    AUTH_RATE_LIMIT: str = "5/minute"

    # Vérification du numéro par code SMS
    OTP_CODE_TTL_MINUTES: int = Field(default=10, ge=2, le=30)
    OTP_MAX_ATTEMPTS: int = Field(default=5, ge=3, le=10)
    OTP_RESEND_COOLDOWN_SECONDS: int = Field(default=60, ge=30, le=300)
    OTP_MAX_PER_HOUR: int = Field(default=3, ge=1, le=10)
    SMS_PROVIDER: Literal["console"] = "console"

    # Vérification du numéro par code SMS à l'inscription. Désactivée par
    # choix : l'inscription tient en un écran, sans attente ni coût d'envoi.
    # Le mécanisme reste en place si l'on veut un jour vérifier les numéros.
    OTP_REQUIRED: bool = False

    # Connexion « Continuer avec Google » : identifiants client OAuth
    # acceptés comme destinataires du jeton Google (l'identifiant du client
    # « Application Web » passé à l'appli). Vide : connexion Google désactivée.
    GOOGLE_CLIENT_IDS: list[str] = []

    # Adresse publique utilisée dans les liens de partage (/g/{id})
    PUBLIC_BASE_URL: str = "http://localhost:8000"
    PLAY_STORE_URL: str = (
        "https://play.google.com/store/apps/details?id=sn.samagargotte.app"
    )

    @model_validator(mode="after")
    def check_security(self) -> "Settings":
        if self.DATABASE_URL is None and not self.POSTGRES_PASSWORD.get_secret_value():
            raise ValueError(
                "Renseignez DATABASE_URL, ou POSTGRES_PASSWORD avec les champs séparés"
            )

        if self.ENVIRONMENT == "production":
            if self.DEBUG:
                raise ValueError("DEBUG doit être False en production")
            if "*" in self.CORS_ORIGINS:
                raise ValueError("CORS_ORIGINS ne doit pas contenir '*' en production")
            if not self.PUBLIC_BASE_URL.startswith("https://"):
                raise ValueError("PUBLIC_BASE_URL doit être en HTTPS en production")
            if (
                self.DATABASE_URL is None
                and len(self.POSTGRES_PASSWORD.get_secret_value()) < 16
            ):
                raise ValueError(
                    "POSTGRES_PASSWORD doit faire au moins 16 caractères en production"
                )

        return self

    @property
    def database_url(self) -> str:
        if self.DATABASE_URL is not None:
            url = self.DATABASE_URL.get_secret_value()
            # Les hébergeurs fournissent postgresql:// ; SQLAlchemy a besoin
            # de savoir quel pilote utiliser.
            if url.startswith("postgresql://"):
                url = url.replace("postgresql://", "postgresql+psycopg://", 1)
            elif url.startswith("postgres://"):
                url = url.replace("postgres://", "postgresql+psycopg://", 1)
            return url

        password = quote_plus(self.POSTGRES_PASSWORD.get_secret_value())
        return (
            f"postgresql+psycopg://{self.POSTGRES_USER}:{password}"
            f"@{self.POSTGRES_HOST}:{self.POSTGRES_PORT}/{self.POSTGRES_DB}"
        )

    @property
    def docs_enabled(self) -> bool:
        return self.ENVIRONMENT != "production"


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
