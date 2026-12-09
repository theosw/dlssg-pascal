// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#include <cuda_fp16.h>
#ifndef THREADS
#define THREADS 256
#endif
#ifndef MODE
#define MODE 0
#endif
__device__ __forceinline__ float hr(float x){return __half2float(__float2half_rn(x));}
#if ID==1
extern "C" __global__ __launch_bounds__(THREADS) void k_initial_merge(unsigned* out,const unsigned* a,const unsigned* b,const half* c,int h,int w,float value){
 int t=blockIdx.x*THREADS+threadIdx.x;
 if(MODE==0){if(t>=w*h*5)return;int p=t/5,n=t%5;unsigned v=n<2?a[p*2+n]:n<4?b[p*2+n-2]:(unsigned)__half_as_ushort(c[p])|((unsigned)__half_as_ushort(__float2half_rn(value))<<16);out[t]=v;}
 else{if(t>=w*h)return;uint2 av=__ldg(reinterpret_cast<const uint2*>(a)+t),bv=__ldg(reinterpret_cast<const uint2*>(b)+t);out[t*5]=av.x;out[t*5+1]=av.y;out[t*5+2]=bv.x;out[t*5+3]=bv.y;out[t*5+4]=(unsigned)__half_as_ushort(c[t])|((unsigned)__half_as_ushort(__float2half_rn(value))<<16);}
}
#elif ID==7
struct __align__(8) Params{unsigned char data[144];};
template<int BR,int C> __device__ __forceinline__ void up(Params params){
 const unsigned char* p=params.data;const half* in=*reinterpret_cast<half* const*>(p+BR*24);half* out=*reinterpret_cast<half* const*>(p+72+BR*24);
 int iw=*reinterpret_cast<const int*>(p+16+BR*24),ih=*reinterpret_cast<const int*>(p+12+BR*24),ow=*reinterpret_cast<const int*>(p+88+BR*24),oh=*reinterpret_cast<const int*>(p+84+BR*24);
 int pos=blockIdx.x*THREADS+threadIdx.x;if(pos>=ow*oh)return;int x=pos%ow,y=pos/ow;
 float fx=x*.5f-.25f,fy=y*.5f-.25f;int x0=max(0,min(iw-1,(int)fx)),x1=fx<0?0:min(iw-1,(int)(fx+1));int y0=max(0,min(ih-1,(int)fy)),y1=fy<0?0:min(ih-1,(int)(fy+1));
 float dx=fx-x0,dy=fy-y0;half vals[C];
 #pragma unroll
 for(int k=0;k<C;k++){float a=__half2float(in[(y0*iw+x0)*C+k]),b=__half2float(in[(y0*iw+x1)*C+k]),c=__half2float(in[(y1*iw+x0)*C+k]),d=__half2float(in[(y1*iw+x1)*C+k]);
  float top=hr(hr((1-dx)*a)+hr(dx*b)),bot=hr(hr((1-dx)*c)+hr(dx*d));vals[k]=__float2half_rn(hr((1-dy)*top)+hr(dy*bot));
 }
 if(C==4){*reinterpret_cast<half2*>(out+pos*C)=__halves2half2(vals[0],vals[1]);*reinterpret_cast<half2*>(out+pos*C+2)=__halves2half2(vals[2],vals[3]);}
 else{
  #pragma unroll
  for(int k=0;k<C;k++)out[pos*C+k]=vals[k];
 }
}
extern "C" __global__ __launch_bounds__(THREADS) void custom_upsample_hf_kernel(Params params){if(blockIdx.z==0)up<0,4>(params);else if(blockIdx.z==1)up<1,1>(params);else up<2,3>(params);}
#elif ID==8
__device__ __forceinline__ void central(half* out,const half* a,const half* b,const half* scalar,const half* flow,const half* mask,const half* rgb,int w,int h,float value,half* sm){
 int t=threadIdx.x,p=blockIdx.x*THREADS+t;int x=p%w,y=p/w;
 if(p<w*h){
  #pragma unroll
  for(int branch=0;branch<2;branch++){
   float fx=hr(hr((float)x)+hr(2*__half2float(flow[p*4+branch*2]))),fy=hr(hr((float)y)+hr(2*__half2float(flow[p*4+branch*2+1])));
   int xi=__float2int_rd(fx),yi=__float2int_rd(fy);float dx=hr(fx-hr((float)xi)),dy=hr(fy-hr((float)yi)),ax=hr(1-dx),ay=hr(1-dy);
   float z0=hr(ax*ay),z1=hr(dx*ay),z2=hr(ax*dy),z3=hr(dx*dy);
   int x0=max(0,min(w-1,xi)),x1=max(0,min(w-1,xi+1)),y0=max(0,min(h-1,yi)),y1=max(0,min(h-1,yi+1));const half* in=branch?b:a;
   #pragma unroll
   for(int k=0;k<4;k++){float r=hr(z0*__half2float(in[(y0*w+x0)*4+k]));r=hr(r+hr(z1*__half2float(in[(y0*w+x1)*4+k])));r=hr(r+hr(z2*__half2float(in[(y1*w+x0)*4+k])));r=hr(r+hr(z3*__half2float(in[(y1*w+x1)*4+k])));sm[t*18+branch*4+k]=__float2half_rn(r);}
  }
  uint2 fv=*reinterpret_cast<const uint2*>(flow+p*4);reinterpret_cast<unsigned*>(sm+t*18+8)[0]=fv.x;reinterpret_cast<unsigned*>(sm+t*18+8)[1]=fv.y;
  sm[t*18+12]=mask[p];sm[t*18+13]=scalar[p];
  sm[t*18+14]=rgb[p*3];sm[t*18+15]=rgb[p*3+1];sm[t*18+16]=rgb[p*3+2];sm[t*18+17]=__float2half_rn(value);
 }
 __syncthreads();
 for(int i=t;i<THREADS*18/8;i+=THREADS){int ix=blockIdx.x*(THREADS*18/8)+i;if(ix<(w*h*18)/8)reinterpret_cast<uint4*>(out)[ix]=reinterpret_cast<const uint4*>(sm)[i];}
}
#define ARGS half* out,const half* a,const half* b,const half* scalar,const half* flow,const half* mask,const half* rgb,int w,int h,float value
#define BODY __shared__ __align__(16) half sm[THREADS*18];central(out,a,b,scalar,flow,mask,rgb,w,h,value,sm);
extern "C" __global__ __launch_bounds__(THREADS) void k_central_block_original(ARGS){BODY}
extern "C" __global__ __launch_bounds__(THREADS) void k_central_block(ARGS){BODY}
#endif
