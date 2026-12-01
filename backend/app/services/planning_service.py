from datetime import date, timedelta
from typing import Any, Dict, List, Optional

from app.data.agronomy_reference import (
    CROP_CALENDAR,
    CROP_COSTS_PER_ACRE,
    DEFAULT_SCHEMES,
    SEED_TREATMENTS,
    detect_indian_season,
    match_crop_key,
    to_acres,
)
from app.services.farm_service import FarmService
from app.services.weather_cache_service import CachedWeatherService


def match_schemes_for_farm(
    season: Optional[str] = None,
    irrigation: Optional[str] = None,
    state: Optional[str] = None,
    area_acres: Optional[float] = None,
) -> List[Dict[str, Any]]:
    matched = []
    for scheme in DEFAULT_SCHEMES:
        rules = scheme.get("eligibility_rules") or {}
        if state and scheme.get("state") and scheme["state"].lower() != state.lower():
            continue
        if season and rules.get("seasons") and season not in rules["seasons"]:
            continue
        if irrigation and rules.get("irrigation"):
            allowed = [x.lower() for x in rules["irrigation"]]
            if irrigation.lower() not in allowed:
                continue
        if area_acres is not None and rules.get("min_area_acre") is not None:
            if area_acres < float(rules["min_area_acre"]):
                continue
        matched.append(scheme)
    return matched


class PlanningService:
    @staticmethod
    def build_crop_plan(user_id: str, farm_id: Optional[str] = None, season_override: Optional[str] = None) -> Dict[str, Any]:
        farm = FarmService.get_primary_farm(user_id, farm_id)
        area_acres = to_acres(
            float(farm.get("area_value", 1.0)) if farm else 1.0,
            farm.get("area_unit", "acre") if farm else "acre",
        )
        area_acres = max(area_acres, 0.25)
        water_source = (farm or {}).get("water_source", "Borewell")
        irrigation_method = (farm or {}).get("irrigation_method", "Drip")
        state = (farm or {}).get("state", "Maharashtra")
        district = (farm or {}).get("district", "Pune")
        season = season_override or detect_indian_season()

        lat = (farm or {}).get("lat") or 18.52
        lng = (farm or {}).get("lng") or 73.85
        forecast = CachedWeatherService.get_forecast(lat, lng)
        total_rain_7d = sum(d.precipitation for d in forecast.daily_forecasts)

        soil_type = "Black"
        if farm and farm.get("id"):
            soil_profile = FarmService.get_soil_profile(user_id, str(farm["id"]))
            soil_type = soil_profile.get("soil_type", "Black")

        plans: List[Dict[str, Any]] = []
        for key, ref in CROP_COSTS_PER_ACRE.items():
            # Score season fit, water fit, soil fit, and calculate investment & profit ranges
            season_match = ref["season"].lower() == season.lower()
            score = 72 if season_match else 45

            water_need = ref["water_need_mm"]
            rain_fed = "rain" in water_source.lower()
            risk_reasons: List[str] = []

            if rain_fed and water_need > 600:
                score -= 22
                risk_reasons.append("High water need with rain-fed source increases dry-spell risk.")
            elif not rain_fed and irrigation_method.lower() == "drip":
                score += 10

            if key in ("onion", "cotton"):
                risk_reasons.append("Mandi price volatility is moderate-to-high across harvest weeks.")
            if total_rain_7d < 5 and rain_fed:
                risk_reasons.append("Low 7-day forecast rainfall may delay initial germination.")
            if not risk_reasons:
                risk_reasons.append("Balanced rainfall, water availability, and stable regional demand.")

            risk_level = "High" if len(risk_reasons) >= 2 and rain_fed else ("Medium" if len(risk_reasons) >= 1 and key in ("onion", "cotton", "rice") else "Low")

            costs = ref["costs"]
            cost_per_acre = sum(costs.values())
            total_investment = round(cost_per_acre * area_acres)

            y = ref["yield_qtl_acre"]
            p = ref["mandi_price_qtl"]
            profit_low = round((y["low"] * p["low"] * area_acres) - total_investment)
            profit_likely = round((y["likely"] * p["likely"] * area_acres) - total_investment)
            profit_high = round((y["high"] * p["high"] * area_acres) - total_investment)

            schemes = match_schemes_for_farm(
                season=ref["season"],
                irrigation=irrigation_method,
                state=state,
                area_acres=area_acres,
            )

            plans.append({
                "crop_key": key,
                "crop_name": ref["display_name"],
                "season": ref["season"],
                "suitability_score": max(10, min(98, score)),
                "seed_varieties": ref["varieties"],
                "duration_days": ref["duration_days"],
                "investment_estimate": {
                    "total_inr": total_investment,
                    "per_acre_inr": cost_per_acre,
                    "breakdown_per_acre": costs,
                },
                "expected_profit_inr": {
                    "low": profit_low,
                    "likely": profit_likely,
                    "high": profit_high,
                },
                "risk": {
                    "level": risk_level,
                    "reasons": risk_reasons,
                },
                "matching_schemes": [
                    {
                        "id": s["id"],
                        "name": s["name"],
                        "benefit_summary": s["benefit_summary"],
                        "documents_required": s["documents_required"],
                        "last_date": s.get("last_date"),
                    }
                    for s in schemes
                ],
                "explanation": (
                    f"{ref['display_name']} fits {season} in {district} ({soil_type} soil, {area_acres:.2f} acres). "
                    f"Estimated investment Rs. {total_investment:,}; likely profit Rs. {profit_likely:,}."
                ),
            })

        plans.sort(key=lambda item: (item["season"].lower() == season.lower(), item["suitability_score"]), reverse=True)
        return {
            "farm_id": farm.get("id") if farm else None,
            "area_acres": area_acres,
            "season": season,
            "soil_type": soil_type,
            "plans": plans,
        }

    @staticmethod
    def build_sowing_plan(user_id: str, crop_name: str, farm_id: Optional[str] = None) -> Dict[str, Any]:
        key = match_crop_key(crop_name) or "soybean"
        ref = CROP_COSTS_PER_ACRE[key]
        cal = CROP_CALENDAR.get(key, {"season": ref["season"], "sow_start_mmdd": "06-15", "sow_end_mmdd": "07-15"})
        treatment = SEED_TREATMENTS.get(
            key,
            {
                "treatment": "Standard fungicide + bio-inoculant seed dressing",
                "dose": "2 g/kg seed",
                "notes": "Confirm exact dosage with your local agriculture office.",
            },
        )

        farm = FarmService.get_primary_farm(user_id, farm_id)
        area_acres = to_acres(
            float(farm.get("area_value", 1.0)) if farm else 1.0,
            farm.get("area_unit", "acre") if farm else "acre",
        )
        area_acres = max(area_acres, 0.25)
        lat = (farm or {}).get("lat") or 18.52
        lng = (farm or {}).get("lng") or 73.85

        forecast = CachedWeatherService.get_forecast(lat, lng)
        suitable_dates: List[str] = []
        avoid_notes: List[str] = []

        for day in forecast.daily_forecasts:
            if day.precipitation > 25.0:
                avoid_notes.append(f"{day.date}: avoid sowing due to heavy rain forecast ({day.precipitation:.1f} mm).")
            elif day.temp_max >= 41.0:
                avoid_notes.append(f"{day.date}: avoid sowing due to extreme heat ({day.temp_max:.1f}°C).")
            else:
                suitable_dates.append(day.date)

        today = date.today()
        best_date = suitable_dates[0] if suitable_dates else (today + timedelta(days=2)).isoformat()
        alternate_dates = suitable_dates[1:4] if len(suitable_dates) > 1 else [
            (today + timedelta(days=3)).isoformat(),
            (today + timedelta(days=5)).isoformat(),
        ]

        seed_qty_kg = round(area_acres * ref["seed_rate_kg_acre"], 2)

        return {
            "crop_name": ref["display_name"],
            "season": cal["season"],
            "area_acres": area_acres,
            "recommended_window": {
                "start_mmdd": cal["sow_start_mmdd"],
                "end_mmdd": cal["sow_end_mmdd"],
            },
            "best_sowing_date": best_date,
            "alternate_dates": alternate_dates,
            "weather_advisories": avoid_notes or ["Forecast is favourable for sowing over the next few days."],
            "seed_quantity": {
                "amount": seed_qty_kg,
                "unit": "kg",
                "rate_per_acre": ref["seed_rate_kg_acre"],
            },
            "seed_treatment": {
                **treatment,
                "verification_note": "Confirm exact formulation and local variety suitability with your local agriculture office (KVK).",
            },
            "varieties": ref["varieties"],
        }
