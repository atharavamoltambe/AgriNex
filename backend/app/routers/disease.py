from typing import List, Optional

from fastapi import APIRouter, Depends, File, Form, UploadFile

from app.dependencies.auth import get_current_user
from app.schemas.disease import (
    DiseaseReport,
    DiseaseReportDetail,
)
from app.services.disease_service import DiseaseService

router = APIRouter(prefix="/disease", tags=["Disease"])


@router.post("/detect")
async def detect_disease(
    image: UploadFile = File(...),
    extra_images: Optional[List[UploadFile]] = File(default=None),
    farm_id: Optional[str] = Form(default=None),
    crop_name: Optional[str] = Form(default=None),
    current_user=Depends(get_current_user),
):
    return await DiseaseService.detect(
        user_id=current_user.id,
        image=image,
        extra_images=extra_images,
        farm_id=farm_id,
        crop_name_override=crop_name,
    )


@router.get(
    "/history",
    response_model=List[DiseaseReport],
)
def get_history(
    current_user=Depends(get_current_user),
):
    return DiseaseService.get_history(current_user.id)


@router.get(
    "/{report_id}",
    response_model=DiseaseReportDetail,
)
def get_report(
    report_id: str,
    current_user=Depends(get_current_user),
):
    return DiseaseService.get_report(current_user.id, report_id)
