// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
// DL1 research. F(2x2,3x3), original provider ABI and weight layout.
#include <cuda_fp16.h>
#ifndef NTX
#define NTX 8
#endif
#ifndef NTY
#define NTY 2
#endif
#ifndef NC
#define NC 32
#endif
#ifndef KC
#define KC 8
#endif
#ifndef CP
#define CP 4
#endif
#ifndef THREADS
#define THREADS 256
#endif
#ifndef MINBLOCKS
#define MINBLOCKS 1
#endif
#ifndef PAD
#define PAD 4
#endif
constexpr int NT=NTX*NTY, QTHREADS=THREADS/16, NG=NC/CP, TP=QTHREADS/NG, PP=NT/TP;
constexpr int OUTNT=16, AS=16*KC*(NT+PAD), BS=16*KC*(NC+PAD), MS=16*OUTNT*NC;
static_assert(THREADS%16==0 && QTHREADS%NG==0 && NT%TP==0 && PP%4==0,"tile");
__device__ __forceinline__ void bt(const float* d,float* v){
 v[0]=d[0]-d[2];v[1]=d[1]+d[2];v[2]=d[2]-d[1];v[3]=d[1]-d[3];
}
__device__ __forceinline__ void gg(const float* d,float* v){
 v[0]=d[0];v[1]=0.5f*(d[0]+d[1]+d[2]);v[2]=0.5f*(d[0]-d[1]+d[2]);v[3]=d[2];
}
__device__ __forceinline__ void ld4(const float* p,float* v){
 unsigned a=__cvta_generic_to_shared(p);
 asm volatile("ld.shared.v4.f32 {%0,%1,%2,%3}, [%4];":"=f"(v[0]),"=f"(v[1]),"=f"(v[2]),"=f"(v[3]):"r"(a):"memory");
}
extern "C" __global__ __launch_bounds__(THREADS,MINBLOCKS) void k_conv_fp16_nhwc(
 const half* __restrict__ w,const half* __restrict__ in,int iw,int ih,int pw,int ph,
 half* __restrict__ out,int ow,int oh){
 __shared__ __align__(16) float scratch[(AS+BS>MS)?AS+BS:MS];
 float* a=scratch;float* b=scratch+AS;
 int t=threadIdx.x,q=t/QTHREADS,n=(t%NG)*CP,p0=((t%QTHREADS)/NG)*PP;
 float acc[PP][CP]={};
 #pragma unroll 1
 int groups;
  // P52 zero-fills lanes 40..47. Standalone and other producers may supply data.
  // Inspect every in-bounds input in the tile's 3x3-convolution footprint.
  {
   constexpr int W=2*NTX+2, H=2*NTY+2;
   unsigned bits=0;
   for(int i=t;i<W*H;i+=THREADS){
    int x=int(blockIdx.x)*(2*NTX)+i%W-1;
    int y=int(blockIdx.y)*(2*NTY)+i/W-1;
    if(unsigned(x)<unsigned(iw) && unsigned(y)<unsigned(ih)){
     uint4 packet=*reinterpret_cast<const uint4*>(in+(y*iw+x)*CI+40);
     bits|=packet.x|packet.y|packet.z|packet.w;
    }
   }
   groups=__syncthreads_or(bits!=0)?CI:40;
  } for(int cg=0;cg<groups;cg+=KC){
  for(int i=t;i<NT*KC;i+=THREADS){
   int tile=i/KC,k=i%KC,x=blockIdx.x*(2*NTX)+2*(tile%NTX)-1,y=blockIdx.y*(2*NTY)+2*(tile/NTX)-1;
   float mid[4][4];
   #pragma unroll
   for(int yy=0;yy<4;yy++){
    float d[4],v[4];
    #pragma unroll
    for(int xx=0;xx<4;xx++)d[xx]=(x+xx>=0&&x+xx<iw&&y+yy>=0&&y+yy<ih)?__half2float(in[((y+yy)*iw+x+xx)*CI+cg+k]):0.0f;
    bt(d,v);
    #pragma unroll
    for(int xx=0;xx<4;xx++)mid[yy][xx]=v[xx];
   }
   #pragma unroll
   for(int xx=0;xx<4;xx++){
    float d[4],v[4];
    #pragma unroll
    for(int yy=0;yy<4;yy++)d[yy]=mid[yy][xx];
    bt(d,v);
    #pragma unroll
    for(int yy=0;yy<4;yy++)a[((yy*4+xx)*KC+k)*(NT+PAD)+tile]=v[yy];
   }
  }
  for(int i=t;i<NC*KC;i+=THREADS){
   int nn=i/KC,k=i%KC,oc=blockIdx.z*NC+nn,ci=cg+k,kk=ci%16;
   int wi=(oc/8)*(CI*72)+(ci/16)*128+(oc%8)*16+((kk%8)/2)*4+(kk/8)*2+kk%2;
   float mid[3][4];
   #pragma unroll
   for(int yy=0;yy<3;yy++){
    float d[3],v[4];
    #pragma unroll
    for(int xx=0;xx<3;xx++)d[xx]=__half2float(w[wi+(yy*3+xx)*CI*8]);
    gg(d,v);
    #pragma unroll
    for(int xx=0;xx<4;xx++)mid[yy][xx]=v[xx];
   }
   #pragma unroll
   for(int xx=0;xx<4;xx++){
    float d[3],v[4];
    #pragma unroll
    for(int yy=0;yy<3;yy++)d[yy]=mid[yy][xx];
    gg(d,v);
    #pragma unroll
    for(int yy=0;yy<4;yy++)b[((yy*4+xx)*KC+k)*(NC+PAD)+nn]=v[yy];
   }
  }
  __syncthreads();
  #pragma unroll
  for(int k=0;k<KC;k++){
   float av[PP],bv[CP];
   #pragma unroll
   for(int p=0;p<PP;p+=4)ld4(a+(q*KC+k)*(NT+PAD)+p0+p,av+p);
   #pragma unroll
   for(int c=0;c<CP;c+=4)ld4(b+(q*KC+k)*(NC+PAD)+n+c,bv+c);
   #pragma unroll
   for(int p=0;p<PP;p++){
    #pragma unroll
    for(int c=0;c<CP;c++)acc[p][c]=fmaf(av[p],bv[c],acc[p][c]);
   }
  }
  __syncthreads();
 }
 #pragma unroll
 for(int batch=0;batch<NT;batch+=OUTNT){
  #pragma unroll
  for(int p=0;p<PP;p++)if(p0+p>=batch&&p0+p<batch+OUTNT){
   #pragma unroll
   for(int c=0;c<CP;c++)scratch[(q*OUTNT+p0+p-batch)*NC+n+c]=acc[p][c];
  }
  __syncthreads();
 for(int i=t;i<OUTNT*NC;i+=THREADS){
  int tile=i/NC+batch,mt=i/NC,oc=i%NC,nn=blockIdx.z*NC+oc,x=blockIdx.x*(2*NTX)+2*(tile%NTX),y=blockIdx.y*(2*NTY)+2*(tile/NTX);
  float mid[2][4];
  #pragma unroll
  for(int xx=0;xx<4;xx++){
   float v0=scratch[((0*4+xx)*OUTNT+mt)*NC+oc],v1=scratch[((1*4+xx)*OUTNT+mt)*NC+oc];
   float v2=scratch[((2*4+xx)*OUTNT+mt)*NC+oc],v3=scratch[((3*4+xx)*OUTNT+mt)*NC+oc];
   mid[0][xx]=v0+v1+v2;mid[1][xx]=v1-v2-v3;
  }
  float bias=__half2float(w[CI*CO*18+(nn/8)*128+nn%8]);
  #pragma unroll
  for(int yy=0;yy<2;yy++){
   float v[2]={mid[yy][0]+mid[yy][1]+mid[yy][2]+bias,mid[yy][1]-mid[yy][2]-mid[yy][3]+bias};
   #pragma unroll
   for(int xx=0;xx<2;xx++)if(x+xx<ow&&y+yy<oh){float z=__half2float(__float2half_rn(v[xx]));out[((y+yy)*ow+x+xx)*CO+nn]=__float2half_rn(z<0?z*0.01000213623046875f:z);}
  }
 }
 __syncthreads();
 }
}
