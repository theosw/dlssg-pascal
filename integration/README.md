# TRP host integration

## Current reference · TRP 0.7.6

[trp-076.patch](trp-076.patch) contains the Pascal research port from TRP
0.7.6 base `a02b568dc57b70a2dc3723f7788d820d9baac888` to research revision
`711d5eeea41884eae27a2b74f7456171f4609522`.
The research heads and the lab base are unpublished local TRP commits.
Use the included patches. The 0.7.6 and 0.7.1 bases are public TRP releases.

The sole omitted file is `tools/dlssg-pascal/README.md`, which contains
workstation-specific build and staging examples. The patch reproduces the other 43 changed files,
including the renderer wiring, Chinese UI strings, tests, validation probe,
translator and production descriptors.

In a TRP checkout at the exact base, set `$patch` to the absolute path of
`trp-076.patch`, then run:

```powershell
git apply --check "$patch"
git apply "$patch"
```

The patch includes the host files under their TRP names. Apply it once.
Build the host with its usual TRP dependencies and the Universal, Neural
Rendering and `TRP_ENABLE_DLSSG_PASCAL_RESEARCH=ON` options. Standard
refuses the research option. The option defaults off, and the research
presenter also requires startup opt-in. The component's standalone CMake
target builds the CPU inspector, module-path hook and composition code.
TRP builds the full evaluator, presenter and settings UI.

### Ownership and output

- TRP qualifies the actual rendering adapter, physical sm_61, working CUDA/NVAPI,
  driver 582.78 or newer, CUDA driver API 12.9 or newer, HAGS enabled,
  provider identity and pack. It keeps the Pascal module
  hook scoped to the research evaluator. Neural Rendering uses its own hook.
  The evaluator also uses TRP's shared research NGX parameter map and the
  temporal helper supplied by the host's dlssg-turing component.
- c15 schedules one, two or three generated outputs per rendered frame for
  x2, x3 and x4. A reset or a multiplier change primes frame history before
  interpolation resumes. The supported sizes are 1920×1080 and 2560×1440
  in 8-bit SDR. x3/x4 require RGBA8. The [measurements](../research/EVIDENCE.md)
  identify the settings qualified in game.
- The presenter retains each generated fraction, its HUD and the real
  endpoint through ordered presentation. A slot can be reused once both
  producer work and presentation readers retire. Pascal and XeFG can rebind
  a retired chain when the immutable DXGI flags agree. Entering or leaving
  ANR requires releasing its three-buffer chain and creating the target chain.

## Historical references

| Patch | TRP base | Research revision | Contents |
| --- | --- | --- | --- |
| [0.7.1](trp-071.patch) | `7fa924306b8659e4dacaaa4d63138e040082b2b9` | `b0e708f05793ea4904bd9ac73496120b14883c8b` | First c15 multi-frame evaluator, group presenter, probe and multiplier UI. Omits the probe README with local examples. |
| [Lab x2](trp-lab.patch) | `1d07ba4a512e2b7c95db7c95967e1e0df404b1d6` | `94bc35d071b3028711a13502883bc1746874e25d` | Selected host, build and UI changes for the c10 x2 path. This is a partial integration reference. |

The lab revision rebased the original x2 research head
`9bf12d57033dbf2ab8e03c960e13c6c484730ce2` onto the 0.6.4-era Lab pacing
code. Each patch describes its own base and is independent of the other two.
