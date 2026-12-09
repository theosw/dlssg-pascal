// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#include "native.cuh"
extern "C" __global__ __launch_bounds__(THREADS) void custom_block1_conv1_kernel(const half* p0, const half* p1, int p2, int p3, int p4, int p5, const half* p6, int p7, int p8, int p9, int p10, half* p11, int p12, int p13, int p14, int p15){conv<10,16,32>(p0,p1,p6,nullptr,p11,p9,p8,p9,p8,p14,p13,0);}
