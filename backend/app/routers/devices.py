from datetime import datetime, timezone
from typing import Literal

from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field

from app.database.supabase import admin_supabase
from app.dependencies.auth import get_current_user

router = APIRouter(prefix="/devices", tags=["Devices"])

_LOCAL_TOKENS: dict[str, list[dict]] = {}


class DeviceTokenRequest(BaseModel):
    token: str = Field(..., min_length=8)
    platform: Literal["android", "ios", "web"] = "android"


@router.post("/token")
def register_device_token(
    data: DeviceTokenRequest,
    current_user=Depends(get_current_user),
):
    record = {
        "user_id": current_user.id,
        "token": data.token,
        "platform": data.platform,
        "updated_at": datetime.now(timezone.utc).isoformat(),
    }
    try:
        res = admin_supabase.table("device_tokens").upsert(record, on_conflict="user_id,token").execute()
        if res.data:
            return res.data[0]
    except Exception:
        pass

    tokens = _LOCAL_TOKENS.setdefault(current_user.id, [])
    tokens = [t for t in tokens if t["token"] != data.token]
    tokens.append(record)
    _LOCAL_TOKENS[current_user.id] = tokens
    return record
