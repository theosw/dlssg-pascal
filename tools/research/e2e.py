# SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
"""Replay a staged network fixture through a supplied Windows GPU lock."""
from pathlib import Path
import argparse,json,re,shutil
from compare import compare,gate
from remote_run import RemoteRun, add_remote_arguments
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('pack',type=Path);p.add_argument('tag');p.add_argument('--res',choices=['1080','1440'],default='1080');p.add_argument('--repeat',type=int,default=9);p.add_argument('--program');p.add_argument('--network',choices=['DL1','DL2']);p.add_argument('--occurrence',type=int,default=0);p.add_argument('--input-capture',type=Path);p.add_argument('--reference',type=Path);p.add_argument('--previous',type=Path);p.add_argument('--workspace',type=Path,required=True);add_remote_arguments(p);a=p.parse_args();ROOT=a.workspace.resolve()
 assert not ROOT.is_relative_to(Path(__file__).resolve().parents[2]),'workspace must be outside the repo'
 assert re.fullmatch(r'[A-Za-z0-9_-]+',a.tag);assert 1<=a.repeat<=1000
 remote=RemoteRun(p,a,'dlssg-hc-')
 pack=a.pack.resolve();pack=pack/'pack.json' if pack.is_dir() else pack;m=json.loads(pack.read_text());assert m['arch']==61
 dest=ROOT/'results'/a.tag;dest.mkdir(parents=True,exist_ok=False);stage=dest/'stage';stage.mkdir();(stage/'pack').mkdir();shutil.copy2(pack,stage/'pack/pack.json')
 from pack import sha
 for row in m['programs'].values():
  source=pack.parent/row['file'];assert sha(source)==row['sha256'];shutil.copy2(source,stage/'pack'/row['file'])
 shutil.copy2(ROOT/'tools/chain.exe',stage/'chain.exe');shutil.copytree(ROOT/'refs/fixtures',stage/'fixtures')
 if a.input_capture:shutil.copytree(a.input_capture,stage/'capture')
 remote.stage(stage)
 command=f'chain.exe --pack pack --fixture fixtures/{a.res}.json --out output --repeat {a.repeat}'
 if a.program:
  if not re.fullmatch(r'[0-9]+',a.program):p.error('--program requires a numeric ID')
  command+=f' --program {a.program} --occurrence {a.occurrence}'
 if a.network:command+=' --network '+a.network
 if a.input_capture:command+=' --input-capture capture'
 remote.execute(command,120,dest/'run.log')
 remote.collect('output',dest)
 for file in (dest/'output').iterdir():shutil.move(str(file),str(dest/file.name))
 (dest/'output').rmdir()
 reference=a.reference or ROOT/'refs'/a.res
 rows=compare(dest,reference,a.previous);qualified=gate(rows,ROOT/'tools/tolerances.json');(dest/'errors.json').write_text(json.dumps(rows,indent=2))
 result=json.loads((dest/'result.json').read_text());total=sum(n['chain_ms'] for n in result['networks']);print(f'SUM chain_ms={total:.6f}')
 for n in result['networks']:
  agg={}
  for d in n['dispatches']:agg[d['program']]=agg.get(d['program'],0)+d['median_ms']
  print(n['network'],'per-program ms:',json.dumps(agg,sort_keys=True))
 print(json.dumps(rows,indent=2));(dest/'receipt.json').write_text(json.dumps(dict(remote=remote.directory,command=command,reference=str(reference),runner_sha256=sha(stage/'chain.exe')),indent=2))
 if not qualified:raise SystemExit(2)
if __name__=='__main__':main()
