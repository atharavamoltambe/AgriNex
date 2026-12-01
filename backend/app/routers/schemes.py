from typing import Optional

from fastapi import APIRouter, Depends, Query

from app.data.agronomy_reference import detect_indian_season
from app.database.supabase import admin_supabase
from app.dependencies.auth import get_current_user
from app.services.planning_service import match_schemes_for_farm

router = APIRouter(prefix="/schemes", tags=["Government Schemes"])


@router.get("")
def list_schemes(
    state: Optional[str] = Query(default=None),
    season: Optional[str] = Query(default=None),
    irrigation: Optional[str] = Query(default=None),
    area_acres: Optional[float] = Query(default=None),
    current_user=Depends(get_current_user),
):
    effective_season = season or detect_indian_season()
    try:
        res = admin_supabase.table("schemes").select("*").eq("is_active", True).execute()
        if res.data:
            return {
                "schemes": res.data,
                "loan_eligibility_note": "You may qualify based on your land and crop records. Verify required documents with your local bank or CSC.",
            }
    except Exception:
        pass

    matched = match_schemes_for_farm(
        season=effective_season,
        irrigation=irrigation,
        state=state,
        area_acres=area_acres,
    )
    return {
        "schemes": matched,
        "loan_eligibility_note": "You may qualify based on your land and crop records. Verify required documents with your local bank or CSC.",
    }
