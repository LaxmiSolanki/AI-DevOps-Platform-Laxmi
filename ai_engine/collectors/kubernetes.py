"""Collect application deployment and owned pod status without secrets."""
from .base import CollectionError, KubectlClient
from ..models import CollectionResult


class KubernetesCollector:
    def __init__(self, config):
        self.config = config
        self.client = KubectlClient(config)

    def collect(self):
        c = self.config
        root = f'/apis/apps/v1/namespaces/{c.app_namespace}'
        try:
            deployment = self.client.get_json(f'{root}/deployments/{c.deployment}')
            uid = deployment['metadata']['uid']
            sets = self.client.get_json(f'{root}/replicasets')['items']
            owned = {r['metadata']['uid'] for r in sets if any(o.get('uid') == uid and o.get('controller') for o in r['metadata'].get('ownerReferences', []))}
            pods = self.client.get_json(f'/api/v1/namespaces/{c.app_namespace}/pods')['items']
            summaries = []
            for pod in pods:
                if not any(o.get('uid') in owned and o.get('controller') for o in pod['metadata'].get('ownerReferences', [])):
                    continue
                status = pod.get('status', {})
                containers = []
                for item in status.get('containerStatuses', []):
                    state = item.get('state', {})
                    containers.append({'name': item['name'], 'ready': item.get('ready', False), 'restarts': item.get('restartCount', 0), 'state': next(iter(state), 'unknown'), 'reason': state.get('waiting', state.get('terminated', {})).get('reason'), 'last_termination_reason': item.get('lastState', {}).get('terminated', {}).get('reason')})
                summaries.append({'name': pod['metadata']['name'], 'phase': status.get('phase'), 'reason': status.get('reason'), 'terminating': bool(pod['metadata'].get('deletionTimestamp')), 'containers': containers})
            status = deployment.get('status', {})
            return CollectionResult('kubernetes', True, {'deployment': c.deployment, 'desired_replicas': deployment['spec'].get('replicas', 1), 'available_replicas': status.get('availableReplicas', 0), 'ready_replicas': status.get('readyReplicas', 0), 'pods': summaries})
        except (CollectionError, KeyError, TypeError, ValueError) as exc:
            return CollectionResult('kubernetes', False, error=str(exc))
