# GTX 1070 Ti kernel experiments

The original x2 research targeted 1920×1080 output (1280×720 render) and
used 2560×1440 as a second geometry. At 1080p the network extents were
480×288 for DL1 and 480×272 for DL2. At 1440p they were 640×384 and
640×368. The score was GPU milliseconds per generated frame.

The network-chain benchmark replayed DL1 and DL2 with real weights and
deterministic nonzero inputs. The full-provider benchmark also timed the
utility kernels. At 1080p, c0 took 13.85 ms and c4 took 9.39 ms in the
full-frame harness. Candidate comparisons recorded the sustained SM clock,
which ranged from 1607 to 1873 MHz.

## Correctness checks

- Compare tensors and generated frames against the original SM89 reference
  on the same fixtures. At 1080p, c0 and c4 measured 74.98 dB RGB PSNR with
  a maximum error of 9/255. At 1440p they measured 72.80 dB and 41/255.
- DL2 was sensitive to accumulator precision. Individual programs scored
  72–82 dB before sequence 15, where differences in the flow changed the
  half-precision sampling coordinates. Program 8 measured 49.7 dB with
  chained inputs and 93.2 dB with identical inputs. A reference-hardware
  experiment varying MMA accumulator precision reproduced a roughly 42 dB
  chain result. The accepted [tensor tolerances](../tools/tolerances.json)
  retain this distinction.
- Verify the actual production launch descriptors at both resolutions. All
  five program-22 pooling launches use block [4,4,16] in production. Four
  per resolution had [4,4,32] aliases in the chain harness.

The [scoreboard](BEST.md) records c0–c10. The [source selections](LANES.md)
and [regeneration guide](../REGENERATION.md) identify the implementations and
rules used by the pinned builds.
