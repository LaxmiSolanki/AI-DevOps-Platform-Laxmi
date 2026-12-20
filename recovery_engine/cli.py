import argparse
import json
from .engine import Engine

def main():
    p=argparse.ArgumentParser(); p.add_argument('action',choices=['baseline','outage','image','recover']); p.add_argument('--approve',action='store_true'); p.add_argument('--ai',action='store_true'); a=p.parse_args()
    if a.action!='baseline' and not a.approve: p.error('Explicit --approve required')
    e=Engine()
    if a.action=='baseline': print(json.dumps(e.baseline()[1],indent=2))
    elif a.action=='recover': e.recover()
    else: print('Evidence:',e.run(a.action,a.ai))
if __name__=='__main__': main()
