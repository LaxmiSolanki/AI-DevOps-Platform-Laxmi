"""Collect recent structured application logs without retaining raw messages."""
import json
import time
from urllib.parse import urlencode
from .base import CollectionError, KubectlClient
from ..models import CollectionResult


class LokiCollector:
    def __init__(self, config):
        self.config = config
        self.client = KubectlClient(config)

    def collect(self):
        c = self.config
        end = time.time_ns()
        query = {'query': '{service="ai-devops-platform"} |= "http_request"',
                 'start': str(end - c.lookback_minutes * 60 * 10**9), 'end': str(end),
                 'limit': str(c.log_limit), 'direction': 'backward'}
        path = (f'/api/v1/namespaces/{c.monitoring_namespace}/services/'
                f'http:{c.loki_service}:{c.loki_port}/proxy/loki/api/v1/query_range?')
        try:
            response = self.client.get_json(path + urlencode(query))
            if response.get('status') != 'success' or response.get('data', {}).get('resultType') != 'streams':
                raise CollectionError('Unexpected Loki response.')
            records, skipped = [], 0
            for stream in response['data']['result']:
                for timestamp, line in stream['values']:
                    try:
                        record = json.loads(line)
                        if not isinstance(record, dict) or record.get('event') != 'http_request':
                            skipped += 1
                            continue
                        records.append({k: record[k] for k in ('timestamp','level','service','environment','event','method','endpoint','status','duration_ms') if k in record})
                    except (ValueError, TypeError):
                        skipped += 1
            return CollectionResult('loki', True, {'records': records[:c.log_limit], 'skipped': skipped, 'lookback_minutes': c.lookback_minutes})
        except (CollectionError, KeyError, TypeError, ValueError) as exc:
            return CollectionResult('loki', False, error=str(exc))
