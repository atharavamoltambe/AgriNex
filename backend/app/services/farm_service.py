import logging
import uuid
from datetime import date, datetime, timezone
from typing import Any, Dict, List, Optional

from fastapi import HTTPException, status

from app.database.supabase import admin_supabase
from app.repositories.profile_repository import ProfileRepository
from app.services.gemini_disease_service import GeminiDiseaseService

logger = logging.getLogger(__name__)

# In-memory fallback store used when Supabase tables are not yet provisioned in local dev/tests
_LOCAL_FARMS: Dict[str, List[Dict[str, Any]]] = {}
_LOCAL_SOILS: Dict[str, Dict[str, Any]] = {}


class FarmService:
    SOIL_BUCKET = "soil-reports"

    @staticmethod
    def list_farms(user_id: str) -> List[Dict[str, Any]]:
        try:
            res = (
                admin_supabase.table("farms")
                .select("*")
                .eq("user_id", user_id)
                .order("is_primary", desc=True)
                .order("created_at")
                .execute()
            )
            farms = res.data or []
            if farms:
                return farms
        except Exception as exc:
            logger.debug("Supabase farms query fallback: %s", exc)
            if _LOCAL_FARMS.get(user_id):
                return _LOCAL_FARMS[user_id]

        # Seed a default primary farm from the user's profile if none exists yet
        profile = ProfileRepository.get_by_id(user_id)
        if profile and (profile.get("district") or profile.get("farm_size")):
            default_farm = {
                "user_id": user_id,
                "name": f"{profile.get('village') or 'Main'} Farm",
                "lat": profile.get("latitude"),
                "lng": profile.get("longitude"),
                "area_value": float(profile.get("farm_size") or 1.0),
                "area_unit": profile.get("farm_unit") or "acre",
                "water_source": profile.get("irrigation") or "Borewell",
                "irrigation_method": profile.get("irrigation") or "Drip",
                "pump_hp": 5.0,
                "power_hours_start": "22:00",
                "power_hours_end": "06:00",
                "village": profile.get("village") or "",
                "taluka": profile.get("taluka") or "",
                "district": profile.get("district") or "",
                "state": profile.get("state") or "",
                "current_crop_id": profile.get("current_crop_id"),
                "sowing_date": profile.get("sowing_date"),
                "growth_stage": profile.get("growth_stage") or "Vegetative",
                "is_primary": True,
            }
            return [FarmService.create_farm(user_id, default_farm)]

        return _LOCAL_FARMS.get(user_id, [])

    @staticmethod
    def get_farm(user_id: str, farm_id: str) -> Dict[str, Any]:
        farms = FarmService.list_farms(user_id)
        for farm in farms:
            if str(farm.get("id")) == str(farm_id):
                return farm
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Farm not found.")

    @staticmethod
    def get_primary_farm(user_id: str, farm_id: Optional[str] = None) -> Optional[Dict[str, Any]]:
        if farm_id:
            return FarmService.get_farm(user_id, farm_id)
        farms = FarmService.list_farms(user_id)
        return farms[0] if farms else None

    @staticmethod
    def create_farm(user_id: str, payload: Dict[str, Any]) -> Dict[str, Any]:
        record = {
            **payload,
            "id": payload.get("id") or str(uuid.uuid4()),
            "user_id": user_id,
            "updated_at": datetime.now(timezone.utc).isoformat(),
        }
        if isinstance(record.get("sowing_date"), date):
            record["sowing_date"] = record["sowing_date"].isoformat()

        # Geocode if lat/lng omitted
        if record.get("lat") is None or record.get("lng") is None:
            from app.recommendation.data_collector import DataCollector

            coords = DataCollector.geocode_location(
                record.get("state") or "",
                record.get("district") or "",
                record.get("taluka") or "",
                record.get("village") or "",
            )
            if coords:
                record["lat"], record["lng"] = coords

        try:
            res = admin_supabase.table("farms").insert(record).execute()
            if res.data:
                return res.data[0]
        except Exception as exc:
            logger.debug("Supabase farms insert fallback: %s", exc)

        user_farms = _LOCAL_FARMS.setdefault(user_id, [])
        user_farms.append(record)
        return record

    @staticmethod
    def update_farm(user_id: str, farm_id: str, updates: Dict[str, Any]) -> Dict[str, Any]:
        updates = {k: v for k, v in updates.items() if v is not None}
        updates["updated_at"] = datetime.now(timezone.utc).isoformat()
        if isinstance(updates.get("sowing_date"), date):
            updates["sowing_date"] = updates["sowing_date"].isoformat()

        try:
            res = (
                admin_supabase.table("farms")
                .update(updates)
                .eq("id", farm_id)
                .eq("user_id", user_id)
                .execute()
            )
            if res.data:
                return res.data[0]
        except Exception as exc:
            logger.debug("Supabase farms update fallback: %s", exc)

        for farm in _LOCAL_FARMS.get(user_id, []):
            if str(farm.get("id")) == str(farm_id):
                farm.update(updates)
                return farm
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Farm not found.")

    @staticmethod
    def delete_farm(user_id: str, farm_id: str) -> Dict[str, str]:
        try:
            admin_supabase.table("farms").delete().eq("id", farm_id).eq("user_id", user_id).execute()
        except Exception as exc:
            logger.debug("Supabase farms delete fallback: %s", exc)

        farms = _LOCAL_FARMS.get(user_id, [])
        _LOCAL_FARMS[user_id] = [f for f in farms if str(f.get("id")) != str(farm_id)]
        return {"message": "Farm deleted"}

    @staticmethod
    def get_soil_profile(user_id: str, farm_id: str) -> Dict[str, Any]:
        FarmService.get_farm(user_id, farm_id)
        try:
            res = (
                admin_supabase.table("soil_profiles")
                .select("*")
                .eq("farm_id", farm_id)
                .eq("user_id", user_id)
                .order("updated_at", desc=True)
                .limit(1)
                .execute()
            )
            if res.data:
                return res.data[0]
        except Exception as exc:
            logger.debug("Supabase soil_profiles get fallback: %s", exc)

        if farm_id in _LOCAL_SOILS:
            return _LOCAL_SOILS[farm_id]

        return {
            "farm_id": farm_id,
            "user_id": user_id,
            "soil_type": "Black",
            "previous_crop": None,
            "ph": None,
            "n": None,
            "p": None,
            "k": None,
            "oc": None,
            "source": "manual",
            "report_file_path": None,
            "tested_on": None,
            "confirmed_by_farmer": False,
        }

    @staticmethod
    def upsert_soil_profile(user_id: str, farm_id: str, data: Dict[str, Any]) -> Dict[str, Any]:
        FarmService.get_farm(user_id, farm_id)
        record = {
            **data,
            "farm_id": farm_id,
            "user_id": user_id,
            "updated_at": datetime.now(timezone.utc).isoformat(),
        }
        if isinstance(record.get("tested_on"), date):
            record["tested_on"] = record["tested_on"].isoformat()

        try:
            existing = (
                admin_supabase.table("soil_profiles")
                .select("id")
                .eq("farm_id", farm_id)
                .eq("user_id", user_id)
                .limit(1)
                .execute()
            )
            if existing.data:
                res = (
                    admin_supabase.table("soil_profiles")
                    .update(record)
                    .eq("id", existing.data[0]["id"])
                    .execute()
                )
                if res.data:
                    return res.data[0]
            else:
                record["id"] = str(uuid.uuid4())
                res = admin_supabase.table("soil_profiles").insert(record).execute()
                if res.data:
                    return res.data[0]
        except Exception as exc:
            logger.debug("Supabase soil_profiles upsert fallback: %s", exc)

        _LOCAL_SOILS[farm_id] = record
        return record

    @staticmethod
    def process_soil_report(
        user_id: str,
        farm_id: str,
        file_bytes: bytes,
        content_type: str,
        filename: str,
    ) -> Dict[str, Any]:
        FarmService.get_farm(user_id, farm_id)
        ext = (filename.rsplit(".", 1)[-1] if "." in filename else "jpg").lower()
        if ext not in {"jpg", "jpeg", "png", "pdf", "webp"}:
            ext = "jpg"
        storage_path = f"{user_id}/{farm_id}/{uuid.uuid4()}.{ext}"

        try:
            admin_supabase.storage.from_(FarmService.SOIL_BUCKET).upload(
                path=storage_path,
                file=file_bytes,
                file_options={"content-type": content_type or "application/octet-stream", "upsert": "false"},
            )
        except Exception as exc:
            logger.warning("Soil report upload skipped/fallback: %s", exc)

        extracted = GeminiDiseaseService.extract_soil_report(file_bytes, content_type)
        extracted["report_file_path"] = storage_path
        extracted["source"] = "report"
        extracted["confirmed_by_farmer"] = False
        return extracted
