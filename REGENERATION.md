# Byte-exact c10 and c15 regeneration

`tools/build_pack.py` rebuilds the c10 and c15 DG2 packs from the user's
original 310.9.1 DLL, committed authored source/recipes and pinned toolchains.
No historical PTX, cubin, pack, lane directory, fixture, reference output,
weight extraction or GPU run is a build input. `externalInputs` is empty in
`tools/program-lock.json`; only the explicitly supplied original DLL/toolchains
are external prerequisites. All generated artifacts remain outside this repo.

All 32 c10 native sources also compile to byte-identical historical PTX, before
assembly. Those PTX hashes are now enforced in the program lock as well as the
71 cubin hashes. Licence comments and external source/build paths do not change
the pinned output. No compiler-generated PTX is stored in Git.

The accepted c10 output is 821,348 bytes, SHA-256
`E959CAE6E24E5F980721EAFA78CD70873BA9670092CC4AF6FCA079B898AD768A`.
The extraction verified that identity against a read-only local copy of the
installed research c10 artifact, then independently rebuilt every program.

## Selecting c15

Use the same DLL and compiler arguments with `--target c15 --output D:/dlssg-build/c15`.
The target defaults to c10. Both require MSVC 19.44.35215 from the x64 vcvars
environment. Each build uses a fresh directory and regenerates 71 cubins.

| Target | Native PTX checked | Exact HC1 manifest SHA-256 | Exact DG2 SHA-256 |
| --- | ---: | --- | --- |
| c10 | 32 | `43c0a4393039b6256446e980a818d8e67f7bd0036a69a38fc542a1e1ff6454bd` | `e959cae6e24e5f980721eafa78cd70873ba9670092cc4af6fca079b898ad768a` |
| c15 | 38 | `e4fd4ca51c991c71081807ec8b5ce25410a69c08127f3c46c7e0e4302cce6702` | `621da600de2421ba6a23c7f5365346768599a8d37992105e78a2cdd8741506f3` |

`tools/c15/overrides.json` selects 21 native program replacements and four
utility recipes over c10. It pins the exact CUDA flags, native PTX hashes and
cubin identities. Unchanged programs inherit their c10 locks. Of the 71 c15
programs, 38 are native, five use post-lowering utility recipes (including
the inherited P46), and 28 use the ordinary lowering path.

P60 applies the c10 row-mask transform followed by the final output-r2 recipe.
P62 and P63 start with their freshly lowered DLL text. P70 uses the temporal
clone of the original P46, lowered separately, before its output-r2 transform.
Each step validates its own input and output hashes. P39 retains c10's cubin.

The full ordered 100-rule set is in `tools/c15/launch-rules.json`.
The builder emits the historical CRLF serialization as `c15-rules.json`
beside the `hc1/` directory, SHA-256
`923fec11a50b8b121ede12fc7f71acbd521d1b759166286ef9f1283e571e6cce`.
The TRP production inventory plus those rules gives 130 exact DG2 descriptors
in `tools/c15/descriptors.json`, including temporal-final at both sizes.
All five pooling launches per size match P22 with original block [4,4,16].
Eight [4,4,32] harness aliases occur only in HC1.

Both targets write `hc1/pack.json`, the DG2 file, per-program hashes in
`program-results.json`, and the checked identities in `acceptance.json`.
The c10 HC1 includes four named PTX sidecars. c15 uses cubin-only HC1 records.
To include both real packs in CTest, configure the CPU build with
`-DDLSSG_PASCAL_TEST_c10=D:/dlssg-build/c10/c10.trpk` and
`-DDLSSG_PASCAL_TEST_c15=D:/dlssg-build/c15/c15.trpk`.

## c10 program classification

`tools/program-lock.json` classifies every program, pins every cubin hash, and
records the CUDA file/defines and source lane for every native replacement.
`python -I -B tools/inventory.py` prints all 71 program and 84 rule rows.

| Class | Programs | Recipe |
| --- | --- | --- |
| Native CUDA (32) | 0,2,3,4,5,6,7,9,10,11,12,13,14,15,16,19,20,21,22,23,24,25,26,27,29,30,32,33,34,35,37,38 | Compile the frozen CUDA/header sets with their locked macro definitions using CUDA 12.9, `-ptx -arch=sm_61 -O3`, then ptxas `-arch=sm_61 -O3`. |
| Lowered plus authored utility transform (2) | 46,60 | Extract SM89 PTX from the original DLL, apply Pascal lowering, then the hash-bound utility recipe. |
| Lowered NVIDIA (37) | All other IDs 0–69, plus `temporal-final` | Extract from the DLL and lower; temporal-final additionally applies the authored temporal-clone recipe to the DLL's program 46 before lowering. |

The native CUDA implements compatible convolution, interpolation, pooling,
activation and buffer-layout behavior. Winograd DL1 uses FP32 F(2x2,3x3);
DL2 programs 6/9 use horizontal F(4,3). It is authored source, not a textual
translation of exported PTX. Parameter names/layout facts preserve the provider
interface; no weights or pretransformed model data are committed.

The builder maps each locked fatbin RVA through the supplied PE's section table
and uses CUDA 13.4 cuobjdump to extract exactly one SM89 program. The pinned
provider hash is verified before extraction. Existing NR `pascal_lowering.py`
and `pascal_groups.py` plus FG `extend_lowering.py` lower tensor operations,
ldmatrix, packed conversion and post-Volta memory operations. The seven
emulation functions are freshly compiled from authored CUDA with `-rdc=true`
and no fast math. It checks the pinned nvcc/ptxas/fatbinary/cuobjdump versions.

## Numeric transforms

`tools/transforms/{46,60,temporal}.json` hold source/result text hashes,
zero-based character spans into generated text, and authored additions. They
store no deleted instructions, proprietary context or complete kernel bodies.
A changed base, invalid span or changed result refuses. Text is read with
Python's universal newline normalization and emitted as explicit CRLF for
assembly. The original extracted whitespace and stand-in function text are
part of the base identity.

- 46: v5-halo46 distributes the extra 68 halo loads among the first 68 of 256
  workers, preserving the original active-pixel mapping. Duplicated inherited
  code is referenced numerically with authored register/label renames.
- 60: v3-bitrows60 packs mask rows with ballots and computes dilation windows
  with shared words/bitwise operations. Inherited arithmetic is referenced;
  the new row-mask algorithm is authored.
- temporal-final: reproduces the named temporal clone previously generated by
  dlssg-turing's RTX40MFG helper, with its temporal input and directional
  multipliers. It is unused by the native x2 presenter but remains required for
  the original 71-program pack identity. Only offsets and edit fragments are
  stored. The upstream MIT notice is retained.

The native kernel sources and full per-unit defines are more maintainable than
historical PTX. Useful superseded sources, including k21 v16 and first-round
DL1/DL2 kernels, are in `tools/sources/archive/`; they are not selected for c10.
`research/LANES.md` records the source-producing LOG findings and log identities.

## c10 launch rules and pack format

The production descriptor rows combine observed provider launch metadata with TRP's replacement geometry and limits:

- `launch-rules.json`: 84 HC1 hill-climb overrides. `rule-inventory.json`
  classifies each individually: 76 production overrides and eight synthetic
  pooling aliases for program 22. The eight `[4,4,32]` block aliases do not occur
  in the captured production schedules; they remain preserved for the network
  harness. They are not silently promoted to production descriptors.
- `descriptors.json`: 128 exact production descriptor rows, preserving both
  resolutions and original/replacement geometry, dynamic shared storage and
  argument bytes. Descriptors without a hill-climb override retain the original
  geometry. CPU tests check every override mapping and all descriptor keys.
- DG2 consists of the 8-byte magic, u32 program/descriptor counts, 32 provider
  hash bytes, 71 ordered length/hash/cubin records, then 128 little-endian
  twenty-u32 rules. Program order is 0–69 followed by temporal-final.

`tools/historical/translate_pack.py` preserves the original translation tool.
The current builder directly assembles these locked descriptors without
requiring the historical baseline manifest and schedule captures.

## Acceptance

Use the README command with a new external output directory. The builder checks
every cubin and the complete pack against the locks for the selected target. Inspect
`program-results.json` for 71 matches and `acceptance.json` for `complete: true`,
`externalInputs: []`, `programsMatched: 71`, and `matched: true`.

From an external working directory, the CPU inspector can additionally check
the rebuilt pack:

```powershell
D:/dlssg-build/host/Release/PackIdentityTests.exe D:/dlssg-build/c10/c10.trpk
```

It checks full-file identity, compiled SM61 ELF entries/parameter layouts and
launch bounds, then verifies that tampered and truncated copies refuse. This
does not load the provider, dispatch kernels, validate a GPU image or establish
game/presentation acceptance. The historical optional research harnesses are
preserved separately with their dependency/layout limits in `tools/research`.
