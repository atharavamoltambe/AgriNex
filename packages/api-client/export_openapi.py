import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BACKEND = ROOT / "backend"
sys.path.insert(0, str(BACKEND))

os.environ.setdefault("ENVIRONMENT", "development")

from app.main import app  # noqa: E402

out_path = ROOT / "packages" / "api-client" / "openapi.json"
out_path.parent.mkdir(parents=True, exist_ok=True)
out_path.write_text(json.dumps(app.openapi(), indent=2), encoding="utf-8")
print(f"Exported OpenAPI schema to {out_path}")
