from dataclasses import asdict
from .detector import detect
from .sanitizer import sanitize
from .prompts import build_prompt
from .llm_provider import GeminiProvider, ProviderError
from .collectors.prometheus import PrometheusCollector
from .collectors.loki import LokiCollector
from .collectors.kubernetes import KubernetesCollector


def analyze(results, use_ai=False, provider=None):
    findings = detect(results)
    health = 'unhealthy' if any(f.severity == 'critical' for f in findings) else 'degraded_or_incomplete' if findings else 'healthy_observed'
    report = {'health_status': health, 'mode': 'rule_based', 'findings': [asdict(f) for f in findings], 'ai_analysis': None, 'provider_error': None, 'recommendations': sorted({a for f in findings for a in f.recommendations})}
    if use_ai:
        provider = provider or GeminiProvider()
        try:
            report['ai_analysis'] = provider.analyze(build_prompt(sanitize(results, findings)))
            report['mode'] = 'gemini'
        except ProviderError as exc:
            report['mode'] = 'rule_based_fallback'
            report['provider_error'] = str(exc)
    return report


def analyze_live(config, use_ai=False):
    results = [cls(config).collect() for cls in (PrometheusCollector,LokiCollector,KubernetesCollector)]
    return analyze(results, use_ai)
