// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#include <cuda_fp16.h>

// NHWC channel packets. Both passes keep every binary16 rounding point.
constexpr unsigned packets = CHANNELS / 8;
struct Axis {
    unsigned a, b;
    float wa, wb;
};

__device__ float rounded(float x) { return __half2float(__float2half_rn(x)); }

__device__ Axis axis(unsigned x, unsigned in, unsigned out) {
    float scale;
    asm("div.approx.ftz.f32 %0,%1,%2;" : "=f"(scale) : "f"(float(in - 1)), "f"(float(out - 1)));
    float u = scale * float(x);
    unsigned a = unsigned(u), b = unsigned(u + 1.f);
    if (b >= in) a = b = in - 1;
    return {a, b, rounded(1.f + (float(a) - u)), rounded(u - float(a))};
}

__device__ unsigned mix(unsigned a, unsigned b, Axis f) {
    __half2_raw ra, rb;
    ra.x = a; ra.y = a >> 16; rb.x = b; rb.y = b >> 16;
    float2 x = __half22float2(half2(ra)), y = __half22float2(half2(rb));
    __half2_raw r = __floats2half2_rn(rounded(x.x * f.wa) + rounded(y.x * f.wb),
                                     rounded(x.y * f.wa) + rounded(y.y * f.wb));
    return unsigned(r.x) | (unsigned(r.y) << 16);
}

__device__ uint4 blend(uint4 a, uint4 b, Axis axis) {
    return make_uint4(mix(a.x,b.x,axis), mix(a.y,b.y,axis), mix(a.z,b.z,axis), mix(a.w,b.w,axis));
}

__device__ unsigned add(unsigned a, unsigned b) {
    __half2_raw ra, rb;
    ra.x = a; ra.y = a >> 16; rb.x = b; rb.y = b >> 16;
    float2 x = __half22float2(half2(ra)), y = __half22float2(half2(rb));
    __half2_raw r = __floats2half2_rn(x.x + y.x, x.y + y.y);
    return unsigned(r.x) | (unsigned(r.y) << 16);
}

#ifdef PRODUCER
extern "C" __global__ void k_upscale(const uint4* in, uint4* out, unsigned ih, unsigned iw,
                                     unsigned oh, unsigned ow, unsigned ph, unsigned pw) {
    const unsigned row = blockIdx.y;
    unsigned i = blockIdx.x * blockDim.x + threadIdx.x;
#ifdef COMPACT
    if (i < iw * packets) out[row * iw * packets + i] = in[row * iw * packets + i];
#else
    if (i >= ow * packets) return;
    Axis x = axis(i / packets, iw, ow);
    const uint4* base = in + row * iw * packets + i % packets;
    out[row * ow * packets + i] = blend(base[x.a * packets], base[x.b * packets], x);
#endif
}
#else
extern "C" __global__ void k_element_wise(const uint4* in, const uint4* skip, uint4* out,
                                          unsigned ow, unsigned oh, unsigned channels,
                                          unsigned aw, unsigned ah, unsigned bw, unsigned bh) {
    unsigned i = blockIdx.x * blockDim.x + threadIdx.x;
    if (i >= ow * packets) return;
    const unsigned row = blockIdx.y, dst = row * ow * packets + i;
    Axis y = axis(row, oh/2, oh);
#ifdef COMPACT
    unsigned iw = ow / 2;
    Axis x = axis(i / packets, iw, ow);
    const uint4* top = in + y.a * iw * packets + i % packets;
    const uint4* bottom = in + y.b * iw * packets + i % packets;
    uint4 a = blend(top[x.a*packets], top[x.b*packets], x);
    uint4 b = blend(bottom[x.a*packets], bottom[x.b*packets], x);
#else
    uint4 a = in[y.a * ow * packets + i], b = in[y.b * ow * packets + i];
#endif
    uint4 v = blend(a, b, y), s = skip[dst];
    out[dst] = make_uint4(add(v.x,s.x), add(v.y,s.y), add(v.z,s.z), add(v.w,s.w));
}
#endif
