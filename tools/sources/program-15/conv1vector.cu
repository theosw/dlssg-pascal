// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#include <cuda_fp16.h>
__device__ unsigned bits(half2 h){__half2_raw r=h;return unsigned(r.x)|(unsigned(r.y)<<16);}
#ifndef TX
#define TX 8
#endif
#ifndef TY
#define TY 8
#endif
#ifndef CP
#define CP 4
#endif
#ifndef THREADS
#define THREADS 128
#endif
#ifndef ROUND
#define ROUND 1
#endif
#ifndef KU
#define KU 16
#endif
#ifndef NC
#define NC 32
#endif
constexpr int NP=TX*TY, GROUPS=NC/CP, PP=NP*GROUPS/THREADS, SP=TX*TY;
extern "C" __global__ __launch_bounds__(THREADS) void k_conv_fp16_nhwc(const half* __restrict__ w, const half* __restrict__ in, int iw,int ih,half* __restrict__ out,int ow,int oh){
 __shared__ __align__(16) float a[16][SP];
 __shared__ __align__(16) float b[1][16][NC];
 int t=threadIdx.x, oc=(t%GROUPS)*CP, p0=(t/GROUPS)*PP;
 float c[PP][CP];
 #pragma unroll
 for(int p=0;p<PP;p++){
  #pragma unroll
  for(int n=0;n<CP;n++) c[p][n]=__half2float(w[CI*CO*2+((oc+n+blockIdx.z*NC)/8)*128+(oc+n)%8]);
 }
 #pragma unroll 1
 for(int cg=0;cg<CI/16;cg++){
  for(int i=t;i<8*SP;i+=THREADS){int k=(i%8)*2,s=i/8,x=blockIdx.x*TX+s%TX,y=blockIdx.y*TY+s/TX;
   float2 v=make_float2(0,0);if(x>=0&&x<iw&&y>=0&&y<ih) v=__half22float2(*reinterpret_cast<const half2*>(in+(y*iw+x)*CI+cg*16+k));
   a[k][s]=v.x; a[k+1][s]=v.y;
  }
  for(int i=t;i<8*NC;i+=THREADS){int pair=i%8,n=(i/8)%8+(i/64)*8,q=0,ky=q/3,kx=q%3,k=(pair/2)*2+(pair%2)*8;
   int nn=n+blockIdx.z*NC; int wi=(nn/8)*(CI*8)+cg*128+(nn%8)*16+pair*2;
   float2 v=__half22float2(*reinterpret_cast<const half2*>(w+wi));
   b[kx*3+ky][k][n]=v.x;b[kx*3+ky][k+1][n]=v.y;
  }
  __syncthreads();
  #pragma unroll 1
  for(int xy=0;xy<1;xy++){
   #pragma unroll KU
   for(int j=0;j<16;j++){
    int k=(j/4)*2+(j%2)+(j%4/2)*8;
    float bv[CP];
    #if CP == 4
    unsigned addr=__cvta_generic_to_shared(&b[xy][k][oc]);
    asm volatile("ld.shared.v4.f32 {%0,%1,%2,%3}, [%4];" : "=f"(bv[0]),"=f"(bv[1]),"=f"(bv[2]),"=f"(bv[3]) : "r"(addr) : "memory");
    #else
    #pragma unroll
    for(int n=0;n<CP;n++) bv[n]=b[xy][k][oc+n];
    #endif
    float av[PP];
    #pragma unroll
    for(int v=0;v<PP/4;v++){
     unsigned ap=__cvta_generic_to_shared(&a[k][p0+v*4]);
     asm volatile("ld.shared.v4.f32 {%0,%1,%2,%3}, [%4];" : "=f"(av[v*4]),"=f"(av[v*4+1]),"=f"(av[v*4+2]),"=f"(av[v*4+3]) : "r"(ap) : "memory");
    }
    #pragma unroll
    for(int p=0;p<PP;p++){
     #pragma unroll
     for(int n=0;n<CP;n++)c[p][n]=fmaf(av[p],bv[n],c[p][n]);
    }
   }
   #if ROUND
   #pragma unroll
   for(int p=0;p<PP;p++){
    #pragma unroll
    for(int n=0;n<CP;n++)c[p][n]=__half2float(__float2half_rn(c[p][n]));
   }
   #endif
  }
  __syncthreads();
 }
 #pragma unroll
 for(int p=0;p<PP;p++){int pos=p0+p,x=blockIdx.x*TX+pos%TX,y=blockIdx.y*TY+pos/TX;
  if(x<ow&&y<oh){
   float v[4];
   #pragma unroll
   for(int n=0;n<4;n++){v[n]=c[p][n];if(ACT && v[n]<0)v[n]*=0.01000213623046875f;}
   uint2 packed=make_uint2(bits(__floats2half2_rn(v[0],v[1])),bits(__floats2half2_rn(v[2],v[3])));
   *reinterpret_cast<uint2*>(out+(y*ow+x)*CO+blockIdx.z*NC+oc)=packed;
  }
 }
}
