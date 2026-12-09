// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
// Each vector contains the same input channel at four horizontally spaced pixels.
// Replicate two halo columns per quarter so every shifted vector is aligned.
#include <cuda_fp16.h>
#if ID==5
#define ENTRY custom_block0_conv2_kernel
#else
#define ENTRY custom_block1_conv2_kernel
#endif
constexpr int channels = ID==5?64:32;
#if PIX==2
using Pixels=float2;
#define TO_VEC(v) make_float2(v[0],v[1])
#else
using Pixels=float4;
#define TO_VEC(v) make_float4(v[0],v[1],v[2],v[3])
#endif
constexpr int span = TX / PIX;
constexpr int threads = span * (TY / ROWS) * (NC / CP);
__device__ __forceinline__ float rounded(float x) {
    return __half2float(__float2half_rn(x));
}
extern "C" __global__ __launch_bounds__(threads) void ENTRY(
    const half* weights, const half* bias, int co, int kh, int kw, int ci,
    const half* input, const half* skip, int batch, int ih, int iw, int channelsIn,
    half* output, int ob, int oh, int ow, int channelsOut, int residual) {
    __shared__ Pixels samples[TY + 2][span + 2][channels+1];

    const int t = threadIdx.x;
    const int channelGroup = t % (NC / CP);
    const int position = t / (NC / CP);
    const int localX = position % span, localY = position / span;
    const int channelBase = blockIdx.z * NC;
    const int oc = channelBase + (channelGroup/8)*(8*CP) + channelGroup%8;
    for (int i = t; i < (TY + 2) * (span + 2) * channels; i += threads) {
        const int k = i % channels;
        const int u = i / channels % (span + 2), v = i / (channels * (span + 2));
        const int y = blockIdx.y * TY + v - 1;
        float values[PIX];
        #pragma unroll
        for (int p = 0; p < PIX; ++p) {
            int x = blockIdx.x * TX + p * span + u - 1;
            values[p] = unsigned(x) < iw && unsigned(y) < ih ?
                __half2float(input[(y * iw + x) * channels + k]) : 0.0f;
        }
        samples[v][u][k] = TO_VEC(values);
    }
    __syncthreads();
    float acc[PIX*ROWS][CP];
    #pragma unroll
    for (int p = 0; p < PIX*ROWS; ++p) {
        #pragma unroll
        for (int n = 0; n < CP; ++n) acc[p][n] = __half2float(bias[oc+n*8]);
    }
    #pragma unroll 1
    for (int q = 0; q < 9; ++q) {
        #pragma unroll 1
        for (int group = 0; group < channels; group += 16) {
            // Each thread reads two aligned 8-half vectors per output channel.
            // Its four spatial accumulators reuse these register-resident weights.
            float values[CP][16];
            #pragma unroll
            for (int n=0; n<CP; ++n) {
                int ocn=oc+n*8;
                #pragma unroll
                for(int eight=0; eight<2; ++eight) {
                    int offset=((ocn/8)*9+q)*channels*8+(group/8+eight)*64+(ocn%8)*8;
                    uint4 packed=__ldg(reinterpret_cast<const uint4*>(weights+offset));
                    unsigned words[4]={packed.x,packed.y,packed.z,packed.w};
                    #pragma unroll
                    for (int j=0;j<4;++j) {
                        float2 pair=__half22float2(*reinterpret_cast<half2*>(&words[j]));
                        values[n][8*eight+2*j]=pair.x;
                        values[n][8*eight+2*j+1]=pair.y;
                    }
                }
            }
            #pragma unroll
            for (int j = 0; j < 16; ++j) {
                const int k = group + j/4*2 + j%2 + j%4/2*8;
                #pragma unroll
                for(int row=0;row<ROWS;++row){
                Pixels a = samples[localY + row*(TY/ROWS) + q/3][localX + q%3][k];

                #if PIX==2
                const float av[2]={a.x,a.y};
#else
                const float av[4]={a.x,a.y,a.z,a.w};
#endif
                #pragma unroll
                for (int p=0; p<PIX; ++p) {
                    #pragma unroll
                    for (int n=0; n<CP; ++n) acc[row*PIX+p][n]=fmaf(av[p], values[n][k-group], acc[row*PIX+p][n]);
                }
                }
            }
        }
    }
    #pragma unroll
    for (int p=0; p<PIX*ROWS; ++p) {
        const int x=blockIdx.x*TX + localX+(p%PIX)*span, y=blockIdx.y*TY+localY+(p/PIX)*(TY/ROWS);
        if (x < ow && y < oh) {
            #pragma unroll
            for (int n=0; n<CP; ++n) {
                const int at = (y*ow+x)*channels+oc+n*8;
                float a=ID==5?rounded(acc[p][n]):acc[p][n];
                float act=fminf(6.0f, fmaxf(-6.0f, fmaxf(a,(ID==5?rounded(a*.01000213623046875f):a*.01000213623046875f))));
                output[at]=__float2half_rn(act+(residual==1 ? __half2float(skip[at]) : 0.0f));
            }
        }
    }
}
