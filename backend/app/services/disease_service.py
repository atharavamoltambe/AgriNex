from typing import List, Optional

from fastapi import HTTPException, UploadFile, status

from app.data.agronomy_reference import match_pesticide_safety
from app.repositories.crop_repository import CropRepository
from app.repositories.disease_repository import DiseaseRepository
from app.repositories.profile_repository import ProfileRepository
from app.services.disease_alert_service import DiseaseAlertService
from app.services.farm_service import FarmService
from app.services.gemini_disease_service import GeminiDiseaseService
from app.services.storage_service import StorageService

MAX_IMAGE_BYTES = 5 * 1024 * 1024
ALLOWED_IMAGE_TYPES = {"image/jpeg", "image/png", "image/webp"}


class DiseaseService:

    @staticmethod
    async def detect(
        user_id: str,
        image: UploadFile,
        extra_images: Optional[List[UploadFile]] = None,
        farm_id: Optional[str] = None,
        crop_name_override: Optional[str] = None,
    ):
        profile = ProfileRepository.get_by_id(user_id) or {}
        farm = FarmService.get_primary_farm(user_id, farm_id) if farm_id else None

        crop_id = (farm or {}).get("current_crop_id") or profile.get("current_crop_id")
        crop_name = crop_name_override or (farm or {}).get("current_crop_name")
        if not crop_name and crop_id:
            try:
                crop_name = CropRepository.get_crop_name(crop_id)
            except Exception:
                crop_name = None

        if not crop_name:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Select a crop before running crop health diagnosis.",
            )

        content_type = image.content_type or "image/jpeg"
        if content_type not in ALLOWED_IMAGE_TYPES:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Unsupported image format. Upload JPEG, PNG, or WebP.",
            )

        image_bytes = await image.read()
        if len(image_bytes) > MAX_IMAGE_BYTES:
            raise HTTPException(
                status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
                detail="Image exceeds 5 MB limit.",
            )

        extra_payloads: list[tuple[bytes, str]] = []
        image_urls: list[str] = []

        try:
            image_url = StorageService.upload_disease_image(
                user_id=user_id,
                image_bytes=image_bytes,
                content_type=content_type,
            )
            image_urls.append(image_url)
        except Exception:
            image_url = ""

        if extra_images:
            for extra in extra_images[:2]:
                e_type = extra.content_type or "image/jpeg"
                if e_type not in ALLOWED_IMAGE_TYPES:
                    continue
                e_bytes = await extra.read()
                if len(e_bytes) <= MAX_IMAGE_BYTES:
                    extra_payloads.append((e_bytes, e_type))
                    try:
                        image_urls.append(
                            StorageService.upload_disease_image(
                                user_id=user_id,
                                image_bytes=e_bytes,
                                content_type=e_type,
                            )
                        )
                    except Exception:
                        pass

        ai_response = GeminiDiseaseService.detect_disease(
            image_bytes=image_bytes,
            mime_type=content_type,
            crop_name=crop_name,
            growth_stage=(farm or {}).get("growth_stage") or profile.get("growth_stage"),
            soil_type=profile.get("soil_type") or "Black",
            irrigation=(farm or {}).get("irrigation_method") or profile.get("irrigation") or "Drip",
            language=profile.get("language") or "English",
            extra_images=extra_payloads,
        )

        # Attach vetted pesticide dose & safety note from reference table (never free-form model dose)
        pesticide_ref = match_pesticide_safety(
            ai_response.get("disease_name", ""),
            ai_response.get("deficiency"),
        )
        ai_response["pesticide_reference"] = pesticide_ref
        if not ai_response.get("estimated_cost_inr"):
            ai_response["estimated_cost_inr"] = pesticide_ref.get("estimated_cost_inr", 0)

        report_id = None
        try:
            report = DiseaseRepository.save_report(
                {
                    "reported_by": user_id,
                    "crop_id": crop_id,
                    "image_url": image_url,
                    "disease_name": ai_response["disease_name"],
                    "confidence": ai_response["confidence"],
                    "ai_response": ai_response,
                    "status": "completed",
                }
            )
            report_id = report.get("id")
        except Exception:
            report_id = None

        disease_name = ai_response["disease_name"].strip().lower()
        district = (farm or {}).get("district") or profile.get("district")
        if crop_id and district and disease_name not in ["healthy", "healthy leaf", "no disease"]:
            try:
                DiseaseAlertService.check_and_create_alert(
                    crop_id=crop_id,
                    disease_name=ai_response["disease_name"],
                    district=district,
                    severity=ai_response["severity"],
                )
            except Exception:
                pass

        return {
            "report_id": report_id or "local-report",
            "image_urls": image_urls,
            **ai_response,
        }

    @staticmethod
    def get_history(user_id: str):
        try:
            return DiseaseRepository.get_history(user_id)
        except Exception:
            return []

    @staticmethod
    def get_report(user_id: str, report_id: str):
        report = DiseaseRepository.get_report(user_id, report_id)
        if not report:
            raise HTTPException(
                status_code=404,
                detail="Disease report not found",
            )
        return report
