# DLSS-G on Pascal

Experimental developer component for DLSS Frame Generation on GTX 10 (sm_61)
in Theo's Render Pipeline (TRP). It rebuilds two compatibility packs from the
developer's own NVIDIA 310.9.1 DLL, inspects them on CPU, and supplies the
host integration for a research build of TRP Universal. c10 is the original
x2 experiment. The c15 evaluator can generate one, two or three intermediate
frames per rendered frame (x2, x3, x4).

No Pascal DLSS-G build or compatibility pack has been published. The research
ports are not part of any TRP release. Any future player build will come
through TRP, with packs distributed only on Nexus, never on GitHub.
This repository has no standalone game injector, DLSS Super Resolution or
DLAA implementation.
Neural Rendering (NR) on Pascal is a separate component, `theosw/dlssnr-pascal`.

## Measured scope

**Measured only on a GTX 1070 Ti in 8-bit SDR.** The host requires driver
582.78 or newer, CUDA driver API 12.9 or newer, and hardware-accelerated GPU
scheduling (HAGS). The c15 test instance used 1920×1080 and 2560×1440. x3 at
1440p was tested off-screen and remains unqualified in game. Input latency,
Reflex and physical panel cadence are unmeasured. VSync off can tear.

On the 0.7.6 research port, **96/96 off-screen images matched c15’s own
earlier GTX 1070 Ti output byte-for-byte** across both sizes and all three
multipliers. Mean GPU time per rendered frame was within 1.1% of stage 1
in every case. Against native RTX 4080 SUPER reference images on the same
fixture, RGB PSNR was 72.09–75.53 dB per generated index. The worst RGB
channel error was 49/255 and alpha matched exactly.

The two 0.7.6 x4 repeats used the same save, 144 Hz SDR and early NR. Each
provider ran one scored window of about 51 seconds per setting. Base FPS
counts rendered frames. Display p99 is the 99th-percentile interval between
PresentMon display events.

| 0.7.6 x4 | Pascal base FPS | XeFG Even base FPS | Pascal display p99 (ms) | XeFG Even display p99 (ms) |
| --- | ---: | ---: | ---: | ---: |
| 1080p, VSync on | 18.16 | 13.71 | 20.89 | 27.80 |
| 1440p, VSync off | 11.31 | 8.46 | 44.32 | 45.73 |

Only three of ten settings met the **assumed stage 2 thresholds**. These
four rows show the passing settings and the 1440p VSync-on throughput failure.
All ten settings and their acceptance criteria are in the [measurement record](research/EVIDENCE.md).

| Stage 2, early NR on | VSync | Pascal / XeFG Even base FPS | Pascal / XeFG Even display p99 (ms) | Result |
| --- | --- | ---: | ---: | --- |
| 1080p x3 | On | 19.60 / 15.32 | 27.85 / 41.68 | Pass |
| 1080p x4 | On | 18.11 / 13.73 | 20.89 / 27.79 | Pass |
| 1440p x4 | On | 11.28 / 12.49 | 41.69 / 111.16 | Fail · 9.7% base-FPS loss |
| 1440p x4 | Off | 11.32 / 8.71 | 44.27 / 45.53 | Pass |

During a **601-second 1080p x4 soak** on 0.7.6 with VSync and early NR on,
card VRAM stayed between 3,634 and 3,662 MiB on the same save without cell changes.

Stage 2’s 20-minute c15 x3 and x4 soaks included cell changes and reloads.
At x4, median whole-card usage rose from 4,135 to 5,192 MiB between the first
and last Riverwood visits. The process-local DXGI medians rose from 2,693 to
2,931 MiB. The x3 run showed comparable whole-card growth. The cause remains
unexplained, as it did in an earlier x2 test. [Stage 2 measurements and source](research/EVIDENCE.md#stage-2-memory-during-cell-changes)

An earlier x2 build also had an unexplained flashing report in LoreRim.
Short 0.7.6 test-instance captures at x2/x3/x4 did not reproduce it. It has
yet to be rechecked in LoreRim.

## Build and verify

Use Windows x64, Python 3.10+, CMake 3.21+, Visual Studio 2022 C++ and the
Windows SDK. Supply these inputs locally:

- Original `nvngx_dlssg.dll` 310.9.1, 7,460,976 bytes, SHA-256
  `ff6e90eb78b827927dff5b4ecc6b1c870c2e9bca29ed9f48c7d348cc9e170b82`.
- CUDA 12.9 **V12.9.86** (`nvcc`, `ptxas`, `fatbinary`) and CUDA 13.4
  **V13.4.92** (`cuobjdump` for extraction). Use x64 MSVC **19.44.35215**.
- NGX SDK headers for the C++ parameter-map tests. Pack regeneration uses the
  Python standard library and the pinned toolchains. CPU tests and pack builds
  run without a GPU.

From the repository root, set the paths below to your installations. Choose
a new output directory outside the checkout for each pack.

```powershell
$build = Join-Path (Split-Path -Parent $PWD.Path) 'dlssg-build'
$inputs = @('--official', '<original-dll>', '--cuda12', '<cuda-12.9-root>',
            '--cuda13', '<cuda-13.4-root>', '--vcvars', '<path-to-vcvars64.bat>')
python -I -B tools/build_pack.py @inputs --target c10 --output "$build/c10"
python -I -B tools/build_pack.py @inputs --target c15 --output "$build/c15"
```

Both packs must reproduce all 71 cubins. Inspect each output's
`acceptance.json` for `complete: true`, `matched: true`, and
`externalInputs: []`. No historical PTX, prior pack or model data is a build
input. The [regeneration guide](REGENERATION.md) lists the HC1 manifest
identities, rule checks and per-program receipts.

| DG2 target | Bytes | Native PTX matches | Expected pack SHA-256 |
| --- | ---: | ---: | --- |
| c10 | 821,348 | 32/32 | `e959cae6e24e5f980721eafa78cd70873ba9670092cc4af6fca079b898ad768a` |
| c15 | 819,260 | 38/38 | `621da600de2421ba6a23c7f5365346768599a8d37992105e78a2cdd8741506f3` |

Build and run the standalone CPU suite, including admission and rejection
tests on both regenerated packs:

```powershell
cmake -S . -B "$build/host" -G "Visual Studio 17 2022" -A x64 `
  "-DDLSSG_PASCAL_NGX_INCLUDE_DIR=<ngx-sdk-include>" `
  "-DDLSSG_PASCAL_TEST_c10=$build/c10/c10.trpk" `
  "-DDLSSG_PASCAL_TEST_c15=$build/c15/c15.trpk"
cmake --build "$build/host" --config Release
ctest --test-dir "$build/host" -C Release --output-on-failure
```

Without the two optional pack arguments, CTest runs the four CPU contract
and tooling targets. The [integration guide](integration/README.md) covers
the 0.7.6 patch, evaluator dependencies and older 0.7.1 and lab references.

## Source and terms

Theo's CUDA kernels reimplement the observed behavior, using compatible
entry points, parameter layouts, weight offsets, numerical constants and
rounding. Other programs are lowered from the supplied DLL. Hash-bound
recipes refer to spans of that generated text and store authored edits.
NVIDIA DLLs, kernels, compiled PTX, weights, packs and captured tensors
stay outside Git. The project licence covers the TRP source. NVIDIA inputs
and their derived outputs retain their separate terms. See the
[per-file provenance](PROVENANCE.md), [licence](LICENSE) and
[third-party notices](THIRD-PARTY.md).
