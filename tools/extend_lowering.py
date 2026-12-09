# SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
"""Pascal FG instruction extensions; input PTX is supplied by the user DLL."""
import re
import pascal_lowering as pl

def extend(s, em):
 counts={}
 def ldm(m):
  regs=m[1].split(',');src=m[2]
  out=['{','.reg .b32 lane, row, col, from, addr;', 'mov.u32 lane, %laneid;', 'shr.u32 row, lane, 2;', 'and.b32 col, lane, 3;', 'shl.b32 col, col, 2;']
  for i,r in enumerate(regs):
   out += [f'add.u32 from, row, {8*i};',f'shfl.sync.idx.b32 addr, {src}, from, 31, -1;', 'add.u32 addr, addr, col;', f'ld.shared.b32 {r.strip()}, [addr];']
  return '\n'.join(out+['}'])
 s,counts['ldmatrix']=re.subn(r'ldmatrix\.sync\.aligned\.x4\.m8n8\.shared(?:::cta)?\.b16\s+\{([^}]+)\},\s*\[(%\w+)\];',ldm,s)
 def k8(m):
  d,a,b,c=[re.findall(r'%\w+',x) for x in m.groups()]
  assert tuple(map(len,(d,a,b,c)))==(2,2,1,2)
  return pl.call('trp_mma_f16',a+['0','0']+b+['0']+c,d,packed_result=True)
 s,counts['mma-k8']=re.subn(r'mma\.sync\.aligned\.m16n8k8\.row\.col\.f16\.f16\.f16\.f16\s+\{([^}]+)\},\s*\{([^}]+)\},\s*\{([^}]+)\},\s*\{([^}]+)\};',k8,s)
 def cvt(m):
  return ('{\n.reg .b16 a,b;\n'+f'cvt.rn.f16.f32 a, {m[2]};\ncvt.rn.f16.f32 b, {m[3]};\nmov.b32 {m[1]}, {{b,a}};\n}}')
 s,counts['cvt-f16x2-f32']=re.subn(r'cvt\.rn\.f16x2\.f32\s+(%\w+),\s*(%\w+),\s*(%\w+);',cvt,s)
 lowered,c=pl.lower(s,em);return lowered,dict(counts,**c)
