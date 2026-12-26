# Changelog

## [20.64] - `2026-12-26`
- Various installer improvements & fixes
- Added initial NoMount support
- AINULINDALE V2.1
  - Harmonic Saturation & Integrated DC Servo: Added NEON-vectorized asymmetrical triode saturation followed by a per-channel DC blocker
  - Proper multichannel processing
  - Added Zero-Allocation RT Buffer & Stream-Boundary Isolation: Caller-owned 4096-sample stack scratch buffer with rate-limited >100 ms inactivity and channel-change state resets
  - Primitives fixes
    - Universal output-stage integration, NEON vector math + direct byte packing for `p24` output, and NEON `vld3_u8` unpacking for `p24` input
    - Added backward copy loops so 2/3-byte to 4-byte expansion does not overwrite unread input
  - Fixed Kaiser generation phase loop to include the guard phase and corrected integer scaling
  - Limiter Latency & Peak Estimation: Replaced the 2-sample delayed lookahead and mis-indexed SIMD taps with a zero-latency peak-aware soft limiter using causal 4-tap inter-sample peak estimation
  - Proper mono detection and processing
    - Dedicated channel-0 DC state and single-channel causal 4-tap limiting for mono
    - Routed mono streams on primitives level exclusively to channel 0 for TPDF dither and noise shaping

## [20.13] - `2026-07-21`
- Bootloop fix (hopefully)
- Added more debug flags in UO
- Various installer improvements & fixes

## [19.61] - `2026-07-15`
- AINULINDALE v2
- Various improvements & fixes

## [19.26] - `2026-03-07`
- Various improvements & fixes

## [19.05] - `2025-12-27`
Initial release
### Installer
- Various installer qoa improvements & fixes
- Staged & dynamic hw/sw/env detection
### General
- AINULINDALE true-res audio
- Studio quality transparent sampling
- Fully attenuated volume curve
- Revised SFX cleanup
- Various policy patches
- Various blob patches
- Various OEM patches
- UO debug section
### Qualcomm
- All platforms HAL/ARE interfaces setup
- Extended codec bitwidth & samplerate setup
- Revised per platform dynamic mixer patching:
  - codec analog & digital gain picker
  - codec bluetooth samplerate picker
  - split compander for spk & hph
- Extended framebuffer setup
- Hw dsp offload disabler
- Hw dsp bitwidth picker
- Disabled Peak-to-range compression
- HPF / Biquads support
- Speaker multi-band drc disabler
- Full Vrms for 3.5 devices
- Selected platforms native dejitter & pmclk enabler
- Selected platforms HAL init params patches
- Selected platforms buffer patch
### Google Tensor
- AOC configuration patching
- AOC mixer patching
- Extended framebuffer setup
- Tensor codec samplerate & bitwidth setup
- Experimental aoc patch
- Experimental spk sfx disabler
### Mediatek
- HAL config setup
- HQA mode
- Forced ljitter clk
- Edits in MTK mixer patching
