from datetime import date
from typing import List, Literal, Optional

from fastapi import APIRouter, Depends, Query, status
from fastapi.responses import PlainTextResponse
from pydantic import BaseModel, Field

from app.dependencies.auth import get_current_user
from app.services.finance_service import FinanceService

router = APIRouter(prefix="/finance", tags=["Farm Finance"])


class ExpenseInput(BaseModel):
    id: Optional[str] = None
    farm_id: Optional[str] = None
    category: Literal["seed", "fertilizer", "pesticide", "labour", "fuel", "other"] = "other"
    amount: float = Field(..., ge=0)
    entry_date: date = Field(default_factory=date.today)
    crop_name: Optional[str] = None
    notes: Optional[str] = None
    receipt_path: Optional[str] = None
    voice_note_path: Optional[str] = None
    deleted: bool = False
    updated_at: Optional[str] = None


class IncomeInput(BaseModel):
    id: Optional[str] = None
    farm_id: Optional[str] = None
    crop_name: str
    quantity_qtl: float = Field(default=0, ge=0)
    price_per_qtl: float = Field(default=0, ge=0)
    amount: float = Field(..., ge=0)
    entry_date: date = Field(default_factory=date.today)
    buyer_or_mandi: Optional[str] = None
    notes: Optional[str] = None
    deleted: bool = False
    updated_at: Optional[str] = None


class LabourInput(BaseModel):
    id: Optional[str] = None
    farm_id: Optional[str] = None
    worker_name: str
    days_worked: float = Field(..., gt=0)
    daily_wage: float = Field(..., ge=0)
    total_amount: Optional[float] = Field(default=None, ge=0)
    work_date: date = Field(default_factory=date.today)
    crop_name: Optional[str] = None
    task_type: Optional[str] = None
    paid: bool = True
    deleted: bool = False
    updated_at: Optional[str] = None


class ReminderInput(BaseModel):
    id: Optional[str] = None
    farm_id: Optional[str] = None
    kind: Literal["task", "emi", "sowing", "spray", "harvest", "scheme"] = "task"
    title: str
    due_date: date
    amount: Optional[float] = None
    notes: Optional[str] = None
    completed: bool = False
    deleted: bool = False
    updated_at: Optional[str] = None


class BatchSyncRequest(BaseModel):
    expenses: List[ExpenseInput] = []
    income: List[IncomeInput] = []
    labour: List[LabourInput] = []
    reminders: List[ReminderInput] = []


@router.get("/expenses")
def list_expenses(farm_id: Optional[str] = Query(default=None), current_user=Depends(get_current_user)):
    return FinanceService.list_expenses(current_user.id, farm_id)


@router.post("/expenses", status_code=status.HTTP_201_CREATED)
def upsert_expense(data: ExpenseInput, current_user=Depends(get_current_user)):
    return FinanceService.upsert_expense(current_user.id, data.model_dump())


@router.delete("/expenses/{expense_id}")
def delete_expense(expense_id: str, current_user=Depends(get_current_user)):
    return FinanceService.delete_expense(current_user.id, expense_id)


@router.get("/income")
def list_income(farm_id: Optional[str] = Query(default=None), current_user=Depends(get_current_user)):
    return FinanceService.list_income(current_user.id, farm_id)


@router.post("/income", status_code=status.HTTP_201_CREATED)
def upsert_income(data: IncomeInput, current_user=Depends(get_current_user)):
    return FinanceService.upsert_income(current_user.id, data.model_dump())


@router.get("/labour")
def list_labour(farm_id: Optional[str] = Query(default=None), current_user=Depends(get_current_user)):
    return FinanceService.list_labour(current_user.id, farm_id)


@router.post("/labour", status_code=status.HTTP_201_CREATED)
def upsert_labour(data: LabourInput, current_user=Depends(get_current_user)):
    return FinanceService.upsert_labour(current_user.id, data.model_dump())


@router.get("/reminders")
def list_reminders(farm_id: Optional[str] = Query(default=None), current_user=Depends(get_current_user)):
    return FinanceService.list_reminders(current_user.id, farm_id)


@router.post("/reminders", status_code=status.HTTP_201_CREATED)
def upsert_reminder(data: ReminderInput, current_user=Depends(get_current_user)):
    return FinanceService.upsert_reminder(current_user.id, data.model_dump())


@router.post("/sync")
def batch_sync(data: BatchSyncRequest, current_user=Depends(get_current_user)):
    return FinanceService.batch_sync(
        current_user.id,
        {
            "expenses": [x.model_dump() for x in data.expenses],
            "income": [x.model_dump() for x in data.income],
            "labour": [x.model_dump() for x in data.labour],
            "reminders": [x.model_dump() for x in data.reminders],
        },
    )


@router.get("/summary")
def finance_summary(farm_id: Optional[str] = Query(default=None), current_user=Depends(get_current_user)):
    return FinanceService.summary(current_user.id, farm_id)


@router.get("/export", response_class=PlainTextResponse)
def export_finance_csv(farm_id: Optional[str] = Query(default=None), current_user=Depends(get_current_user)):
    csv_text = FinanceService.export_csv(current_user.id, farm_id)
    return PlainTextResponse(
        content=csv_text,
        media_type="text/csv",
        headers={"Content-Disposition": "attachment; filename=beej2bazaar-finance.csv"},
    )
