from ai_engine.models import CollectionResult
from ai_engine.analyzer import analyze
from ai_engine.llm_provider import ProviderError
from ai_engine.sanitizer import sanitize
from ai_engine.detector import detect


def scenario():
    return [CollectionResult('prometheus', True, {'application_up':[{'value':[0,'1']}]}), CollectionResult('loki',True,{'records':[{'status':500,'endpoint':'SECRET_SENTINEL'}]}), CollectionResult('kubernetes',True,{'desired_replicas':2,'available_replicas':1,'pods':[]})]


def test_detection():
    codes = {f.code for f in detect(scenario())}
    assert {'REPLICA_MISMATCH','HTTP_5XX','MISSING_METRIC'} <= codes


def test_sanitization():
    assert 'SECRET_SENTINEL' not in str(sanitize(scenario(),detect(scenario())))


def test_offline():
    assert analyze(scenario())['mode'] == 'rule_based'


def test_fallback():
    class Broken:
        def analyze(self, prompt): raise ProviderError('test failure')
    assert analyze(scenario(), True, Broken())['mode'] == 'rule_based_fallback'


def test_ai():
    class Mock:
        def analyze(self, prompt): return {'summary':'test','possible_root_causes':[],'recommendations':[]}
    assert analyze(scenario(), True, Mock())['mode'] == 'gemini'
