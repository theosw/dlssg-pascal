# SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
"""Replay full-provider Evaluate through a supplied Windows GPU lock."""
from pathlib import Path
import argparse,hashlib,json,math,re,shutil,statistics,subprocess,sys
import numpy as np
from PIL import Image
ROOT=None
LANE=None
HERE=None
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from remote_run import RemoteRun, add_remote_arguments
PROVIDER=None
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def run(args,**kwargs):return subprocess.run([str(x) for x in args],check=True,**kwargs)
def compare(folder,reference,previous=None,require_native=True):
 a=json.loads((folder/'result.json').read_text()); b=json.loads((reference/'result.json').read_text())
 for k in ['fixture','provider_sha256','output','render']:assert a[k]==b[k],f'fixture mismatch: {k}'
 assert b['native'] or not require_native,'reference must use original native provider'
 if previous:
  p=json.loads((previous/'result.json').read_text())
  for k in ['fixture','provider_sha256','output','render']:assert a[k]==p[k],f'previous fixture mismatch: {k}'
 out=[];sum_sq=0;elements=0;max_error=0
 for f in a['frames']:
  n=f['frame']
  if n<4:continue
  im=np.array(Image.open(folder/f'frame-{n}.png').convert('RGBA')); ref=np.array(Image.open(reference/f'frame-{n}.png').convert('RGBA'))
  assert hashlib.sha256(im.tobytes()).hexdigest()==f['sha256'],'candidate image integrity'
  rf=next(x for x in b['frames'] if x['frame']==n);assert hashlib.sha256(ref.tobytes()).hexdigest()==rf['sha256'],'reference image integrity'
  delta=im[:,:,:3].astype(np.float64)-ref[:,:,:3];sq=float(np.square(delta).sum());rmse=math.sqrt(sq/delta.size);mx=float(np.abs(delta).max());sum_sq+=sq;elements+=delta.size;max_error=max(max_error,mx)
  record={'frame':n,'max_error_8bit':mx,'rmse_8bit':rmse,'psnr_db':20*math.log10(255/rmse) if rmse else None,'rgba_sha256':f['sha256'],'reference_rgba_sha256':rf['sha256'],'alpha_max_error':int(np.abs(im[:,:,3].astype(int)-ref[:,:,3].astype(int)).max())}
  if previous:
   old=np.array(Image.open(previous/f'frame-{n}.png').convert('RGBA'));record['previous_byte_identical']=bool(np.array_equal(im,old))
  if n in {4,7,9,11}:
   # A numerical error image: RGB absolute error amplified 16x, clipped to 255.
   prefix='diff' if require_native else 'diff-previous'
   Image.fromarray(np.minimum(np.abs(delta)*16,255).astype(np.uint8)).save(folder/f'{prefix}-{n}-x16.png')
  out.append(record)
 rmse=math.sqrt(sum_sq/elements)
 report={'reference':str(reference),'metric':'RGB PSNR, peak 255; alpha reported separately; RGBA for byte identity','max_error_8bit':max_error,'rmse_8bit':rmse,'psnr_db':20*math.log10(255/rmse) if rmse else None,'frames':out}
 if previous:report.update(previous=str(previous),previous_byte_identical=all(x['previous_byte_identical'] for x in out))
 (folder/('quality.json' if require_native else 'quality-previous.json')).write_text(json.dumps(report,indent=2));return report
def compare_previous(folder,previous):
 a=json.loads((folder/'result.json').read_text());b=json.loads((previous/'result.json').read_text())
 for k in ['fixture','provider_sha256','output','render']:assert a[k]==b[k],f'previous fixture mismatch: {k}'
 records=[]
 for f in a['frames'][4:]:
  n=f['frame'];im=np.array(Image.open(folder/f'frame-{n}.png').convert('RGBA'));old=np.array(Image.open(previous/f'frame-{n}.png').convert('RGBA'))
  previous_frame=next(x for x in b['frames'] if x['frame']==n)
  assert hashlib.sha256(im.tobytes()).hexdigest()==f['sha256'] and hashlib.sha256(old.tobytes()).hexdigest()==previous_frame['sha256']
  records.append({'frame':n,'byte_identical':bool(np.array_equal(im,old)),'max_error_8bit':int(np.abs(im.astype(int)-old.astype(int)).max())})
 report={'previous':str(previous),'byte_identical':all(x['byte_identical'] for x in records),'frames':records};(folder/'previous.json').write_text(json.dumps(report,indent=2));return report
def summary(folder):
 data=json.loads((folder/'result.json').read_text());vals=[f['gpu_ms'] for f in data['frames'] if f['frame']>=4]
 out={'method':'outer D3D12 GPU timestamps around complete Evaluate; inputs/readback excluded','instrumented':data['instrumented'],'mean_ms':statistics.mean(vals),'median_ms':statistics.median(vals),'min_ms':min(vals),'max_ms':max(vals),'frames':len(vals)}
 out['sm_clock_mhz']=sorted({f['telemetry']['sm_mhz'] for f in data['frames'][4:] if 'sm_mhz' in f.get('telemetry',{})})
 out['memory_clock_mhz']=sorted({f['telemetry']['memory_mhz'] for f in data['frames'][4:] if 'memory_mhz' in f.get('telemetry',{})})
 if data['instrumented']:
  grouped={}
  for f in data['frames'][4:]:
   cursor=0
   for c in f['chains']:
    assert c['count']==1,'multi-kernel attribution not supported'
    launch=f['launches'][cursor];cursor+=1;key=str(launch['program']);grouped.setdefault(key,[]).append(c['gpu_ms'])
  out['per_launch_mean_ms']={k:statistics.mean(v) for k,v in grouped.items()}
 (folder/'timing.json').write_text(json.dumps(out,indent=2));return out
def main():
 global ROOT,LANE,HERE,PROVIDER
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('pack',help='pack directory or pack.json; native with --native-reference');p.add_argument('tag');p.add_argument('--res',choices=['1080','1440'],default='1080');p.add_argument('--repeat',type=int,default=8);p.add_argument('--instrumented',action='store_true');p.add_argument('--previous',type=Path);p.add_argument('--reference',type=Path);p.add_argument('--native-reference',action='store_true');p.add_argument('--allow-pending-reference',action='store_true');p.add_argument('--validate-only',action='store_true');p.add_argument('--workspace',type=Path,required=True);add_remote_arguments(p);a=p.parse_args()
 ROOT=a.workspace.resolve();assert not ROOT.is_relative_to(Path(__file__).resolve().parents[3]),'workspace must be outside the repo'
 LANE=ROOT/'lanes/frame';HERE=ROOT/'tools-frame';PROVIDER=ROOT/'lanes/integration/nvngx_dlssg.dll'
 assert not a.native_reference,'Reference capture is excluded; supply existing reference data'
 assert re.fullmatch(r'[A-Za-z0-9_-]+',a.tag);assert 1<=a.repeat<=100
 dest=LANE/('references' if a.native_reference else 'results')/a.tag;dest.mkdir(parents=True,exist_ok=False)
 cfg={'native':a.native_reference,'width':1920 if a.res=='1080' else 2560,'height':int(a.res),'repeat':a.repeat,'instrumented':a.instrumented,'provider':str(PROVIDER),'out':str(dest),'validate_only':a.validate_only}
 if not a.native_reference:
  pack=Path(a.pack).resolve();pack=pack/'pack.json' if pack.is_dir() else pack
  cfg.update(pack=str(pack),baseline=str(ROOT/'combined/c0'))
  cfg['validate_only']=True;(dest/'validate.json').write_text(json.dumps(cfg));run([HERE/'frame-probe.exe',dest/'validate.json'])
  if a.validate_only:return
  cfg['validate_only']=False
  reference=a.reference or LANE/'references'/('nvidia-'+a.res)
  assert (reference/'result.json').exists() or a.allow_pending_reference,f'capture native reference first: {reference}'
  if (reference/'result.json').exists():
   reference_data=json.loads((reference/'result.json').read_text());assert reference_data['repeat']>=a.repeat,'reference has fewer frames; capture a longer native reference first'
  stage=dest/'stage';stage.mkdir();(stage/'pack').mkdir();(stage/'baseline').mkdir()
  shutil.copy2(pack,stage/'pack/pack.json');m=json.loads(pack.read_text())
  for row in m['programs'].values():
   relative=Path(row['file']);assert not relative.is_absolute() and '..' not in relative.parts
   target=stage/'pack'/relative;target.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(pack.parent/relative,target);assert sha(target)==row['sha256']
  for file in (ROOT/'combined/c0').glob('*.cubin'):shutil.copy2(file,stage/'baseline'/file.name)
  shutil.copy2(HERE/'frame-probe.exe',stage/'frame-probe.exe');shutil.copy2(PROVIDER,stage/'nvngx_dlssg.dll')
  cfg.update(pack='pack/pack.json',baseline='baseline',provider='nvngx_dlssg.dll',out='output');(stage/'run.json').write_text(json.dumps(cfg))
  remote=RemoteRun(p,a,'dlssg-frame-')
  remote.stage(stage)
  (dest/'remote.txt').write_text(remote.directory)
  remote.execute('frame-probe.exe run.json',90,dest/'run.log')
  remote.collect('output/.',dest)
 else:
  raise ValueError('reference execution is excluded')
 (dest/'provenance.json').write_text(json.dumps({'probe_sha256':sha(HERE/'frame-probe.exe'),'source_sha256':sha(LANE/'probe.cpp'),'configuration':cfg,'provider_sha256':sha(PROVIDER)},indent=2))
 timing=summary(dest);print(json.dumps(timing,indent=2))
 if a.previous:
  prior=compare_previous(dest,a.previous);print(json.dumps({k:v for k,v in prior.items() if k!='frames'}))
  if not prior['byte_identical']:print(json.dumps({k:v for k,v in compare(dest,a.previous,require_native=False).items() if k!='frames'}))
 if not a.native_reference:
  if (reference/'result.json').exists():print(json.dumps({k:v for k,v in compare(dest,reference,a.previous).items() if k!='frames'},indent=2))
  else:print('IMAGE QUALITY PENDING: native reference not captured yet')
 print('Results:',dest)
if __name__=='__main__':main()
