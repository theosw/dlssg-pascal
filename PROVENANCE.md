# Per-file provenance

TRP-076 in the table means TRP 0.7.6 research revision
`711d5eeea41884eae27a2b74f7456171f4609522`. The research heads and lab
base are unpublished local commits. The [0.7.6 patch](integration/trp-076.patch)
contains the current port. The [integration guide](integration/README.md)
identifies the public release bases and the two older patches.

The component began as an extraction of Theo's TRP-authored Pascal FG research, based on lab
head `94bc35d071b3028711a13502883bc1746874e25d`; original research head is
`9bf12d57033dbf2ab8e03c960e13c6c484730ce2`. `TRP-lab:` below means that exact
lab revision. The historical lab diff is against
`1d07ba4a512e2b7c95db7c95967e1e0df404b1d6`, and includes only research-added
host/build/UI changes. It preserves live provider-switch/presenter call sites
without duplicating the rest of the renderer.

The two NR lowering/grouping scripts come from TRP
at `134498c632b1651ea9d98395f39054e75af43f43`. Emulation source and LICENSE
were read from dlssnr-pascal at `8a7b3a19070ba2cf60ecb663bc4191f719c74c05`.
`hillclimb/` and `kernel-lane/` name the non-git authored research folders;
their source-producing logs are identified in `research/lane-log-lock.json`.
`program-lock.json` records the exact selected source lane, flags, historical
PTX and cubin hashes. No research directory is required by the builder.

Source copies carry the component licence header and use LF. Nine DL1/DL2
CUDA snapshots also shorten a comment label. “Identical” refers to the source
before those edits. Both pack rebuilds verify the resulting compiled bytes.
The two standalone NGX parameter include names share one implementation.
Optional research runners accept an external workspace and a remote host.

The CUDA kernels reimplement observed behavior and numerical conventions.
The recipes store generated-base and result hashes, character spans and
authored edits. Inherited instruction bodies, weights and pretransformed
weights are regenerated or supplied externally. Entry names, parameter
layouts, launch geometry, provider offsets, short machine-code signatures
and fingerprints identify the vendor interfaces and version. The
[third-party notices](THIRD-PARTY.md) document TRP's licence and the
temporal helper's MIT attribution.

## MFG lineage

c11 adds P1/2/5/6 from DL2 block0. Block1 adds P9/11/12/13.
c13b combines those lanes with output-v1 P60/62/63/70 and retains c10 P39.
The `select` lane replaces P0/2/3/4/5/6/9/10 and fourteen rules. Together
with output-r2's four final utility recipes and two new P63 rules it produces
c14. The DL1 `pre` selection then replaces nine programs, removes eight
rules and adds twenty for c15. The program locks carry the final selections.
Superseded c11/block1 CUDA and output-v1 recipes are omitted wherever a later
selection replaces them. The c10 inputs and pre-existing source archive remain
available for reproducing c10 and studying earlier designs.

The surviving c11 input is P1 (`p1v`). Block1 contributes P11/12/13,
`select` contributes eight DL2 programs and `pre` contributes P17/18/21/28/29/31/32/36/37.
P60's final recipe depends on c10's bit-row transform. The temporal clone
uses the temporal recipe over original P46 before lowering. P46 itself keeps its c10
x2 implementation. P70 then receives its own output-r2 recipe.

## Files

Every checked-in file is listed below, including this document. "New" means
created for this standalone extraction rather than present in either TRP branch.
No Git history from TRP was imported: only the selected source and integration
delta are included.

| File | Source / relationship to TRP |
| --- | --- |
| `.gitattributes` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `.gitignore` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `CMakeLists.txt` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `LICENSE` | dlssnr-pascal LICENSE (TRP GPL-3.0 with project exceptions); identical |
| `PROVENANCE.md` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `README.md` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `REGENERATION.md` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `THIRD-PARTY.md` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `integration/README.md` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `integration/trp-lab.patch` | TRP 1d07ba4a512e2b7c95db7c95967e1e0df404b1d6..94bc35d071b3028711a13502883bc1746874e25d; modified host call sites only; extracted integration diff |
| `licenses/RTX40MFG-MIT.txt` | TRP extern/dlssg-turing/extern/RTX40MFG/LICENSE; identical notice |
| `research/BEST.md` | hillclimb/BEST.md; excerpt/adapted research record; not current instructions |
| `research/EVIDENCE.md` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `research/HILLCLIMB.md` | hillclimb/HILLCLIMB.md; excerpt/adapted research record; not current instructions |
| `research/LANES.md` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `research/lane-log-lock.json` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `src/FrameGen/DlssgPascalAbi.h` | TRP-076 `src/FrameGen/DlssgPascalAbi.h`, verbatim except licence header and LF. |
| `src/FrameGen/DlssgPascalCandidate.h` | TRP-076 `src/FrameGen/DlssgPascalCandidate.h`, verbatim except licence header and LF. |
| `src/FrameGen/DlssgPascalCapture.h` | TRP-076 `src/FrameGen/DlssgPascalCapture.h`, verbatim except licence header and LF. |
| `src/FrameGen/DlssgPascalCompose.cpp` | TRP-076 `src/FrameGen/DlssgPascalCompose.cpp`, verbatim except licence header and LF. |
| `src/FrameGen/DlssgPascalCompose.h` | TRP-076 `src/FrameGen/DlssgPascalCompose.h`, verbatim except licence header and LF. |
| `src/FrameGen/DlssgPascalContract.h` | TRP-076 `src/FrameGen/DlssgPascalContract.h`, verbatim except licence header and LF. |
| `src/FrameGen/DlssgPascalInventory.h` | TRP-076 `src/FrameGen/DlssgPascalInventory.h`, verbatim except licence header and LF. |
| `src/FrameGen/DlssgPascalPacing.h` | TRP-076 `src/FrameGen/DlssgPascalPacing.h`, verbatim except licence header and LF. |
| `src/FrameGen/DlssgPascalPresent.h` | TRP-076 `src/FrameGen/DlssgPascalPresent.h`, verbatim except licence header and LF. |
| `src/FrameGen/DlssgPascalResearch.cpp` | TRP-076 `src/FrameGen/DlssgPascalResearch.cpp`, verbatim except licence header and LF. |
| `src/FrameGen/DlssgPascalResearch.h` | TRP-076 `src/FrameGen/DlssgPascalResearch.h`, verbatim except licence header and LF. |
| `src/FrameGen/DlssgPascalRuntimeState.h` | TRP-076 `src/FrameGen/DlssgPascalRuntimeState.h`, verbatim except licence header and LF. |
| `src/FrameGen/DlssgPascalSchedule.h` | TRP-076 `src/FrameGen/DlssgPascalSchedule.h`, verbatim except licence header and LF. |
| `src/FrameGen/DlssgPascalSwitch.h` | TRP-076 `src/FrameGen/DlssgPascalSwitch.h`, verbatim except licence header and LF. |
| `src/FrameGen/FrameGenerationProvider.h` | TRP-076 `src/FrameGen/FrameGenerationProvider.h`, verbatim except licence header and LF. |
| `src/FrameGen/NgxModulePathHook.cpp` | TRP-076 `src/FrameGen/NgxModulePathHook.cpp`, verbatim except licence header and LF. |
| `src/FrameGen/NgxModulePathHook.h` | TRP-076 `src/FrameGen/NgxModulePathHook.h`, verbatim except licence header and LF. |
| `src/FrameGen/ResearchNgxParameters.h` | TRP-076 `src/FrameGen/ResearchNgxParameters.h`, verbatim except licence header and LF. |
| `src/FrameGen/NgxParameters.h` | Standalone forwarding header preserving the original include and namespace for callers of the pre-0.7.6 map. |
| `src/FrameGen/PresentationVSync.h` | TRP-076 `src/FrameGen/PresentationVSync.h`, verbatim except licence header and LF. |
| `src/FrameGen/SteadyPacing.h` | TRP-076 `src/FrameGen/SteadyPacing.h`, verbatim except licence header and LF. |
| `src/runtime.cpp` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `src/runtime.hpp` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `tests/DlssgPascalCandidateTests.cpp` | TRP-076 `tests/DlssgPascalCandidateTests.cpp`, verbatim except licence header and LF. |
| `tests/DlssgPascalComposeTests.cpp` | TRP-076 `tests/DlssgPascalComposeTests.cpp`, verbatim except licence header and LF. |
| `tests/DlssgPascalPacingTests.cpp` | TRP-076 `tests/DlssgPascalPacingTests.cpp`, verbatim except licence header and LF. |
| `tests/DlssgPascalTests.cpp` | TRP-076 `tests/DlssgPascalTests.cpp`, verbatim except licence header and LF. |
| `tests/NgxHookProvider.cpp` | TRP-076 `tests/NgxHookProvider.cpp`, verbatim except licence header and LF. |
| `tests/PackIdentityTests.cpp` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `tests/test_tooling.py` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `tools/audit_tree.py` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `tools/build_pack.py` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `tools/descriptors.json` | c10 DG2 exact production descriptors (numeric launch metadata); extracted metadata |
| `tools/extend_lowering.py` | kernel lane extend_lowering.py; adapted: explicit emulation argument, no workstation paths |
| `tools/historical/translate_pack.py` | TRP-lab:tools/dlssg-pascal/translate_pack.py; adapted: original DG2 translator plus external-output refusal |
| `tools/inventory.py` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `tools/launch-rules.json` | hillclimb combined/c10-rules.json; identical metadata (JSON normalized) |
| `tools/pascal_groups.py` | TRP main tools/nr-runtime/pascal_groups.py; identical |
| `tools/pascal_lowering.py` | TRP main tools/nr-runtime/pascal_lowering.py; identical |
| `tools/program-lock.json` | c10 manifest and lane source/build receipts; new classification and lock |
| `tools/research/README.md` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `tools/research/chain.cpp` | hillclimb/tools/chain.cpp; identical substantive source; licence/LF/EOF normalization |
| `tools/research/compare.py` | hillclimb/tools/compare.py; identical |
| `tools/research/dispatch.py` | kernel-lane/dispatch.py; adapted |
| `tools/research/e2e.py` | hillclimb/tools/e2e.py; adapted |
| `tools/research/e2e.sh` | hillclimb/tools/e2e.sh; identical except LF normalization |
| `tools/research/frame/frame.py` | hillclimb/tools-frame/frame.py; adapted |
| `tools/research/frame/frame.sh` | hillclimb/tools-frame/frame.sh; identical except LF normalization |
| `tools/research/frame/originals.h` | hillclimb/lanes/frame/originals.h; identical except LF normalization |
| `tools/research/frame/pack_loader.h` | hillclimb/lanes/frame/pack_loader.h; identical except LF normalization |
| `tools/research/frame/png.h` | hillclimb/lanes/frame/png.h; identical except LF normalization |
| `tools/research/frame/probe.cpp` | hillclimb/lanes/frame/probe.cpp; identical except LF normalization |
| `tools/research/frame/telemetry.h` | hillclimb/lanes/frame/telemetry.h; identical except LF normalization |
| `tools/research/remote_run.py` | New standalone SSH staging and GPU lock invocation shared by the two optional research runners. |
| `tools/research/pack.py` | hillclimb/tools/pack.py; adapted |
| `tools/rule-inventory.json` | New per-rule classification derived from c10 launch rules and exact production descriptors |
| `tools/sources/archive/dl1/round2/conv1vector.cu` | hillclimb/lanes/dl1/round2/conv1vector.cu; identical except LF normalization |
| `tools/sources/archive/dl1/round2/conv3stage-limit.cu` | hillclimb/lanes/dl1/round2/conv3stage-limit.cu; identical except LF normalization |
| `tools/sources/archive/dl1/round2/conv3stage.cu` | hillclimb/lanes/dl1/round2/conv3stage.cu; identical except LF normalization |
| `tools/sources/archive/dl1/round2/conv3vector-n16.cu` | hillclimb/lanes/dl1/round2/conv3vector-n16.cu; identical except LF normalization |
| `tools/sources/archive/dl1/round2/conv3vector-r0.cu` | hillclimb/lanes/dl1/round2/conv3vector-r0.cu; identical except LF normalization |
| `tools/sources/archive/dl1/round2/conv3vector.cu` | hillclimb/lanes/dl1/round2/conv3vector.cu; identical except LF normalization |
| `tools/sources/archive/dl1/round2/element.cu` | hillclimb/lanes/dl1/round2/element.cu; identical except LF normalization |
| `tools/sources/archive/dl1/round2/upscale.cu` | hillclimb/lanes/dl1/round2/upscale.cu; identical except LF normalization |
| `tools/sources/archive/dl1conv/conv1.cu` | hillclimb/lanes/dl1conv/conv1.cu; identical except LF normalization |
| `tools/sources/archive/dl1conv/conv1full.cu` | hillclimb/lanes/dl1conv/conv1full.cu; identical except LF normalization |
| `tools/sources/archive/dl1conv/conv1fullvec.cu` | hillclimb/lanes/dl1conv/conv1fullvec.cu; identical except LF normalization |
| `tools/sources/archive/dl1conv/conv1mem.cu` | hillclimb/lanes/dl1conv/conv1mem.cu; identical except LF normalization |
| `tools/sources/archive/dl1conv/conv1vec.cu` | hillclimb/lanes/dl1conv/conv1vec.cu; identical except LF normalization |
| `tools/sources/archive/dl1conv/conv1vol.cu` | hillclimb/lanes/dl1conv/conv1vol.cu; identical except LF normalization |
| `tools/sources/archive/dl1conv/conv26.cu` | hillclimb/lanes/dl1conv/conv26.cu; identical except LF normalization |
| `tools/sources/archive/dl1conv/conv26mem.cu` | hillclimb/lanes/dl1conv/conv26mem.cu; identical except LF normalization |
| `tools/sources/archive/dl1conv/conv3.cu` | hillclimb/lanes/dl1conv/conv3.cu; identical except LF normalization |
| `tools/sources/archive/dl1conv/conv3mem.cu` | hillclimb/lanes/dl1conv/conv3mem.cu; identical except LF normalization |
| `tools/sources/archive/dl1conv/pool-v1.cu` | hillclimb/lanes/dl1conv/pool-v1.cu; identical except LF normalization |
| `tools/sources/archive/dl1conv/pool.cu` | hillclimb/lanes/dl1conv/pool.cu; identical except LF normalization |
| `tools/sources/archive/dl2b0/best-0.cu` | hillclimb/lanes/dl2b0/best-0.cu; identical except LF normalization |
| `tools/sources/archive/dl2b0/best-2.cu` | hillclimb/lanes/dl2b0/best-2.cu; identical except LF normalization |
| `tools/sources/archive/dl2b0/best-3.cu` | hillclimb/lanes/dl2b0/best-3.cu; identical except LF normalization |
| `tools/sources/archive/dl2b0/best-4.cu` | hillclimb/lanes/dl2b0/best-4.cu; identical except LF normalization |
| `tools/sources/archive/dl2b0/best-5.cu` | hillclimb/lanes/dl2b0/best-5.cu; identical except LF normalization |
| `tools/sources/archive/dl2b0/best-6.cu` | hillclimb/lanes/dl2b0/best-6.cu; identical except LF normalization |
| `tools/sources/archive/dl2b0/global-u4.cu` | hillclimb/lanes/dl2b0/global-u4.cu; identical except LF normalization |
| `tools/sources/archive/dl2b0/global-weights.cu` | hillclimb/lanes/dl2b0/global-weights.cu; identical except LF normalization |
| `tools/sources/archive/dl2b0/native.cu` | hillclimb/lanes/dl2b0/native.cu; identical except LF normalization |
| `tools/sources/archive/dl2b0/optimized.cu` | hillclimb/lanes/dl2b0/optimized.cu; identical except LF normalization |
| `tools/sources/archive/dl2b0/staged-volatile.cu` | hillclimb/lanes/dl2b0/staged-volatile.cu; identical except LF normalization |
| `tools/sources/archive/dl2b0/staged.cu` | hillclimb/lanes/dl2b0/staged.cu; identical except LF normalization |
| `tools/sources/archive/dl2b0/wide.cu` | hillclimb/lanes/dl2b0/wide.cu; identical except LF normalization |
| `tools/sources/archive/dl2b1/native-10.cu` | hillclimb/lanes/dl2b1/native-10.cu; identical |
| `tools/sources/archive/dl2b1/native-11.cu` | hillclimb/lanes/dl2b1/native-11.cu; identical |
| `tools/sources/archive/dl2b1/native-12.cu` | hillclimb/lanes/dl2b1/native-12.cu; identical |
| `tools/sources/archive/dl2b1/native-13.cu` | hillclimb/lanes/dl2b1/native-13.cu; identical |
| `tools/sources/archive/dl2b1/native-9.cu` | hillclimb/lanes/dl2b1/native-9.cu; identical |
| `tools/sources/archive/dl2b1/native.cuh` | hillclimb/lanes/dl2b1/native.cuh; identical |
| `tools/sources/archive/k21/best.cu` | hillclimb/lanes/k21/best.cu; identical |
| `tools/sources/emu/pascal_emulation.cu` | dlssnr-pascal tools/sources/emu/pascal_emulation.cu; identical |
| `tools/sources/program-0/best-0.cu` | hillclimb/lanes/dl2b0/round2/best-0.cu; identical |
| `tools/sources/program-10/native-10.cu` | hillclimb/lanes/dl2b1/round2/best/sources/10/native-10.cu; identical |
| `tools/sources/program-10/native-branch13.cuh` | hillclimb/lanes/dl2b1/round2/best/sources/10/native-branch13.cuh; identical |
| `tools/sources/program-10/native-grouped.cuh` | hillclimb/lanes/dl2b1/round2/best/sources/10/native-grouped.cuh; identical |
| `tools/sources/program-10/native.cuh` | hillclimb/lanes/dl2b1/round2/best/sources/10/native.cuh; identical |
| `tools/sources/program-11/native-11.cu` | hillclimb/lanes/dl2b1/round2/best/sources/11/native-11.cu; identical |
| `tools/sources/program-11/native-branch13.cuh` | hillclimb/lanes/dl2b1/round2/best/sources/11/native-branch13.cuh; identical |
| `tools/sources/program-11/native-grouped.cuh` | hillclimb/lanes/dl2b1/round2/best/sources/11/native-grouped.cuh; identical |
| `tools/sources/program-11/native.cuh` | hillclimb/lanes/dl2b1/round2/best/sources/11/native.cuh; identical |
| `tools/sources/program-12/native-12.cu` | hillclimb/lanes/dl2b1/round2/best/sources/12/native-12.cu; identical |
| `tools/sources/program-12/native-branch13.cuh` | hillclimb/lanes/dl2b1/round2/best/sources/12/native-branch13.cuh; identical |
| `tools/sources/program-12/native-grouped.cuh` | hillclimb/lanes/dl2b1/round2/best/sources/12/native-grouped.cuh; identical |
| `tools/sources/program-12/native.cuh` | hillclimb/lanes/dl2b1/round2/best/sources/12/native.cuh; identical |
| `tools/sources/program-13/native-13.cu` | hillclimb/lanes/dl2b1/round2/best/sources/13/native-13.cu; identical |
| `tools/sources/program-13/native-branch13.cuh` | hillclimb/lanes/dl2b1/round2/best/sources/13/native-branch13.cuh; identical |
| `tools/sources/program-13/native-grouped.cuh` | hillclimb/lanes/dl2b1/round2/best/sources/13/native-grouped.cuh; identical |
| `tools/sources/program-13/native.cuh` | hillclimb/lanes/dl2b1/round2/best/sources/13/native.cuh; identical |
| `tools/sources/program-14/conv1vector.cu` | hillclimb/lanes/dl1/round2/conv1vector.cu; identical |
| `tools/sources/program-15/conv1vector.cu` | hillclimb/lanes/dl1/round2/conv1vector.cu; identical |
| `tools/sources/program-16/16.cu` | hillclimb/lanes/dl1/round3/best/16.cu; identical (source comment label shortened) |
| `tools/sources/program-19/conv1vector.cu` | hillclimb/lanes/dl1/round2/conv1vector.cu; identical |
| `tools/sources/program-2/best-2.cu` | hillclimb/lanes/dl2b0/round2/best-2.cu; identical |
| `tools/sources/program-20/conv1vector.cu` | hillclimb/lanes/dl1/round2/conv1vector.cu; identical |
| `tools/sources/program-21/21.cu` | hillclimb/lanes/dl1/round3/best/21.cu; identical (source comment label shortened) |
| `tools/sources/program-22/pool.cu` | hillclimb/lanes/dl1conv/pool.cu; identical |
| `tools/sources/program-23/conv1vector.cu` | hillclimb/lanes/dl1/round2/conv1vector.cu; identical |
| `tools/sources/program-24/conv1vec.cu` | hillclimb/lanes/dl1conv/conv1vec.cu; identical |
| `tools/sources/program-25/25.cu` | hillclimb/lanes/dl1/round3/best/25.cu; identical (source comment label shortened) |
| `tools/sources/program-26/26.cu` | hillclimb/lanes/dl1/round3/best/26.cu; identical (source comment label shortened) |
| `tools/sources/program-27/conv1vec.cu` | hillclimb/lanes/dl1conv/conv1vec.cu; identical |
| `tools/sources/program-29/element.cu` | hillclimb/lanes/dl1/round2/element.cu; identical |
| `tools/sources/program-3/best-3.cu` | hillclimb/lanes/dl2b0/round2/best-3.cu; identical |
| `tools/sources/program-30/conv1vec.cu` | hillclimb/lanes/dl1conv/conv1vec.cu; identical |
| `tools/sources/program-32/element.cu` | hillclimb/lanes/dl1/round2/element.cu; identical |
| `tools/sources/program-33/conv1vec.cu` | hillclimb/lanes/dl1conv/conv1vec.cu; identical |
| `tools/sources/program-34/conv1vector.cu` | hillclimb/lanes/dl1/round2/conv1vector.cu; identical |
| `tools/sources/program-35/conv1vec.cu` | hillclimb/lanes/dl1conv/conv1vec.cu; identical |
| `tools/sources/program-37/element.cu` | hillclimb/lanes/dl1/round2/element.cu; identical |
| `tools/sources/program-38/conv1vector.cu` | hillclimb/lanes/dl1/round2/conv1vector.cu; identical |
| `tools/sources/program-4/best-4.cu` | hillclimb/lanes/dl2b0/round2/best-4.cu; identical |
| `tools/sources/program-5/source.cu` | hillclimb/lanes/dl2/round3/best/sources/5/source.cu; identical |
| `tools/sources/program-6/source.cu` | hillclimb/lanes/dl2/round3/best/sources/6/source.cu; identical (source comment label shortened) |
| `tools/sources/program-7/source.cu` | hillclimb/lanes/dl2/round3/best/sources/7/source.cu; identical |
| `tools/sources/program-9/source.cu` | hillclimb/lanes/dl2/round3/best/sources/9/source.cu; identical (source comment label shortened) |
| `tools/tolerances.json` | hillclimb/tools/tolerances.json; identical |
| `tools/transform.py` | New standalone extraction file; TRP research behavior, identities and evidence as documented above |
| `tools/transforms/46.json` | New hash-bound numeric recipe over DLL-generated text; frame lane authored utility edits |
| `tools/transforms/60.json` | New hash-bound numeric recipe over DLL-generated text; frame lane authored utility edits |
| `tools/transforms/temporal.json` | New hash-bound numeric recipe over DLL-generated text; TRP/dlssg-turing temporal-clone semantics, upstream MIT notice retained |
| `integration/trp-076.patch` | TRP 0.7.6 base `a02b568dc57b70a2dc3723f7788d820d9baac888` to TRP-076, excluding the probe README with machine-specific examples. All 43 included paths reproduce the corresponding research blobs. |
| `integration/trp-071.patch` | TRP-derived source diff from 0.7.1 main to the pinned research commit in integration/README.md |
| `tools/c15/descriptors.json` | TRP-derived DG2 rows from the 0.7.1 production-descriptors.json and c15 launch rules, in loader order |
| `tools/c15/launch-rules.json` | TRP-authored ordered rules from hillclimb/combined/c15-rules.json, LF in source |
| `tools/c15/overrides.json` | TRP-derived program selections, flags, native PTX/cubin and container hashes from block0/block1, select, pre and output-r2 receipts |
| `tools/sources/mfg/b0x32t128/source.cu` | Authored CUDA for P0 from mfg-r2-dl2/b0x32t128/source.cu |
| `tools/sources/mfg/dl1/resample.cu` | Authored CUDA for P17, P18, P28, P29, P31, P32, P36, P37 from mfg-r3-dl1/resample.cu |
| `tools/sources/mfg/dl1/wino-pad.cu` | Authored CUDA for P21 from mfg-r3-dl1/packs/pre/wino-pad.cu (source comment label shortened) |
| `tools/sources/mfg/grid2b/source.cu` | Authored CUDA for P2, P3, P4, P10 from mfg-r2-dl2/grid2b/source.cu, mfg-r2-dl2/cell3/source.cu, mfg-r2-dl2/cell4/source.cu, mfg-r2-dl2/grid10b/source.cu |
| `tools/sources/mfg/p1v/source.cu` | Authored CUDA for P1 from mfg-dl2-block0/p1v/source.cu |
| `tools/sources/mfg/pair6/source.cu` | Authored CUDA for P6 from mfg-r2-dl2/pair6/source.cu (source comment label shortened) |
| `tools/sources/mfg/pair9/source.cu` | Authored CUDA for P9 from mfg-r2-dl2/pair9/source.cu (source comment label shortened) |
| `tools/sources/mfg/quad12/source.cu` | Authored CUDA for P12 from mfg-dl2-block1/quad12/source.cu |
| `tools/sources/mfg/quad13/source.cu` | Authored CUDA for P13 from mfg-dl2-block1/quad13/source.cu |
| `tools/sources/mfg/rSmall/source.cu` | Authored CUDA for P11 from mfg-dl2-block1/rSmall/source.cu |
| `tools/sources/mfg/sp5b/source.cu` | Authored CUDA for P5 from mfg-r2-dl2/sp5b/source.cu |
| `tools/transforms/c15/60.recipe.json` | Hash-bound copy ranges and lane-authored additions over the regenerated c10 P60 text from hillclimb/lanes/mfg-r2-output/packs/output-r2/60.recipe.json |
| `tools/transforms/c15/62.recipe.json` | Hash-bound copy ranges and lane-authored additions over the regenerated c10 P62 text from hillclimb/lanes/mfg-r2-output/packs/output-r2/62.recipe.json |
| `tools/transforms/c15/63.recipe.json` | Hash-bound copy ranges and lane-authored additions over the regenerated c10 P63 text from hillclimb/lanes/mfg-r2-output/packs/output-r2/63.recipe.json |
| `tools/transforms/c15/temporal-final.recipe.json` | Hash-bound copy ranges and lane-authored additions over the regenerated c10 Ptemporal-final text from hillclimb/lanes/mfg-r2-output/packs/output-r2/temporal-final.recipe.json |
