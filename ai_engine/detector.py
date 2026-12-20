"""Deterministic evidence-based detection; no cluster mutations."""
import math
from .models import Finding


def values(vector):
    result = []
    for item in vector or []:
        try:
            n = float(item['value'][1])
            if math.isfinite(n):
                result.append(n)
        except (KeyError, IndexError, TypeError, ValueError):
            continue
    return result


def detect(results, latency_threshold=1.0):
    findings = []
    def add(code, severity, title, evidence, advice):
        findings.append(Finding(code, severity, title, title, evidence,
                                [], [advice]))
    sources = {r.source: r for r in results}
    for name in ('prometheus', 'loki', 'kubernetes'):
        if name not in sources or not sources[name].success:
            add('COLLECTION_FAILURE', 'warning', 'Monitoring collection incomplete',
                {'source': name}, 'Inspect monitoring connectivity.')
    p = sources['prometheus'].data if 'prometheus' in sources else {}
    k = sources['kubernetes'].data if 'kubernetes' in sources else {}
    l = sources['loki'].data if 'loki' in sources else {}
    up = values(p.get('application_up'))
    if up and not any(v == 1 for v in up):
        add('APPLICATION_UNAVAILABLE', 'critical', 'All observed targets down', {'targets': len(up)}, 'Inspect deployment and service endpoints.')
    elif up and any(v != 1 for v in up):
        add('TARGET_DOWN', 'warning', 'Some targets down', {'targets': len(up), 'healthy': up.count(1)}, 'Inspect affected pods.')
    for name in ('application_up', 'cpu_cores', 'memory_bytes', 'latency_p95_seconds'):
        if not values(p.get(name)):
            add('MISSING_METRIC', 'warning', 'Metric unavailable', {'metric': name}, 'Check scrape targets and recent traffic.')
    desired, available = k.get('desired_replicas'), k.get('available_replicas')
    if isinstance(desired, int) and isinstance(available, int) and available < desired:
        add('REPLICA_MISMATCH', 'critical' if available == 0 else 'warning', 'Available replicas below desired', {'desired': desired, 'available': available}, 'Inspect deployment conditions and pod events.')
    for pod in k.get('pods', []):
        if pod.get('terminating'): continue
        if pod.get('phase') != 'Running':
            add('POD_NOT_RUNNING', 'warning', 'Pod not running', {}, 'Inspect pod events.')
        for c in pod.get('containers', []):
            reason = c.get('reason')
            if reason in ('CrashLoopBackOff', 'ImagePullBackOff', 'ErrImagePull', 'CreateContainerConfigError', 'OOMKilled'):
                add('CONTAINER_FAILURE', 'critical', 'Container failure observed', {'reason': reason}, 'Inspect container logs and pod events.')
            if c.get('last_termination_reason') == 'OOMKilled':
                add('OOM_HISTORY', 'warning', 'Previous OOM termination', {}, 'Review memory limits and usage.')
            if not c.get('ready'):
                add('CONTAINER_NOT_READY', 'warning', 'Container not ready', {}, 'Inspect readiness and startup probes.')
            if c.get('restarts', 0) > 0:
                add('RESTART_HISTORY', 'warning', 'Container restart history', {'count': c['restarts']}, 'Inspect previous logs; establish whether restarts are recent.')
    errors = sum(values(p.get('http_5xx_rate')))
    log_errors = sum(str(r.get('status', '')).isdigit() and 500 <= int(r['status']) <= 599 for r in l.get('records', []))
    if errors > 0 or log_errors:
        add('HTTP_5XX', 'warning', 'HTTP server errors observed', {'rate': errors, 'log_count': log_errors}, 'Inspect application error logs.')
    latency = values(p.get('latency_p95_seconds'))
    if latency and max(latency) > latency_threshold:
        add('HIGH_LATENCY', 'warning', 'P95 latency exceeds threshold', {'seconds': max(latency), 'threshold': latency_threshold}, 'Inspect application performance.')
    for alert in p.get('alerts', []):
        if alert.get('state') in ('pending', 'firing'):
            add('PROMETHEUS_ALERT', 'warning', 'Active monitoring alert', {}, 'Review Prometheus alert rules.')
    return findings
