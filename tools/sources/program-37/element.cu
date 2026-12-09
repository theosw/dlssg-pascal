// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#include <cuda_fp16.h>
__device__ __forceinline__ unsigned addh(unsigned a,unsigned b){
 __half2_raw ar,br;ar.x=a;ar.y=a>>16;br.x=b;br.y=b>>16;
 float2 av=__half22float2(half2(ar)),bv=__half22float2(half2(br));__half2_raw r=__floats2half2_rn(av.x+bv.x,av.y+bv.y);return unsigned(r.x)|(unsigned(r.y)<<16);
}
extern "C" __global__ __launch_bounds__(256) void k_element_wise(const uint4* a,const uint4* b,uint4* out,int ow,int oh,int channels,int aw,int ah,int bw,int bh){
 int i=blockIdx.x*256+threadIdx.x;if(i>=ow*oh*(channels/8))return;
 int ai=i,bi=i;
 if(aw!=ow||ah!=oh||bw!=ow||bh!=oh){int n=channels/8,c=i%n,p=i/n,x=p%ow,y=p/ow;ai=((y%ah)*aw+x%aw)*n+c;bi=((y%bh)*bw+x%bw)*n+c;}
 uint4 av=a[ai],bv=b[bi];out[i]=make_uint4(addh(av.x,bv.x),addh(av.y,bv.y),addh(av.z,bv.z),addh(av.w,bv.w));
}
