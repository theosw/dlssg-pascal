// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#include <cuda_fp16.h>
extern "C" __global__ __launch_bounds__(256) void k_pooling(const half2* in, half2* out, int iw,int ih,int ow,int oh,int channels){
 int i=blockIdx.x*256+threadIdx.x,n=channels/2;
 if(i>=ow*oh*n)return;
 int c=i%n,p=i/n,x=(p%ow)*2,y=(p/ow)*2;
 float2 v=__half22float2(in[(y*iw+x)*n+c]);
 #pragma unroll
 for(int yy=0;yy<2;yy++){
  #pragma unroll
  for(int xx=0;xx<2;xx++) if((xx||yy)&&x+xx<iw&&y+yy<ih){float2 a=__half22float2(in[((y+yy)*iw+x+xx)*n+c]);v.x=fmaxf(v.x,a.x);v.y=fmaxf(v.y,a.y);}
 }
 if(v.x==0)v.x=0; if(v.y==0)v.y=0;
 out[i]=__floats2half2_rn(v.x,v.y);
}
