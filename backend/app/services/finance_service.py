import csv
import io
import logging
import uuid
from collections import defaultdict
from datetime import date, datetime, timezone
from typing import Any, Dict, List, Optional

from app.data.agronomy_reference import to_acres
from app.database.supabase import admin_supabase
from app.services.farm_service import FarmService

logger = logging.getLogger(__name__)

# In-memory store per user for offline-first tests & local dev without Supabase tables
_LOCAL_FINANCE: Dict[str, Dict[str, List[Dict[str, Any]]]] = defaultdict(
    lambda: {"expenses": [], "income_entries": [], "labour_entries": [], "reminders": []}
)


def _upsert_lww(table: str, user_id: str, record: Dict[str, Any]) -> Dict[str, Any]:
    record = {
        **record,
        "id": str(record.get("id") or uuid.uuid4()),
        "user_id": user_id,
        "updated_at": record.get("updated_at") or datetime.now(timezone.utc).isoformat(),
    }
    for dkey in ("entry_date", "work_date", "due_date"):
        if isinstance(record.get(dkey), date):
            record[dkey] = record[dkey].isoformat()

    try:
        existing = (
            admin_supabase.table(table)
            .select("id, updated_at")
            .eq("id", record["id"])
            .eq("user_id", user_id)
            .limit(1)
            .execute()
        )
        if existing.data:
            server_ts = str(existing.data[0].get("updated_at") or "")
            if str(record["updated_at"]) >= server_ts:
                res = admin_supabase.table(table).update(record).eq("id", record["id"]).eq("user_id", user_id).execute()
                if res.data:
                    return res.data[0]
            return existing.data[0]
        res = admin_supabase.table(table).insert(record).execute()
        if res.data:
            return res.data[0]
    except Exception as exc:
        logger.debug("Supabase %s upsert fallback: %s", table, exc)

    bucket = _LOCAL_FINANCE[user_id][table]
    for idx, item in enumerate(bucket):
        if item["id"] == record["id"]:
            if str(record["updated_at"]) >= str(item.get("updated_at") or ""):
                bucket[idx] = record
                return record
            return item
    bucket.append(record)
    return record


def _list_records(table: str, user_id: str, farm_id: Optional[str] = None) -> List[Dict[str, Any]]:
    try:
        q = admin_supabase.table(table).select("*").eq("user_id", user_id).eq("deleted", False)
        if farm_id:
            q = q.eq("farm_id", farm_id)
        res = q.order("updated_at", desc=True).execute()
        if res.data is not None:
            return res.data
    except Exception as exc:
        logger.debug("Supabase %s list fallback: %s", table, exc)

    items = [r for r in _LOCAL_FINANCE[user_id][table] if not r.get("deleted")]
    if farm_id:
        items = [r for r in items if str(r.get("farm_id")) == str(farm_id)]
    return sorted(items, key=lambda x: str(x.get("updated_at") or ""), reverse=True)


def _soft_delete(table: str, user_id: str, record_id: str) -> Dict[str, str]:
    now_iso = datetime.now(timezone.utc).isoformat()
    try:
        admin_supabase.table(table).update({"deleted": True, "updated_at": now_iso}).eq("id", record_id).eq("user_id", user_id).execute()
    except Exception as exc:
        logger.debug("Supabase %s delete fallback: %s", table, exc)

    for item in _LOCAL_FINANCE[user_id][table]:
        if item["id"] == record_id:
            item["deleted"] = True
            item["updated_at"] = now_iso
    return {"message": "Deleted"}


class FinanceService:
    @staticmethod
    def list_expenses(user_id: str, farm_id: Optional[str] = None):
        return _list_records("expenses", user_id, farm_id)

    @staticmethod
    def upsert_expense(user_id: str, data: Dict[str, Any]):
        return _upsert_lww("expenses", user_id, data)

    @staticmethod
    def delete_expense(user_id: str, expense_id: str):
        return _soft_delete("expenses", user_id, expense_id)

    @staticmethod
    def list_income(user_id: str, farm_id: Optional[str] = None):
        return _list_records("income_entries", user_id, farm_id)

    @staticmethod
    def upsert_income(user_id: str, data: Dict[str, Any]):
        return _upsert_lww("income_entries", user_id, data)

    @staticmethod
    def list_labour(user_id: str, farm_id: Optional[str] = None):
        return _list_records("labour_entries", user_id, farm_id)

    @staticmethod
    def upsert_labour(user_id: str, data: Dict[str, Any]):
        data = {**data}
        if "total_amount" not in data or data["total_amount"] is None:
            data["total_amount"] = round(float(data["days_worked"]) * float(data["daily_wage"]), 2)
        return _upsert_lww("labour_entries", user_id, data)

    @staticmethod
    def list_reminders(user_id: str, farm_id: Optional[str] = None):
        return _list_records("reminders", user_id, farm_id)

    @staticmethod
    def upsert_reminder(user_id: str, data: Dict[str, Any]):
        return _upsert_lww("reminders", user_id, data)

    @staticmethod
    def batch_sync(user_id: str, payload: Dict[str, List[Dict[str, Any]]]) -> Dict[str, Any]:
        synced_expenses = [_upsert_lww("expenses", user_id, item) for item in payload.get("expenses", [])]
        synced_income = [_upsert_lww("income_entries", user_id, item) for item in payload.get("income", [])]
        synced_labour = [FinanceService.upsert_labour(user_id, item) for item in payload.get("labour", [])]
        synced_reminders = [_upsert_lww("reminders", user_id, item) for item in payload.get("reminders", [])]
        return {
            "synced_counts": {
                "expenses": len(synced_expenses),
                "income": len(synced_income),
                "labour": len(synced_labour),
                "reminders": len(synced_reminders),
            },
            "server_time": datetime.now(timezone.utc).isoformat(),
        }

    @staticmethod
    def summary(user_id: str, farm_id: Optional[str] = None) -> Dict[str, Any]:
        expenses = FinanceService.list_expenses(user_id, farm_id)
        income = FinanceService.list_income(user_id, farm_id)
        labour = FinanceService.list_labour(user_id, farm_id)

        farm = FarmService.get_primary_farm(user_id, farm_id)
        area_acres = to_acres(
            float((farm or {}).get("area_value") or 1.0),
            (farm or {}).get("area_unit") or "acre",
        )
        area_acres = max(area_acres, 0.25)

        total_expense = sum(float(e.get("amount") or 0) for e in expenses)
        total_labour = sum(float(l.get("total_amount") or 0) for l in labour)
        total_cost = round(total_expense + total_labour, 2)
        total_income = round(sum(float(i.get("amount") or 0) for i in income), 2)
        net_profit = round(total_income - total_cost, 2)

        by_category: Dict[str, float] = defaultdict(float)
        for e in expenses:
            by_category[str(e.get("category") or "other")] += float(e.get("amount") or 0)
        if total_labour > 0:
            by_category["labour"] += total_labour

        by_crop: Dict[str, Dict[str, float]] = defaultdict(lambda: {"cost": 0.0, "income": 0.0, "profit": 0.0})
        for e in expenses:
            crop = str(e.get("crop_name") or "General")
            by_crop[crop]["cost"] += float(e.get("amount") or 0)
        for l in labour:
            crop = str(l.get("crop_name") or "General")
            by_crop[crop]["cost"] += float(l.get("total_amount") or 0)
        for i in income:
            crop = str(i.get("crop_name") or "General")
            by_crop[crop]["income"] += float(i.get("amount") or 0)
        for crop, vals in by_crop.items():
            vals["cost"] = round(vals["cost"], 2)
            vals["income"] = round(vals["income"], 2)
            vals["profit"] = round(vals["income"] - vals["cost"], 2)

        monthly: Dict[str, Dict[str, float]] = defaultdict(lambda: {"cost": 0.0, "income": 0.0})
        for e in expenses:
            m = str(e.get("entry_date") or date.today().isoformat())[:7]
            monthly[m]["cost"] += float(e.get("amount") or 0)
        for l in labour:
            m = str(l.get("work_date") or date.today().isoformat())[:7]
            monthly[m]["cost"] += float(l.get("total_amount") or 0)
        for i in income:
            m = str(i.get("entry_date") or date.today().isoformat())[:7]
            monthly[m]["income"] += float(i.get("amount") or 0)

        return {
            "total_cultivation_cost": total_cost,
            "total_income": total_income,
            "net_profit": net_profit,
            "cost_per_acre": round(total_cost / area_acres, 2),
            "area_acres": area_acres,
            "by_category": {k: round(v, 2) for k, v in by_category.items()},
            "crop_wise_pnl": dict(by_crop),
            "monthly": dict(sorted(monthly.items())),
        }

    @staticmethod
    def export_csv(user_id: str, farm_id: Optional[str] = None) -> str:
        buf = io.StringIO()
        writer = csv.writer(buf)
        writer.writerow(["Type", "Date", "Category/Buyer", "Crop", "Amount (INR)", "Notes"])

        for e in FinanceService.list_expenses(user_id, farm_id):
            writer.writerow(["Expense", e.get("entry_date"), e.get("category"), e.get("crop_name") or "", e.get("amount"), e.get("notes") or ""])
        for l in FinanceService.list_labour(user_id, farm_id):
            writer.writerow(["Labour", l.get("work_date"), l.get("worker_name"), l.get("crop_name") or "", l.get("total_amount"), f"{l.get('days_worked')}d @ {l.get('daily_wage')}"])
        for i in FinanceService.list_income(user_id, farm_id):
            writer.writerow(["Income", i.get("entry_date"), i.get("buyer_or_mandi") or "Sale", i.get("crop_name"), i.get("amount"), i.get("notes") or ""])

        return buf.getvalue()
