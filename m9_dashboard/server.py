"""Loopback-only dashboard; no extra dependencies. Single trusted operator."""
import json
import threading
import secrets
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from uuid import uuid4
from urllib.parse import urlsplit
from .engine import STATE, ROOT, K, deploy, execute, validate_url, utc
from ai_engine.config import AnalysisConfig
from ai_engine.analyzer import analyze_live
from ai_engine.collectors.prometheus import PrometheusCollector
from ai_engine.collectors.loki import LokiCollector
from recovery_engine.engine import Engine

LOCK=threading.Lock()
TOKEN=secrets.token_urlsafe(32)
PORT=8090

def read(path, default=None):
    try: return json.loads(path.read_text(encoding='utf-8'))
    except (OSError, ValueError): return default

def save(path, value):
    tmp=path.with_suffix('.tmp'); tmp.write_text(json.dumps(value,indent=2),encoding='utf-8'); tmp.replace(path)

def worker(job, kind, url, ai):
    def emit(line):
        with (job/'execution.log').open('a',encoding='utf-8') as f: f.write(utc()+' '+str(line).replace('\r',' ')[:2000]+'\n')
    status={'id':job.name,'kind':kind,'url':url,'status':'running','started':utc()}
    try:
        save(job/'status.json',status)
        if kind=='deploy': deploy(job,url,ai,emit)
        elif kind=='observe':
            c=AnalysisConfig(); p=PrometheusCollector(c).collect(); l=LokiCollector(c).collect()
            data={'prometheus':{'success':p.success,'data':p.data,'error':p.error},'loki':{'success':l.success,'data':l.data,'error':l.error},'reference':analyze_live(c,use_ai=ai)}
            for label,args in [('kubernetes',['-n','ai-devops','get','deploy,pods,svc','-o','wide']),('monitoring',['-n','monitoring','get','deploy','-o','wide']),('health',['get','--raw=/api/v1/namespaces/ai-devops/services/http:ai-devops-platform-service:5000/proxy/health'])]:
                try: data[label]=execute(K+args,emit,timeout=35)
                except Exception as e: data[label]={'error':str(e)}
            save(job/'observability.json',data); emit('Reference application observation saved (inspect collection status).')
        elif kind=='inspect':
            target=url
            for args in (['-n',target,'get','deploy,pods,svc','-o','wide'],['-n',target,'get','events','--sort-by=.lastTimestamp'],['-n',target,'logs','deployment/'+target,'--tail=50'],['get','--raw',f'/api/v1/namespaces/{target}/services/http:{target}:8080/proxy/']):
                try: execute(K+args,emit,timeout=35)
                except Exception as e: emit('Inspection error: '+str(e))
        else:
            e=Engine(emit=emit)
            if kind=='recover': e.recover()
            else:
                result=e.run(kind,ai); emit('Incident evidence: '+str(result)); save(job/'incident.json',{'path':str(result),'result':read(result/'result.json'),'during':read(result/'during.json'),'after':read(result/'after.json')})
        status['status']='completed'
    except Exception as e:
        status['status']='failed'; emit(type(e).__name__+': '+str(e))
    finally:
        status['finished']=utc()
        try: save(job/'status.json',status)
        finally: LOCK.release()

class Handler(BaseHTTPRequestHandler):
    def send_data(self, value, code=200, mime='application/json'):
        body=json.dumps(value).encode() if mime=='application/json' else value.encode()
        self.send_response(code); self.send_header('Content-Type',mime+'; charset=utf-8'); self.send_header('Content-Length',str(len(body))); self.send_header('Cache-Control','no-store'); self.send_header('X-Content-Type-Options','nosniff'); self.send_header('Content-Security-Policy',"default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; frame-ancestors 'none'"); self.end_headers(); self.wfile.write(body)
    def allowed(self): return self.headers.get('Host')==f'127.0.0.1:{PORT}'
    def do_GET(self):
        if not self.allowed(): return self.send_data({'error':'Invalid host'},403)
        path=urlsplit(self.path).path
        if path=='/favicon.ico':
            self.send_response(204); self.send_header('Content-Length','0'); self.end_headers(); return
        if path=='/': return self.send_data(Path(__file__).with_name('index.html').read_text(encoding='utf-8').replace('__CSRF__',TOKEN),mime='text/html')
        if path=='/api/history':
            rows=[read(p/'status.json') for p in STATE.glob('m9-*')]; return self.send_data(sorted([r for r in rows if r],key=lambda r:r['started'],reverse=True))
        if path.startswith('/api/job/'):
            import re
            name=path.removeprefix('/api/job/')
            if re.fullmatch(r'm9-[a-f0-9]{12}',name):
                p=STATE/name; status=read(p/'status.json')
                if status:
                    log=p/'execution.log'; text=''
                    if log.exists():
                        with log.open('rb') as f: f.seek(max(0,log.stat().st_size-100000)); text=f.read().decode('utf-8','replace')
                    files={n:(p/n).read_text(encoding='utf-8')[:100000] for n in ('analysis.json','Jenkinsfile','manifest.json','observability.json','incident.json') if (p/n).exists()}
                    if (p/'build/Dockerfile').exists(): files['Dockerfile']=(p/'build/Dockerfile').read_text(encoding='utf-8')
                    return self.send_data({'status':status,'log':text,'files':files})
        return self.send_data({'error':'Not found'},404)
    def do_POST(self):
        if not self.allowed() or self.headers.get('Origin')!=f'http://127.0.0.1:{PORT}' or self.headers.get('X-M9-Token')!=TOKEN: return self.send_data({'error':'Forbidden'},403)
        if self.path!='/api/start': return self.send_data({'error':'Not found'},404)
        try:
            size=int(self.headers.get('Content-Length','0'))
            if not 0<size<=8192: raise ValueError('Invalid request size')
            d=json.loads(self.rfile.read(size)); kind=d['kind']; url=d.get('url',''); ai=d.get('ai') is True
            if kind not in ('deploy','observe','inspect','outage','image','recover'): raise ValueError('Unknown action')
            if kind=='deploy':
                if d.get('approved') is not True: raise ValueError('Trusted source approval required')
                if url!='demo:static': validate_url(url)
            if kind=='inspect':
                import re
                if not re.fullmatch(r'm9-[a-f0-9]{12}',url) or read(STATE/url/'status.json',{}).get('kind')!='deploy': raise ValueError('Select an existing deployment job')
            if kind in ('outage','image','recover') and d.get('approved') is not True: raise ValueError('Explicit lab approval required')
            if kind!='recover' and (ROOT/'recovery_engine/evidence/active.json').exists() and kind in ('deploy','outage','image'): raise ValueError('M8 journal exists: recover first')
        except (ValueError,KeyError,TypeError) as e: return self.send_data({'error':str(e)},400)
        if not LOCK.acquire(blocking=False): return self.send_data({'error':'Another operation is running'},409)
        try:
            job=STATE/('m9-'+uuid4().hex[:12]); job.mkdir(parents=True)
            save(job/'status.json',{'id':job.name,'kind':kind,'url':url,'status':'queued','started':utc()})
            threading.Thread(target=worker,args=(job,kind,url,ai),daemon=False).start()
        except Exception:
            LOCK.release(); return self.send_data({'error':'Cannot start job'},500)
        return self.send_data({'id':job.name},202)

def main():
    STATE.mkdir(parents=True,exist_ok=True)
    # Mark interrupted dashboard jobs, without deleting any resources or M8 journal.
    for p in STATE.glob('m9-*/status.json'):
        r=read(p,{})
        if r.get('status') in ('running','queued'): r['status']='interrupted'; save(p,r)
    print(f'M9 dashboard: http://127.0.0.1:{PORT}',flush=True)
    ThreadingHTTPServer(('127.0.0.1',PORT),Handler).serve_forever()

if __name__=='__main__': main()
