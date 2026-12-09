// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
// DL2 research. F(4x4,3x3), FP32 transforms and channel reduction.
#include <cuda_fp16.h>
#ifndef ID
#define ID 11
#endif
#ifndef TX
#define TX 16
#endif
#ifndef TY
#define TY 8
#endif
#ifndef THREADS
#define THREADS 256
#endif
#ifndef NC
#define NC 32
#endif
#ifndef KB
#define KB 8
#endif
#ifndef CP
#define CP 1
#endif
#ifndef KU
#define KU 1
#endif
#if ID==2
#define IC 10
#define CI 16
#define CO 32
#define ENTRY custom_block0_convPre_kernel
#elif ID==3
#define IC 32
#define CI 32
#define CO 32
#define ENTRY custom_block0_conv0_c8_kernel
#elif ID==4
#define IC 32
#define CI 32
#define CO 64
#define ENTRY custom_block0_conv1_kernel
#elif ID==5
#define IC 64
#define CI 64
#define CO 64
#define ENTRY custom_block0_conv2_kernel
#elif ID==6
#define IC 64
#define CI 64
#define CO 96
#define ENTRY custom_block0_conv_bot0_hf_kernel
#elif ID==0
#define IC 32
#define CI 32
#define CO 8
#define ENTRY custom_block0_conv_bot1_hf_kernel
#elif ID==9
#define IC 18
#define CI 18
#define CO 16
#define ENTRY custom_block1_conv0_kernel
#elif ID==10
#define IC 16
#define CI 16
#define CO 32
#define ENTRY custom_block1_conv1_kernel
#elif ID==11
#define IC 32
#define CI 32
#define CO 32
#define ENTRY custom_block1_conv2_kernel
#elif ID==12
#define IC 32
#define CI 32
#define CO 48
#define ENTRY custom_block1_conv_bot0_hf_kernel
#elif ID==13
#define IC 16
#define CI 16
#define CO 8
#define ENTRY custom_block1_conv_bot1_hf_kernel
#endif
constexpr int NT=TX*TY/4, G=NC/CP, PP=NT*G/THREADS;
static_assert(TX%4==0 && TY%2==0 && THREADS%G==0 && NT*G%THREADS==0 && PP>0,"exact tile coverage");
__device__ __forceinline__ float hr(float x){return __half2float(__float2half_rn(x));}
__device__ __forceinline__ float sample(const half* in,int iw,int ih,int x,int y,int k){
 float fx=x*.5f-.25f,fy=y*.5f-.25f;
 int x0=max(0,min(iw-1,(int)fx)),x1=fx<0?0:min(iw-1,(int)(fx+1));
 int y0=max(0,min(ih-1,(int)fy)),y1=fy<0?0:min(ih-1,(int)(fy+1));
 float dx=fx-x0,dy=fy-y0;
 float a=__half2float(in[(y0*iw+x0)*IC+k]),b=__half2float(in[(y0*iw+x1)*IC+k]);
 float c=__half2float(in[(y1*iw+x0)*IC+k]),d=__half2float(in[(y1*iw+x1)*IC+k]);
 if(ID==6){float top=hr(hr((1-dx)*a)+hr(dx*b)),bot=hr(hr((1-dx)*c)+hr(dx*d));return hr(hr((1-dy)*top)+hr(dy*bot));}
 if(ID==0){float top=(1-dx)*a+dx*b,bot=(1-dx)*c+dx*d;return hr((1-dy)*top+dy*bot);}
 float top=fmaf(dx,b-a,a),bot=fmaf(dx,d-c,c);return hr(fmaf(dy,bot-top,top));
}
__device__ __forceinline__ int wi(int oc,int k,int q){
 if(ID==9)return (oc*9+q)*IC+k;
 return (oc/8)*9*CI*8+q*CI*8+(k/16)*128+(k%16/8)*64+(oc%8)*8+k%8;
}
#if ID==0 || ID==6 || ID==12 || ID==13
struct __align__(8) Params {unsigned char data[ID==0?144:ID==13?152:96];};
#endif
extern "C" __global__ __launch_bounds__(THREADS) void ENTRY(
#if ID==0 || ID==6 || ID==12 || ID==13
 Params params
#else
 const half* w,const half* bias,int co,int kh,int kw,int ci,const half* in,
#if ID==5 || ID==11
 const half* skip,
#endif
 int batch,int ih,int iw,int channels,half* out,int ob,int oh,int ow,int ocnt
#if ID==5 || ID==11
 ,int residual
#endif
#endif
){
 int branch=blockIdx.z;
#if ID==0 || ID==6 || ID==12 || ID==13
 const unsigned char* d=params.data;
#define PTR(o) (*reinterpret_cast<half* const*>(d+(o)))
#define INT(o) (*reinterpret_cast<const int*>(d+(o)))
 const half* w=PTR(0),*bias=PTR(8);
#if ID==6 || ID==12
 const half* in=PTR(32);half* out=PTR(56);half* outB=PTR(64);half* outC=PTR(72);
 int iw=INT(48),ih=INT(44),ow=INT(88),oh=INT(84);
#elif ID==0
 const half* in=PTR(32+8*branch);half* out=PTR(72+24*branch);
 int iw=INT(64),ih=INT(60),ow=INT(88+24*branch),oh=INT(84+24*branch);
#else
 const half* in=PTR(32+8*branch),*skip=PTR(56+8*branch);half* out=PTR(96);
 int iw=INT(88),ih=INT(84),ow=INT(112+16*branch),oh=INT(108+16*branch);
#endif
#endif
 constexpr bool POOL=ID==2||ID==3||ID==4||ID==9||ID==10;
 constexpr bool UP=ID==0||ID==6||ID==12||ID==13;
 int cw=UP?ow:iw,ch=UP?oh:ih;
 int base=(ID==0||ID==13)?(branch==0?0:4):branch*NC;
 __shared__ float2 u[3][KB][3][NC];
 __shared__ union {float2 v[TY+2][TX/4][3][KB];half pool[POOL?TX*TY*NC:1];} scratch;
 auto &v=scratch.v;auto &pool=scratch.pool;
 int t=threadIdx.x,oc=t%G,tp=t/G;
 float accum[PP][CP][6];
 #pragma unroll
 for(int p=0;p<PP;p++){
  #pragma unroll
  for(int n=0;n<CP;n++){
   #pragma unroll
   for(int q=0;q<6;q++)accum[p][n][q]=0;
  }
 }
 #pragma unroll 1
 for(int kb=0;kb<IC;kb+=KB){
  for(int i=t;i<3*KB*NC;i+=THREADS){int k=i%KB,n=(i/KB)%NC,y=i/(KB*NC);float a[3];
   #pragma unroll
   for(int x=0;x<3;x++)a[x]=(kb+k<IC && base+n<CO)?__half2float(w[wi(base+n,kb+k,y*3+x)]):0;
   int nn=n ^ ((k%(NC/4))*4);
   u[y][k][0][nn].x=a[0]*.25f;
   u[y][k][0][nn].y=(a[0]+a[1]+a[2])*(-1.f/6.f);
   u[y][k][1][nn].x=(a[0]-a[1]+a[2])*(-1.f/6.f);
   u[y][k][1][nn].y=a[0]*(1.f/24.f)+a[1]*(1.f/12.f)+a[2]*(1.f/6.f);
   u[y][k][2][nn].x=a[0]*(1.f/24.f)-a[1]*(1.f/12.f)+a[2]*(1.f/6.f);
   u[y][k][2][nn].y=a[2];
  }
  // Compute each upsampled halo pixel once per CTA/channel stage.
  __shared__ half pixels[TY+2][TX+2][BATCH];
  // One spatial quad per channel pair. Its two rows share both horizontal blends.
  if(kb%BATCH==0){
  constexpr int QW=(TX+2)/2, QH=(TY+2)/2;
  for(int i=t;i<QW*QH*(BATCH/2);i+=THREADS) {
   int k=(i%(BATCH/2))*2, u=i/(BATCH/2)%QW, v=i/(BATCH/2*QW);
   int ix=int(blockIdx.x)*(TX/2)+u-1,iy=int(blockIdx.y)*(TY/2)+v-1;
   int x0=max(0,min(iw-1,ix)),x1=max(0,min(iw-1,ix+1));
   int y0=max(0,min(ih-1,iy)),y1=max(0,min(ih-1,iy+1));
   auto load=[&](int x,int y){return __half22float2(__ldg(reinterpret_cast<const half2*>(in+(y*iw+x)*IC+kb+k)));};
   float2 a=load(x0,y0),b=load(x1,y0),c=load(x0,y1),d=load(x1,y1);
   #pragma unroll
   for(int px=0;px<2;px++){
    int gx=int(blockIdx.x)*TX+u*2+px-1;
    float dx=gx==0?-.25f:(px?.75f:.25f);
    auto blend=[](float l,float r,float frac){return hr(hr((1-frac)*l)+hr(frac*r));};
    float2 top=make_float2(blend(a.x,b.x,dx),blend(a.y,b.y,dx));
    float2 bot=make_float2(blend(c.x,d.x,dx),blend(c.y,d.y,dx));
    #pragma unroll
    for(int py=0;py<2;py++){
     int gy=int(blockIdx.y)*TY+v*2+py-1;
     float dy=gy==0?-.25f:(py?.75f:.25f);
     bool valid=unsigned(gx)<cw && unsigned(gy)<ch;
     pixels[2*v+py][2*u+px][k]=__float2half_rn(valid?blend(top.x,bot.x,dy):0);
     pixels[2*v+py][2*u+px][k+1]=__float2half_rn(valid?blend(top.y,bot.y,dy):0);
    }
   }
  }
  __syncthreads();
  }
  for(int i=t;i<(TY+2)*(TX/4)*KB;i+=THREADS){int k=i%KB,x=(i/KB)%(TX/4),y=i/(KB*(TX/4));int x0=blockIdx.x*TX+x*4-1,gy=blockIdx.y*TY+y-1;float a[6];
   #pragma unroll
   for(int j=0;j<6;j++){a[j]=__half2float(pixels[y][x*4+j][kb%BATCH+k]);}
   v[y][x][0][k].x=4*a[0]-5*a[2]+a[4];
   v[y][x][0][k].y=-4*a[1]-4*a[2]+a[3]+a[4];
   v[y][x][1][k].x=4*a[1]-4*a[2]-a[3]+a[4];
   v[y][x][1][k].y=-2*a[1]-a[2]+2*a[3]+a[4];
   v[y][x][2][k].x=2*a[1]-a[2]-2*a[3]+a[4];
   v[y][x][2][k].y=4*a[1]-5*a[3]+a[5];
  }
  __syncthreads();
  #pragma unroll 1
  for(int ky=0;ky<3;ky++){
   #pragma unroll KU
   for(int k=0;k<KB;k++){
    #pragma unroll
    for(int q=0;q<3;q++){
     float2 b[CP];
     #pragma unroll
     for(int n=0;n<CP;n++) b[n]=u[ky][k][q][(oc+n*G)^((k%(NC/4))*4)];
     #pragma unroll
     for(int p=0;p<PP;p++){
      int pos=tp+p*(THREADS/G);
      float2 a=v[pos/(TX/4)+ky][pos%(TX/4)][q][k];
      #pragma unroll
      for(int n=0;n<CP;n++){
       accum[p][n][2*q]=fmaf(a.x,b[n].x,accum[p][n][2*q]);
       accum[p][n][2*q+1]=fmaf(a.y,b[n].y,accum[p][n][2*q+1]);
      }
     }
    }
   }
  }
  __syncthreads();
 }
 #pragma unroll
 for(int p=0;p<PP;p++){int pos=tp+p*(THREADS/G),x0=blockIdx.x*TX+(pos%(TX/4))*4,y=blockIdx.y*TY+pos/(TX/4);
  #pragma unroll
  for(int n=0;n<CP;n++){int cn=base+oc+n*G;float z[4],b=__half2float(bias[cn]);
   z[0]=accum[p][n][0]+accum[p][n][1]+accum[p][n][2]+accum[p][n][3]+accum[p][n][4]+b;
   z[1]=accum[p][n][1]-accum[p][n][2]+2*(accum[p][n][3]-accum[p][n][4])+b;
   z[2]=accum[p][n][1]+accum[p][n][2]+4*(accum[p][n][3]+accum[p][n][4])+b;
   z[3]=accum[p][n][1]-accum[p][n][2]+8*(accum[p][n][3]-accum[p][n][4])+accum[p][n][5]+b;
   #pragma unroll
   for(int j=0;j<4;j++){int x=x0+j;float a=z[j];
    if(ID<9)a=hr(a);
    if(ID!=0 && ID!=13)a=fmaxf(a,ID<9?hr(a*.01000213623046875f):a*.01000213623046875f);
    if(POOL||ID==5||ID==11||(ID==6&&cn>=32)||(ID==0&&branch!=0))a=fminf(6.f,fmaxf(-6.f,a));
    if(POOL)pool[((pos/(TX/4))*TX+(pos%(TX/4))*4+j)*NC+oc+n*G]=__float2half_rn(a);
    else if(x<ow&&y<oh){
#if ID==5 || ID==11
     int ix=(y*ow+x)*CO+cn;out[ix]=__float2half_rn(a+(residual==1?__half2float(skip[ix]):0.f));
#elif ID==6 || ID==12
     constexpr int BC=CO/3;half* dst=cn<BC?out:cn<2*BC?outB:outC;dst[(y*ow+x)*BC+cn%BC]=__float2half_rn(a);
#elif ID==0 || ID==13
     int first=branch==0?0:branch==1?4:5,count=branch==0?4:branch==1?1:3;
     if(cn>=first&&cn<first+count){
#if ID==13
      float vs=__half2float(skip[(y*ow+x)*count+cn-first]);a=branch==0?a+hr(2*vs):fminf(6.f,fmaxf(-6.f,a))+vs;out[(y*ow+x)*8+cn]=__float2half_rn(a);
#else
      out[(y*ow+x)*count+cn-first]=__float2half_rn(a);
#endif
     }
#endif
    }
   }
  }
 }
 if(POOL){__syncthreads();for(int i=t;i<TX*TY/4*NC;i+=THREADS){int n=i%NC,pos=i/NC,x=pos%(TX/2),y=pos/(TX/2),s=(y*2*TX+x*2)*NC+n;float a=hr(__half2float(pool[s])+__half2float(pool[s+NC]));a=hr(a+__half2float(pool[s+TX*NC]));a=hr(a+__half2float(pool[s+(TX+1)*NC]));int ox=blockIdx.x*(TX/2)+x,oy=blockIdx.y*(TY/2)+y;if(ox<ow&&oy<oh)out[(oy*ow+ox)*CO+base+n]=__float2half_rn(a*.25f);}}
}
