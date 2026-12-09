# SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
from pathlib import Path
import json,struct,sys
import capstone
import argparse
parser=argparse.ArgumentParser(description='CPU-only provider-as-data dispatch discovery')
parser.add_argument('--provider',type=Path,required=True)
parser.add_argument('--network-vm',type=Path,required=True,help='TRP dlssg-turing network_selection.py')
parser.add_argument('--output',type=Path,required=True)
args=parser.parse_args();ROOT=args.output.resolve()
assert not ROOT.is_relative_to(Path(__file__).resolve().parents[2]),'output must be outside repo'
ROOT.mkdir(parents=True,exist_ok=True)
sys.argv=['network_selection.py',str(args.provider),str(ROOT/'audit75'),str(ROOT/'audit86'),str(ROOT/'unused.json')]
exec(args.network_vm.read_text().split('rows=[]')[0])
cs=capstone.Cs(capstone.CS_ARCH_X86,capstone.CS_MODE_64)
def dis(rva,n=0x1000):
 for a in cs.disasm(mapped[rva:rva+n],rva): print(f'{a.address:08x} {a.mnemonic:9} {a.op_str}')
class DispatchVM(VM):
 def __init__(self):
  self.handles={}; self.launches=[];self.arguments=[]
  super().__init__()
 def hook(self,u,a,size,unused):
  reg=u.reg_read;rcx=reg(UC_X86_REG_RCX);rdx=reg(UC_X86_REG_RDX);r8=reg(UC_X86_REG_R8);r9=reg(UC_X86_REG_R9);sp=reg(UC_X86_REG_RSP)
  if a==base+0x68670:
   buf=self.alloc(0x80); self.q(rdx+16,buf);self.allocations.append(r8);self.ret(rdx)
  elif a==base+0x68c60:
   super().hook(u,a,size,unused); self.handles[reg(UC_X86_REG_RAX)]=self.kernels[-1]
  elif a in [base+x for x in (0x68790,0x687a0,0x688b0,0x68880,0x68780,0x68850,0x68810)]:
   if a==base+0x68780:self.arguments=[]
   elif a==base+0x68880:self.arguments.append(dict(value=rdx&0xffffffff,type='u32'))
   elif a==base+0x68850:self.arguments.append(dict(value=reg(UC_X86_REG_XMM1)&0xffffffff,type='f32-bits'))
   elif a==base+0x688b0:self.arguments.append(dict(value=self.getq(rdx+16),type='ptr'))
   self.ret()
  elif a==base+0x68980:
   self.arguments.append(dict(type='raw',hex=bytes(u.mem_read(rdx,r8)).hex()));self.ret()
  elif a==base+0x68ba0:
   k=self.handles[rdx]; st=[x&0xffffffff for x in struct.unpack('<5Q',u.mem_read(sp+0x28,40))]
   self.launches.append(dict(**k,block=[r8&0xffffffff,r9&0xffffffff,st[0]],grid=list(st[1:4]),shared=st[4],arguments=self.arguments.copy()))
   self.ret(1)
  else:super().hook(u,a,size,unused)
 def call(self,rva,rcx=0,rdx=0,r8=0,r9=0,extra=()):
  self.u.reg_write(UC_X86_REG_RDX,rdx);self.u.reg_write(UC_X86_REG_R8,r8);self.u.reg_write(UC_X86_REG_R9,r9)
  for i,x in enumerate(extra):self.q(self.stack+0xf000-8+0x28+i*8,x)
  return self.run(rva,rcx)
def capture(ctor,w,h,dl2_input=None):
 v=DispatchVM();obj=v.heap;v.call(ctor,obj);vt=v.getq(obj);fns=struct.unpack('<12Q',v.u.mem_read(vt,96))
 if ctor==0x4b730:
  iw,ih=dl2_input or (w,h);v.call(fns[3]-base,obj,iw,ih,w,extra=(h,w,h,0))
 else:v.call(fns[3]-base,obj,w,h,0)
 v.call(fns[4]-base,obj)
 bufs=[v.alloc(0x80) for _ in range(5)]
 for b in bufs:v.q(b+16,v.alloc(0x80))
 try:v.call(fns[8]-base,obj,bufs[0],bufs[1],bufs[2],extra=bufs[3:])
 except Exception:
  print('FAIL at',hex(v.u.reg_read(UC_X86_REG_RIP)-base));raise
 return dict(ctor=ctor,width=w,height=h,launches=v.launches)
if __name__=='__main__':
 records=[]
 for ow,oh in ((2560,1440),(1920,1080)):
  dim=DispatchVM();dim.call(0x34db0,dim.heap,ow,oh);ds=struct.unpack('<77I',dim.u.mem_read(dim.heap,308))
  for ctor in (0x46410,0x4b730):
   w,h=(ds[39],ds[40]) if ctor==0x46410 else (ds[48],ds[49])
   r=capture(ctor,w,h,(ds[39],ds[40]));r.update(output=[ow,oh],dimensions=list(ds));records.append(r)
   print(hex(ctor),w,h,len(r['launches']))
   for l in r['launches']:print(l['name'],l['grid'],l['block'])
 (ROOT/'dispatches.json').write_text(json.dumps(records,indent=2))
