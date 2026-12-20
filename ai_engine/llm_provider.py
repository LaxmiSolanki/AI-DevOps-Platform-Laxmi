import json
import os
import re
from urllib.request import Request, urlopen
from urllib.error import HTTPError, URLError


class ProviderError(RuntimeError):
    pass


class GeminiProvider:
    def __init__(self):
        self.model = os.getenv('GEMINI_MODEL', 'gemini-3.1-flash-lite')

    def analyze(self, prompt):
        key = os.getenv('GEMINI_API_KEY')
        if not key: raise ProviderError('API key unavailable')
        if not re.fullmatch(r'gemini-[a-zA-Z0-9.\-]+', self.model):
            raise ProviderError('Invalid model name')
        payload = {'contents': [{'parts': [{'text': prompt}]}], 'generationConfig': {'temperature': 0.2, 'maxOutputTokens': 2048, 'responseMimeType': 'application/json'}}
        request = Request(f'https://generativelanguage.googleapis.com/v1beta/models/{self.model}:generateContent', data=json.dumps(payload).encode(), headers={'x-goog-api-key': key, 'Content-Type': 'application/json'}, method='POST')
        try:
            with urlopen(request, timeout=60) as response:
                raw = json.load(response)
            candidate = raw['candidates'][0]
            if candidate.get('finishReason') != 'STOP': raise ValueError('Incomplete response')
            answer = json.loads(''.join(p.get('text','') for p in candidate['content']['parts'] if not p.get('thought')))
            if not isinstance(answer, dict) or not isinstance(answer.get('summary'), str): raise ValueError('Invalid summary')
            for field in ('possible_root_causes','recommendations'):
                if not isinstance(answer.get(field), list) or not all(isinstance(x,str) for x in answer[field]): raise ValueError('Invalid list')
            return {field: answer[field] for field in ('summary','possible_root_causes','recommendations')}
        except HTTPError as exc:
            raise ProviderError(f'Gemini HTTP {exc.code}') from None
        except (URLError, OSError, ValueError, KeyError, IndexError, TypeError):
            raise ProviderError('Gemini request or response failed') from None
