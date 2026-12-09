// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#include "native.cuh"
struct __align__(8) Params { unsigned char data[152]; };
extern "C" __global__ __launch_bounds__(THREADS) void custom_block1_conv_bot1_hf_kernel(Params p0){const unsigned char* p=p0.data;
#define PTR(o) (*reinterpret_cast<half* const*>(p+(o)))
#define INT(o) (*reinterpret_cast<const int*>(p+(o)))
int g=blockIdx.z;conv<13,16,C13>(PTR(0),PTR(8),PTR(32+g*8),PTR(56+g*8),PTR(96),INT(88),INT(84),INT(112+g*16),INT(108+g*16),INT(112+g*16),INT(108+g*16),0,g);}

