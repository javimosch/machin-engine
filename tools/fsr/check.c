/* compares the pieces of AMD's interface written out in engine/vk/fsr.h with AMD's own headers. Compiles or it does not; nothing to run.
 * clang -std=c2x -fsyntax-only -I SDK/Kits/FidelityFX -I VULKAN_HEADERS tools/fsr/check.c   (tools/fsr/fetch.sh gets the headers) */
#include <stddef.h>
#include <stdlib.h>
#ifdef _WIN32
#include <windows.h>
#endif
#include <vulkan/vulkan.h>
#include "api/include/ffx_api.h"
#include "api/include/ffx_api_types.h"
#include "api/include/vk/ffx_api_vk.h"
#include "upscalers/include/ffx_upscale.h"
#include "../../engine/vk/fsr.h"
#define SAME(a, x, b, y) _Static_assert(offsetof(a, x) == offsetof(b, y), #a "." #x)
#define SIZE(a, b) _Static_assert(sizeof(a) == sizeof(b), #a)
#define T fsr_dispatch_t
#define U struct ffxDispatchDescUpscale
SIZE(fsr_head, ffxApiHeader); SIZE(fsr_res_t, struct FfxApiResource); SAME(fsr_res_t, state, struct FfxApiResource, state); SIZE(fsr_backend_t, struct ffxCreateBackendVKDesc); SIZE(fsr_ver_t, struct ffxCreateContextDescUpscaleVersion); SIZE(fsr_override_t, struct ffxOverrideVersion);
SIZE(fsr_create_t, struct ffxCreateContextDescUpscale); SAME(fsr_create_t, rw, struct ffxCreateContextDescUpscale, maxRenderSize); SAME(fsr_create_t, w, struct ffxCreateContextDescUpscale, maxUpscaleSize); SAME(fsr_create_t, msg, struct ffxCreateContextDescUpscale, fpMessage);
SIZE(T, U); SAME(T, colour, U, color); SAME(T, motion, U, motionVectors); SAME(T, out, U, output); SAME(T, jx, U, jitterOffset); SAME(T, mx, U, motionVectorScale); SAME(T, rw, U, renderSize); SAME(T, w, U, upscaleSize); SAME(T, sharpen, U, enableSharpening); SAME(T, ms, U, frameTimeDelta); SAME(T, pre, U, preExposure); SAME(T, reset, U, reset); SAME(T, znear, U, cameraNear); SAME(T, fovy, U, cameraFovAngleVertical); SAME(T, metres, U, viewSpaceToMetersFactor); SAME(T, flags, U, flags);
SIZE(fsr_versions_t, struct ffxQueryDescGetVersions); SAME(fsr_versions_t, names, struct ffxQueryDescGetVersions, versionNames); SIZE(fsr_which_t, struct ffxQueryGetProviderVersion); SIZE(fsr_phases_t, struct ffxQueryDescUpscaleGetJitterPhaseCount); SIZE(fsr_offset_t, struct ffxQueryDescUpscaleGetJitterOffset); SAME(fsr_offset_t, x, struct ffxQueryDescUpscaleGetJitterOffset, pOutX); SIZE(fsr_mem_t, struct ffxQueryDescUpscaleGetGPUMemoryUsage);
_Static_assert(FSR_T_CREATE == FFX_API_CREATE_CONTEXT_DESC_TYPE_UPSCALE && FSR_T_DISPATCH == FFX_API_DISPATCH_DESC_TYPE_UPSCALE && FSR_T_PHASES == FFX_API_QUERY_DESC_TYPE_UPSCALE_GETJITTERPHASECOUNT && FSR_T_OFFSET == FFX_API_QUERY_DESC_TYPE_UPSCALE_GETJITTEROFFSET && FSR_T_MEM == FFX_API_QUERY_DESC_TYPE_UPSCALE_GPU_MEMORY_USAGE && FSR_T_VERSION == FFX_API_CREATE_CONTEXT_DESC_TYPE_UPSCALE_VERSION && FSR_T_BACKEND == FFX_API_CREATE_CONTEXT_DESC_TYPE_BACKEND_VK && FSR_API == FFX_UPSCALER_VERSION, "kinds");
_Static_assert(FSR_T_VERSIONS == FFX_API_QUERY_DESC_TYPE_GET_VERSIONS && FSR_T_WHICH == FFX_API_QUERY_DESC_TYPE_GET_PROVIDER_VERSION && FSR_T_OVERRIDE == FFX_API_DESC_TYPE_OVERRIDE_VERSION, "general kinds");
_Static_assert(FFX_API_SURFACE_FORMAT_R32G32B32A32_FLOAT == 3 && FFX_API_SURFACE_FORMAT_R16G16B16A16_FLOAT == 4 && FFX_API_SURFACE_FORMAT_R32G32_FLOAT == 6 && FFX_API_SURFACE_FORMAT_R8G8B8A8_UNORM == 10 && FFX_API_SURFACE_FORMAT_R8G8B8A8_SRGB == 12 && FFX_API_SURFACE_FORMAT_B8G8R8A8_UNORM == 14 && FFX_API_SURFACE_FORMAT_R11G11B10_FLOAT == 16 && FFX_API_SURFACE_FORMAT_R10G10B10A2_UNORM == 17 && FFX_API_SURFACE_FORMAT_R16G16_FLOAT == 18 && FFX_API_SURFACE_FORMAT_R32_FLOAT == 28, "formats");
_Static_assert(FFX_API_RESOURCE_TYPE_TEXTURE2D == 2 && FFX_API_RESOURCE_USAGE_UAV == 2 && FFX_API_RESOURCE_USAGE_DEPTHTARGET == 4 && FFX_API_RESOURCE_STATE_UNORDERED_ACCESS == 2 && FFX_API_RESOURCE_STATE_COMPUTE_READ == 4 && FFX_UPSCALE_FLAG_NON_LINEAR_COLOR_SRGB == 2 && FFX_UPSCALE_ENABLE_DEBUG_CHECKING == 1 << 7, "states");
_Static_assert((int)FSR_DEPTH_INVERTED == FFX_UPSCALE_ENABLE_DEPTH_INVERTED && (int)FSR_DEPTH_INFINITE == FFX_UPSCALE_ENABLE_DEPTH_INFINITE && (int)FSR_COLOUR_HDR == FFX_UPSCALE_ENABLE_HIGH_DYNAMIC_RANGE && (int)FSR_AUTO_EXPOSURE == FFX_UPSCALE_ENABLE_AUTO_EXPOSURE && (int)FSR_COLOUR_SRGB == FFX_UPSCALE_ENABLE_NON_LINEAR_COLORSPACE, "flags");
