import json
import pytest
from recovery_engine.engine import Engine, classify, write

def state(desired=1,available=1,pods=None):
    return {'desired_replicas':desired,'available_replicas':available,'pods':pods or []}

def test_healthy(): assert classify(state(),True)==[]
def test_scale_zero(): assert classify(state(0,0),False)==['APPLICATION_UNAVAILABLE']
def test_mismatch(): assert classify(state(2,1),True)==['REPLICA_MISMATCH']
def test_missing_image():
    assert classify(state(pods=[{'terminating':False,'phase':'Pending','containers':[{'reason':'ErrImageNeverPull'}]}]),True)==['CONTAINER_FAILURE','POD_NOT_RUNNING']
def test_terminating_ignored():
    assert classify(state(pods=[{'terminating':True,'phase':'Failed','containers':[]}]),True)==[]
def test_journal_identity_guard(tmp_path,monkeypatch):
    e=Engine(tmp_path); write(e.journal,{'uid':'old','field':'replicas'})
    monkeypatch.setattr(e,'deployment',lambda:{'metadata':{'uid':'new'}})
    with pytest.raises(RuntimeError,match='identity'): e.recover()
    assert e.journal.exists()
def test_concurrent_change_guard(tmp_path,monkeypatch):
    e=Engine(tmp_path); write(e.journal,{'uid':'same','field':'replicas','original':1,'injected':0})
    monkeypatch.setattr(e,'deployment',lambda:{'metadata':{'uid':'same'},'spec':{'replicas':2}})
    with pytest.raises(RuntimeError,match='concurrent'): e.recover()
    assert e.journal.exists()
def test_active_guard(tmp_path):
    e=Engine(tmp_path); write(e.journal,{})
    with pytest.raises(RuntimeError,match='Active'): e.run('outage')
def test_json_write(tmp_path):
    p=tmp_path/'test.json'; write(p,{'a':1}); write(p,{'a':2}); assert json.loads(p.read_text())=={'a':2}
