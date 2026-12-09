# DLSS-G Pascal hill-climb scoreboard

Primary score: GPU ms per generated frame at 1920x1080 output on the GTX 1070 Ti (lower is better),
correctness-gated by `tools/tolerances.json` (max error <= 1.05x c0, RMSE <= 1.025x c0 against the
4080 SM89 reference on the fixed real-weight fixture). Secondary: 2560x1440.
The first table gives DL1 + DL2 chain time from the network harness (CUDA-graph
median, real weights, deterministic nonzero inputs). The second table also includes
utility kernels. Lane paths in the tables identify historical measurements.

| Candidate | 1080p DL1 + DL2 (ms) | 1440p DL1 + DL2 (ms) | Error | Contents |
|---|---|---|---|---|
| c0 (harness, results/c0-*-warm) | 5.846 + 6.002 = **11.85** | 9.676 + 10.606 = **20.28** | baseline; vs 4080 DL1 max 1.85 / RMSE 0.0745, DL2 max 0.944 / RMSE 0.0493 (1080p) | all programs lowered (main pascal_lowering + extend_lowering) |
| c1 = c0 + k21 v16 (lane results) | 4.540 (DL1 measured with k21) + 6.002 = **~10.54** | 7.520 + 10.606 = **~18.13** | PASS; byte-identical to c0 | k21 `lanes/k21/best.ptx` (23b1714b...), rule 256x1x1, grids 30x18 / 40x24 (`lanes/k21/launch-rules.json`) |
| **c2** = c1 + dl2b0 r1 (programs 0,2,3,4,5,6) - `combined/c2` (pack.json c6633274...), rules `combined/c2-rules.json` | 4.619 + 5.090 = **9.709** (measured, results/c2-1080) | 7.567 + 8.792 = **16.359** (results/c2-1440) | PASS both; DL1 66.19 / 69.25 dB, DL2 42.07 / 41.75 dB (= c0) | k21 best.ptx + dl2b0 best-*.ptx |
| **c3** = c2 + dl2b1 r1 (programs 9-13) - `combined/c3`, rules `combined/c3-rules.json` (24) | 4.555 + 3.841 = **8.396** (measured, results/c3-1080) | 7.513 + 6.602 = **14.115** (results/c3-1440) | PASS both; DL1 66.19 / 69.25 dB, DL2 42.07 / 41.75 dB (= c0) | c2 + dl2b1 best/9-13.ptx |
| **c4** = c3 + dl1conv r1 (programs 14-16,19,20,22-27,30,33-35,38) - `combined/c4`, rules `combined/c4-rules.json` (64) | 3.526 + 3.838 = **7.364** (measured, results/c4-1080) | 5.784 + 6.596 = **12.380** (results/c4-1440) | PASS both; DL1 66.19 / 69.25 dB, DL2 42.07 / 41.75 dB (= c0, byte-identical) | c3 + dl1conv best/*.ptx |
| **c5** = c4 with dl2b0 round 2 (programs 0,2,3,4,5,6) - `combined/c5`, rules `combined/c5-rules.json` (64) | 3.528 + 3.368 = **6.896** (measured, results/c5-1080) | 5.776 + 5.932 = **11.708** (results/c5-1440) | PASS both; DL1 66.19 / 69.25 dB, DL2 42.17 / 41.74 dB (DL2 no longer byte-identical; per-program 4080 checks pending) | c4 + lanes/dl2b0/round2/best-*.ptx |
| **c7** = c6 with DL1 round 2 (programs 14,15,16,19,20,21,23,25,29,32,34,37,38) - `combined/c7`, rules `combined/c7-rules.json` (82; all production launches matched) | 3.029 + 3.372 = **6.401** (results/c7-1080) | 4.987 + 5.973 = **10.960** (results/c7-1440) | PASS both; DL1 67.09 / 70.17 dB, DL2 42.17 / 41.74 dB | c6 + lanes/dl1/round2 |
| **c8** = c7 with dl2b1 round 2 (programs 9-13) - `combined/c8`, rules `combined/c8-rules.json` (82; all production launches matched) | 2.998 + 2.943 = **5.941** (results/c8-1080) | 4.983 + 5.153 = **10.136** (results/c8-1440) | PASS both; DL1 67.09 / 70.17 dB, DL2 42.17 / 41.75 dB | c7 + lanes/dl2b1/round2/best |
| **c9** = c8 with DL1 round 3 Winograd (programs 16,21,25,26) - `combined/c9`, rules `combined/c9-rules.json` (82; all production launches matched) | 2.734 + 2.956 = **5.690** (results/c9-1080) | 4.561 + 5.185 = **9.746** (results/c9-1440) | PASS both; DL1 67.56 / 70.52 dB, DL2 42.17 / 41.75 dB | c8 + lanes/dl1/round3/best |
| **c10** = c9 with DL2 round 3 (programs 5,6,7,9; horizontal Winograd F(4,3) on 6/9) - `combined/c10`, rules `combined/c10-rules.json` (84; all production launches matched) | 2.690 + 2.730 = **5.420** (results/c10-1080) | 4.492 + 4.897 = **9.389** (results/c10-1440) | PASS both; DL1 67.56 / 70.52 dB, DL2 42.08 / 41.96 dB | c9 + lanes/dl2/round3/best/pack |

## Complete generated frame · x2 integration measurements

The measurements used unpublished local TRP research commit `157a0214`.
The later x2 rebase is documented in the [lab integration patch](../integration/trp-lab.patch).

| Candidate | 1080p whole Evaluate (ms) | 1440p (ms) | How |
|---|---|---|---|
| c0 | **13.79** (13.70-13.81); frame lane 13.85 | **23.66**; frame lane 23.82 | measured: production off-screen Evaluate, outer GPU timestamps, frames 4-11, 77 launches (32 DL1 + 28 DL2 + 17 utility) |
| c1 (c0 + k21) | ~12.5 | ~21.5 | derived: c0 minus k21's in-chain saving; the loader admits only c0 so far |
| c2 | ~11.6 | ~19.7 | derived: c0 whole minus (c0 - c2) network saving (2.16 / 3.96 ms); frame lane to measure |
| c3 | ~10.3 | ~17.8 | derived: c0 whole minus (c0 - c3) network saving (3.45 / 6.17 ms) |
| c4 | ~9.3 | ~15.8 | derived: c0 whole minus (c0 - c4) network saving (4.48 / 7.90 ms); utilities still c0 |
| c5 | ~8.8 | ~15.2 | derived: c0 whole minus (c0 - c5) network saving (4.95 / 8.57 ms); utilities still c0 |
| **c6** = c5 + 8 production pooling aliases + frame utilities 46/60 - `combined/c6`, rules `combined/c6-rules.json` | **8.99 mean / 8.92 median** (8.88-9.56) | 15.60 mean / 15.24 median | measured, tools-frame (results lanes/frame/results/c6-*); image vs NVIDIA 74.98 dB, max 5/255 at 1080p; 72.85 dB, max 41/255 at 1440p; 1440p run saw a 1632 MHz clock dip |
| **c7** | **8.40 mean / 8.40 median** (8.38-8.41, 1847 MHz) | **14.45** (14.42-14.48) | measured, tools-frame (lanes/frame/results/c7f-*); image vs NVIDIA 74.98 dB, max 5/255 at 1080p; 72.85 dB, max 41/255 at 1440p. 1440p now under the 15 ms gate |
| **c8** | **7.93 mean / 7.93 median** (7.92-7.94, 1860 MHz) **< 8 ms gate** | **13.51** (13.47-13.54) | measured, tools-frame (lanes/frame/results/c8f-*); image vs NVIDIA 75.14 dB, max 6/255 at 1080p; 72.93 dB, max 41/255 at 1440p |
| **c9** | **7.68 mean / 7.68 median** (7.67-7.70, 1860 MHz) | **13.15** (13.13-13.17) | measured, tools-frame (lanes/frame/results/c9f-*); image vs NVIDIA 75.14 dB, max 6/255 at 1080p (frames byte-identical to c8); 72.93 dB at 1440p |
| **c10** | **7.42 mean / 7.42 median** (7.41-7.43, 1873 MHz) | 14.21 at **1607 MHz** (two runs, c10f-1440 and -r2; the card stayed in that state). Same-clock comparison: c8 at 1607 MHz was 15.12 (dl2 round3 LOG), so about -0.9 ms | measured, tools-frame (lanes/frame/results/c10f-*); image vs NVIDIA 75.25 dB, max 6/255 at 1080p; 73.11 dB at 1440p |

Utilities (instrumented sums): 2.10 ms at 1080p, 3.35 ms at 1440p. Top at 1080p:
39 BlendCandidatesFused 0.41 | 60 OutputPull 0.38 | 45 DownsampleRGBAndEstimateUIFused 0.24 |
46 EstimateIntermMvecsScatter 0.22 | 52 DL1Net_Input 0.18 | 63 OutputPushFine 0.13 | 56 Prev2CurrUnpackPull 0.11 | 47 EstimatePrev2CurrScatter 0.10.
No optical-flow-engine blocker: creation, 12 evaluations and retirement completed on Pascal.

The derived FP32 matrix-work floor was 1.88–2.07 ms at 1080p and 3.34–3.67 ms at 1440p.
Projection (assumed, NR efficiency): native networks 4.6-5.5 ms at 1080p; whole FG 5-8 ms.

c0 per-program dispatch sums at 1080p (results/c0-1080-warm/per-program.csv), largest first:
21 DL1 2.28 (now 0.99 native) | 5 DL2 0.84 (8 calls) | 16 DL1 0.82 | 11 DL2 0.75 (8 calls) | 13 DL2 0.73 |
2 DL2 0.70 | 9 DL2 0.66 | 6 DL2 0.60 | 12 DL2 0.54 | 25 DL1 0.54 | 0 DL2 0.37 | 3 DL2 0.35 |
22 DL1 0.23 | 19 DL1 0.21 | 26 DL1 0.20 | 34 DL1 0.19

## DL2 correctness (resolved 2026-11-03, lanes/dl2err/REPORT.md)
- c0's DL2 at ~42 dB against 4080 SM89 is precision sensitivity, not a lowering defect.
- It amplifies at program 8 (k_central_block). Changing only the 4080's accumulator precision
  reproduces 42 dB.
- The DL2 ceilings stay; c0 byte-identity is not required for DL2.
- Fresh c0 re-measure: 1080p 5.892 + 5.976 = 11.868 ms; 1440p 9.748 + 10.569 = 20.317 ms.

## Kernel and integration experiments · 2026-11-03 snapshot

- Program 21 v16 (k21) measured 0.988 ms at 1080p and 1.709 ms at 1440p (2.29× speedup).
- The harness established [tensor tolerances](../tools/tolerances.json). The DL2 precision investigation retained those tolerances.
- The first DL1 convolution and DL2 block 0/1 experiments reproduced their baseline outputs byte-for-byte.
- DL2 block 0 round 2 used FP32 accumulation. DL2 measured 4.614 ms with the other round 1 programs. DL2 block 1 round 2 measured 4.344 ms with the other c0 programs.
- The frame harness measured whole-frame output against NVIDIA reference images and exercised utility programs 46 and 60.
- DL1 round 2 measured 3.022 ms at 1080p. Round 3 used Winograd for DL1 programs 16/21/25/26 and updated DL2 programs 5/6/7/9.
- Integration work in this period covered the round 5 presenter and the NR pixel check.
