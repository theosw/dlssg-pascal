# SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
"""Compare finite FP16 tensors, with a reference-peak PSNR convention."""
from pathlib import Path
import argparse,json,hashlib,math
import numpy as np
def compare(actual,reference,previous=None):
 a=json.loads((actual/'result.json').read_text());r=json.loads((reference/'result.json').read_text())
 assert a['fixture_sha256']==r['fixture_sha256'],'different fixtures'
 rows=[]
 for net in a['networks']:
  ref=next(n for n in r['networks'] if n['network']==net['network'])
  assert net['single']==ref['single']
  assert [(d['sequence'],d['program']) for d in net['dispatches']]==[(d['sequence'],d['program']) for d in ref['dispatches']]
  for o in net['outputs']:
   ro=next(x for x in ref['outputs'] if x['file']==o['file'])
   ab=(actual/o['file']).read_bytes();rb=(reference/o['file']).read_bytes()
   assert len(ab)==len(rb)==o['bytes']==ro['bytes']
   assert hashlib.sha256(ab).hexdigest()==o['sha256'] and hashlib.sha256(rb).hexdigest()==ro['sha256'],'tensor hash mismatch'
   x=np.frombuffer(ab,dtype='<f2').astype(np.float64);y=np.frombuffer(rb,dtype='<f2').astype(np.float64)
   finite=bool(np.isfinite(x).all() and np.isfinite(y).all());row=dict(network=net['network'],file=o['file'],role=o['role'],finite=finite,sha256=o['sha256'],reference_sha256=ro['sha256'],identical=ab==rb)
   if finite:
    e=x-y;rmse=float(np.sqrt(np.mean(e*e)));peak=float(np.max(np.abs(y)));ma=float(np.max(np.abs(e)))
    row.update(max_abs=ma,rmse=rmse,reference_peak=peak,psnr_db=20*math.log10(peak/rmse) if peak and rmse else ('inf' if not rmse else '-inf'),reference_nonzero=int(np.count_nonzero(y)),actual_nonzero=int(np.count_nonzero(x)))
   if previous:
    pp=previous/o['file'];row['identical_previous']=pp.exists() and ab==pp.read_bytes()
   row['fixture_sha256']=a['fixture_sha256'];row['single']=net['single']
   rows.append(row)
 return rows
def gate(rows,tolerances):
 """A baseline non-regression gate, never an image-quality certification."""
 rules=json.loads(tolerances.read_text())['rules'];passed=True
 for row in rows:
  match=next((q for q in rules if q['fixture_sha256']==row['fixture_sha256'] and q['single']==row['single'] and q['file']==row['file'] and q['reference_sha256']==row['reference_sha256']),None)
  if row['role']=='input':ok=row['finite'] and row['identical'];row['gate']='PASS' if ok else 'FAIL'
  elif match:
   ok=row['finite'] and row['max_abs']<=match['max_abs'] and row['rmse']<=match['rmse'];row['gate']='PASS' if ok else 'FAIL'
   row['limits']=dict(max_abs=match['max_abs'],rmse=match['rmse'])
  else:ok=False;row['gate']='UNQUALIFIED'
  passed=passed and ok
 return passed
if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('actual',type=Path);p.add_argument('reference',type=Path);p.add_argument('--previous',type=Path);p.add_argument('--tolerances',type=Path);a=p.parse_args();rows=compare(a.actual,a.reference,a.previous);ok=gate(rows,a.tolerances) if a.tolerances else all(x['finite'] for x in rows);(a.actual/'errors.json').write_text(json.dumps(rows,indent=2));print(json.dumps(rows,indent=2));raise SystemExit(0 if ok else 2)
