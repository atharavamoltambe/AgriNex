from typing import Optional

from fastapi import APIRouter, Depends, Query

from app.dependencies.auth import get_current_user
from app.services.planning_service import PlanningService

router = APIRouter(prefix="/sowing", tags=["Crop Planning & Sowing"])


@router.get("/crop-plan")
def get_crop_plan(
    farm_id: Optional[str] = Query(default=None),
    season: Optional[str] = Query(default=None),
    current_user=Depends(get_current_user),
):
    return PlanningService.build_crop_plan(current_user.id, farm_id=farm_id, season_override=season)


@router.get("/plan")
def get_sowing_plan(
    crop_name: str = Query(..., min_length=2),
    farm_id: Optional[str] = Query(default=None),
    current_user=Depends(get_current_user),
):
    return PlanningService.build_sowing_plan(current_user.id, crop_name=crop_name, farm_id=farm_id)
