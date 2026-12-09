// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions

#ifndef GROUPED
#define GROUPED 0
#endif
#if GROUPED
// FP32 reduction permits grouping all nine positions under one input-channel stage.
template<int ID,int IC,int NC> __device__ __forceinline__ void conv_grouped(const half* w,const half* bias,const half* in,const half* skip,half* out,int iw,int ih,int cw,int ch,int ow,int oh,int residual,int group=0,half* outB=nullptr,half* outC=nullptr){
 constexpr int SP=(TX+2)*(TY+2),G=NC/CP,PP=TX*TY*G/THREADS,KC=16;
 static_assert(THREADS%G==0 && (TX*TY*G)%THREADS==0,"thread/channel tiling must divide exactly");
 __shared__ float a[KC][SP];
 __shared__ __align__(16) float b[9][KC][NC];
 __shared__ half pool[ID<=10?TX*TY*NC:1];
 int t=threadIdx.x,oc=t%G*CP,p0=t/G,base=(ID==13&&NC==4&&group>0)?4:0;
 float c[PP][CP];
 #pragma unroll
 for(int p=0;p<PP;p++){
  #pragma unroll
  for(int n=0;n<CP;n++)c[p][n]=__half2float(bias[(ID==12?group*16:base)+oc+n]);
 }
 #pragma unroll 1
 for(int cg=0;cg<(IC+15)/16;cg++){
  for(int i=t;i<SP*(KC/2);i+=THREADS){int k=i%(KC/2)*2,s=i/(KC/2),x=blockIdx.x*TX+s%(TX+2)-1,y=blockIdx.y*TY+s/(TX+2)-1;
   float2 v=make_float2(0,0);int kk=cg*KC+k;
   if(kk<IC&&x>=0&&x<cw&&y>=0&&y<ch){
    if(ID>=12){v.x=interp(in,iw,ih,IC,x,y,kk);v.y=interp(in,iw,ih,IC,x,y,kk+1);}
    else v=__half22float2(*reinterpret_cast<const half2*>(in+(y*iw+x)*IC+kk));
   }
   a[k][s]=v.x;a[k+1][s]=v.y;
  }
  for(int i=t;i<9*KC*NC/2;i+=THREADS){int k=i%(KC/2)*2,n=(i/(KC/2))%NC,q=i/(KC*NC/2),nn=n+(ID==12?group*16:base),kk=cg*KC+k;
   float2 v=make_float2(0,0);
   if(kk<IC){int wi=ID==9?(nn*9+q)*IC+kk:(nn/8)*9*IC*8+q*IC*8+(kk/16)*128+(kk%16/8)*64+(nn%8)*8+kk%8;
    v=__half22float2(*reinterpret_cast<const half2*>(w+wi));}
   b[q][k][n]=v.x;b[q][k+1][n]=v.y;
  }
  __syncthreads();
  #pragma unroll 1
  for(int q=0;q<9;q++){
   #pragma unroll KU
   for(int j=0;j<KC;j++){
    int k=(j/4)*2+(j%2)+(j%4/2)*8;
    float bv[CP];
    #pragma unroll
    for(int n=0;n<CP;n+=4){unsigned addr=__cvta_generic_to_shared(&b[q][k][oc+n]);
     asm volatile("ld.shared.v4.f32 {%0,%1,%2,%3}, [%4];":"=f"(bv[n]),"=f"(bv[n+1]),"=f"(bv[n+2]),"=f"(bv[n+3]):"r"(addr):"memory");}
    #pragma unroll
    for(int p=0;p<PP;p++){int pos=p0+p*(THREADS/G);float av=a[k][(pos/TX+q/3)*(TX+2)+pos%TX+q%3];
     #pragma unroll
     for(int n=0;n<CP;n++)c[p][n]=fmaf(av,bv[n],c[p][n]);
    }
   }
  }
  __syncthreads();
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

#define conv conv_grouped
#endif
