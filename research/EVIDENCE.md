# GTX 1070 Ti research measurements

The GPU and game results below come from the original experiments. The
component can reproduce and check the packs on CPU. The host revisions are
unpublished local TRP research commits. Their reference patches are included
in the [integration guide](../integration/README.md).

## TRP 0.7.6 · c15

Measured on one GTX 1070 Ti with the 0.7.6 research host at `711d5ee`,
8-bit SDR. Across 1080p and 1440p at x2/x3/x4, **96/96** warmed off-screen
images matched c15’s own earlier GTX 1070 Ti output byte-for-byte after
decoding to RGBA. This measures repeatability across the host port.
Eight base frames contributed respectively 8, 16 and 24 images per mode
at each size. A separate x2 → x3 → x4 → x2 sequence matched all 56
expected images.

Mean GPU time covers all generated indices per rendered base. The last
eight bases of six sequences were timed with readback disabled. Every
mean was within 1.1% of the corresponding stage 1 result.

| Output | Mode | Stage 1 ms/base | 0.7.6 ms/base |
| --- | --- | ---: | ---: |
| 1080p | x2 | 6.377 | 6.325 |
| 1080p | x3 | 9.451 | 9.387 |
| 1080p | x4 | 12.606 | 12.495 |
| 1440p | x2 | 10.852 | 10.751 |
| 1440p | x3 | 16.180 | 16.036 |
| 1440p | x4 | 21.640 | 21.473 |

### x4 A/B against XeFG Even

One same-save window per provider per setting, about 51 seconds each,
144 Hz SDR, early NR on. 1080p used composed flip and 1440p used borderless
independent flip. PresentMon measured the interval between display events.
Base FPS counts rendered frames.

| 0.7.6 x4 | VSync | Pascal base FPS | XeFG Even base FPS | Pascal display p99 (ms) | XeFG Even display p99 (ms) |
| --- | --- | ---: | ---: | ---: | ---: |
| 1080p | On | 18.16 | 13.71 | 20.89 | 27.80 |
| 1440p | Off | 11.31 | 8.46 | 44.32 | 45.73 |

Both settings met the assumed stage 2 thresholds. In a separate 601.10-second
1080p x4 same-save soak with early NR and VSync on, the presenter recorded
11,033 complete interior groups, zero incomplete interior groups and no
GPU failure. The 285 card VRAM samples stayed within 3,634–3,662 MiB.
First- and last-minute medians were 3,662 and 3,634 MiB. PresentMon reported
139 overflowed events during the soak, so displayed order and p99 come from
the shorter A/B windows. This 0.7.6 window contained no cell changes.

An earlier x2 build produced an unexplained flashing report in LoreRim.
The 0.7.6 test-instance captures showed no scene-wide flash across 90
desktop updates sampled per multiplier. LoreRim itself has yet to be rechecked.
Input latency, Reflex, active VRR, physical display cadence and other cards
remain unmeasured. VSync off may tear. The experimental path requires
driver 582.78 or newer, CUDA driver API 12.9 or newer, HAGS enabled and
8-bit SDR output. x3 at 1440p remains unqualified in game.

### Earlier stage 2 comparison

Earlier research host based on TRP 0.7.1, same save within each pair,
XeSS Quality, uncapped, 143.979 Hz non-VRR. Early NR and VSync were varied.
Under the assumed stage 2 thresholds, a pass required at most 5% base-FPS
loss versus XeFG Even, display p99 no higher than XeFG, and complete
displayed output in the expected order. Negative loss means Pascal rendered more base frames.
Display intervals below are **mean / p95 / p99** in milliseconds.

| Output | NR | VSync | Pascal base FPS | XeFG Even base FPS | Pascal loss (%) | Pascal display (ms) | XeFG display (ms) | Result |
| --- | --- | --- | ---: | ---: | ---: | --- | --- | --- |
| 1080p x3 | On | On | 19.60 | 15.32 | -27.9 | 17.02/27.81/27.85 | 21.76/34.73/41.68 | Pass |
| 1080p x3 | On | Off | 19.64 | 15.43 | -27.3 | 18.55/34.74/34.78 | 21.61/34.72/34.77 | Fail — display p99, display integrity |
| 1080p x3 | Off | On | 42.77 | 47.67 | 10.3 | 7.80/13.89/13.92 | 6.99/6.98/7.01 | Fail — base, display p99 |
| 1080p x3 | Off | Off | 53.56 | 36.97 | -44.9 | 7.07/6.98/13.89 | 9.04/13.92/13.93 | Fail — display integrity |
| 1080p x4 | On | On | 18.11 | 13.73 | -31.8 | 13.82/20.84/20.89 | 18.20/27.74/27.79 | Pass |
| 1080p x4 | On | Off | 18.17 | 13.76 | -32.0 | 14.87/27.82/27.86 | 19.07/34.67/34.74 | Fail — display integrity |
| 1080p x4 | Off | On | 31.90 | 35.99 | 11.4 | 7.84/13.89/13.93 | 6.95/7.00/7.03 | Fail — base, display p99 |
| 1080p x4 | Off | Off | 44.68 | 27.90 | -60.2 | 6.97/6.97/6.99 | 8.98/13.92/13.93 | Fail — display integrity |
| 1440p x4 | On | On | 11.28 | 12.49 | 9.7 | 22.19/34.74/41.69 | 20.04/111.07/111.16 | Fail — base |
| 1440p x4 | On | Off | 11.32 | 8.71 | -30.0 | 22.09/43.23/44.27 | 28.70/44.98/45.53 | Pass |

At 1440p x4 with NR and VSync on, the base rate of 11.28 against 12.49
missed the throughput threshold despite the lower display p99. The 0.7.6
A/B repeated only the two x4 settings in the table above.

### Stage 2 memory during cell changes

The stage 2 c15 soaks at 1080p with early NR and VSync on lasted 1,201.15 s
at x3 and 1,201.91 s at x4. Both included travel between cells and reloading.
The archived `REPORT-stage2.md` compares visits to the same cell. It uses
`nvidia-smi` samples for whole-card usage and the renderer’s DXGI telemetry
for process-local usage. Each visit’s median excludes its first five seconds.

From the first to the last Riverwood visit at x4, the whole-card median rose
from **4,135 to 5,192 MiB** and the process-local median from **2,693 to
2,931 MiB**. The report describes comparable travel-related whole-card
growth at x3. These counters did not identify the cause or allocation owner.

| Historical measurement record (external archive) | SHA-256 |
| --- | --- |
| `REPORT-stage2.md` (A/B and travel soaks) | `3a85b64d518108f8a9be03ee2a22ba23345d571d9f8bd0266f7468c91e814941` |
| `REPORT-076.md` (0.7.6 parity, A/B and same-save soak) | `ead06a17b8e539c74abf45bae9d5595af05a7a9496e2d8fd4a5758955cc34121` |

## c15 offline MFG

On the GTX 1070 Ti, the sustained c15 Evaluate GPU interval averaged
6.455 ms/base at 1080p x2. Across 1847, 1860 and 1873 MHz it measured
9.593 / 9.555 / 9.498 at x3 and 12.748 / 12.714 / 12.659 at x4.
The 1440p x2/x3/x4 means were 10.962 / 16.359 / 21.850 ms/base.
The test scored bases 4–11 of the sixth twelve-base SDR sequence,
including every generated index. All 96 scored images and four network
endpoints matched c14 and c10 byte-for-byte. The archived image comparison
against the native RTX 4080 SUPER reference measured 72.09–75.53 dB RGB PSNR
per generated index. The worst RGB error was 49/255 (1440p x3, index 2).
Alpha matched exactly. Input latency and display timing were outside this test.

The hashes below identify the historical archive files. This repository’s
scoreboard and research brief are edited excerpts of those records.

| Historical hill-climb record | SHA-256 |
| --- | --- |
| `BEST.md` | `d115eb0827b74817beb9ceef845364b320a2c582237799f8083a2d0c76d9d580` |
| `HILLCLIMB.md` | `296ded15c1df6249b7efc2e90d2ac1db30a8e4a301a463128a7e19a580107d97` |
| `lanes/mfg-combine/REPORT-c15.md` | `d6ebba837326765fcc52ba8c5cd52d38b8291189d23ef4c55ab603a4c955edd5` |
| `lanes/mfg-combine/identities15.json` | `d19b7dc9235290bdcf2a2d4a32f8559c3ea26447664b29378e5aa9e99638ebca` |

Source regeneration independently matched 38 native PTX files, 71 cubins,
the ordered launch-rule file, the full HC1 JSON and the TRP loader's DG2
identity. CPU tests inspect both real packs, compiled ABI and launch limits.
The original GPU, image and timing records are historical.

## Measurements

The preserved `BEST.md` distinguishes CUDA-graph DL1+DL2 chain measurements from
whole-provider Evaluate, derived projections and image comparisons. c10's 1080p
network chain was 5.420 ms; whole Evaluate was 7.42 ms at 1873 MHz. At 1440p the
network chain was 9.389 ms, while whole Evaluate was 14.21 ms at 1607 MHz in two
runs. c9's whole Evaluate was 13.15 ms at its recorded clock. The c10 clock dip
prevents treating these as a matched-clock whole-frame improvement comparison.
The c10 1080p deterministic fixture reported 75.25 dB RGB PSNR, maximum 6/255,
against an already captured original-SM89 reference. No new reference run was made.

Round 7 (2026-11-03): GTX 1070 Ti / 582.78, 1920x1080 SDR, x2, VSync On,
uncapped, XeSS Quality and one alternating NR pass. Final native NR-on measured
20.99 base FPS; ETW display intervals were mean/p95/p99
23.815/48.644/48.672 ms; whole Evaluate mean was 7.648 ms. Adjacent XeFG NR-on
had 20.49 base FPS and p99 62.691 ms. The historical same-session old native
control had 19.05 base FPS and p99 83.385 ms. This supports that configuration's
pacing result, not a general cost, physical-panel or input-latency claim.

Round 9: paired early/late NR controls and a roughly 25-minute late-NR session.
Full-window Evaluate mean was 7.700 ms. Settled base rates were about 9.6–10.0
FPS and p99 display intervals about 104 ms. Zero renderer/GPU failures or
steady-state slot exhaustion were logged. Whole-board memory finished about
1.62 GiB above the initial settled mean; the no-growth gate failed. Per-process
and DXGI domains did not establish an allocation owner, and the result is not
a demonstrated TRP-owned leak. Cell-load memory behavior remains unresolved.

Round 12 (2026-11-04, local x2 research commit `9bf12d5`) used the same GTX 1070 Ti,
582.78, 1080p SDR, XeSS Quality 1130x636, early alternating one-pass NR, x2,
VSync On and uncapped. Fourteen provider switches/reload completed in 421.427 s,
with zero renderer/GPU failures or slot exhaustion and one NGX feature create.
Maximum request-to-replacement-plus-warmup was 1048.745 ms. The small later
same-provider local-memory increase (+1.676 MiB) and rising allocation counts
were retained; this is not indefinite leak qualification. Direct menu Apply
was independently exercised. Input/Reflex latency and active VRR were unmeasured.

## Original record identities

These hashes identify the original measurement records. Paths in this table are archive identifiers.

| Record | SHA-256 |
| --- | --- |
| `lanes/integration/round7/REPORT.md` | `980cf55c8557bf3162dd0eac445f0d7dbe7ce3545afc28a243ad157165c86267` |
| `lanes/integration/round9/REPORT.md` | `6b8047b440900ebc40a977eaf16b78ae2d025ae888943f5224a2cf88d30b5d15` |
| `lanes/integration/round12/REPORT.md` | `60af3e179a218ce54abc4f1c1e2230c256a63afd5bf62c69b2ea016044c33033` |

## Standalone build verification

Fresh builds from the original provider and pinned compilers reproduced all
32 c10 and 38 c15 native PTX files and all 71 cubins in each pack. The HC1
manifests, DG2 pack bytes and c15 launch-rule serialization matched their
references. The [regeneration guide](../REGENERATION.md) identifies each
output. Six Release CTests passed, including inspection of both actual packs
and rejection of tampered and truncated copies. The tooling target ran eight
Python cases. The preserved WARP composition test is outside this CPU suite.
