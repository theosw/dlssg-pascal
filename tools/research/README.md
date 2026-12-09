# Preserved research tools

These are the authored hill-climb harness sources, adapted to keep generated
artifacts in an explicit `--workspace` outside this repository. They are separate
from the fully verified `../build_pack.py` workflow. No fixture, captured tensor,
reference image, vendor header, provider DLL or executable is bundled.

- `pack.py`: HC1 experimental pack assembly, with explicit `--kernels` and
  `--ptxas`. A supplied kernel workspace contains `inventory-final.json`,
  `original/` and `extended/`. Use `../build_pack.py` for the pinned c10 rebuild.
- `e2e.py`, `e2e.sh`, `chain.cpp`, `compare.py`: network-chain replay and finite
  FP16 comparisons. The workspace supplies `tools/chain.exe`, `refs/fixtures/`
  and previously captured references. NumPy is required for comparisons. Building
  `chain.cpp` additionally needs user-supplied CUDA headers/libraries and
  nlohmann/json's `json.hpp`.
- `frame/`: full-provider off-screen Evaluate probe, original-module identity
  metadata, compiled-ABI/launch checks, image comparison and timing summaries.
  Building the preserved probe additionally needs the Windows SDK, NGX SDK and
  nlohmann/json. `canonical.h` is a generated ABI contract from a supplied HC1
  baseline manifest; keep it in the external build workspace. The historical
  c0 baseline/fixture layout must be supplied for this older harness. The main
  builder also emits c10's HC1 manifest and cubins under `hc1/`.
- `dispatch.py`: CPU provider-as-data network dispatch discovery. Supply the
  pinned DLL, the public dlssg-turing `tests/turing/network_selection.py` through
  `--network-vm`, and an external `--output`. It requires pefile, Unicorn and
  Capstone. This exploratory VM is separate from the pack rebuild and CPU suite.

The network and frame runners accept `--host` (an OpenSSH alias) and
`--remote-root` (a directory on that Windows host). Install OpenSSH locally.
Supply a remote `gpu-lock.ps1` under that directory that accepts `-Tag`,
`-WorkingDirectory`, `-Command` and `-TimeoutSeconds`, serializes GPU use,
and reports `[gpu-lock] exit code 0` when the child succeeds. Runs stage under
`runs/`. Frame probe `--validate-only` uses the local workspace.

These optional harnesses require historical fixtures and separately built
executables. The [pack builder](../build_pack.py) and the standalone CPU suite
can be used independently of the harnesses.
