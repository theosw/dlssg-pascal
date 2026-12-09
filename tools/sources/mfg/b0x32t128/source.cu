// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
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
constexpr int NC=(ID==0?4:32),CP=4,GR=NC/CP,NP=TX*TY,PP=NP*GR/THREADS,SP=(TX+2)*(TY+2);
__device__ __forceinline__ float hr(float x){return __half2float(__float2half_rn(x));}
#if ID==0 || ID==6
struct __align__(8) Params { unsigned char data[144]; };
__device__ __forceinline__ float sample(const half* in,int iw,int ih,int x,int y,int c){
 float fx=(x-.5f)*.5f,fy=(y-.5f)*.5f;
 int x0=max(0,min(iw-1,(int)fx)),y0=max(0,min(ih-1,(int)fy));
 int x1=fx<0?0:min(iw-1,(int)(fx+1)),y1=fy<0?0:min(ih-1,(int)(fy+1));
 float ax=fx-x0,ay=fy-y0,bx=1-ax,by=1-ay;
 float u=bx*__half2float(in[(y0*iw+x0)*IC+c])+ax*__half2float(in[(y0*iw+x1)*IC+c]);
 float v=bx*__half2float(in[(y1*iw+x0)*IC+c])+ax*__half2float(in[(y1*iw+x1)*IC+c]);
 return hr(by*u+ay*v);
}
#endif

// Each branch computes exactly the channels that its provider output owns.
template<int BR,int OUT> __device__ __forceinline__ void branch0(Params params,half (&a)[32][SP],float (&b)[9][32][4]) {
 const unsigned char* d=params.data;
 const half* w=*reinterpret_cast<const half* const*>(d),*bias=*reinterpret_cast<const half* const*>(d+8);
 const half* in=*reinterpret_cast<const half* const*>(d+32+8*BR);
 half* out=*reinterpret_cast<half* const*>(d+72+24*BR);
 int ih=*reinterpret_cast<const int*>(d+60),iw=*reinterpret_cast<const int*>(d+64),oh=*reinterpret_cast<const int*>(d+84+24*BR),ow=*reinterpret_cast<const int*>(d+88+24*BR);
 constexpr int FIRST=BR==0?0:(BR==1?4:5),PIX=TX*TY/THREADS;
 int t=threadIdx.x;
 constexpr int qw=(TX+2)/2, qh=(TY+2)/2;
 for(int i=t;i<qw*qh*(32/2);i+=THREADS) {
    int pair=i%(32/2), u=(i/(32/2))%qw, v=i/(32/2*qw);
    int bx=blockIdx.x*TX, by=blockIdx.y*TY;
    int ix=bx/2+u-1, iy=by/2+v-1;
    int x0=max(0,min(iw-1,ix)), x1=max(0,min(iw-1,ix+1));
    int y0=max(0,min(ih-1,iy)), y1=max(0,min(ih-1,iy+1));
    auto load=[&](int xx,int yy){return __half22float2(__ldg(reinterpret_cast<const half2*>(in+(yy*iw+xx)*32)+pair));};
    float2 tl=load(x0,y0), tr=load(x1,y0), bl=load(x0,y1), br=load(x1,y1);
    #pragma unroll
    for(int px=0;px<2;++px) {
        float dx=(bx+u*2+px==1)?-.25f:(px?.75f:.25f);
        float2 top=make_float2((1-dx)*tl.x+dx*tr.x,(1-dx)*tl.y+dx*tr.y);
        float2 bot=make_float2((1-dx)*bl.x+dx*br.x,(1-dx)*bl.y+dx*br.y);
        #pragma unroll
        for(int py=0;py<2;++py) {
            float dy=(by+v*2+py==1)?-.25f:(py?.75f:.25f);
            int x=u*2+px,y=v*2+py;
            half2 value=__floats2half2_rn((1-dy)*top.x+dy*bot.x,(1-dy)*top.y+dy*bot.y);
            if(unsigned(bx+x-1)>=ow || unsigned(by+y-1)>=oh) value=__float2half2_rn(0);
            a[2*pair][y*(TX+2)+x]=__low2half(value); a[2*pair+1][y*(TX+2)+x]=__high2half(value);
        }
    }
 }
 for(int i=t;i<9*32*OUT;i+=THREADS){int n=i%OUT,k=i/OUT%32,q=i/(OUT*32),gn=FIRST+n;int wi=q*32*8+(k/16)*128+gn*8+k%8+(k%16/8)*64;b[q][k][n]=__half2float(w[wi]);}
 __syncthreads();
 float c[PIX][OUT];
 #pragma unroll
 for(int p=0;p<PIX;p++){
 #pragma unroll
 for(int n=0;n<OUT;n++)c[p][n]=__half2float(bias[FIRST+n]);}
 #pragma unroll 1
 for(int q=0;q<9;q++){
 #pragma unroll 1
 for(int cg=0;cg<32;cg+=16){
 #pragma unroll
 for(int j=0;j<16;j++){int k=cg+(j/4)*2+j%2+(j%4/2)*8;float bv[OUT];
 #pragma unroll
 for(int n=0;n<OUT;n++)bv[n]=b[q][k][n];
 #pragma unroll
 for(int p=0;p<PIX;p++){int pos=t+p*THREADS;float av=__half2float(a[k][(pos/TX+q/3)*(TX+2)+pos%TX+q%3]);
 #pragma unroll
 for(int n=0;n<OUT;n++)c[p][n]=fmaf(av,bv[n],c[p][n]);}}
 #pragma unroll
 for(int p=0;p<PIX;p++){
 #pragma unroll
 for(int n=0;n<OUT;n++)c[p][n]=hr(c[p][n]);}}
 }
 #pragma unroll
 for(int p=0;p<PIX;p++){int pos=t+p*THREADS,x=blockIdx.x*TX+pos%TX,y=blockIdx.y*TY+pos/TX;if(x<ow&&y<oh){
 #pragma unroll
 for(int n=0;n<OUT;n++){float v=c[p][n];if(BR!=0)v=fminf(6.f,fmaxf(-6.f,v));out[(y*ow+x)*OUT+n]=__float2half_rn(v);}}}
}
extern "C" __global__ __launch_bounds__(THREADS) void custom_block0_conv_bot1_hf_kernel(Params params){
 __shared__ half a[32][SP];__shared__ float b[9][32][4];
 if(blockIdx.z==0)branch0<0,4>(params,a,b);else if(blockIdx.z==1)branch0<1,1>(params,a,b);else branch0<2,3>(params,a,b);
}
