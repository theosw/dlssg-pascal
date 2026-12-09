// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#include <cuda_fp16.h>
// Stage one five-word record per lane, then write consecutive groups of four words.
extern "C" __global__ __launch_bounds__(128) void k_initial_merge(
    unsigned* out, const unsigned* a, const unsigned* b, const half* c,
    int height, int width, float value) {
    __shared__ __align__(16) unsigned tile[128*5];
    int t=threadIdx.x, base=blockIdx.x*128, p=base+t, pixels=width*height;
    if(p<pixels) {
        uint2 av=__ldg(reinterpret_cast<const uint2*>(a)+p);
        uint2 bv=__ldg(reinterpret_cast<const uint2*>(b)+p);
        tile[5*t]=av.x; tile[5*t+1]=av.y;
        tile[5*t+2]=bv.x; tile[5*t+3]=bv.y;
        tile[5*t+4]=__half_as_ushort(c[p])|(unsigned(__half_as_ushort(__float2half_rn(value)))<<16);
    }
    __syncthreads();
    int words=min(128,pixels-base)*5;
    for(int i=4*t;i<words;i+=4*128){
        if(i+4<=words) *reinterpret_cast<uint4*>(out+5*base+i)=*reinterpret_cast<uint4*>(tile+i);
        else for(int j=i;j<words;++j)out[5*base+j]=tile[j];
    }
}
