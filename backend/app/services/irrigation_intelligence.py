import logging
import uuid
from datetime import date, datetime, timezone
from typing import Any, Dict, List, Optional

from app.data.agronomy_reference import CROP_COSTS_PER_ACRE, match_crop_key, to_acres
from app.database.supabase import admin_supabase
from app.irrigation.calculators.electricity_optimizer import ElectricityOptimizer
from app.irrigation.calculators.irrigation_calculator import IrrigationCalculator
from app.irrigation.calculators.rainfall_calculator import RainfallCalculator
from app.irrigation.pyfao_service import PyFAOService
from app.services.farm_service import FarmService
from app.services.weather_cache_service import CachedWeatherService

logger = logging.getLogger(__name__)

_LOCAL_IRRIGATION_LOGS: Dict[str, List[Dict[str, Any]]] = {}


def infer_growth_stage(sowing_date_str: Optional[str], fallback: str = "Vegetative") -> str:
    if not sowing_date_str:
        return fallback
    try:
        sowed = date.fromisoformat(str(sowing_date_str)[:10])
    except ValueError:
        return fallback
    days = (date.today() - sowed).days
    if days < 0:
        return "Pre-Sowing"
    if days <= 20:
        return "Initial"
    if days <= 55:
        return "Vegetative"
    if days <= 90:
        return "Flowering"
    return "Maturity"


class IrrigationIntelligenceService:
    FIELD_CAPACITY_MM = 65.0
    STRESS_THRESHOLD_MM = 24.0
    INITIAL_SOIL_WATER_MM = 42.0

    @staticmethod
    def get_logs(user_id: str, farm_id: Optional[str] = None) -> List[Dict[str, Any]]:
        try:
            q = admin_supabase.table("irrigation_logs").select("*").eq("user_id", user_id)
            if farm_id:
                q = q.eq("farm_id", farm_id)
            res = q.order("irrigated_date", desc=True).limit(30).execute()
            if res.data is not None:
                return res.data
        except Exception as exc:
            logger.debug("Supabase irrigation_logs fallback: %s", exc)
        logs = _LOCAL_IRRIGATION_LOGS.get(user_id, [])
        if farm_id:
            return [l for l in logs if str(l.get("farm_id")) == str(farm_id)]
        return logs

    @staticmethod
    def log_irrigation(user_id: str, payload: Dict[str, Any]) -> Dict[str, Any]:
        record = {
            "id": payload.get("id") or str(uuid.uuid4()),
            "user_id": user_id,
            "farm_id": payload.get("farm_id"),
            "irrigated_date": payload.get("irrigated_date") or date.today().isoformat(),
            "quantity_mm": float(payload.get("quantity_mm") or 20.0),
            "quantity_liters": float(payload.get("quantity_liters") or 0.0),
            "duration_minutes": int(payload.get("duration_minutes") or 60),
            "method": payload.get("method") or "Drip",
            "source": payload.get("source") or "Borewell",
            "notes": payload.get("notes") or "Logged from mobile app",
            "updated_at": datetime.now(timezone.utc).isoformat(),
        }
        try:
            res = admin_supabase.table("irrigation_logs").insert(record).execute()
            if res.data:
                return res.data[0]
        except Exception as exc:
            logger.debug("Supabase irrigation_logs insert fallback: %s", exc)
        _LOCAL_IRRIGATION_LOGS.setdefault(user_id, []).insert(0, record)
        return record

    @staticmethod
    def compute_intelligence(user_id: str, farm_id: Optional[str] = None) -> Dict[str, Any]:
        farm = FarmService.get_primary_farm(user_id, farm_id)
        lat = (farm or {}).get("lat") or 18.52
        lng = (farm or {}).get("lng") or 73.85
        crop_name = (farm or {}).get("current_crop_name") or "Soybean"
        growth_stage = infer_growth_stage(
            (farm or {}).get("sowing_date"),
            fallback=(farm or {}).get("growth_stage") or "Vegetative",
        )
        irrigation_method = (farm or {}).get("irrigation_method") or "Drip"
        area_acres = max(
            0.25,
            to_acres(
                float((farm or {}).get("area_value") or 1.0),
                (farm or {}).get("area_unit") or "acre",
            ),
        )
        pump_hp = float((farm or {}).get("pump_hp") or 5.0)
        power_start = (farm or {}).get("power_hours_start") or "22:00"
        power_end = (farm or {}).get("power_hours_end") or "06:00"

        forecast = CachedWeatherService.get_forecast(lat, lng)
        logs = IrrigationIntelligenceService.get_logs(user_id, farm.get("id") if farm else None)
        recent_irrigated_mm = sum(
            float(l.get("quantity_mm") or 0)
            for l in logs
            if str(l.get("irrigated_date")) >= date.today().isoformat()
        )
        used_seasonal_mm = sum(float(l.get("quantity_mm") or 0) for l in logs)

        crop_key = match_crop_key(crop_name) or "soybean"
        seasonal_target_mm = float(CROP_COSTS_PER_ACRE[crop_key]["water_need_mm"])

        # Monsoon transition check: >= 35 mm across >= 2 days in next 5 days
        next5 = forecast.daily_forecasts[:5]
        rainy_days = sum(1 for d in next5 if d.precipitation >= 5.0)
        rain_5d = sum(d.precipitation for d in next5)
        monsoon_transition = rain_5d >= 35.0 and rainy_days >= 2

        soil_water = min(
            IrrigationIntelligenceService.FIELD_CAPACITY_MM,
            IrrigationIntelligenceService.INITIAL_SOIL_WATER_MM + recent_irrigated_mm,
        )

        daily_balance: List[Dict[str, Any]] = []
        next_irrigation_date: Optional[str] = None
        next_irrigation_mm: float = 0.0
        early_warning_48h = False
        waterlogging_warning = False

        for idx, day in enumerate(forecast.daily_forecasts):
            pyfao = PyFAOService.calculate_crop_water_demand(
                latitude=lat,
                weather=day,
                crop_name=crop_name,
                growth_stage=growth_stage,
            )
            peff = RainfallCalculator.calculate_effective_rainfall(day.precipitation)
            projected_before_irr = soil_water + peff - pyfao.etc

            if projected_before_irr > IrrigationIntelligenceService.FIELD_CAPACITY_MM:
                waterlogging_warning = True
                projected_before_irr = IrrigationIntelligenceService.FIELD_CAPACITY_MM

            irrigate_needed = projected_before_irr < IrrigationIntelligenceService.STRESS_THRESHOLD_MM
            if irrigate_needed and idx < 2:
                early_warning_48h = True

            recommended_mm = 0.0
            if irrigate_needed:
                net_refill = IrrigationIntelligenceService.FIELD_CAPACITY_MM - max(0.0, projected_before_irr)
                eta = IrrigationCalculator.get_system_efficiency(irrigation_method)
                recommended_mm = round(net_refill / eta, 1)
                if monsoon_transition:
                    recommended_mm = round(recommended_mm * 0.5, 1)
                if next_irrigation_date is None:
                    next_irrigation_date = day.date
                    next_irrigation_mm = recommended_mm
                soil_water = IrrigationIntelligenceService.FIELD_CAPACITY_MM
            else:
                soil_water = max(0.0, projected_before_irr)

            daily_balance.append({
                "date": day.date,
                "etc_mm": round(pyfao.etc, 2),
                "effective_rain_mm": round(peff, 2),
                "soil_water_mm": round(soil_water, 1),
                "irrigate": irrigate_needed,
                "recommended_mm": recommended_mm,
            })

        # Water stress score (0 = optimal moisture, 100 = severe stress)
        today_balance = daily_balance[0]["soil_water_mm"] if daily_balance else IrrigationIntelligenceService.INITIAL_SOIL_WATER_MM
        stress_ratio = max(
            0.0,
            min(
                1.0,
                (IrrigationIntelligenceService.FIELD_CAPACITY_MM - today_balance)
                / (IrrigationIntelligenceService.FIELD_CAPACITY_MM - 10.0),
            ),
        )
        stress_score = round(stress_ratio * 100)
        stress_level = "High" if stress_score >= 70 else ("Moderate" if stress_score >= 40 else "Low")

        liters_needed = round(next_irrigation_mm * 4046.86 * area_acres) if next_irrigation_mm > 0 else 0
        pump_info = ElectricityOptimizer.calculate_pump_runtime(
            farm_size=area_acres,
            water_mm=next_irrigation_mm,
            pump_hp=pump_hp,
        )

        return {
            "farm_id": farm.get("id") if farm else None,
            "crop_name": crop_name,
            "growth_stage": growth_stage,
            "irrigation_method": irrigation_method,
            "water_stress_score": stress_score,
            "stress_level": stress_level,
            "early_warning_48h": early_warning_48h,
            "early_warning_message": (
                "Soil moisture will drop below stress threshold within 48 hours. Schedule irrigation."
                if early_warning_48h
                else "No water stress expected in the next 48 hours."
            ),
            "waterlogging_warning": waterlogging_warning,
            "waterlogging_message": (
                "Heavy rainfall may saturate soil beyond field capacity. Ensure field drainage channels are clear."
                if waterlogging_warning
                else None
            ),
            "monsoon_transition_mode": monsoon_transition,
            "monsoon_banner": (
                "Monsoon onset conditions detected — irrigation quantities reduced by 50% to avoid over-watering."
                if monsoon_transition
                else None
            ),
            "next_irrigation": {
                "date": next_irrigation_date,
                "water_mm": next_irrigation_mm,
                "liters": liters_needed,
                "pump_runtime": pump_info["runtime_str"] if next_irrigation_mm > 0 else "0 mins",
                "recommended_power_window": f"{power_start} - {power_end}",
            },
            "seasonal_water_budget": {
                "target_mm": seasonal_target_mm,
                "used_mm": round(used_seasonal_mm, 1),
                "progress_pct": round(min(100.0, (used_seasonal_mm / seasonal_target_mm) * 100.0), 1),
            },
            "daily_balance": daily_balance,
            "recent_logs": logs[:5],
        }
