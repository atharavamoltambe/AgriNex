"""
Curated agronomy reference tables for Beej2Bazaar V1 MVP.
Kept as structured data so agronomy teams can review/edit values without touching business logic.
"""

from datetime import date
from typing import Any, Dict, List, Optional

AREA_TO_ACRE_FACTOR: Dict[str, float] = {
    "acre": 1.0,
    "hectare": 2.47105,
    "bigha": 0.619,
    "guntha": 0.025,
}


def to_acres(value: float, unit: str) -> float:
    factor = AREA_TO_ACRE_FACTOR.get((unit or "acre").lower(), 1.0)
    return round(max(0.0, value) * factor, 4)


def detect_indian_season(today: Optional[date] = None) -> str:
    d = today or date.today()
    month = d.month
    if 6 <= month <= 10:
        return "Kharif"
    if month >= 11 or month <= 3:
        return "Rabi"
    return "Zaid"


CROP_COSTS_PER_ACRE: Dict[str, Dict[str, Any]] = {
    "soybean": {
        "display_name": "Soybean",
        "season": "Kharif",
        "duration_days": 100,
        "seed_rate_kg_acre": 30.0,
        "water_need_mm": 480.0,
        "costs": {"seed": 2800, "fertilizer": 3200, "pesticide": 2100, "labour": 5500, "irrigation": 1200},
        "yield_qtl_acre": {"low": 6.0, "likely": 9.0, "high": 12.0},
        "mandi_price_qtl": {"low": 4100, "likely": 4650, "high": 5200},
        "varieties": ["JS-335", "JS-9560", "MACS-1188", "Phule Sangam"],
    },
    "rice": {
        "display_name": "Rice",
        "season": "Kharif",
        "duration_days": 135,
        "seed_rate_kg_acre": 20.0,
        "water_need_mm": 1100.0,
        "costs": {"seed": 1800, "fertilizer": 4200, "pesticide": 2400, "labour": 8500, "irrigation": 3200},
        "yield_qtl_acre": {"low": 14.0, "likely": 20.0, "high": 25.0},
        "mandi_price_qtl": {"low": 2100, "likely": 2350, "high": 2700},
        "varieties": ["Indrayani", "Sahyadri-4", "PR-126", "Naveen"],
    },
    "wheat": {
        "display_name": "Wheat",
        "season": "Rabi",
        "duration_days": 125,
        "seed_rate_kg_acre": 45.0,
        "water_need_mm": 420.0,
        "costs": {"seed": 2200, "fertilizer": 3600, "pesticide": 1400, "labour": 5000, "irrigation": 2200},
        "yield_qtl_acre": {"low": 13.0, "likely": 18.0, "high": 22.0},
        "mandi_price_qtl": {"low": 2250, "likely": 2500, "high": 2800},
        "varieties": ["HD-2967", "Lokwan", "MACS-6222", "PBW-343"],
    },
    "cotton": {
        "display_name": "Cotton",
        "season": "Kharif",
        "duration_days": 165,
        "seed_rate_kg_acre": 2.0,
        "water_need_mm": 650.0,
        "costs": {"seed": 2200, "fertilizer": 4800, "pesticide": 4200, "labour": 9500, "irrigation": 2500},
        "yield_qtl_acre": {"low": 6.5, "likely": 9.5, "high": 12.5},
        "mandi_price_qtl": {"low": 6200, "likely": 7100, "high": 7900},
        "varieties": ["Ajit-155", "Rashi-659", "Suraj"],
    },
    "maize": {
        "display_name": "Maize",
        "season": "Kharif",
        "duration_days": 105,
        "seed_rate_kg_acre": 8.0,
        "water_need_mm": 500.0,
        "costs": {"seed": 2400, "fertilizer": 3500, "pesticide": 1800, "labour": 5200, "irrigation": 1800},
        "yield_qtl_acre": {"low": 15.0, "likely": 22.0, "high": 28.0},
        "mandi_price_qtl": {"low": 1900, "likely": 2200, "high": 2550},
        "varieties": ["NK-6240", "P3396", "Rajarshi"],
    },
    "chickpea": {
        "display_name": "Chickpea",
        "season": "Rabi",
        "duration_days": 110,
        "seed_rate_kg_acre": 32.0,
        "water_need_mm": 280.0,
        "costs": {"seed": 2800, "fertilizer": 2000, "pesticide": 1800, "labour": 4500, "irrigation": 1100},
        "yield_qtl_acre": {"low": 5.5, "likely": 8.0, "high": 10.5},
        "mandi_price_qtl": {"low": 4900, "likely": 5500, "high": 6200},
        "varieties": ["Jaki-9218", "Vijay", "Digvijay"],
    },
    "onion": {
        "display_name": "Onion",
        "season": "Rabi",
        "duration_days": 115,
        "seed_rate_kg_acre": 3.5,
        "water_need_mm": 450.0,
        "costs": {"seed": 3800, "fertilizer": 4800, "pesticide": 3200, "labour": 11500, "irrigation": 2800},
        "yield_qtl_acre": {"low": 65.0, "likely": 90.0, "high": 120.0},
        "mandi_price_qtl": {"low": 900, "likely": 1650, "high": 2600},
        "varieties": ["N-53", "Bhima Super", "Bhima Shakti"],
    },
    "moong": {
        "display_name": "Moong (Green Gram)",
        "season": "Zaid",
        "duration_days": 70,
        "seed_rate_kg_acre": 8.0,
        "water_need_mm": 260.0,
        "costs": {"seed": 1600, "fertilizer": 1500, "pesticide": 1200, "labour": 3500, "irrigation": 1200},
        "yield_qtl_acre": {"low": 3.5, "likely": 5.0, "high": 6.5},
        "mandi_price_qtl": {"low": 6800, "likely": 7600, "high": 8500},
        "varieties": ["Vaibhav", "BM-2003-2", "SML-668"],
    },
}

CROP_CALENDAR: Dict[str, Dict[str, Any]] = {
    "soybean": {"season": "Kharif", "sow_start_mmdd": "06-15", "sow_end_mmdd": "07-15"},
    "rice": {"season": "Kharif", "sow_start_mmdd": "06-10", "sow_end_mmdd": "07-20"},
    "cotton": {"season": "Kharif", "sow_start_mmdd": "05-25", "sow_end_mmdd": "07-05"},
    "maize": {"season": "Kharif", "sow_start_mmdd": "06-15", "sow_end_mmdd": "07-20"},
    "wheat": {"season": "Rabi", "sow_start_mmdd": "11-01", "sow_end_mmdd": "12-10"},
    "chickpea": {"season": "Rabi", "sow_start_mmdd": "10-15", "sow_end_mmdd": "11-25"},
    "onion": {"season": "Rabi", "sow_start_mmdd": "11-01", "sow_end_mmdd": "12-20"},
    "moong": {"season": "Zaid", "sow_start_mmdd": "02-15", "sow_end_mmdd": "04-10"},
}

SEED_TREATMENTS: Dict[str, Dict[str, str]] = {
    "soybean": {
        "treatment": "Carboxin + Thiram followed by Rhizobium & PSB bio-inoculant",
        "dose": "2 g fungicide per kg seed + 25 g Rhizobium/PSB per kg seed",
        "notes": "Treat with fungicide first, dry in shade, then coat with Rhizobium right before sowing. Confirm with local Krishi Vigyan Kendra (KVK).",
    },
    "rice": {
        "treatment": "Carbendazim or Trichoderma viride wet seed treatment",
        "dose": "2 g Carbendazim or 10 g Trichoderma per kg seed",
        "notes": "Soak seeds for 12 hours and shade-dry before nursery sowing. Confirm with local agriculture officer.",
    },
    "wheat": {
        "treatment": "Tebuconazole 2% DS or Trichoderma bio-agent",
        "dose": "1 g Tebuconazole per kg seed",
        "notes": "Protects against loose smut and early root rot. Confirm with local agriculture office.",
    },
    "cotton": {
        "treatment": "Imidacloprid 70 WS (if untreated) + Trichoderma",
        "dose": "5 g per kg delinted seed",
        "notes": "Most certified Bt packets come pre-treated; check packet label before re-treating.",
    },
    "maize": {
        "treatment": "Metalaxyl 35% WS + Azospirillum",
        "dose": "2.5 g Metalaxyl per kg seed",
        "notes": "Helps prevent downy mildew. Confirm with local agriculture office.",
    },
    "chickpea": {
        "treatment": "Trichoderma viride + Rhizobium culture",
        "dose": "4 g Trichoderma + 25 g Rhizobium per kg seed",
        "notes": "Essential for wilt suppression and nodulation. Confirm with local agriculture office.",
    },
    "onion": {
        "treatment": "Thiram or Trichoderma viride",
        "dose": "2 g Thiram or 5 g Trichoderma per kg seed",
        "notes": "Helps prevent damping-off in nursery beds. Confirm with local agriculture office.",
    },
    "moong": {
        "treatment": "Rhizobium + PSB + Carbendazim",
        "dose": "2 g Carbendazim + 20 g Rhizobium per kg seed",
        "notes": "Shade-dry after treatment before sowing. Confirm with local agriculture office.",
    },
}

PESTICIDE_SAFETY_TABLE: List[Dict[str, Any]] = [
    {
        "keywords": ["blight", "leaf spot", "alternaria", "blast", "rust", "mildew", "fungal"],
        "category": "Fungal Disease",
        "vetted_chemical": "Mancozeb 75% WP or Azoxystrobin (per label)",
        "dose": "2.0 - 2.5 g/litre of water (approx. 400-500 g in 200 L/acre)",
        "estimated_cost_inr": 450,
        "waiting_period_days": 7,
        "safety_note": "Wear gloves, mask, and full-sleeve clothing. Spray during calm morning/evening hours. Observe a 7-day pre-harvest waiting period and verify label with your local agriculture office.",
    },
    {
        "keywords": ["aphid", "thrips", "whitefly", "hopper", "sucking", "borer", "caterpillar", "pest"],
        "category": "Insect / Pest",
        "vetted_chemical": "Neem Oil 1500 ppm (first line) or Imidacloprid 17.8% SL",
        "dose": "Neem Oil 3-5 ml/litre OR Imidacloprid 0.3-0.5 ml/litre of water",
        "estimated_cost_inr": 380,
        "waiting_period_days": 14,
        "safety_note": "Start with Neem-based IPM spray. Avoid spraying during peak bee pollination hours. Wear protective mask/gloves and wait at least 14 days before harvest if chemical insecticide is used.",
    },
    {
        "keywords": ["deficiency", "nitrogen", "potassium", "zinc", "iron", "chlorosis"],
        "category": "Nutrient Deficiency",
        "vetted_chemical": "Foliar NPK 19:19:19 or Chelated Micronutrient Mix",
        "dose": "5 g/litre NPK 19:19:19 or 1-2 g/litre chelated zinc/iron",
        "estimated_cost_inr": 320,
        "waiting_period_days": 3,
        "safety_note": "Test soil before heavy basal application. Spray micronutrients in cool evening hours to avoid leaf scorch.",
    },
]

DEFAULT_SCHEMES: List[Dict[str, Any]] = [
    {
        "id": "scheme-pmkisan",
        "name": "PM-KISAN Samman Nidhi",
        "description": "Direct income support for landholding farmer families across India.",
        "benefit_summary": "Rs. 6,000/year in 3 equal instalments of Rs. 2,000",
        "eligibility_rules": {"min_area_acre": 0.1},
        "documents_required": ["Aadhaar Card", "Land Record (7/12 or Khatauni)", "Bank Passbook"],
        "last_date": None,
        "scope": "National",
        "state": None,
        "official_link": "https://pmkisan.gov.in",
    },
    {
        "id": "scheme-pmfby",
        "name": "PM Fasal Bima Yojana (PMFBY)",
        "description": "Crop insurance against natural calamities, pests, and post-harvest losses.",
        "benefit_summary": "Subsidized premium: 2% Kharif, 1.5% Rabi, 5% commercial/horticultural",
        "eligibility_rules": {"seasons": ["Kharif", "Rabi"]},
        "documents_required": ["Aadhaar Card", "Land Record", "Sowing Certificate", "Bank Account"],
        "last_date": "2026-07-31",
        "scope": "National",
        "state": None,
        "official_link": "https://pmfby.gov.in",
    },
    {
        "id": "scheme-pmksy",
        "name": "PM Krishi Sinchayee Yojana (Micro-Irrigation)",
        "description": "Capital subsidy for installing drip and sprinkler irrigation systems.",
        "benefit_summary": "Up to 55% subsidy for small & marginal farmers",
        "eligibility_rules": {"irrigation": ["Drip", "Sprinkler"]},
        "documents_required": ["Aadhaar Card", "7/12 Extract", "Approved Vendor Quote", "Bank Passbook"],
        "last_date": None,
        "scope": "National",
        "state": None,
        "official_link": "https://pmksy.gov.in",
    },
    {
        "id": "scheme-kcc",
        "name": "Kisan Credit Card (KCC)",
        "description": "Low-interest working capital crop loan for seeds, fertilizers, and farm operations.",
        "benefit_summary": "4% effective interest rate on timely repayment up to Rs. 3 lakh",
        "eligibility_rules": {},
        "documents_required": ["Aadhaar Card", "PAN Card", "Land Ownership Proof", "Passport Photo"],
        "last_date": None,
        "scope": "National",
        "state": None,
        "official_link": "https://www.myscheme.gov.in",
    },
]


def match_crop_key(crop_name: str) -> Optional[str]:
    lower = (crop_name or "").strip().lower()
    for key in CROP_COSTS_PER_ACRE:
        if key in lower or lower in key:
            return key
    return None


def match_pesticide_safety(disease_name: str, deficiency: Optional[str] = None) -> Dict[str, Any]:
    text = f"{disease_name or ''} {deficiency or ''}".lower()
    if "healthy" in text:
        return {
            "category": "Healthy",
            "vetted_chemical": "No pesticide needed",
            "dose": "None",
            "estimated_cost_inr": 0,
            "waiting_period_days": 0,
            "safety_note": "Crop appears healthy. Continue routine field scouting twice a week.",
        }
    for entry in PESTICIDE_SAFETY_TABLE:
        if any(kw in text for kw in entry["keywords"]):
            return entry
    return {
        "category": "General Plant Protection",
        "vetted_chemical": "Consult local agronomist / KVK before applying chemical sprays",
        "dose": "Follow local agriculture extension prescription",
        "estimated_cost_inr": 400,
        "waiting_period_days": 7,
        "safety_note": "Use protective gear (gloves and mask) for any spray and confirm dosage with your local agriculture office.",
    }
