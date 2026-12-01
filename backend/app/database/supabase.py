from typing import Optional
from supabase import Client, create_client

from app.core.config import settings


class _LazySupabaseClient:
    """Delays Supabase client initialization until first use so tests and OpenAPI generation work without live credentials."""

    def __init__(self, key_attr: str):
        self._key_attr = key_attr
        self._client: Optional[Client] = None

    def _get_client(self) -> Client:
        if self._client is None:
            url = settings.SUPABASE_URL.strip()
            key = getattr(settings, self._key_attr, "").strip()
            if not url or not key:
                raise RuntimeError(
                    f"Supabase client not configured: SUPABASE_URL and {self._key_attr} are required."
                )
            self._client = create_client(url, key)
        return self._client

    def __getattr__(self, name: str):
        return getattr(self._get_client(), name)


def _init_client(key_attr: str) -> Client:
    url = settings.SUPABASE_URL.strip()
    key = getattr(settings, key_attr, "").strip()
    if url and key:
        try:
            return create_client(url, key)
        except Exception:
            pass
    return _LazySupabaseClient(key_attr)  # type: ignore[return-value]


# Client for authentication
auth_supabase: Client = _init_client("SUPABASE_ANON_KEY")

# Client for backend database operations
admin_supabase: Client = _init_client("SUPABASE_SERVICE_ROLE_KEY")
