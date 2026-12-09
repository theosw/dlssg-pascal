// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#include "native.cuh"
struct __align__(8) Params { unsigned char data[96]; };
extern "C" __global__ __launch_bounds__(THREADS) void custom_block1_conv_bot0_hf_kernel(Params p0){const unsigned char* p=p0.data;
#define PTR(o) (*reinterpret_cast<half* const*>(p+(o)))
#define INT(o) (*reinterpret_cast<const int*>(p+(o)))
int g=C12==48?0:blockIdx.z;conv<12,32,C12>(PTR(0),PTR(8),PTR(32),nullptr,PTR(56+g*8),INT(48),INT(44),INT(88),INT(84),INT(88),INT(84),0,g,PTR(64),PTR(72));}
