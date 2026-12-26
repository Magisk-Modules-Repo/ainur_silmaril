<div align="center">

[![AINUR SILMARIL](https://i.imgur.com/kBHYzRT.png)](https://ainuraudio.webflow.com/)

# AINUR 💎 SILMARIL

*Unleash the true scale of iridescent high-fidelity audioscapes and enchant music with celestial splendor across all playback & connectivity types.*

[![Version](https://img.shields.io/badge/dynamic/regex?url=https%3A%2F%2Fraw.githubusercontent.com%2FMagisk-Modules-Repo%2Fainur_silmaril%2Fmaster%2Fmodule.prop&search=version%3D(.*)&replace=%241&label=Version&style=for-the-badge&color=6f42c1)](https://github.com/Magisk-Modules-Repo/ainur_silmaril/blob/master/changelog.md)
[![Root](https://img.shields.io/badge/Root-Magisk%20%7C%20KernelSU%20%7C%20KernelSU--Next%20%7C%20APatch%20%7C%20SukiSU%20%7C%20NoMount-10b981?style=for-the-badge)](#-installation)

[![Telegram Pub](https://img.shields.io/badge/Telegram-Ainur%20Audio-26A5E4?style=flat-square&logo=telegram&logoColor=white)](https://t.me/ainuraudio)
[![Tech Kush](https://img.shields.io/badge/Telegram-Tech%20Kush-26A5E4?style=flat-square&logo=telegram&logoColor=white)](https://t.me/android_og)
[![XDA](https://img.shields.io/badge/XDA-Thread-EA7600?style=flat-square&logo=xdadevelopers&logoColor=white)](https://forum.xda-developers.com/android/software/soundmod-ainur-audio-t3450516)
[![Website](https://img.shields.io/badge/Web-Ainur%20Audio-18181b?style=flat-square&logo=safari&logoColor=white)](https://ainuraudio.webflow.com/)

[Overview](#-overview) • [Core Features](#-core-features) • [AINULINDALE v2.1](#-ainulindale-v21) • [Installation](#-installation) • [Troubleshooting](#-troubleshooting) • [Credits](#-credits)

</div>

---

## ✨ Overview

**SILMARIL** is the latest Android audio modification installment in the **AINUR AUDIO** series. Named after the Silmarils - J.R.R. Tolkien's legendarium light-embodying gems - **SILMARIL** stays true to its legendary namesake, encapsulating the luminous essence of sound: vivid, nuanced, rapid, grand, and deeply emotional.

Dedicated to bringing high-fidelity true-res audio to a wide range of devices, **SILMARIL**'s adaptive design scales across **Qualcomm**, **MediaTek**, and **Google Tensor** platforms, ensuring optimal audio output tailored to each device. Whether you're using headphones, external DACs, streaming services, or dedicated music players, **SILMARIL** elevates your listening experience and transforms your device into a vessel that sails through immersive sound waves.

---

## ⚙️ Core Features

| Feature | Description |
| :--- | :--- |
| **Dynamic Installer** | Dynamically inspects the hardware and software environment during installation to determine which patches apply. Backed by source-verified patch corrections, it adapts granularly to each **SoC / SDK / OEM** combination. |
| **UserOptions (UO)** | Overhauled with expanded flags for universal and platform-specific tinkering. Flags are crosslinked with each other and with the dynamic installer logic, plus a dedicated debug section for iterating through tricky setups. |
| **Multi-Connectivity** | Variable patching supports the full spectrum of playback paths: **internal speakers**, **USB-C**, **Bluetooth**, and **legacy 3.5mm jack**. |

---

## 🎼 AINULINDALE v2.1

With **AINULINDALE** at its core, **SILMARIL** aims to eradicate Android's long-standing forced up/down-sampling bottleneck. By looping the input sample rate to the output, it establishes **1:1 native sampling** for the OS and third-party apps that rely on it.

To keep resampling fully transparent, it increases temporal-domain resolution by expanding the number of discrete points - preserving signal characteristics and transients while exponentially dialing down quantization errors, phase distortion, temporal smearing, and aliasing artifacts. **AINULINDALE** also improves buffer & memory allocation and switches the sampler to UHQ state, eliminating throttling jitter during FIR generation.

The second-generation **AINULINDALE** engine reworks Android's audio pipeline at the system level, replacing core processing stages with refined implementations:

* **Custom Double-Precision Bessel** *(by James34602)*
  Replaces the original truncated approximation used during FIR coefficient generation. By converging to machine precision, the Kaiser window is generated with significantly lower numerical error, producing more accurate filter coefficients and improved stop-band performance for cleaner resampling.
* **Asymmetrical Harmonic Saturation**
  ARMv8 NEON Horner-form triode transfer curve injecting subtle 2nd- and 3rd-order warmth while remaining strictly monotonic.
* **Post-Saturation DC Servo**
  A real-time single-pole DC blocker runs immediately after harmonic saturation in the output mastering chain. With an ultra-low sub-audible cutoff, it removes both upstream DC offset and any asymmetric saturation drift before limiting while preserving the deepest sub-bass transparency.
* **TPDF Dither Engine**
  A NEON-accelerated TPDF dither engine, combined with second-order noise shaping on 16-bit output, minimizes correlated quantization distortion during bit-depth reduction, shifting quantization noise toward higher frequencies while keeping low-level detail intact.
* **Peak-Aware Soft-Saturation Limiter**
  A zero-latency limiter uses a 4-tap half-band interpolation kernel to estimate inter-sample peaks alongside discrete sample peaks. Signals below the -1 dBFS threshold pass untouched, while overshoots up to 0 dBFS are shaped with a smooth tanh soft-knee curve that avoids harsh brickwall clipping artifacts.
* **NEON 5.1-to-Stereo Downmix**
  Register-transposed ARMv8 matrix downmix with controlled LFE weighting, headroom normalization, and per-channel NaN/Inf protection.

---

## 📦 Installation

### Requirements & Compatibility

* **Android Version & Architecture:** Android **8.0+ (API 26+)** on **64-bit (`ARM64`)** devices only (32-bit-only devices are not supported).
* **Supported Root & Mounting Solutions:** `Magisk (Official / Delta / Kitsune)` · `KernelSU` · `KernelSU-Next` · `APatch` · `SukiSU / ReSukiSU` · `NoMount` (plus metamodules such as `meta-overlayfs`, `meta-magic_mount`, `meta-hybrid_mount`, and `mountify`).
> [!NOTE]
> With the growing number of root solutions, metamodules, and forks (along with frequent changes to their core mounting logic), some root and/or mounting combinations may behave differently.
* **Booted Install Only:** Flash **SILMARIL** from your root manager app inside Android. Flashing in custom recovery triggers **uninstall** instead of installation.
* **Legacy Ainur Modules:** Uninstall **Ainur Sauron** or **Ainur Narsil** before flashing SILMARIL (the installer will abort if they are present).
* **Other Audio Mods & AML:** If you use other AML-compatible audio mods (e.g., ViPER4Android, JamesDSP), install **Audio Modification Library (AML)** so patches merge cleanly. Non-AML modules that modify system audio configs or libraries will conflict with **SILMARIL**.

### Setup Steps

1. **Pre-configure UserOptions (optional):**
   If you already have a `silmaril_useroptions` file, place and edit it at `/storage/emulated/0/silmaril_useroptions` before flashing. Otherwise, the initial install will generate one automatically in your internal storage. Existing `silmaril_useroptions` settings are preserved and migrated across updates.
2. **Flash & Reboot:**
   Install the **SILMARIL** zip via your root manager app and **reboot** your device.
3. **Customize via UserOptions (optional):**
   Open `/storage/emulated/0/silmaril_useroptions` as a plain text file and follow the inline documentation:
   * **Enable a boolean flag:** set its value to `true` (e.g., `U_AINUV2=true`).
   * **Configure a value flag:** enter a supported number or string within the documented range.
   * **Disable any flag:** leave the value blank after `=` (e.g., `U_AINUV2=`).

   > [!IMPORTANT]
   > `silmaril_useroptions` is only read during installation - changes do **not** apply live. To apply edits, **uninstall SILMARIL, reinstall it, and reboot** rather than flashing over an existing installation.

### Verify Installation (Optional)

* **Install & Debug Archive:** Check for `/storage/emulated/0/silmaril_debug.zip`, which is generated on install and updated ~40 seconds after boot with your active `silmaril_useroptions` and AML install log (if applicable).
* **Runtime Logcat:** Run `adb logcat -s "AINUR SILMARIL"` after boot to check initialization messages (such as `AINULINDALE V2.1 initialized` or NoMount VFS routing status).

---

## 🛠️ Troubleshooting

### Common Issues & Quick Fixes

| Symptom | Likely Cause & Fix |
| :--- | :--- |
| **Bootloop after install** | Flash the SILMARIL zip in **custom recovery** (auto-uninstalls the module), boot into your root manager's safe mode, or delete `/data/adb/modules/zyx_ainur_silmaril` via recovery/ADB. |
| **No sound, crackling, or artifacts** | `U_AINUV2=true` and `U_HL=960` are enabled by default in `silmaril_useroptions`. Lower `U_HL` to `480` (or lower), or blank `U_AINUV2=` especially if the installer printed a `U_AINUV2 warning`. |
| **UserOptions changes didn't apply** | Make sure disabled flags are left blank (`FLAG=`), values match the allowed range, and you **uninstall & reinstall** SILMARIL followed by a reboot. |
| **No audible effect / not mounting** | Verify your root manager or metamodule mounting setup, and check for conflicting non-AML audio mods or a missing AML install when stacking audio modules. |

### Step-by-Step Debug Flag Isolation

If unsetting custom flags in `silmaril_useroptions` does not resolve the issue, use the [Debug Section](https://github.com/Magisk-Modules-Repo/ainur_silmaril/blob/master/silmaril_useroptions) at the bottom of `silmaril_useroptions` to isolate which subsystem is causing the problem.

> [!IMPORTANT]
> Test **only ONE debug flag at a time** using the loop: **set `FLAG=true` → uninstall & reinstall SILMARIL → reboot → test**.

| Debug Flag | What It Skips During Installation |
| :--- | :--- |
| `D_LIBS=true` | Skips non-SFX library edits (including `U_AINUV2` injection) |
| `D_PROPS=true` | Skips setting audio property keys |
| `D_MIXERS=true` | Skips mixer XML/config edits |
| `D_HAL=true` | Skips Audio HAL and platform config edits |
| `D_APOLICY=true` | Skips AudioPolicy config edits |

**Advanced — Manual File Isolation:** If none of the `D_*` flags resolve the issue, navigate to `/data/adb/modules/zyx_ainur_silmaril`, remove modified files one by one (rebooting after each removal) until the exact culprit file is identified.

### Before Reporting an Issue

> [!WARNING]
> Bug reports without supporting logs, device context, or debug follow-up will be ignored in support channels.

Include all of the following when reporting in the [Ainur Audio Pub Chat](https://t.me/ainuraudio):

1. **Debug Archive:** Attach `/storage/emulated/0/silmaril_debug.zip` generated by the installer.
2. **Device & Environment:** Device model, ROM/Android version, root solution/metamodule, and a link to your stock firmware or dump (e.g., from [dumps.tadiphone.dev/dumps](https://dumps.tadiphone.dev/dumps)) if available.
3. **Runtime / Boot Logs:** An ADB `logcat` captured while reproducing audio/ROM issues, or boot logs (`dmesg` / `pstore` / `logcat`) for bootloops.
4. **Isolation Findings:** Which `silmaril_useroptions` setting, `D_*` debug flag, or module file resolved or isolated the issue.

---

## 💬 Get in Touch

* **Telegram Community:** [Ainur Audio Pub Chat](https://t.me/ainuraudio)
* **Telegram Channel:** [Tech Kush](https://t.me/android_og)
* **Forum:** [Ainur Audio @ XDA-Developers](https://forum.xda-developers.com/android/software/soundmod-ainur-audio-t3450516)

---

## 🙏 Credits

* [Magisk](https://github.com/topjohnwu/Magisk) | [KernelSU](https://github.com/tiann/KernelSU) | [APatch](https://github.com/bmax121/APatch) | [NoMount](https://github.com/maxsteeel/nomount)
* [MMT-Ex Template](https://github.com/Zackptg5/MMT-Extended/)
* [XMLStarlet](http://xmlstar.sourceforge.net)
