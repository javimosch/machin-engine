#!/bin/sh
# gets AMD's FSR libraries for Vulkan (Windows only) at a fixed version, checks them, and puts AMD's licence beside them.
#   tools/fsr/fetch.sh FOLDER [headers]      headers: also AMD's four C headers, only needed for tools/fsr/check.c
# They are not part of this repository and must not be committed; ship them only together with AMD-FSR-LICENSE.md (see NOTICE.md).
set -e
[ -n "$1" ] || { sed -n 2,4p "$0"; exit 2; }
REV=7539ae8b6568ad29ed78a753404351daf3b5cca7        # FSR SDK 2.4.0, 28 October 2026
U=https://raw.githubusercontent.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/$REV
mkdir -p "$1"; cd "$1"
get() {  # URL_PATH FILE SHA256
  if [ -f "$2" ] && [ "$(sha256sum "$2" | cut -d' ' -f1)" = "$3" ]; then echo "have $2"; return; fi
  curl -fsSL "$U/$1" -o "$2.part"
  [ "$(sha256sum "$2.part" | cut -d' ' -f1)" = "$3" ] || { rm -f "$2.part"; echo "$2 is not the file expected: stopped" >&2; exit 1; }
  mv "$2.part" "$2"; echo "got $2"; }
get Kits/FidelityFX/signedbin/amd_fidelityfx_loader_vk.dll amd_fidelityfx_loader_vk.dll 38a56a01fb3565c0757d9f5c1e4e69de4b65e5f2e5769b323b200dc1f142bab9
get Kits/FidelityFX/signedbin/amd_fidelityfx_upscaler_vk.dll amd_fidelityfx_upscaler_vk.dll 4a7e895af6e0b615d40a84d59eb8c2b1054ad91cdd0c739567940270d51bdab7
get Kits/FidelityFX/docs/license.md AMD-FSR-LICENSE.md 32357259b965d6a8001e9e508ba60eda6034027c5923a7d226ffbaff813c2bfb
[ "$2" = headers ] || exit 0
mkdir -p api/include/vk upscalers/include
get Kits/FidelityFX/api/include/ffx_api.h api/include/ffx_api.h 4d9dcf243ef5efbf03340a02f16b51a22053243a22e8a9a0b3ce91c26982b4bf
get Kits/FidelityFX/api/include/ffx_api_types.h api/include/ffx_api_types.h 53f07c113a9ba493f297656e4481b6539aed0afc9f3cc8da682aa477d270c46c
get Kits/FidelityFX/api/include/vk/ffx_api_vk.h api/include/vk/ffx_api_vk.h 09ac1855bc4c2f711243d6982909385072ca3f8d30db44d1a82ee5bd637832ad
get Kits/FidelityFX/upscalers/include/ffx_upscale.h upscalers/include/ffx_upscale.h 13091e7fe5fd9c82b1fb7c044b9f08f664d9653f599d2ea500738709236fca4d
