// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#include "native.cuh"
extern "C" __global__ __launch_bounds__(THREADS) void custom_block1_conv2_kernel(const half* p0, const half* p1, int p2, int p3, int p4, int p5, const half* p6, const half* p7, int p8, int p9, int p10, int p11, half* p12, int p13, int p14, int p15, int p16, int p17){conv<11,32,32>(p0,p1,p6,p7,p12,p10,p9,p10,p9,p15,p14,p17);}
