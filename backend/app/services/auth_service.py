import base64
import hashlib
import hmac
import json
import secrets
import time
import uuid
from types import SimpleNamespace
from typing import Dict, Optional

from fastapi import HTTPException

from app.core.config import settings
from app.database.supabase import auth_supabase

_DEV_SIGNING_KEY = secrets.token_bytes(32)
_DEV_USERS: Dict[str, dict] = {}


def is_local_dev_auth_mode() -> bool:
    return bool(
        settings.ALLOW_DEV_OTP
        and settings.ENVIRONMENT.lower() != "production"
        and not settings.SUPABASE_URL.strip()
    )


def _sign_dev_payload(payload: dict) -> str:
    raw = json.dumps(payload, separators=(",", ":"), sort_keys=True).encode("utf-8")
    b64 = base64.urlsafe_b64encode(raw).decode("ascii").rstrip("=")
    sig = hmac.new(_DEV_SIGNING_KEY, b64.encode("ascii"), hashlib.sha256).hexdigest()
    return f"dev.{b64}.{sig}"


def _verify_dev_token(token: str) -> Optional[dict]:
    parts = token.split(".")
    if len(parts) != 3 or parts[0] != "dev":
        return None
    b64, sig = parts[1], parts[2]
    expected = hmac.new(_DEV_SIGNING_KEY, b64.encode("ascii"), hashlib.sha256).hexdigest()
    if not hmac.compare_digest(sig, expected):
        return None
    padding = "=" * (-len(b64) % 4)
    try:
        payload = json.loads(base64.urlsafe_b64decode(b64 + padding).decode("utf-8"))
    except Exception:
        return None
    if payload.get("exp", 0) < time.time():
        return None
    return payload


def issue_dev_session(phone: str, name: Optional[str] = None) -> dict:
    user_id = str(uuid.uuid5(uuid.NAMESPACE_URL, f"beej2bazaar:{phone}"))
    existing = _DEV_USERS.get(user_id) or {}
    clean_name = (name or existing.get("name") or "Farmer").strip()
    user_record = {
        "id": user_id,
        "email": f"phone_{phone.lstrip('+')}@dev.beej2bazaar.local",
        "phone": phone,
        "name": clean_name,
        "role": "farmer",
        "is_profile_complete": existing.get("is_profile_complete", True),
    }
    _DEV_USERS[user_id] = user_record

    now = int(time.time())
    access = _sign_dev_payload({"sub": user_id, "type": "access", "exp": now + 86400})
    refresh = _sign_dev_payload({"sub": user_id, "type": "refresh", "exp": now + 86400 * 30})
    return {
        "access_token": access,
        "refresh_token": refresh,
        "expires_at": now + 86400,
        "user": user_record,
    }


def refresh_dev_session(refresh_token: str) -> Optional[dict]:
    payload = _verify_dev_token(refresh_token)
    if not payload or payload.get("type") != "refresh":
        return None
    user_id = payload.get("sub")
    user = _DEV_USERS.get(user_id)
    if not user:
        return None
    now = int(time.time())
    return {
        "access_token": _sign_dev_payload({"sub": user_id, "type": "access", "exp": now + 86400}),
        "refresh_token": refresh_token,
        "expires_at": now + 86400,
    }


def sign_in(email: str, password: str):
    return auth_supabase.auth.sign_in_with_password(
        {
            "email": email,
            "password": password,
        }
    )


def get_user_from_token(token: str):
    if is_local_dev_auth_mode() and token.startswith("dev."):
        payload = _verify_dev_token(token)
        if not payload or payload.get("type") != "access":
            return None
        user_record = _DEV_USERS.get(payload.get("sub"))
        if not user_record:
            return None
        return SimpleNamespace(
            id=user_record["id"],
            email=user_record["email"],
            phone=user_record["phone"],
            user_metadata={"role": user_record["role"], "name": user_record["name"]},
        )

    try:
        response = auth_supabase.auth.get_user(token)

        if response.user is None:
            return None

        return response.user

    except Exception:
        return None


def sign_up(email: str, password: str):
    try:
        return auth_supabase.auth.sign_up({
            "email": email,
            "password": password,
        })
    except Exception:
        raise HTTPException(
            status_code=400,
            detail="User already registered",
        )
