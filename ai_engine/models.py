"""Common data models for DevOps analysis."""

from dataclasses import dataclass, field
from datetime import datetime, timezone
from typing import Any


def utc_timestamp():
    return datetime.now(timezone.utc).isoformat()


@dataclass
class CollectionResult:
    source: str
    success: bool
    data: dict[str, Any] = field(default_factory=dict)
    error: str | None = None
    collected_at: str = field(default_factory=utc_timestamp)


@dataclass
class Finding:
    code: str
    severity: str
    title: str
    description: str
    evidence: dict[str, Any] = field(default_factory=dict)
    possible_causes: list[str] = field(default_factory=list)
    recommendations: list[str] = field(default_factory=list)