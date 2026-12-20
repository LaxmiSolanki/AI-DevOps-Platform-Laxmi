"""Construct an allowlisted cloud payload, never send raw logs or identifiers."""
import math
from .detector import values


def sanitize(results, findings):
    sources = {r.source: r for r in results}
    p = sources['prometheus'].data if 'prometheus' in sources else {}
    k = sources['kubernetes'].data if 'kubernetes' in sources else {}
    l = sources['loki'].data if 'loki' in sources else {}
    return {
        'collection_success': {name: bool(name in sources and sources[name].success) for name in ('prometheus','loki','kubernetes')},
        'metrics': {name: values(p.get(name))[:100] for name in ('application_up','request_rate','http_5xx_rate','latency_p95_seconds','cpu_cores','memory_bytes')},
        'replicas': {name: k[name] for name in ('desired_replicas','available_replicas','ready_replicas') if type(k.get(name)) is int},
        'log_count': len(l.get('records', [])),
        'findings': [{'code': f.code, 'severity': f.severity, 'evidence': {key: value for key, value in f.evidence.items() if type(value) in (int, float) and math.isfinite(value)}} for f in findings][:100],
    }
