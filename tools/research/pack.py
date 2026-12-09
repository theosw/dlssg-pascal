# SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
"""Build a version-1 research pack with the CUDA 12.9 assembler."""
from pathlib import Path
import argparse,json,hashlib,re,shutil,subprocess
ROOT=None;K=None
PTXAS=None
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def abi(s):
 return {n:re.sub(r'\s+',' ',a).strip() for n,a in re.findall(r'\.entry\s+(\w+)\s*\((.*?)\)',s,re.S)}
def main():
 global K,PTXAS
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('output',type=Path);p.add_argument('--base',type=Path);p.add_argument('--reference',action='store_true');p.add_argument('--override',action='append',default=[],help='ID=PTX or cubin');p.add_argument('--rules',type=Path);p.add_argument('--kernels',type=Path,required=True);p.add_argument('--ptxas',type=Path,required=True);a=p.parse_args();K=a.kernels.resolve();PTXAS=a.ptxas
 assert not a.output.resolve().is_relative_to(Path(__file__).resolve().parents[2]),'output must be outside repo'
 assert not a.reference,'Reference builds are excluded'
 dst=a.output.resolve();dst.mkdir(parents=True,exist_ok=True)
 overrides=dict(x.split('=',1) for x in a.override); inv=json.loads((K/'inventory-final.json').read_text())
 base=json.loads((a.base/'pack.json').read_text()) if a.base else None
 manifest=dict(format='TRPDLSSG-HC1',provider_sha256='ff6e90eb78b827927dff5b4ecc6b1c870c2e9bca29ed9f48c7d348cc9e170b82',arch=89 if a.reference else 61,programs={},launch_rules=[])
 for row in inv:
  pid=str(row['index']);original=(K/'original'/f'{pid}.ptx').read_text();source=None
  if pid in overrides:source=Path(overrides[pid])
  elif base:source=a.base/base['programs'][pid]['file']
  else:source=K/('original' if a.reference else 'extended')/f'{pid}.ptx'
  entry=dict(entries=list(abi(original)),abi=abi(original))
  if source:
   target=dst/f'{pid}{source.suffix}'
   if source.resolve()!=target.resolve():shutil.copyfile(source,target)
   if source.suffix=='.ptx':
    assert abi(target.read_text())==abi(original),f'ABI changed for {pid}'
    entry.update(ptx=target.name,ptx_sha256=sha(target))
    compiled=dst/f'{pid}.cubin'
    result=subprocess.run([str(PTXAS),f'-arch=sm_{manifest["arch"]}','-O3',str(target),'-o',str(compiled)],capture_output=True,text=True)
    (dst/f'{pid}.log').write_text(result.stdout+result.stderr);assert result.returncode==0,(pid,result.stderr)
    target=compiled
  entry.update(file=target.name,sha256=sha(target));manifest['programs'][pid]=entry
 assert len(manifest['programs'])==71 and set(overrides)<=manifest['programs'].keys()
 if base:manifest['launch_rules']=base.get('launch_rules',[])
 if a.rules:manifest['launch_rules']=json.loads(a.rules.read_text())
 (dst/'pack.json').write_text(json.dumps(manifest,indent=2));print(dst/'pack.json')
if __name__=='__main__':main()
