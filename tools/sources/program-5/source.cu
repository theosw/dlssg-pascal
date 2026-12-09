// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#undef NC
#undef CP
#include <cuda_fp16.h>
#ifndef TX
#define TX 8
#endif
#ifndef TY
#define TY 4
#endif
#ifndef THREADS
#define THREADS 128
#endif
#ifndef ID
#define ID 5
#endif
#if ID==2
#define CI 16
#define IC 10
#define CO 32
#define ENTRY custom_block0_convPre_kernel
#elif ID==3
#define CI 32
#define IC 32
#define CO 32
#define ENTRY custom_block0_conv0_c8_kernel
#elif ID==4
#define CI 32
#define IC 32
#define CO 64
#define ENTRY custom_block0_conv1_kernel
#elif ID==6
#define CI 64
#define IC 64
#define CO 32
#define ENTRY custom_block0_conv_bot0_hf_kernel
#elif ID==0
#define CI 32
#define IC 32
#define CO 8
#define ENTRY custom_block0_conv_bot1_hf_kernel
#else
#define CI 64
#define IC 64
#define CO 64
#define ENTRY custom_block0_conv2_kernel
#endif
#ifndef NCH
#define NCH 32
#endif
constexpr int NC=(ID==0?8:NCH),CP=4,GR=NC/CP,NP=TX*TY,PP=NP*GR/THREADS,SP=(TX+2)*(TY+2);
__device__ __forceinline__ float hr(float x){return __half2float(__float2half_rn(x));}
#if ID==0 || ID==6
struct __align__(8) Params { unsigned char data[ID==0?144:96]; };
__device__ __forceinline__ float sample(const half* in,int iw,int ih,int x,int y,int c){
 float fx=(x-.5f)*.5f,fy=(y-.5f)*.5f;
 int x0=max(0,min(iw-1,(int)fx)),y0=max(0,min(ih-1,(int)fy));
 int x1=fx<0?0:min(iw-1,(int)(fx+1)),y1=fy<0?0:min(ih-1,(int)(fy+1));
 float ax=fx-x0,ay=fy-y0,bx=1-ax,by=1-ay;
 float u=hr(hr(bx*__half2float(in[(y0*iw+x0)*IC+c]))+hr(ax*__half2float(in[(y0*iw+x1)*IC+c])));
 float v=hr(hr(bx*__half2float(in[(y1*iw+x0)*IC+c]))+hr(ax*__half2float(in[(y1*iw+x1)*IC+c])));
 return hr(hr(by*u)+hr(ay*v));
}
#endif
extern "C" __global__ __launch_bounds__(THREADS) void ENTRY(
#if ID==0 || ID==6
Params params
#else
const half* w,const half* bias,int co,int kh,int kw,int ci,const half* in,
#if ID==5
const half* skip,
#endif
int batch,int ih,int iw,int channels,half* out,int ob,int oh,int ow,int ocnt
#if ID==5
,int residual
#endif


#endif
){
#if ID==0 || ID==6
 const unsigned char* d=params.data;
 const half* w=*reinterpret_cast<const half* const*>(d),*bias=*reinterpret_cast<const half* const*>(d+8);
#if ID==6
 const half* in=*reinterpret_cast<const half* const*>(d+32);
 half* out=*reinterpret_cast<half* const*>(d+56+8*blockIdx.z);
 int ih=*reinterpret_cast<const int*>(d+44),iw=*reinterpret_cast<const int*>(d+48),oh=*reinterpret_cast<const int*>(d+84),ow=*reinterpret_cast<const int*>(d+88);
#else
 const half* in=*reinterpret_cast<const half* const*>(d+32+8*blockIdx.z);
 half* out=*reinterpret_cast<half* const*>(d+72+24*blockIdx.z);
 int ih=*reinterpret_cast<const int*>(d+60),iw=*reinterpret_cast<const int*>(d+64),oh=*reinterpret_cast<const int*>(d+84+24*blockIdx.z),ow=*reinterpret_cast<const int*>(d+88+24*blockIdx.z);
 int outch=*reinterpret_cast<const int*>(d+92+24*blockIdx.z),first=blockIdx.z==0?0:(blockIdx.z==1?4:5);
#endif
#endif
 __shared__ union {half a[CI][SP];float pool[(ID==5 || ID==6 || ID==0)?1:NP][NC];} scratch;
 auto &a=scratch.a; auto &pool=scratch.pool;
 __shared__ __align__(16) float b[CI][NC];

 int t=threadIdx.x,n0=(t%GR)*CP,p0=t/GR,base=(ID==0?0:blockIdx.z*NC);
 for(int i=t;i<SP*(CI/2);i+=THREADS){int s=i/(CI/2),k=i%(CI/2)*2;int x=blockIdx.x*TX+s%(TX+2)-1,y=blockIdx.y*TY+s/(TX+2)-1;float2 v=make_float2(0,0);
#if ID==0 || ID==6
 if(x>=0&&x<ow&&y>=0&&y<oh){v.x=sample(in,iw,ih,x,y,k);v.y=sample(in,iw,ih,x,y,k+1);}
#else
 if(x>=0&&x<iw&&y>=0&&y<ih&&k<IC)v=__half22float2(*reinterpret_cast<const half2*>(in+(y*iw+x)*IC+k));
#endif
 a[k][s]=__float2half_rn(v.x);a[k+1][s]=__float2half_rn(v.y);}
 float c[PP][CP];
 #pragma unroll
 for(int p=0;p<PP;p++){
 #pragma unroll
 for(int n=0;n<CP;n++)c[p][n]=__half2float(bias[base+n0+n]);}
 #pragma unroll 1
 for(int ky=0;ky<3;ky++){
  #pragma unroll 1
  for(int kx=0;kx<3;kx++){
    __syncthreads();
    for(int i=t;i<CI*NC/2;i+=THREADS){int k=(i/NC)*2,n=i%NC,gn=base+n;
     int wi=(gn/8)*9*CI*8+(ky*3+kx)*CI*8+(k/16)*128+(gn%8)*8+k%8+(k%16/8)*64;
     float2 v=__half22float2(*reinterpret_cast<const half2*>(w+wi));b[k][n]=v.x;b[k+1][n]=v.y;}
    __syncthreads();
   #pragma unroll 1
   for(int cg=0;cg<CI;cg+=16){
    #pragma unroll
    for(int j=0;j<16;j++){int k=cg+(j/4)*2+j%2+(j%4/2)*8; if(ID==2 && k>=IC)continue;float bv[CP];unsigned addr=__cvta_generic_to_shared(&b[k][n0]);asm volatile("ld.shared.v4.f32 {%0,%1,%2,%3}, [%4];":"=f"(bv[0]),"=f"(bv[1]),"=f"(bv[2]),"=f"(bv[3]):"r"(addr):"memory");
     #pragma unroll
     for(int p=0;p<PP;p++){int pos=p0+p*(THREADS/GR);float av=__half2float(a[k][(pos/TX+ky)*(TX+2)+pos%TX+kx]);
      #pragma unroll
      for(int n=0;n<CP;n++)c[p][n]=fmaf(av,bv[n],c[p][n]);}
    }
    #pragma unroll
    for(int p=0;p<PP;p++){
     #pragma unroll
     for(int n=0;n<CP;n++)c[p][n]=c[p][n];}
   }
  }
  __syncthreads();
 }
 #pragma unroll
 for(int p=0;p<PP;p++){int pos=p0+p*(THREADS/GR),x=blockIdx.x*TX+pos%TX,y=blockIdx.y*TY+pos/TX;
  #pragma unroll
  for(int n=0;n<CP;n++){c[p][n]=hr(c[p][n]);float v=fminf(6.f,fmaxf(-6.f,fmaxf(c[p][n],hr(c[p][n]*0.01000213623046875f))));
#if ID==0
   v=c[p][n];if(blockIdx.z!=0)v=fminf(6.f,fmaxf(-6.f,v));
   if(x<ow&&y<oh&&n0+n>=first&&n0+n<first+outch)out[(y*ow+x)*outch+n0+n-first]=__float2half_rn(v);
#elif ID==6
   if(blockIdx.z==0)v=fmaxf(c[p][n],hr(c[p][n]*0.01000213623046875f));
   if(x<ow&&y<oh)out[(y*ow+x)*CO+n0+n]=__float2half_rn(v);
#elif ID==5
   if(x<ow&&y<oh){int idx=(y*ow+x)*CO+base+n0+n;out[idx]=__float2half_rn(v+(residual==1?__half2float(skip[idx]):0.f));}
#else
   pool[pos][n0+n]=v;
#endif
  }
 }
#if ID==2 || ID==3 || ID==4
 __syncthreads();
 for(int i=t;i<(TX/2)*(TY/2)*NC;i+=THREADS){int n=i%NC,s=i/NC,px=(s%(TX/2))*2,py=s/(TX/2)*2,x=(blockIdx.x*TX+px)/2,y=(blockIdx.y*TY+py)/2;float v=hr(pool[py*TX+px][n]+pool[py*TX+px+1][n]);v=hr(v+pool[(py+1)*TX+px][n]);v=hr(v+pool[(py+1)*TX+px+1][n]);if(x<ow&&y<oh)out[(y*ow+x)*CO+base+n]=__float2half_rn(v*0.25f);}
#endif
}
