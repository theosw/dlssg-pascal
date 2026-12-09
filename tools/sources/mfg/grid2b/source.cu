// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
// Pool, residual or upsample convolutions, with four spatial accumulators
// for each output channel. Each shared vector spans four quadrants of the CTA.
#include <cuda_fp16.h>
#if ID==2
#define ENTRY custom_block0_convPre_kernel
#elif ID==3
#define ENTRY custom_block0_conv0_c8_kernel
#elif ID==4
#define ENTRY custom_block0_conv1_kernel
#elif ID==5
#define ENTRY custom_block0_conv2_kernel
#elif ID==10
#define ENTRY custom_block1_conv1_kernel
#elif ID==11
#define ENTRY custom_block1_conv2_kernel
#else
#define ENTRY custom_block1_conv_bot0_hf_kernel
#endif
constexpr int IC=ID==2?10:ID==5?64:ID==10?16:32;
constexpr int PAD=ID==2?16:IC;
constexpr int CO=ID==4||ID==5?64:ID==12?48:32;
constexpr int X=TX/2,Y=TY/2, groups=NC/CP, threads=X*Y*groups/ROWS;
constexpr bool pool=ID==2||ID==3||ID==4||ID==10;
__device__ __forceinline__ float hr(float x){return __half2float(__float2half_rn(x));}
struct __align__(8) Params {unsigned char data[96];};
extern "C" __global__ __launch_bounds__(threads) void ENTRY(
#if ID==12
Params params
#else
const half* weights,const half* bias,int co,int kh,int kw,int ci,const half* input,
#if ID==5 || ID==11
const half* skip,
#endif
int batch,int ih,int iw,int channelsIn,half* output,int ob,int oh,int ow,int channelsOut
#if ID==5 || ID==11
,int residual
#endif
#endif
){
#if ID==12
#define PTR(i) (*reinterpret_cast<half* const*>(params.data+(i)))
#define INT(i) (*reinterpret_cast<const int*>(params.data+(i)))
 const half *weights=PTR(0), *bias=PTR(8), *input=PTR(32);
 int ih=INT(44),iw=INT(48),oh=INT(84),ow=INT(88);
#endif
 const int t=threadIdx.x,bx=blockIdx.x*TX,by=blockIdx.y*TY;
 const int group=t%groups, base=blockIdx.z*NC, oc=base+group;
 const int u=t/groups%X, v=t/groups/X;
 __shared__ union {float4 a[Y+2][X+2][IC+1]; half p[pool?TX*TY*NC:1];} shared;
 for(int i=t;i<(X+2)*(Y+2)*IC;i+=threads){
    int k=i%IC, x=i/IC%(X+2)-1,y=i/(IC*(X+2))-1;
    float a[4];
    #pragma unroll
    for(int j=0;j<4;j++){
        int gx=bx+x+(j%2)*X, gy=by+y+(j/2)*Y;
#if ID==12
        int ix=(gx-1)>>1,iy=(gy-1)>>1;
        int x0=max(0,min(iw-1,ix)),x1=max(0,min(iw-1,ix+1));
        int y0=max(0,min(ih-1,iy)),y1=max(0,min(ih-1,iy+1));
        float dx=(gx&1)?.25f:.75f,dy=(gy&1)?.25f:.75f;
        auto load=[&](int xx,int yy){return __half2float(input[(yy*iw+xx)*IC+k]);};
        float tl=load(x0,y0),tr=load(x1,y0),bl=load(x0,y1),br=load(x1,y1);
        float top=fmaf(dx,tr-tl,tl),bot=fmaf(dx,br-bl,bl);
        a[j]=(unsigned(gx)<ow && unsigned(gy)<oh)?hr(fmaf(dy,bot-top,top)):0;
#else
        a[j]=(unsigned(gx)<iw && unsigned(gy)<ih)?__half2float(input[(gy*iw+gx)*IC+k]):0;
#endif
    }
    shared.a[y+1][x+1][k]=make_float4(a[0],a[1],a[2],a[3]);
 }
 __syncthreads();
 float acc[ROWS][CP][4];
 #pragma unroll
 for(int r=0;r<ROWS;r++)
  #pragma unroll
  for(int n=0;n<CP;n++)
   #pragma unroll
   for(int j=0;j<4;j++)acc[r][n][j]=__half2float(bias[oc+n*groups]);
 #pragma unroll 1
 for(int q=0;q<9;q++){
  #pragma unroll UNROLLG
  for(int g=0;g<PAD;g+=16){
   float b[CP][16];
   #pragma unroll
   for(int n=0;n<CP;n++){
    int ch=oc+n*groups;
    #pragma unroll
    for(int h=0;h<2;h++){
     int offset=((ch/8)*9+q)*PAD*8+(g/8+h)*64+ch%8*8;
     uint4 raw=__ldg(reinterpret_cast<const uint4*>(weights+offset));
     unsigned words[4]={raw.x,raw.y,raw.z,raw.w};
     #pragma unroll
     for(int j=0;j<4;j++){float2 p=__half22float2(*reinterpret_cast<half2*>(&words[j]));b[n][h*8+j*2]=p.x;b[n][h*8+j*2+1]=p.y;}
    }
   }
   #pragma unroll
   for(int j=0;j<16;j++){
    int k=j/4*2+j%2+(j%4/2)*8;
    if(g+k<IC){
     #pragma unroll
     for(int r=0;r<ROWS;r++){
      float4 a=shared.a[v+r*(Y/ROWS)+q/3][u+q%3][g+k];
      float vals[]={a.x,a.y,a.z,a.w};
      #pragma unroll
      for(int n=0;n<CP;n++)
       #pragma unroll
       for(int p=0;p<4;p++)acc[r][n][p]=fmaf(vals[p],b[n][k],acc[r][n][p]);
     }
    }
   }
   if(ID==3||ID==4){
    #pragma unroll
    for(int r=0;r<ROWS;r++)
     #pragma unroll
     for(int n=0;n<CP;n++)
      #pragma unroll
      for(int p=0;p<4;p++)acc[r][n][p]=hr(acc[r][n][p]);
   }
  }
 }
 if(pool)__syncthreads();
 #pragma unroll
 for(int r=0;r<ROWS;r++)
  #pragma unroll
  for(int n=0;n<CP;n++)
   #pragma unroll
   for(int p=0;p<4;p++){
    int lx=u+(p%2)*X,ly=v+r*(Y/ROWS)+(p/2)*Y, ch=oc+n*groups;
    float z=acc[r][n][p];
    if(ID<9)z=hr(z);
    z=fmaxf(z,ID<9?hr(z*.01000213623046875f):z*.01000213623046875f);
    if(ID!=12)z=fminf(6.f,fmaxf(-6.f,z));
    if(pool)shared.p[(ly*TX+lx)*NC+ch-base]=__float2half_rn(z);
#if ID==11 || ID==5
    else if(bx+lx<ow && by+ly<oh){int a=((by+ly)*ow+bx+lx)*CO+ch;output[a]=__float2half_rn(z+(residual==1?__half2float(skip[a]):0.f));}
#elif ID==12
    else if(bx+lx<ow && by+ly<oh)PTR(56+8*(ch/16))[((by+ly)*ow+bx+lx)*16+ch%16]=__float2half_rn(z);
#endif
   }
#if ID<5 || ID==10
 __syncthreads();
 for(int i=t;i<X*Y*NC;i+=threads){
  int x=i/NC%X,y=i/(NC*X),n=i%NC,at=(y*2*TX+2*x)*NC+n;
  float s=hr(__half2float(shared.p[at])+__half2float(shared.p[at+NC]));
  s=hr(s+__half2float(shared.p[at+TX*NC]));
  s=hr(s+__half2float(shared.p[at+(TX+1)*NC]));
  if(bx/2+x<ow && by/2+y<oh)output[((by/2+y)*ow+bx/2+x)*CO+base+n]=__float2half_rn(s*.25f);
 }
#endif
}
