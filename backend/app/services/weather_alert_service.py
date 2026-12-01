import logging
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional

from app.database.supabase import admin_supabase
from app.services.farm_service import FarmService
from app.services.weather_cache_service import CachedWeatherService

logger = logging.getLogger(__name__)

_LOCAL_PREFS: Dict[str, Dict[str, Any]] = {}
_LOCAL_ALERTS: Dict[str, List[Dict[str, Any]]] = {}


class WeatherAlertService:
    @staticmethod
    def get_preferences(user_id: str) -> Dict[str, Any]:
        try:
            res = (
                admin_supabase.table("alert_preferences")
                .select("*")
                .eq("user_id", user_id)
                .limit(1)
                .execute()
            )
            if res.data:
                return res.data[0]
        except Exception as exc:
            logger.debug("Supabase alert_preferences fallback: %s", exc)

        return _LOCAL_PREFS.get(
            user_id,
            {
                "user_id": user_id,
                "heavy_rain": True,
                "flood_risk": True,
                "drought_dry_spell": True,
                "heatwave": True,
                "frost": True,
                "water_stress": True,
                "disease_outbreak": True,
                "sms_critical_fallback": True,
                "quiet_hours_start": "22:00",
                "quiet_hours_end": "06:00",
            },
        )

    @staticmethod
    def update_preferences(user_id: str, data: Dict[str, Any]) -> Dict[str, Any]:
        prefs = {
            **WeatherAlertService.get_preferences(user_id),
            **{k: v for k, v in data.items() if v is not None},
            "user_id": user_id,
            "updated_at": datetime.now(timezone.utc).isoformat(),
        }
        try:
            res = admin_supabase.table("alert_preferences").upsert(prefs).execute()
            if res.data:
                return res.data[0]
        except Exception as exc:
            logger.debug("Supabase alert_preferences upsert fallback: %s", exc)
        _LOCAL_PREFS[user_id] = prefs
        return prefs

    @staticmethod
    def evaluate_weather_alerts(user_id: str, farm_id: Optional[str] = None) -> Dict[str, Any]:
        farm = FarmService.get_primary_farm(user_id, farm_id)
        lat = (farm or {}).get("lat") or 18.52
        lng = (farm or {}).get("lng") or 73.85
        prefs = WeatherAlertService.get_preferences(user_id)
        forecast = CachedWeatherService.get_forecast(lat, lng)

        alerts: List[Dict[str, Any]] = []
        days = forecast.daily_forecasts

        # 1. Heavy rain & Flood risk
        max_rain = max((d.precipitation for d in days), default=0.0)
        rain_3d = sum(d.precipitation for d in days[:3])
        if prefs.get("flood_risk", True) and rain_3d >= 100.0:
            alerts.append({
                "id": f"wx-flood-{days[0].date}",
                "type": "flood",
                "severity": "critical",
                "title": "Flood & Waterlogging Risk",
                "message": f"3-day cumulative rainfall forecast is {rain_3d:.0f} mm.",
                "action_advice": "Clear bund drainage channels, harvest mature produce early, and postpone fertilizer application.",
                "created_at": datetime.now(timezone.utc).isoformat(),
            })
        elif prefs.get("heavy_rain", True) and max_rain >= 45.0:
            rain_day = next(d for d in days if d.precipitation == max_rain)
            alerts.append({
                "id": f"wx-rain-{rain_day.date}",
                "type": "heavy_rain",
                "severity": "high",
                "title": "Heavy Rain Alert",
                "message": f"{max_rain:.1f} mm rain expected on {rain_day.date}.",
                "action_advice": "Delay pesticide spraying and top-dressing so inputs are not washed away.",
                "created_at": datetime.now(timezone.utc).isoformat(),
            })

        # 2. Heatwave
        max_temp = max((d.temp_max for d in days), default=30.0)
        if prefs.get("heatwave", True) and max_temp >= 41.0:
            heat_day = next(d for d in days if d.temp_max == max_temp)
            alerts.append({
                "id": f"wx-heat-{heat_day.date}",
                "type": "heatwave",
                "severity": "high",
                "title": "Heatwave Warning",
                "message": f"Maximum temperature may reach {max_temp:.1f}°C on {heat_day.date}.",
                "action_advice": "Irrigate during evening/night hours and apply light mulching to conserve moisture.",
                "created_at": datetime.now(timezone.utc).isoformat(),
            })

        # 3. Frost
        min_temp = min((d.temp_min for d in days), default=20.0)
        if prefs.get("frost", True) and min_temp <= 4.0:
            frost_day = next(d for d in days if d.temp_min == min_temp)
            alerts.append({
                "id": f"wx-frost-{frost_day.date}",
                "type": "frost",
                "severity": "critical",
                "title": "Frost Risk Alert",
                "message": f"Night temperature may drop to {min_temp:.1f}°C on {frost_day.date}.",
                "action_advice": "Give light protective irrigation in the evening to reduce frost injury.",
                "created_at": datetime.now(timezone.utc).isoformat(),
            })

        # 4. Dry spell
        dry_days = sum(1 for d in days if d.precipitation < 1.0)
        if prefs.get("drought_dry_spell", True) and dry_days >= 7 and max_temp >= 34.0:
            alerts.append({
                "id": f"wx-dry-{days[0].date}",
                "type": "drought",
                "severity": "medium",
                "title": "7-Day Dry Spell Ahead",
                "message": "No significant rain expected over the next 7 days with warm daytime temperatures.",
                "action_advice": "Prioritize critical crop stages for drip/sprinkler irrigation.",
                "created_at": datetime.now(timezone.utc).isoformat(),
            })

        today_wx = days[0] if days else None
        return {
            "farm_id": farm.get("id") if farm else None,
            "location": {
                "district": (farm or {}).get("district") or "Pune",
                "state": (farm or {}).get("state") or "Maharashtra",
                "lat": lat,
                "lng": lng,
            },
            "today_weather": today_wx.model_dump() if today_wx else None,
            "forecast_7d": [d.model_dump() for d in days],
            "alerts": alerts,
        }

    @staticmethod
    def get_insurance_info() -> Dict[str, Any]:
        return {
            "disclaimer": "General public information about government crop insurance schemes; not personalized insurance or financial advice.",
            "schemes": [
                {
                    "name": "Pradhan Mantri Fasal Bima Yojana (PMFBY)",
                    "premium_rates": "Kharif: 2% | Rabi: 1.5% | Horticultural/Commercial: 5%",
                    "typical_deadlines": "Kharif: 31 July | Rabi: 31 December (check state notification)",
                    "helpline": "14447",
                    "portal": "https://pmfby.gov.in",
                    "documents": ["Aadhaar Card", "Land Record (7/12)", "Sowing Certificate", "Bank Passbook"],
                },
                {
                    "name": "Restructured Weather Based Crop Insurance Scheme (RWBCIS)",
                    "premium_rates": "Same farmer share as PMFBY; payout triggered by weather station index",
                    "typical_deadlines": "Aligned with state Kharif/Rabi cut-off dates",
                    "helpline": "14447",
                    "portal": "https://pmfby.gov.in",
                    "documents": ["Aadhaar Card", "Land Record", "Bank Passbook"],
                },
            ],
        }
