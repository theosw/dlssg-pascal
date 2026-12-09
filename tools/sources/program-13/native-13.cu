// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#include "native.cuh"
#include "native-branch13.cuh"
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

