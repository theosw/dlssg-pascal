// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#include <cuda_fp16.h>
__device__ __forceinline__ float hr(float x){return __half2float(__float2half_rn(x));}
__device__ __forceinline__ unsigned interp(unsigned a,unsigned b,unsigned c,unsigned d,float wx,float vx,float wy,float vy){
 __half2_raw ar,br,cr,dr;ar.x=a;ar.y=a>>16;br.x=b;br.y=b>>16;cr.x=c;cr.y=c>>16;dr.x=d;dr.y=d>>16;
 float2 av=__half22float2(half2(ar)),bv=__half22float2(half2(br)),cv=__half22float2(half2(cr)),dv=__half22float2(half2(dr));
 float x=hr(hr(hr(hr(av.x*vx)+hr(bv.x*wx))*vy)+hr(hr(hr(cv.x*vx)+hr(dv.x*wx))*wy));
 float y=hr(hr(hr(hr(av.y*vx)+hr(bv.y*wx))*vy)+hr(hr(hr(cv.y*vx)+hr(dv.y*wx))*wy));
 __half2_raw r=__floats2half2_rn(x,y);return unsigned(r.x)|(unsigned(r.y)<<16);
}
extern "C" __global__ __launch_bounds__(256) void k_upscale(const uint4* in,uint4* out,unsigned ih,unsigned iw,unsigned oh,unsigned ow,unsigned ph,unsigned pw){
 int i=blockIdx.x*256+threadIdx.x;constexpr int n=CHANNELS/8;if(i>=pw*ph*n)return;int c=i%n,p=i/n,x=p%pw,y=p/pw;
 if(x>=ow||y>=oh){out[i]=make_uint4(0,0,0,0);return;}
 float sy=0,sx=0;if(oh>1)asm("div.approx.ftz.f32 %0, %1, %2;":"=f"(sy):"f"(float(ih-1)),"f"(float(oh-1)));if(ow>1)asm("div.approx.ftz.f32 %0, %1, %2;":"=f"(sx):"f"(float(iw-1)),"f"(float(ow-1)));
 float fx=sx*x,fy=sy*y;unsigned x0=unsigned(fx),y0=unsigned(fy),x1=unsigned(fx+1),y1=unsigned(fy+1);
 if(x1>=iw)x0=x1=iw-1;if(y1>=ih)y0=y1=ih-1;
 float wx=hr(fx-x0),vx=hr(1+(float(x0)-fx)),wy=hr(fy-y0),vy=hr(1+(float(y0)-fy));
 uint4 a=in[(y0*iw+x0)*n+c],b=in[(y0*iw+x1)*n+c],d=in[(y1*iw+x1)*n+c],e=in[(y1*iw+x0)*n+c];
 out[i]=make_uint4(interp(a.x,b.x,e.x,d.x,wx,vx,wy,vy),interp(a.y,b.y,e.y,d.y,wx,vx,wy,vy),interp(a.z,b.z,e.z,d.z,wx,vx,wy,vy),interp(a.w,b.w,e.w,d.w,wx,vx,wy,vy));
}
