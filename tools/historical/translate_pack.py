# SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
"""Translate a pinned HC1 manifest and captured production descriptors to DG2.
No GPU work. All output (vendor material) must stay outside the source repository.
The runtime independently verifies compiled entries, parameter layouts and bounds.
"""
import argparse, hashlib, json, struct
from pathlib import Path
PROVIDER='ff6e90eb78b827927dff5b4ecc6b1c870c2e9bca29ed9f48c7d348cc9e170b82'
def sha(b): return hashlib.sha256(b).hexdigest()
def translate(pack, baseline, schedules, output):
    if output.resolve().is_relative_to(Path(__file__).resolve().parents[2]):
        raise ValueError('generated pack must be outside the repository')
    assert sha(baseline.read_bytes())=='536426a2a57f7d4c9d3f9eac2e3c2d337af3b7945252f6cd898a19a4ff553d00', 'unqualified baseline'
    m=json.loads(pack.read_bytes()); base=json.loads(baseline.read_bytes())
    assert m['format']=='TRPDLSSG-HC1' and m['arch']==61 and m['provider_sha256'].lower()==PROVIDER
    assert set(m['programs'])==set(map(str,range(70)))|{'temporal-final'}
    chunks=[]
    for key,p in m['programs'].items():
        assert p['entries']==base['programs'][key]['entries'] and p['abi']==base['programs'][key]['abi'], ('ABI',key)
    for key in list(map(str,range(70)))+['temporal-final']:
        p=m['programs'][key];rel=Path(p['file']); assert not rel.is_absolute() and '..' not in rel.parts
        b=(pack.parent/rel).read_bytes();assert sha(b)==p['sha256'], ('hash',key)
        chunks.append(struct.pack('<I',len(b))+bytes.fromhex(p['sha256'])+b)
    rules={}
    for schedule in schedules:
        data=json.loads(schedule.read_bytes())
        for frame in data['frames']:
            for launch in frame['launches']:
                pid=launch['program'];w,h=data['output'];g=launch.get('original_grid',launch['grid']);b=launch.get('original_block',launch['block']);shared=launch.get('original_shared',0)
                match=[r for r in m['launch_rules'] if r['program']==str(pid) and r['network']==('DL2' if pid<14 else 'DL1' if pid<39 else 'utility') and r['output']==[w,h] and r['original_grid']==g and r['original_block']==b]
                assert len(match)<=1, 'ambiguous rule'
                ng,nb,ns=(match[0]['grid'],match[0]['block'],match[0].get('shared',shared)) if match else (g,b,shared)
                key=(pid,w,h,*g,*b,shared);val=(pid,w,h,*g,*b,*ng,*nb,shared,ns,launch['argument_bytes'],0,0)
                assert key not in rules or rules[key]==val
                rules[key]=val
    assert rules
    output.write_bytes(b'TRPDG2\0\0'+struct.pack('<II',71,len(rules))+bytes.fromhex(PROVIDER)+b''.join(chunks)+b''.join(struct.pack('<20I',*v) for v in rules.values()))
    receipt={'format':'TRPDG2','source_manifest_sha256':sha(pack.read_bytes()),'baseline_manifest_sha256':sha(baseline.read_bytes()),'pack_sha256':sha(output.read_bytes()),'programs':71,'exact_descriptors':len(rules),'schedules':{str(p):sha(p.read_bytes()) for p in schedules}}
    output.with_suffix('.receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps(receipt,indent=2))
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('manifest',type=Path);p.add_argument('--baseline',type=Path,required=True);p.add_argument('--schedule',type=Path,action='append',required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args();translate(a.manifest,a.baseline,a.schedule,a.out)
