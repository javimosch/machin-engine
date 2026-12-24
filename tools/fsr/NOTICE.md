# Notice: AMD FSR

`engine/vk/fsr.h`, `tools/fsr/test.c`, `check.c` and `fetch.sh` are part of this repository (MIT). The header writes out the few structures and numbers of AMD's interface that it uses, from `ffx_api.h`, `ffx_api_types.h`, `ffx_api_vk.h` and `ffx_upscale.h` of the FSR SDK 2.4.0: MIT, Copyright (C) 2026 Advanced Micro Devices, Inc.

The two libraries that `fetch.sh` downloads are AMD's and are not in this repository:
- `amd_fidelityfx_loader_vk.dll`, `amd_fidelityfx_upscaler_vk.dll` (FSR SDK 2.4.0, signed by AMD)
- They may be used and passed on free of charge in binary form only, unchanged, together with AMD's copyright notice, permission notice and disclaimers. Reverse engineering, decompiling and disassembling them is not allowed.
- A game that ships them must ship `AMD-FSR-LICENSE.md` (fetched beside them) too.

AMD, Radeon, FSR and FidelityFX are trademarks of Advanced Micro Devices, Inc.
