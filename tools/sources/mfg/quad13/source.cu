// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#include <cuda_fp16.h>
#ifndef ACC32
#define ACC32 0
#endif
#ifndef INTERP32
#define INTERP32 0
#endif
#ifndef EP32
#define EP32 0
#endif
#ifndef DIRECTW
#define DIRECTW 0
#endif
#ifndef AHALF
#define AHALF 0
#endif
#ifndef BHALF
#define BHALF 0
#endif
#ifndef TX
#define TX 16
#endif
#ifndef TY
#define TY 8
#endif
#ifndef THREADS
#define THREADS 128
#endif
#ifndef CP
#define CP 4
#endif
#ifndef C13
#define C13 8
#endif
#ifndef C12
#define C12 16
#endif
#ifndef KU
#define KU 16
#endif
#ifndef WB
#define WB 1
#endif
__device__ __forceinline__ float hr(float v){return __half2float(__float2half_rn(v));}
__device__ __forceinline__ float interp(const half* in,int iw,int ih,int ic,int x,int y,int k){
 float fx=x*.5f-.25f,fy=y*.5f-.25f;
 int x0=max(0,min(iw-1,(int)fx)),x1=max(0,min(iw-1,(int)(fx+1)));
 int y0=max(0,min(ih-1,(int)fy)),y1=max(0,min(ih-1,(int)(fy+1)));
 if(fx<0)x0=x1=0;if(fy<0)y0=y1=0;
 float dx=fx-x0,dy=fy-y0;
 float a=__half2float(in[(y0*iw+x0)*ic+k]),b=__half2float(in[(y0*iw+x1)*ic+k]);
 float c=__half2float(in[(y1*iw+x0)*ic+k]),d=__half2float(in[(y1*iw+x1)*ic+k]);
 if(INTERP32){float top=fmaf(dx,b-a,a),bot=fmaf(dx,d-c,c);return fmaf(dy,bot-top,top);}
 float top=hr(hr((1-dx)*a)+hr(dx*b)),bot=hr(hr((1-dx)*c)+hr(dx*d));
 return hr(hr((1-dy)*top)+hr(dy*bot));
}
template<int IC> __device__ __forceinline__ float2 paired(const half* in,int iw,int ih,int x,int y,int k){
 int ix=(x-1)>>1,iy=(y-1)>>1;
 int x0=max(ix,0),x1=min(ix+1,iw-1),y0=max(iy,0),y1=min(iy+1,ih-1);
 float dx=(x&1)?.25f:.75f,dy=(y&1)?.25f:.75f;
 auto load=[&](int xx,int yy){return __half22float2(__ldg(reinterpret_cast<const half2*>(in+(yy*iw+xx)*IC+k)));};
 auto a=load(x0,y0),b=load(x1,y0),c=load(x0,y1),d=load(x1,y1);
 auto blend=[&](float aa,float bb,float cc,float dd){float top=fmaf(dx,bb-aa,aa),bottom=fmaf(dx,dd-cc,cc);return fmaf(dy,bottom-top,top);};
 return make_float2(blend(a.x,b.x,c.x,d.x),blend(a.y,b.y,c.y,d.y));
}
template<int ID,int IC,int NC> __device__ __forceinline__ void conv(const half* w,const half* bias,const half* in,const half* skip,half* out,int iw,int ih,int cw,int ch,int ow,int oh,int residual,int group=0,half* outB=nullptr,half* outC=nullptr){
 constexpr int SP=(TX+2)*(TY+2),G=NC/CP,PP=TX*TY*G/THREADS;
 static_assert(THREADS%G==0 && (TX*TY*G)%THREADS==0,"thread/channel tiling must divide exactly");
 #if AHALF == 2
 __shared__ half2 a[IC/2][SP];
 #elif AHALF
 __shared__ half a[IC][SP];
 #else
 __shared__ float a[IC][SP];
 #endif
 #if BHALF
 __shared__ __align__(16) half b[WB][IC][NC];
 #else
 __shared__ __align__(16) float b[DIRECTW?1:WB][DIRECTW?1:IC][DIRECTW?1:NC];
 #endif
 __shared__ half pool[ID<=10?TX*TY*NC:1];
 int t=threadIdx.x,oc=t%G*CP,p0=t/G,base=(ID==13&&NC==4&&group>0)?4:0;
 for(int i=t;i<SP*(IC/2);i+=THREADS){int k=i%(IC/2)*2,s=i/(IC/2),x=blockIdx.x*TX+s%(TX+2)-1,y=blockIdx.y*TY+s/(TX+2)-1;
  float2 v=make_float2(0,0);
  if(x>=0&&x<cw&&y>=0&&y<ch){
   if(ID>=12){v=paired<IC>(in,iw,ih,x,y,k);}
   else v=__half22float2(*reinterpret_cast<const half2*>(in+(y*iw+x)*IC+k));
  }
  #if AHALF == 2
  a[k/2][s]=__floats2half2_rn(v.x,v.y);
  #elif AHALF
  a[k][s]=__float2half_rn(v.x);a[k+1][s]=__float2half_rn(v.y);
  #else
  a[k][s]=v.x;a[k+1][s]=v.y;
  #endif
 }
 float c[PP][CP];
 #pragma unroll
 for(int p=0;p<PP;p++){
  #pragma unroll
  for(int n=0;n<CP;n++)c[p][n]=__half2float(bias[(ID==12?group*16:base)+oc+n]);
 }
 __syncthreads();
 #pragma unroll 1
 for(int qb=0;qb<9;qb+=WB){
  for(int i=t;i<(DIRECTW?0:WB*IC*NC/2);i+=THREADS){int k=i%(IC/2)*2,n=(i/(IC/2))%NC,ql=i/(IC*NC/2),q=qb+ql,nn=n+(ID==12?group*16:base);
   int wi;
   if(ID==9)wi=(nn*9+q)*IC+k;
   else wi=(nn/8)*9*IC*8+q*IC*8+(k/16)*128+(k%16/8)*64+(nn%8)*8+k%8;
   #if BHALF
   b[ql][k][n]=w[wi];b[ql][k+1][n]=w[wi+1];
   #else
   float2 v=__half22float2(*reinterpret_cast<const half2*>(w+wi));b[ql][k][n]=v.x;b[ql][k+1][n]=v.y;
   #endif
  }
  if(!DIRECTW)__syncthreads();
  #pragma unroll 1
  for(int ql=0;ql<WB;ql++){int q=qb+ql;
  #pragma unroll
  for(int cg=0;cg<(IC+15)/16;cg++){
   #pragma unroll KU
   for(int j=0;j<16;j++){
    int k=cg*16+(j/4)*2+(j%2)+(j%4/2)*8;
    if(k<IC){
     float bv[CP];
     #if DIRECTW
     #pragma unroll
     for(int n=0;n<CP;n++){
      int nn=oc+n+(ID==12?group*16:base);
      int wi=ID==9?(nn*9+q)*IC+k:(nn/8)*9*IC*8+q*IC*8+(k/16)*128+(k%16/8)*64+(nn%8)*8+k%8;
      bv[n]=__half2float(__ldg(w+wi));
     }
     #elif BHALF
     #pragma unroll
     for(int n=0;n<CP;n+=2){float2 v=__half22float2(*reinterpret_cast<const half2*>(&b[ql][k][oc+n]));bv[n]=v.x;bv[n+1]=v.y;}
     #elif CP == 4
     unsigned addr=__cvta_generic_to_shared(&b[ql][k][oc]);
     asm volatile("ld.shared.v4.f32 {%0,%1,%2,%3}, [%4];":"=f"(bv[0]),"=f"(bv[1]),"=f"(bv[2]),"=f"(bv[3]):"r"(addr):"memory");
     #else
     #pragma unroll
     for(int n=0;n<CP;n++)bv[n]=b[ql][k][oc+n];
     #endif
     #pragma unroll
     for(int p=0;p<PP;p++){int pos=p0+p*(THREADS/G);
      #if AHALF == 2
      float2 ap=__half22float2(a[k/2][(pos/TX+q/3)*(TX+2)+pos%TX+q%3]);float av=(k&1)?ap.y:ap.x;
      #else
      float av=a[k][(pos/TX+q/3)*(TX+2)+pos%TX+q%3];
      #endif
      #pragma unroll
      for(int n=0;n<CP;n++)c[p][n]=fmaf(av,bv[n],c[p][n]);
     }
    }
   }
   #pragma unroll
   for(int p=0;p<PP;p++){
    #pragma unroll
    for(int n=0;n<CP;n++)if(!ACC32)c[p][n]=hr(c[p][n]);
   }
  }
  }
  if(!DIRECTW)__syncthreads();
 }
 #pragma unroll
 for(int p=0;p<PP;p++){int pos=p0+p*(THREADS/G),x=blockIdx.x*TX+pos%TX,y=blockIdx.y*TY+pos/TX;
  #pragma unroll
  for(int n=0;n<CP;n++){
   float v=c[p][n];int cn=oc+n+base;
   if(ID!=13)v=fmaxf(v,EP32?v*0.01000213623046875f:hr(v*0.01000213623046875f));
   if(ID<=11)v=fminf(6.f,fmaxf(-6.f,v));
   if(ID<=10)pool[pos*NC+cn]=__float2half_rn(v);
   else if(x<ow&&y<oh){
    int ix=(y*ow+x)*(ID==13?8:NC)+cn;
    if(ID==11)v=hr(v+(residual?__half2float(skip[ix]):0.f));
    if(ID==13){int lo=group==0?0:group==1?4:5,hi=group==0?4:group==1?5:8;
     if(cn>=lo&&cn<hi){float s=__half2float(skip[(y*ow+x)*(hi-lo)+cn-lo]);v=group==0?hr(v+hr(2*s)):hr(fminf(6.f,fmaxf(-6.f,v))+s);out[ix]=__float2half_rn(v);}
    }else if(ID==12&&NC==48){half* dst=cn<16?out:cn<32?outB:outC;dst[(y*ow+x)*16+cn%16]=__float2half_rn(v);}
    else out[ix]=__float2half_rn(v);
   }
  }
 }
 if(ID<=10){
  __syncthreads();
  for(int i=t;i<TX*TY/4*NC;i+=THREADS){int n=i%NC,pos=i/NC,x=pos%(TX/2),y=pos/(TX/2),s=(y*2*TX+x*2)*NC+n;
   float v=hr(__half2float(pool[s])+__half2float(pool[s+NC]));v=hr(v+__half2float(pool[s+TX*NC]));v=hr(v+__half2float(pool[s+(TX+1)*NC]));
   int ox=blockIdx.x*(TX/2)+x,oy=blockIdx.y*(TY/2)+y;if(ox<ow&&oy<oh)out[(oy*ow+ox)*NC+n]=__float2half_rn(v*.25f);
  }
 }
}



// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
template<int NC,int CPT,int BASE> __device__ __forceinline__ void conv_branch13(const half* w,const half* bias,const half* in,const half* skip,half* out,int iw,int ih,int cw,int ch,int ow,int oh,int residual,int group=0,half* outB=nullptr,half* outC=nullptr){
 constexpr int ID=13,IC=16;
 constexpr int SP=(TX+2)*(TY+2),G=NC/CPT,PP=TX*TY*G/THREADS;
 static_assert(THREADS%G==0 && (TX*TY*G)%THREADS==0,"thread/channel tiling must divide exactly");
 extern __shared__ __align__(16) float arena[];
 #if AHALF == 2
 half2 (*a)[SP]=reinterpret_cast<half2 (*)[SP]>(arena);
 #else
 float (*a)[SP]=reinterpret_cast<float (*)[SP]>(arena);
 #endif
 float (*b)[IC][NC]=reinterpret_cast<float (*)[IC][NC]>(arena+IC*SP/(AHALF==2?2:1));
 half pool[1];
 int t=threadIdx.x,oc=t%G*CPT,p0=t/G,base=BASE;
 // Four adjacent upsampled pixels share the same four low-resolution values.
 // The top-left halo coordinate is odd on both axes.
 constexpr int qw=(TX+2)/2, qh=(TY+2)/2;
 for(int i=t;i<qw*qh*(IC/2);i+=THREADS) {
    int pair=i%(IC/2), u=(i/(IC/2))%qw, v=i/(IC/2*qw);
    int bx=blockIdx.x*TX, by=blockIdx.y*TY;
    int ix=bx/2+u-1, iy=by/2+v-1;
    int x0=max(0,min(iw-1,ix)), x1=max(0,min(iw-1,ix+1));
    int y0=max(0,min(ih-1,iy)), y1=max(0,min(ih-1,iy+1));
    auto load=[&](int xx,int yy){return __half22float2(__ldg(reinterpret_cast<const half2*>(in+(yy*iw+xx)*IC)+pair));};
    float2 tl=load(x0,y0), tr=load(x1,y0), bl=load(x0,y1), br=load(x1,y1);
    #pragma unroll
    for(int px=0;px<2;++px) {
        float dx=px?.75f:.25f;
        float2 top=make_float2(fmaf(dx,tr.x-tl.x,tl.x),fmaf(dx,tr.y-tl.y,tl.y));
        float2 bot=make_float2(fmaf(dx,br.x-bl.x,bl.x),fmaf(dx,br.y-bl.y,bl.y));
        #pragma unroll
        for(int py=0;py<2;++py) {
            float dy=py?.75f:.25f;
            int x=u*2+px,y=v*2+py;
            half2 value=__floats2half2_rn(fmaf(dy,bot.x-top.x,top.x),fmaf(dy,bot.y-top.y,top.y));
            if(unsigned(bx+x-1)>=cw || unsigned(by+y-1)>=ch) value=__float2half2_rn(0);
            a[pair][y*(TX+2)+x]=value;
        }
    }
 }
 float c[PP][CPT];
 #pragma unroll
 for(int p=0;p<PP;p++){
  #pragma unroll
  for(int n=0;n<CPT;n++)c[p][n]=__half2float(bias[(ID==12?group*16:base)+oc+n]);
 }
 __syncthreads();
 #pragma unroll 1
 for(int qb=0;qb<9;qb+=WB){
  for(int i=t;i<(DIRECTW?0:WB*IC*NC/2);i+=THREADS){int k=i%(IC/2)*2,n=(i/(IC/2))%NC,ql=i/(IC*NC/2),q=qb+ql,nn=n+(ID==12?group*16:base);
   int wi;
   if(ID==9)wi=(nn*9+q)*IC+k;
   else wi=(nn/8)*9*IC*8+q*IC*8+(k/16)*128+(k%16/8)*64+(nn%8)*8+k%8;
   #if BHALF
   b[ql][k][n]=w[wi];b[ql][k+1][n]=w[wi+1];
   #else
   float2 v=__half22float2(*reinterpret_cast<const half2*>(w+wi));b[ql][k][n]=v.x;b[ql][k+1][n]=v.y;
   #endif
  }
  if(!DIRECTW)__syncthreads();
  #pragma unroll 1
  for(int ql=0;ql<WB;ql++){int q=qb+ql;
  #pragma unroll
  for(int cg=0;cg<(IC+15)/16;cg++){
   #pragma unroll KU
   for(int j=0;j<16;j++){
    int k=cg*16+(j/4)*2+(j%2)+(j%4/2)*8;
    if(k<IC){
     float bv[CPT];
     #if DIRECTW
     #pragma unroll
     for(int n=0;n<CPT;n++){
      int nn=oc+n+(ID==12?group*16:base);
      int wi=ID==9?(nn*9+q)*IC+k:(nn/8)*9*IC*8+q*IC*8+(k/16)*128+(k%16/8)*64+(nn%8)*8+k%8;
      bv[n]=__half2float(__ldg(w+wi));
     }
     #elif BHALF
     #pragma unroll
     for(int n=0;n<CPT;n+=2){float2 v=__half22float2(*reinterpret_cast<const half2*>(&b[ql][k][oc+n]));bv[n]=v.x;bv[n+1]=v.y;}
     #else
     #pragma unroll
     for(int n=0;n<CPT;n++)bv[n]=b[ql][k][oc+n];
     #endif
     #pragma unroll
     for(int p=0;p<PP;p++){int pos=p0+p*(THREADS/G);
      #if AHALF == 2
      float2 ap=__half22float2(a[k/2][(pos/TX+q/3)*(TX+2)+pos%TX+q%3]);float av=(k&1)?ap.y:ap.x;
      #else
      float av=a[k][(pos/TX+q/3)*(TX+2)+pos%TX+q%3];
      #endif
      #pragma unroll
      for(int n=0;n<CPT;n++)c[p][n]=fmaf(av,bv[n],c[p][n]);
     }
    }
   }
   #pragma unroll
   for(int p=0;p<PP;p++){
    #pragma unroll
    for(int n=0;n<CPT;n++)if(!ACC32)c[p][n]=hr(c[p][n]);
   }
  }
  }
  if(!DIRECTW)__syncthreads();
 }
 #pragma unroll
 for(int p=0;p<PP;p++){int pos=p0+p*(THREADS/G),x=blockIdx.x*TX+pos%TX,y=blockIdx.y*TY+pos/TX;
  #pragma unroll
  for(int n=0;n<CPT;n++){
   float v=c[p][n];int cn=oc+n+base;
   if(ID!=13)v=fmaxf(v,EP32?v*0.01000213623046875f:hr(v*0.01000213623046875f));
   if(ID<=11)v=fminf(6.f,fmaxf(-6.f,v));
   if(ID<=10)pool[pos*NC+cn]=__float2half_rn(v);
   else if(x<ow&&y<oh){
    int ix=(y*ow+x)*(ID==13?8:NC)+cn;
    if(ID==11)v=hr(v+(residual?__half2float(skip[ix]):0.f));
    if(ID==13){int lo=group==0?0:group==1?4:5,hi=group==0?4:group==1?5:8;
     if(cn>=lo&&cn<hi){float s=__half2float(skip[(y*ow+x)*(hi-lo)+cn-lo]);v=group==0?hr(v+hr(2*s)):hr(fminf(6.f,fmaxf(-6.f,v))+s);out[ix]=__float2half_rn(v);}
    }else if(ID==12&&NC==48){half* dst=cn<16?out:cn<32?outB:outC;dst[(y*ow+x)*16+cn%16]=__float2half_rn(v);}
    else out[ix]=__float2half_rn(v);
   }
  }
 }
 if(ID<=10){
  __syncthreads();
  for(int i=t;i<TX*TY/4*NC;i+=THREADS){int n=i%NC,pos=i/NC,x=pos%(TX/2),y=pos/(TX/2),s=(y*2*TX+x*2)*NC+n;
   float v=hr(__half2float(pool[s])+__half2float(pool[s+NC]));v=hr(v+__half2float(pool[s+TX*NC]));v=hr(v+__half2float(pool[s+(TX+1)*NC]));
   int ox=blockIdx.x*(TX/2)+x,oy=blockIdx.y*(TY/2)+y;if(ox<ow&&oy<oh)out[(oy*ow+ox)*NC+n]=__float2half_rn(v*.25f);
  }
 }
}


struct __align__(8) Params { unsigned char data[152]; };
extern "C" __global__ __launch_bounds__(THREADS) void custom_block1_conv_bot1_hf_kernel(Params p0){const unsigned char* p=p0.data;
#define PTR(o) (*reinterpret_cast<half* const*>(p+(o)))
#define INT(o) (*reinterpret_cast<const int*>(p+(o)))
int g=blockIdx.z;
#if BRANCH13
if(g==0)conv_branch13<4,4,0>(PTR(0),PTR(8),PTR(32),PTR(56),PTR(96),INT(88),INT(84),INT(112),INT(108),INT(112),INT(108),0,0);
else if(g==1)conv_branch13<1,1,4>(PTR(0),PTR(8),PTR(40),PTR(64),PTR(96),INT(88),INT(84),INT(128),INT(124),INT(128),INT(124),0,1);
else conv_branch13<3,3,5>(PTR(0),PTR(8),PTR(48),PTR(72),PTR(96),INT(88),INT(84),INT(144),INT(140),INT(144),INT(140),0,2);
#else
conv<13,16,C13>(PTR(0),PTR(8),PTR(32+g*8),PTR(56+g*8),PTR(96),INT(88),INT(84),INT(112+g*16),INT(108+g*16),INT(112+g*16),INT(108+g*16),0,g);
#endif
}
