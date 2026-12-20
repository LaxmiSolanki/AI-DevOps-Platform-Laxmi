"""Serialize local reports without overwriting existing evidence."""
import json
from pathlib import Path
from datetime import datetime, timezone


def build_report(analysis, application):
    return {'schema_version': 1, 'generated_at': datetime.now(timezone.utc).isoformat(), 'application': application, **analysis}


def render_report(report):
    return json.dumps(report, indent=2, ensure_ascii=True, allow_nan=False)


def save_report(report, path):
    path = Path(path)
    with path.open('x', encoding='utf-8') as f:
        f.write(render_report(report) + '\n')
