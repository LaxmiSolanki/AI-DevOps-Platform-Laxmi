import json
import pytest
from m9_dashboard.engine import validate_url, inspect_source, generate, deploy, copy_source

@pytest.mark.parametrize('url',['http://github.com/a/b','https://github.com/a/b?x=1','https://github.com/a/..','https://github.com.evil/a/b','https://user@github.com/a/b'])
def test_invalid_urls(url):
    with pytest.raises(ValueError): validate_url(url)

def test_valid_url(): assert validate_url('https://github.com/example/demo.git').endswith('demo.git')

def test_static(tmp_path):
    (tmp_path/'index.html').write_text('hello'); p=inspect_source(tmp_path); assert p['kind']=='static'
    d,j,m=generate(p,'m9-123456abcdef'); assert 'http.server' in d and 'docker build' in j
    assert m['items'][0]['spec']['template']['spec']['automountServiceAccountToken'] is False
    assert m['items'][0]['spec']['template']['spec']['containers'][0]['imagePullPolicy']=='Never'

def test_flask(tmp_path):
    (tmp_path/'requirements.txt').write_text('Flask==3.1.3'); (tmp_path/'app.py').write_text('app = Flask(__name__)')
    p=inspect_source(tmp_path); assert p['module']=='app'; assert 'app:app' in generate(p,'m9-123456abcdef')[0]

def test_reject_dependency_url(tmp_path):
    (tmp_path/'requirements.txt').write_text('Flask\n-r evil.txt')
    with pytest.raises(ValueError): inspect_source(tmp_path)

def test_copy_excludes(tmp_path):
    src=tmp_path/'src'; dst=tmp_path/'dst'; src.mkdir(); dst.mkdir()
    for n in ['.env','secret.json','Dockerfile','index.html']: (src/n).write_text('x')
    copy_source(src,dst); assert [p.name for p in dst.iterdir()]==['index.html']

def test_mock_deploy(tmp_path):
    job=tmp_path/'m9-123456abcdef'; job.mkdir(); calls=[]
    def run(args,*a,**kw): calls.append(args); return 'ok'
    deploy(job,'demo:static',False,lambda x:None,run)
    assert any('--dry-run=server' in c for c in calls)
    assert calls[-1][-1].endswith('/proxy/')
    assert (job/'analysis.json').exists()

def test_mock_failure(tmp_path):
    job=tmp_path/'m9-123456abcdef'; job.mkdir(); calls=[]
    def run(args,*a,**kw):
        calls.append(args)
        if 'build' in args: raise RuntimeError('build failed')
        return 'ok'
    with pytest.raises(RuntimeError): deploy(job,'demo:static',False,lambda x:None,run)
    assert not any('namespace' in c for c in calls)
