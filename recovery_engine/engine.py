import json
import subprocess
import time
import tempfile
from pathlib import Path
from datetime import datetime, timezone
from uuid import uuid4
from ai_engine.config import AnalysisConfig
from ai_engine.analyzer import analyze_live
from ai_engine.collectors.kubernetes import KubernetesCollector

ROOT = '/apis/apps/v1/namespaces/ai-devops/deployments/ai-devops-platform'
APP = '/api/v1/namespaces/ai-devops/services/http:ai-devops-platform-service:5000/proxy'
PROM = '/api/v1/namespaces/monitoring/services/http:prometheus:9090/proxy'
ALERTS = {'outage':'ApplicationUnavailable', 'image':'ApplicationReplicaMismatch'}

def utc():
    return datetime.now(timezone.utc).isoformat()

def write(path, data):
    path = Path(path)
    tmp = path.with_suffix('.tmp')
    tmp.write_text(json.dumps(data, indent=2), encoding='utf-8')
    tmp.replace(path)

def classify(k, health):
    findings = []
    if k['available_replicas'] == 0 and not health:
        findings.append('APPLICATION_UNAVAILABLE')
    if k['available_replicas'] < k['desired_replicas']:
        findings.append('REPLICA_MISMATCH')
    for p in k['pods']:
        if p['terminating']: continue
        if p['phase'] != 'Running': findings.append('POD_NOT_RUNNING')
        for c in p['containers']:
            if c['reason'] in ('ErrImageNeverPull','ImagePullBackOff','ErrImagePull','CrashLoopBackOff','CreateContainerConfigError'):
                findings.append('CONTAINER_FAILURE')
    return sorted(set(findings))

class Engine:
    def __init__(self, directory=Path('recovery_engine/evidence'), emit=print):
        self.config = AnalysisConfig()
        self.directory = Path(directory)
        self.directory.mkdir(parents=True, exist_ok=True)
        self.journal = self.directory / 'active.json'
        self.emit = emit

    def cmd(self, *args, timeout=35):
        r = subprocess.run(['kubectl','--context','docker-desktop','--request-timeout=25s',*args], capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=timeout)
        if r.returncode: raise RuntimeError('kubectl failed: ' + args[0] + ' (exit '+str(r.returncode)+')')
        return r.stdout

    def raw(self, path): return self.cmd('get','--raw',path)
    def deployment(self): return json.loads(self.raw(ROOT))
    def rules(self):
        r = json.loads(self.raw(PROM+'/api/v1/rules'))
        if r['status'] != 'success': raise RuntimeError('Prometheus unavailable')
        return {x['name']: {'state':x['state'],'health':x['health']} for g in r['data']['groups'] for x in g['rules'] if x['type']=='alerting'}

    def snapshot(self, ai=False, analysis=False):
        k = KubernetesCollector(self.config).collect()
        if not k.success: raise RuntimeError('Kubernetes collector failed')
        try: healthy = json.loads(self.raw(APP+'/health')).get('status')=='healthy'
        except RuntimeError: healthy = False
        s = {'timestamp':utc(),'kubernetes':k.data,'service_healthy':healthy,'rules':self.rules(),'findings':classify(k.data,healthy)}
        if analysis: s['m7'] = analyze_live(self.config, use_ai=ai)
        return s

    def wait(self, predicate, seconds=240):
        deadline=time.monotonic()+seconds
        while True:
            s=self.snapshot()
            if predicate(s): return s
            if time.monotonic()>=deadline: raise RuntimeError('Observation timeout')
            time.sleep(5)

    def baseline(self):
        d=self.deployment(); s=self.snapshot(analysis=True)
        n=d['spec']['replicas']; k=s['kubernetes']
        if n not in (1,2) or k['available_replicas']!=n or k['ready_replicas']!=n or not s['service_healthy'] or s['findings'] or d['status'].get('observedGeneration')!=d['metadata']['generation']:
            raise RuntimeError('Unhealthy or unsupported baseline')
        if any(s['rules'].get(a)!={'state':'inactive','health':'ok'} for a in (*ALERTS.values(),'ApplicationHttpErrors')): raise RuntimeError('Alert baseline not clear')
        if any(f['code']=='COLLECTION_FAILURE' for f in s['m7']['findings']): raise RuntimeError('M7 collection incomplete')
        c=d['spec']['template']['spec']['containers']
        if len(c)!=1 or c[0]['name']!='application' or c[0]['imagePullPolicy']!='Never': raise RuntimeError('Unexpected workload contract')
        if d['spec']['strategy'].get('rollingUpdate',{}).get('maxUnavailable')!=0: raise RuntimeError('Unexpected rollout strategy')
        return d,s

    def patch(self, d, field, old, new):
        path={'replicas':'/spec/replicas','image':'/spec/template/spec/containers/0/image'}[field]
        ops=[{'op':'test','path':'/metadata/uid','value':d['metadata']['uid']},{'op':'test','path':path,'value':old},{'op':'replace','path':path,'value':new}]
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder)/'patch.json'
            path.write_text(json.dumps(ops),encoding='utf-8')
            self.cmd('-n','ai-devops','patch','deployment','ai-devops-platform','--type=json','--patch-file',str(path))

    @staticmethod
    def value(d, field):
        return d['spec']['replicas'] if field=='replicas' else d['spec']['template']['spec']['containers'][0]['image']

    def recover(self):
        j=json.loads(self.journal.read_text(encoding='utf-8'))
        d=self.deployment()
        if j['field'] not in ('replicas','image') or d['metadata']['uid']!=j['uid']: raise RuntimeError('Recovery identity mismatch')
        current=self.value(d,j['field'])
        if current==j['injected']: self.patch(d,j['field'],current,j['original'])
        elif current!=j['original']: raise RuntimeError('Unexpected concurrent change; manual review required')
        self.cmd('-n','ai-devops','rollout','status','deployment/ai-devops-platform','--timeout=240s',timeout=260)
        s=self.wait(lambda x: x['service_healthy'] and x['kubernetes']['available_replicas']==j['replicas'] and x['kubernetes']['ready_replicas']==j['replicas'] and not x['findings'] and x['rules'].get(j['alert'])=={'state':'inactive','health':'ok'}, 300)
        s['m7']=analyze_live(self.config)
        write(Path(j['run'])/'after.json',s)
        self.journal.unlink()
        self.emit('Recovery verified')
        return s

    def run(self, scenario, ai=False):
        if scenario not in ALERTS: raise ValueError('Unknown scenario')
        if self.journal.exists(): raise RuntimeError('Active journal exists; recover first')
        d,b=self.baseline(); run=self.directory / (datetime.now().strftime('%Y%m%d-%H%M%S')+'-'+uuid4().hex[:8]); run.mkdir()
        write(run/'before.json',b)
        field='replicas' if scenario=='outage' else 'image'
        original=self.value(d,field); injected=0 if scenario=='outage' else 'ai-devops-platform:m8-missing-'+uuid4().hex
        if scenario=='image':
            r=subprocess.run(['docker','--context','desktop-linux','image','ls','--format','{{.Repository}}:{{.Tag}}'],capture_output=True,text=True,timeout=30)
            if r.returncode or injected in r.stdout.splitlines(): raise RuntimeError('Cannot confirm missing local image')
        j={'uid':d['metadata']['uid'],'field':field,'original':original,'injected':injected,'replicas':d['spec']['replicas'],'alert':ALERTS[scenario],'run':str(run.resolve())}
        # Exclusive creation prevents two local runs from claiming the same journal.
        with self.journal.open('x',encoding='utf-8') as f: json.dump(j,f)
        passed=False
        try:
            self.emit('Injecting '+scenario)
            self.patch(d,field,original,injected)
            # A failed rolling update preserves old ready replicas; desired vs available may stay equal.
            if scenario=='image':
                s=self.wait(lambda x:'CONTAINER_FAILURE' in x['findings'],180)
            else:
                s=self.wait(lambda x:'APPLICATION_UNAVAILABLE' in x['findings'] and x['rules'].get(j['alert'])=={'state':'firing','health':'ok'},240)
            write(run/'during.json',s)
            s['m7']=analyze_live(self.config,use_ai=ai)
            write(run/'during.json',s)
            passed=True
        finally:
            self.emit('Restoring baseline')
            self.recover()
            write(run/'result.json',{'scenario':scenario,'failure_observed':passed,'recovery_verified':True,'timestamp':utc()})
        return run
