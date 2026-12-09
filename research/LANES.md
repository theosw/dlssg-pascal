# Source-producing lane evidence

These are historical records of the November 2026 experiments. The source
extraction read each lane's LOG and frozen build receipts; it did not rerun any
GPU experiment. `lane-log-lock.json` identifies the original logs by SHA-256.
The table identifies the retained sources for each experiment.

| Lane | Preserved source and result |
| --- | --- |
| k21 | `tools/sources/archive/k21/best.cu`; v16, TX=16, TY=16, THREADS=256, CP=4, KU=16, ROUND=1. Superseded in c10 by DL1 round 3. |
| dl1conv | First-round authored convolution/pooling templates under `archive/dl1conv`. c10 retains programs 22,24,27,30,33,35 from this lane. |
| dl1/round2 | Coalesced 1x1 convolutions and elementwise/upsample helpers; c10 retains 14,15,19,20,23,29,32,34,37,38. Generic source templates are also archived. |
| dl1/round3 | Programs 16,21,25,26: FP32 Winograd F(2x2,3x3) transforms and accumulation, retaining the final half conversions. Frozen CUDA snapshots and compiler defines are in each program lock row. The original LOG records byte-identical cubin rebuilds; this extraction independently reproduced them. |
| dl2b0 | Original half-rounded direct-convolution sources are archived. The v3 inline shared-load compiler contract was invalid; the kept source uses volatile/memory constraints. No ptxas-miscompile claim. |
| dl2b0/round2 | c10 retains 0,2,3,4. Frozen `best-*.cu`, per-program macro definitions and authored helper contracts are preserved. Programs 5/6 are superseded by DL2 round 3. |
| dl2b1 | Original grouped/branch kernels and headers are archived. Nonvolatile shared loads and an excessive shared allocation were rejected in early experiments. |
| dl2b1/round2 | c10 retains 10,11,12,13 with their complete per-program header sets and frozen build settings. Program 9 is superseded by DL2 round 3. |
| dl2/round3 | 5=r5b direct FP32; 6=x6b and 9=x9a horizontal Winograd F(4,3); 7=h7b vectorized branch helper. Exact source snapshots/settings are preserved. Two-dimensional F(4,3) trials were rejected; no rejected program is selected. |
| frame | Kept v5-halo46 and v3-bitrows60 are authored edits over lowered NVIDIA programs. Numeric, hash-bound recipes regenerate them without storing the inherited instructions. Other utility trials were rejected and are not selected. |

All 32 selected native CUDA programs now independently rebuild to c10's locked
cubin bytes. Archives preserve useful superseded authored kernels; they are not
selected by the c10 builder and are not claimed to have been requalified here.
There are no pretransformed weights, fixed-weight arrays or exported NVIDIA
program bodies in the sources.
