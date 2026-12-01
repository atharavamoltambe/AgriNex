from datetime import date
from typing import Any, Dict, List, Optional

from fastapi import APIRouter, Depends, Query

from app.dependencies.auth import get_current_user
from app.services.farm_service import FarmService
from app.services.finance_service import FinanceService
from app.services.irrigation_intelligence import IrrigationIntelligenceService
from app.services.weather_alert_service import WeatherAlertService

router = APIRouter(prefix="/today", tags=["Today"])

_SEVERITY_RANK = {"critical": 4, "high": 3, "medium": 2, "low": 1}


@router.get("")
def get_today_dashboard(
    farm_id: Optional[str] = Query(default=None),
    current_user=Depends(get_current_user),
):
    """
    Aggregates weather summary, water-stress & next irrigation, active alerts,
    and due tasks into a single request, ranked by severity then time sensitivity.
    """
    farm = FarmService.get_primary_farm(current_user.id, farm_id)
    target_farm_id = str(farm["id"]) if farm and farm.get("id") else farm_id

    weather_data = WeatherAlertService.evaluate_weather_alerts(current_user.id, farm_id=target_farm_id)
    irrigation_data = IrrigationIntelligenceService.compute_intelligence(current_user.id, farm_id=target_farm_id)
    reminders = FinanceService.list_reminders(current_user.id, farm_id=target_farm_id)

    urgent_items: List[Dict[str, Any]] = []

    # 1. Weather alerts
    for alert in weather_data.get("alerts", []):
        urgent_items.append({
            "id": alert["id"],
            "source": "weather",
            "severity": alert.get("severity", "medium"),
            "title": alert["title"],
            "subtitle": alert["message"],
            "action_label": "View Weather",
            "route": "/weather",
            "due_date": date.today().isoformat(),
        })

    # 2. Waterlogging / 48h water stress
    if irrigation_data.get("waterlogging_warning"):
        urgent_items.append({
            "id": "irr-waterlog",
            "source": "irrigation",
            "severity": "high",
            "title": "Waterlogging Risk",
            "subtitle": irrigation_data.get("waterlogging_message") or "Check drainage channels.",
            "action_label": "Check Water",
            "route": "/irrigation",
            "due_date": date.today().isoformat(),
        })
    elif irrigation_data.get("early_warning_48h"):
        nxt = irrigation_data.get("next_irrigation", {})
        urgent_items.append({
            "id": "irr-stress-48h",
            "source": "irrigation",
            "severity": "high" if irrigation_data.get("water_stress_score", 0) >= 70 else "medium",
            "title": f"Irrigate {nxt.get('water_mm', 0)} mm Soon",
            "subtitle": f"Next irrigation due {nxt.get('date') or 'today'} ({nxt.get('pump_runtime')}).",
            "action_label": "Log Irrigation",
            "route": "/irrigation",
            "due_date": nxt.get("date") or date.today().isoformat(),
        })

    # 3. Due or upcoming tasks/EMIs
    today_iso = date.today().isoformat()
    for r in reminders:
        if r.get("completed"):
            continue
        due = str(r.get("due_date") or today_iso)
        severity = "high" if due <= today_iso else "low"
        urgent_items.append({
            "id": f"rem-{r['id']}",
            "source": r.get("kind", "task"),
            "severity": severity,
            "title": r["title"],
            "subtitle": f"Due {due}" + (f" • Rs. {r['amount']}" if r.get("amount") else ""),
            "action_label": "Open Tasks",
            "route": "/money",
            "due_date": due,
        })

    # Rank by severity descending, then earliest due date
    urgent_items.sort(
        key=lambda item: (-_SEVERITY_RANK.get(item["severity"], 1), str(item.get("due_date") or "9999-99-99"))
    )

    return {
        "farm": farm,
        "weather_summary": weather_data.get("today_weather"),
        "irrigation_status": {
            "water_stress_score": irrigation_data.get("water_stress_score"),
            "stress_level": irrigation_data.get("stress_level"),
            "next_irrigation": irrigation_data.get("next_irrigation"),
            "monsoon_transition_mode": irrigation_data.get("monsoon_transition_mode"),
            "monsoon_banner": irrigation_data.get("monsoon_banner"),
        },
        "urgent_items": urgent_items[:5],
        "total_urgent_count": len(urgent_items),
        "quick_actions": [
            {"id": "scan_plant", "label": "Scan Plant", "route": "/crops/scan"},
            {"id": "log_expense", "label": "Log Expense", "route": "/money/add-expense"},
            {"id": "log_irrigation", "label": "I Irrigated", "route": "/irrigation"},
        ],
    }
