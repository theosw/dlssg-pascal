# Attribution and licensing

Theo authored the Pascal host integration, compatible kernels, emulation and
lowering tools, launch rules and research harnesses for Theo's Render Pipeline
(TRP). Source headers identify the project's GPL v3 licence with modding and
linking exceptions as `LicenseRef-TRP-GPL-3.0-with-exceptions`. The full
licence is identical to the one in `theosw/dlssnr-pascal`. Its preamble retains
TRP's credits to PureDark (Skyrim-Upscaler) and doodlum and contributors
(ENBFrameGeneration / Community Shaders). Integration patch context retains
the terms of its TRP sources. See the [licence](LICENSE) and
[per-file provenance](PROVENANCE.md).

## Temporal helper

The c15 temporal-clone recipe and evaluator use semantics from
**RTX40MFG-Unlock** by Michael Robles (MIT), through TRP's dlssg-turing
adaptation. Upstream revisions are `4ab7b5e16941e065f81c665b6d7fe2c2e2ec843f`
and, for the named temporal profile, `e13a9841733b0ae43b7215e8c51fe0eb3897816f`.
The evaluator references the host's midpoint and executable-matching helpers.
This component stores a numeric recipe over freshly extracted program 46.
The upstream MIT grant applies to the helper contribution. See the
[upstream project](https://github.com/dashdogy/RTX40MFG-Unlock) and
[retained MIT notice](licenses/RTX40MFG-MIT.txt).

The optional dispatch discovery tool takes a separately supplied
`theosw/dlssg-turing` test VM. That project credits ImDreamt, mavismmg and
nefh (MFGAmpereUnlock-RenoDx) for architecture and container work, and
Michael Robles for temporal/provider helpers. Its VM, converter and vendor
outputs are external dependencies.

## NVIDIA inputs and generated output

NVIDIA retains its terms for the provider, kernels, weights, SDK headers and
CUDA toolchains. Neither the TRP licence nor the upstream MIT notice grants
rights to NVIDIA material or relicenses the derived PTX, cubins or packs.
Developers supply their own original 310.9.1 DLL and toolchains. No NVIDIA
file or compiled GPU payload is included.

The authored sources reproduce observed kernel and parameter names, tensor
and weight-buffer layouts, launch geometry, approximation constants and
half-rounding points. The host uses short provider signatures, offsets and
fingerprints for version checks. Those compatibility facts come from the
provider. The implementation does not claim authorship of NVIDIA's models
or algorithms. The lowering tools regenerate inherited instructions from
the supplied DLL during the build.

The optional research harnesses use separately supplied NumPy, Pillow,
pefile, Capstone, Unicorn and nlohmann/json under their upstream terms.
The verified c10/c15 builder uses Python's standard library.
