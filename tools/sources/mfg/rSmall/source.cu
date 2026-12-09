// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#include <cuda_fp16.h>

constexpr int span = TX / 4;
constexpr int threads = span * (TY / ROWS) * 8;
constexpr int inputs = 32;

#if PROGRAM == 12
struct __align__(8) Params { unsigned char data[96]; };

__device__ __forceinline__ float upsample(const half* in, int iw, int ih, int x, int y, int k) {
    const float fx=x*.5f-.25f, fy=y*.5f-.25f;
    const int x0=max(0,min(iw-1,(int)fx)), x1=fx<0?0:min(iw-1,(int)(fx+1));
    const int y0=max(0,min(ih-1,(int)fy)), y1=fy<0?0:min(ih-1,(int)(fy+1));
    float a=__half2float(in[(y0*iw+x0)*inputs+k]), b=__half2float(in[(y0*iw+x1)*inputs+k]);
    float c=__half2float(in[(y1*iw+x0)*inputs+k]), d=__half2float(in[(y1*iw+x1)*inputs+k]);
    float top=fmaf(fx-x0,b-a,a), bottom=fmaf(fx-x0,d-c,c);
    return __half2float(__float2half_rn(fmaf(fy-y0,bottom-top,top)));
}

extern "C" __global__ __launch_bounds__(threads) void custom_block1_conv_bot0_hf_kernel(Params args) {
    const unsigned char* p=args.data;
    #define PTR(o) (*reinterpret_cast<half* const*>(p+(o)))
    #define INT(o) (*reinterpret_cast<const int*>(p+(o)))
    const half *weights=PTR(0), *bias=PTR(8), *input=PTR(32);
    const int ih=INT(44), iw=INT(48), oh=INT(84), ow=INT(88);
#else
extern "C" __global__ __launch_bounds__(threads) void custom_block1_conv2_kernel(
    const half* weights, const half* bias, int co, int kh, int kw, int ci,
    const half* input, const half* skip, int batch, int ih, int iw, int channelsIn,
    half* output, int ob, int oh, int ow, int channelsOut, int residual) {
#endif
    __shared__ float4 samples[TY+2][span+2][inputs+1];
    const int t=threadIdx.x, oc=t%8+blockIdx.z*CP*8;
    const int localX=(t/8)%span, localY=t/(8*span);
    for (int i=t; i<(TY+2)*(span+2)*inputs; i+=threads) {
        int k=i%inputs, u=i/inputs%(span+2), v=i/(inputs*(span+2));
        int y=blockIdx.y*TY+v-1;
        float pixel[4];
        #pragma unroll
        for (int j=0;j<4;++j) {
            int x=blockIdx.x*TX+j*span+u-1;
#if PROGRAM == 12
            pixel[j]=unsigned(x)<ow && unsigned(y)<oh ? upsample(input,iw,ih,x,y,k) : 0;
#else
            pixel[j]=unsigned(x)<iw && unsigned(y)<ih ? __half2float(input[(y*iw+x)*inputs+k]) : 0;
#endif
        }
        samples[v][u][k]=make_float4(pixel[0],pixel[1],pixel[2],pixel[3]);
    }
    __syncthreads();
    float acc[ROWS][4][CP];
    #pragma unroll
    for (int r=0;r<ROWS;++r)
        #pragma unroll
        for (int p=0;p<4;++p)
            #pragma unroll
            for (int n=0;n<CP;++n) acc[r][p][n]=__half2float(bias[oc+n*8]);
    #pragma unroll 1
    for (int q=0;q<9;++q) {
        #pragma unroll 1
        for (int g=0;g<inputs;g+=16) {
            float filter[CP][16];
            #pragma unroll
            for (int n=0;n<CP;++n) {
                int outChannel=oc+n*8;
                #pragma unroll
                for(int h=0;h<2;++h) {
                    int offset=((outChannel/8)*9+q)*inputs*8+(g/8+h)*64+(outChannel%8)*8;
                    uint4 packed=__ldg(reinterpret_cast<const uint4*>(weights+offset));
                    unsigned words[]={packed.x,packed.y,packed.z,packed.w};
                    #pragma unroll
                    for(int j=0;j<4;++j) {
                        float2 pair=__half22float2(*reinterpret_cast<half2*>(&words[j]));
                        filter[n][8*h+2*j]=pair.x;
                        filter[n][8*h+2*j+1]=pair.y;
                    }
                }
            }
            #pragma unroll
            for(int j=0;j<16;++j) {
                int k=j/4*2+j%2+(j%4/2)*8;
                #pragma unroll
                for(int r=0;r<ROWS;++r) {
                    float4 v=samples[localY+r*(TY/ROWS)+q/3][localX+q%3][g+k];
                    float pixel[]={v.x,v.y,v.z,v.w};
                    #pragma unroll
                    for(int p=0;p<4;++p)
                        #pragma unroll
                        for(int n=0;n<CP;++n) acc[r][p][n]=fmaf(pixel[p],filter[n][k],acc[r][p][n]);
                }
            }
        }
    }
    #pragma unroll
    for(int r=0;r<ROWS;++r) {
        #pragma unroll
        for(int j=0;j<4;++j) {
            int x=blockIdx.x*TX+localX+j*span, y=blockIdx.y*TY+localY+r*(TY/ROWS);
            if(x<ow && y<oh) {
                #pragma unroll
                for(int n=0;n<CP;++n) {
                    int ch=oc+n*8;
                    float v=acc[r][j][n];
                    v=fmaxf(v,v*.01000213623046875f);
#if PROGRAM == 12
                    PTR(56+(ch/16)*8)[(y*ow+x)*16+ch%16]=__float2half_rn(v);
#else
                    int at=(y*ow+x)*32+ch;
                    v=fminf(6.0f,fmaxf(-6.0f,v));
                    output[at]=__float2half_rn(v+(residual?__half2float(skip[at]):0.0f));
#endif
                }
            }
        }
    }
}
