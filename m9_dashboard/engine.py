import ast
import json
import os
import re
import shutil
import subprocess
import tempfile
import time
from pathlib import Path
from uuid import uuid4
from datetime import datetime, timezone
from ai_engine.llm_provider import GeminiProvider, ProviderError

ROOT = Path(__file__).resolve().parents[1]
STATE = ROOT / 'm9_dashboard' / 'runtime'
K = ['kubectl', '--context', 'docker-desktop', '--request-timeout=25s']
D = ['docker', '--context', 'desktop-linux']

def utc(): return datetime.now(timezone.utc).isoformat()

def validate_url(url):
    if not isinstance(url, str) or not re.fullmatch(r'https://github\.com/[A-Za-z0-9][A-Za-z0-9-]{0,38}/[A-Za-z0-9_.-]{1,100}', url):
        raise ValueError('Use a public HTTPS GitHub owner/repository URL without query or credentials.')
    if url.rsplit('/',1)[1] in ('.','..','.git'): raise ValueError('Invalid repository')
    return url

def execute(args, emit, cwd=None, timeout=300, env=None):
    # No shell, no inherited Gemini credentials for external tools.
    safe = dict(os.environ if env is None else env)
    for key in list(safe):
        if any(x in key.upper() for x in ('GEMINI','API_KEY','TOKEN','PASSWORD','SECRET')): safe.pop(key,None)
    emit('Running: ' + ' '.join(str(x) for x in args[:8]))
    # Disk-backed capture prevents subprocess pipe deadlocks; poll to stream lines.
    with tempfile.TemporaryFile() as f:
        p = subprocess.Popen(args, cwd=cwd, stdout=f, stderr=subprocess.STDOUT, env=safe)
        deadline = time.monotonic()+timeout
        pos=0; chunks=[]; pending=b''
        try:
            while True:
                f.seek(pos); data=f.read(65536); pos+=len(data)
                if data:
                    chunks.append(data)
                    if pos>4_000_000: raise RuntimeError('Command output exceeded limit')
                    lines=(pending+data).split(b'\n'); pending=lines.pop()
                    for line in lines: emit(line.decode('utf-8','replace')[:2000])
                if p.poll() is not None and not data: break
                if time.monotonic()>deadline: raise RuntimeError('Command timed out')
                time.sleep(.15)
            if pending: emit(pending.decode('utf-8','replace')[:2000])
            if p.returncode: raise RuntimeError(f'{args[0]} failed (exit {p.returncode})')
            return b''.join(chunks).decode('utf-8','replace')
        finally:
            if p.poll() is None: p.kill(); p.wait()

def inspect_source(src):
    # Reject symlinks, submodules, hidden content from build context; only curated source copied below.
    for p in src.rglob('*'):
        if '.git' in p.relative_to(src).parts: continue
        if p.is_symlink(): raise ValueError('Symlinks are unsupported')
    req=src/'requirements.txt'
    if req.is_file():
        lines=[x.strip() for x in req.read_text(encoding='utf-8').splitlines() if x.strip() and not x.strip().startswith('#')]
        if not lines or any(not re.fullmatch(r'[A-Za-z0-9_-]+(?:==[0-9][A-Za-z0-9.]*|>=\d[\d.]*)?',x) for x in lines): raise ValueError('Only simple package requirements supported; no URLs, flags or includes')
        if not any(re.match(r'flask(?:[=>]|$)',x,re.I) for x in lines): raise ValueError('Only Flask or static HTML supported')
        for name in ('app.py','main.py','app/main.py'):
            p=src/name
            if p.is_file():
                tree=ast.parse(p.read_text(encoding='utf-8'))
                if any(isinstance(n,ast.Assign) and any(isinstance(t,ast.Name) and t.id=='app' for t in n.targets) for n in tree.body):
                    return {'kind':'flask','module':name[:-3].replace('/','.'),'port':8080,'health':'/','requirements':lines}
        raise ValueError('Flask requires app.py, main.py or app/main.py exporting app')
    if (src/'index.html').is_file(): return {'kind':'static','port':8080,'health':'/'}
    raise ValueError('Unsupported application: use root index.html or simple Flask with requirements.txt')

def generate(plan, name):
    if not re.fullmatch(r'm9-[a-f0-9]{12}',name): raise ValueError('Invalid job name')
    if plan['kind']=='flask':
        if plan['module'] not in ('app','main','app.main'): raise ValueError('Invalid module')
        docker='FROM python:3.13-slim\nWORKDIR /app\nCOPY requirements.txt .\nRUN pip install --no-cache-dir -r requirements.txt\nCOPY . .\nUSER 65534:65534\nEXPOSE 8080\nCMD ["python", "-m", "flask", "--app", "'+plan['module']+':app", "run", "--host=0.0.0.0", "--port=8080"]\n'
    elif plan['kind']=='static':
        docker='FROM python:3.13-slim\nWORKDIR /site\nCOPY . .\nUSER 65534:65534\nEXPOSE 8080\nCMD ["python", "-m", "http.server", "8080", "--bind", "0.0.0.0"]\n'
    else: raise ValueError('Unsupported plan')
    image=name+':local'; labels={'app':name}
    meta={'name':name,'namespace':name,'labels':labels}
    probe={'httpGet':{'path':'/','port':8080},'periodSeconds':5,'timeoutSeconds':3}
    container={'name':'application','image':image,'imagePullPolicy':'Never','ports':[{'containerPort':8080}], 'startupProbe':dict(probe,periodSeconds=2,failureThreshold=30),'readinessProbe':probe,'livenessProbe':dict(probe,initialDelaySeconds=15),'securityContext':{'runAsNonRoot':True,'runAsUser':65534,'allowPrivilegeEscalation':False,'capabilities':{'drop':['ALL']}},'resources':{'requests':{'cpu':'50m','memory':'64Mi'},'limits':{'cpu':'250m','memory':'128Mi'}}}
    manifest={'apiVersion':'v1','kind':'List','items':[{'apiVersion':'apps/v1','kind':'Deployment','metadata':meta,'spec':{'replicas':1,'selector':{'matchLabels':labels},'template':{'metadata':{'labels':labels},'spec':{'automountServiceAccountToken':False,'securityContext':{'seccompProfile':{'type':'RuntimeDefault'}},'containers':[container]}}}},{'apiVersion':'v1','kind':'Service','metadata':meta,'spec':{'selector':labels,'ports':[{'port':8080,'targetPort':8080}],'type':'ClusterIP'}}]}
    jenkins="pipeline {\n  agent any\n  stages {\n    stage('Build') { steps { sh 'docker build -t "+image+" .' } }\n  }\n}\n"
    return docker,jenkins,manifest

def copy_source(src,dst,kind=None):
    total=0; count=0
    for p in src.rglob('*'):
        rel=p.relative_to(src)
        if any(x.startswith('.') or x in ('venv','node_modules','__pycache__','Dockerfile','Jenkinsfile','kubernetes','k8s') for x in rel.parts): continue
        if not p.is_file(): continue
        if kind=='static' and p.suffix.lower() not in ('.html','.css','.js','.png','.jpg','.jpeg','.svg','.ico','.webp'): continue
        if p.suffix.lower() not in ('.py','.txt','.html','.css','.js','.json','.png','.jpg','.jpeg','.svg','.ico','.webp'): continue
        if any(x in p.name.lower() for x in ('secret','credential','password','token')): continue
        total+=p.stat().st_size; count+=1
        if total>20_000_000 or count>1000: raise ValueError('Demo source exceeds limits')
        target=dst/rel; target.parent.mkdir(parents=True,exist_ok=True); shutil.copyfile(p,target)

def deploy(job, url, ai, emit, run=execute):
    name=job.name
    src=job/'source'; build=job/'build'; build.mkdir()
    if url=='demo:static':
        src.mkdir(); (src/'index.html').write_text('<html><body style="font-family:sans-serif;background:#edf5ff;padding:60px"><h1>AI DevOps Platform</h1><h2>Deployment successful</h2><p>Static demonstration application deployed by M9.</p></body></html>',encoding='utf-8')
    else:
        validate_url(url)
        env=dict(os.environ,GIT_TERMINAL_PROMPT='0',GIT_CONFIG_NOSYSTEM='1',GIT_CONFIG_GLOBAL=os.devnull)
        run(['git','-c','core.hooksPath='+os.devnull,'-c','credential.helper=','clone','--depth','1','--no-recurse-submodules','--',url,str(src)],emit,timeout=120,env=env)
        run(['git','rev-parse','HEAD'],emit,cwd=src,timeout=15)
    emit('STAGE: Source analysis'); plan=inspect_source(src)
    advisory={'mode':'rule_based','analysis':None}
    if ai:
        try:
            # Only bounded type/port markers, not source or dependencies, are sent.
            advisory={'mode':'gemini','analysis':GeminiProvider().analyze('Return JSON summary, possible_root_causes and recommendations (lists of strings). Describe deployment requirements for a trusted '+plan['kind']+' application on port 8080. Advice only.')}
        except ProviderError as e: advisory={'mode':'rule_based_fallback','error':str(e)}
    (job/'analysis.json').write_text(json.dumps({'plan':plan,'advisory':advisory},indent=2),encoding='utf-8')
    emit('AI mode: '+advisory['mode']); emit('STAGE: Generate configuration')
    copy_source(src,build,plan['kind']); docker,jenkins,manifest=generate(plan,name)
    # Keep Jenkinsfile and manifest outside image context.
    (job/'Jenkinsfile').write_text(jenkins,encoding='utf-8'); (job/'manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8'); (build/'Dockerfile').write_text(docker,encoding='utf-8')
    emit('STAGE: Validate environment and configuration')
    run(D+['info','--format','{{.OSType}}'],emit,timeout=30)
    run(K+['get','--raw=/readyz'],emit,timeout=30)
    emit('STAGE: Build image')
    run(D+['build','-t',name+':local',str(build)],emit,timeout=600)
    emit('STAGE: Deploy isolated workload')
    run(K+['create','namespace',name],emit,timeout=40)
    try:
        run(K+['apply','--dry-run=server','-f',str(job/'manifest.json')],emit,timeout=60)
        run(K+['apply','-f',str(job/'manifest.json')],emit,timeout=60)
        run(K+['-n',name,'rollout','status','deployment/'+name,'--timeout=180s'],emit,timeout=210)
        run(K+['get','--raw',f'/api/v1/namespaces/{name}/services/http:{name}:8080/proxy/'],emit,timeout=35)
    except Exception:
        emit('Deployment failed: isolated namespace retained for inspection; existing M0–M8 resources untouched.')
        raise
    emit('STAGE: HTTP verification passed')
