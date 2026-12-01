from typing import Optional

from fastapi import APIRouter, Depends, Query
from pydantic import BaseModel

from app.dependencies.auth import get_current_user
from app.services.weather_alert_service import WeatherAlertService

router = APIRouter(prefix="/weather-alerts", tags=["Weather & Risk Alerts"])


class AlertPreferencesUpdate(BaseModel):
    heavy_rain: Optional[bool] = None
    flood_risk: Optional[bool] = None
    drought_dry_spell: Optional[bool] = None
    heatwave: Optional[bool] = None
    frost: Optional[bool] = None
    water_stress: Optional[bool] = None
    disease_outbreak: Optional[bool] = None
    sms_critical_fallback: Optional[bool] = None
    quiet_hours_start: Optional[str] = None
    quiet_hours_end: Optional[str] = None


@router.get("")
def get_weather_and_risk_alerts(
    farm_id: Optional[str] = Query(default=None),
    current_user=Depends(get_current_user),
):
    return WeatherAlertService.evaluate_weather_alerts(current_user.id, farm_id=farm_id)


@router.get("/preferences")
def get_alert_preferences(current_user=Depends(get_current_user)):
    return WeatherAlertService.get_preferences(current_user.id)


@router.put("/preferences")
def update_alert_preferences(
    data: AlertPreferencesUpdate,
    current_user=Depends(get_current_user),
):
    return WeatherAlertService.update_preferences(current_user.id, data.model_dump(exclude_unset=True))


@router.get("/insurance")
def get_crop_insurance_info(current_user=Depends(get_current_user)):
    return WeatherAlertService.get_insurance_info()
