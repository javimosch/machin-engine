/* fsr.h: AMD FSR upscaling and smoothing for any Vulkan renderer. Header only, optional, view only. MIT (this file).
 *
 * AMD's two libraries are loaded at run time from a folder you name (tools/fsr/fetch.sh gets them). Without them, or on a
 * machine that cannot use them, fsr_open says so in fsr_says() and the renderer goes on as before. Include after vulkan.h.
 *
 *   fsr_need need;                                    before vkCreateDevice (instance made for Vulkan 1.2 or later):
 *   if (!fsr_ask(gipa, inst, pd, &need)) { add need.ext[0..need.next_] to your extensions; info.pNext = &need.f2; info.pEnabledFeatures = NULL; }
 *   fsr_open(dir, gipa, inst, pd, dev, rw, rh, w, h, flags, NULL);
 *   each picture: fsr_jitter(&x, &y); draw moved by (x, y) pixels; fsr_run(cb, &frame);
 *
 * What the renderer must give, all at the drawn size rw x rh, one sample per pixel: linear colour, depth, and for every pixel
 * where it was one picture ago: (its place then - its place now), as a fraction of the picture, x right, y down, without jitter.
 * Words, menus and film grain go on top afterwards. Set frame.reset when the camera jumps. See docs/FSR.md. */
#ifndef ENGINE_VK_FSR_H
#define ENGINE_VK_FSR_H
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <wchar.h>
#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#endif

enum { FSR_DEPTH_INVERTED = 1 << 3, FSR_DEPTH_INFINITE = 1 << 4, FSR_COLOUR_HDR = 1 << 0, FSR_COLOUR_SRGB = 1 << 8 };

typedef struct {           /* what to turn on when the device is made; keep it alive until vkCreateDevice returns */
  VkPhysicalDeviceFeatures2 f2; VkPhysicalDeviceVulkan11Features v11; VkPhysicalDeviceVulkan12Features v12;
  VkPhysicalDeviceSubgroupSizeControlFeatures size; VkPhysicalDeviceShaderIntegerDotProductFeatures dot; VkPhysicalDeviceSynchronization2Features sync;
  VkPhysicalDeviceShaderDemoteToHelperInvocationFeatures demote; VkPhysicalDeviceMaintenance4Features m4;
  VkPhysicalDeviceCooperativeMatrixFeaturesKHR coop;        /* not VK_AMD_device_coherent_memory: having it on made FSR 4 a third slower on an RX 6600 */
#ifdef VK_EXT_shader_float8
  VkPhysicalDeviceShaderFloat8FeaturesEXT f8;
#endif
  const char *ext[16]; uint32_t next_;
} fsr_need;

typedef struct { VkImage image; VkFormat format; uint32_t w, h; } fsr_img;
typedef struct {
  fsr_img colour, depth, motion;      /* VK_IMAGE_LAYOUT_SHADER_READ_ONLY_OPTIMAL, made with VK_IMAGE_USAGE_SAMPLED_BIT */
  fsr_img out;                        /* VK_IMAGE_LAYOUT_GENERAL, made with VK_IMAGE_USAGE_STORAGE_BIT, at the full size */
  float jx, jy;                       /* what fsr_jitter gave for this picture */
  float ms, znear, zfar, fovy;        /* time since the last picture; the camera, fovy in radians */
  float sharpen;                      /* 0 none .. 1 */
  int reset;                          /* the camera jumped: forget what came before */
} fsr_frame;

/* ---- AMD's interface, the few pieces used here (FSR SDK 2.4.0, ffx_api.h, ffx_api_types.h, ffx_api_vk.h, ffx_upscale.h: MIT, (c) Advanced Micro Devices).
 * tools/fsr/check.c compares these with the real headers. ---- */
typedef struct fsr_head { uint64_t type; struct fsr_head *next; } fsr_head;
typedef struct { uint32_t type, format, w, h, depth, mips, flags, usage; } fsr_desc_t;
typedef struct { void *resource; fsr_desc_t d; uint32_t state; } fsr_res_t;
typedef struct { VkDevice dev; VkPhysicalDevice pd; PFN_vkGetDeviceProcAddr gdpa; } fsr_dev_t;
typedef struct { fsr_head h; fsr_dev_t d; } fsr_backend_t;
typedef struct { fsr_head h; uint32_t version; } fsr_ver_t;
typedef struct { fsr_head h; uint64_t id; } fsr_override_t;
typedef struct { fsr_head h; uint32_t flags, rw, rh, w, hh; void (*msg)(uint32_t, const wchar_t *); } fsr_create_t;
typedef struct { fsr_head h; void *cb; fsr_res_t colour, depth, motion, exposure, reactive, transparent, out; float jx, jy, mx, my; uint32_t rw, rh, w, hh; bool sharpen; float sharpness, ms, pre; bool reset; float znear, zfar, fovy, metres; uint32_t flags; } fsr_dispatch_t;
typedef struct { fsr_head h; uint64_t kind; void *dev; uint64_t *n, *ids; const char **names; } fsr_versions_t;
typedef struct { fsr_head h; uint64_t id; const char *name; } fsr_which_t;
typedef struct { fsr_head h; uint32_t rw, w; int32_t *n; } fsr_phases_t;
typedef struct { fsr_head h; int32_t i, n; float *x, *y; } fsr_offset_t;
typedef struct { fsr_head h; uint64_t *use; } fsr_mem_t;       /* use: total, then what may be shared with other passes */
enum { FSR_T_OVERRIDE = 5, FSR_T_VERSIONS = 4, FSR_T_WHICH = 6, FSR_T_CREATE = 0x10000, FSR_T_DISPATCH = 0x10001, FSR_T_PHASES = 0x10004, FSR_T_OFFSET = 0x10005, FSR_T_MEM = 0x10008, FSR_T_VERSION = 0x1000b, FSR_T_BACKEND = 0x1000003, FSR_API = 4 << 22 | 1 << 12 | 2 };

static struct {
  uint32_t (*create)(void **, fsr_head *, const void *), (*destroy)(void **, const void *), (*query)(void **, fsr_head *), (*dispatch)(void **, const fsr_head *);
  void *lib, *ctx; fsr_dev_t dev; uint32_t rw, rh, w, h, flags; int32_t phases, n; int64_t bytes; char says[320], name[64];
} fsr;

/* what is running, or why nothing is: one line of text */
static const char *fsr_says(void) { return fsr.says[0] ? fsr.says : "FSR: not asked for"; }
static const char *fsr_name(void) { return fsr.ctx ? fsr.name : ""; }      /* "4.1.2", "" when off */
static int64_t fsr_bytes(void) { return fsr.ctx ? fsr.bytes : 0; }
static int fsr_no(const char *why) { snprintf(fsr.says, sizeof fsr.says, "FSR: off, %s", why); return -1; }
static void fsr_note(uint32_t type, const wchar_t *m) { fprintf(stderr, "fsr: %s %ls\n", type ? "warning" : "error", m); }

/* fills need with the features and extensions this machine has and FSR can use. 0: fine; else FSR cannot run here */
static int fsr_ask(PFN_vkGetInstanceProcAddr gipa, VkInstance inst, VkPhysicalDevice pd, fsr_need *q) {
  memset(q, 0, sizeof *q); q->f2.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_FEATURES_2;
  PFN_vkGetPhysicalDeviceProperties props = (PFN_vkGetPhysicalDeviceProperties)gipa(inst, "vkGetPhysicalDeviceProperties");
  PFN_vkGetPhysicalDeviceFeatures2 feats = (PFN_vkGetPhysicalDeviceFeatures2)gipa(inst, "vkGetPhysicalDeviceFeatures2");
  PFN_vkEnumerateDeviceExtensionProperties exts = (PFN_vkEnumerateDeviceExtensionProperties)gipa(inst, "vkEnumerateDeviceExtensionProperties");
  VkPhysicalDeviceProperties p; if (!props || !feats || !exts) return fsr_no("the Vulkan instance is older than 1.2"); props(pd, &p); if (p.apiVersion < VK_API_VERSION_1_2) return fsr_no("the graphics driver is older than Vulkan 1.2");
  static VkExtensionProperties e[512]; uint32_t n = 512; exts(pd, NULL, &n, e); void **tail = &q->f2.pNext;
#define FSR_ADD(f, t) do { q->f.sType = t; *tail = &q->f; tail = &q->f.pNext; } while (0)
#define FSR_EXT(name) for (uint32_t i = 0; i < n; i++) if (!strcmp(e[i].extensionName, name) && ((q->ext[q->next_++] = name), 1))
  FSR_ADD(v11, VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_1_FEATURES); FSR_ADD(v12, VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_2_FEATURES);
  FSR_EXT("VK_EXT_subgroup_size_control") FSR_ADD(size, VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_SUBGROUP_SIZE_CONTROL_FEATURES);
  FSR_EXT("VK_KHR_shader_integer_dot_product") FSR_ADD(dot, VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_SHADER_INTEGER_DOT_PRODUCT_FEATURES);
  FSR_EXT("VK_KHR_synchronization2") FSR_ADD(sync, VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_SYNCHRONIZATION_2_FEATURES);
  FSR_EXT("VK_EXT_shader_demote_to_helper_invocation") FSR_ADD(demote, VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_SHADER_DEMOTE_TO_HELPER_INVOCATION_FEATURES);
  FSR_EXT("VK_KHR_maintenance4") FSR_ADD(m4, VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_MAINTENANCE_4_FEATURES);
  FSR_EXT("VK_KHR_cooperative_matrix") FSR_ADD(coop, VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_COOPERATIVE_MATRIX_FEATURES_KHR);
#ifdef VK_EXT_shader_float8
  FSR_EXT("VK_EXT_shader_float8") FSR_ADD(f8, VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_SHADER_FLOAT8_FEATURES_EXT);
#endif
  feats(pd, &q->f2);           /* everything the card has, less what costs something just by being on */
  q->f2.features.robustBufferAccess = 0; q->v11.protectedMemory = 0; q->v12.bufferDeviceAddressCaptureReplay = q->v12.bufferDeviceAddressMultiDevice = 0; q->coop.cooperativeMatrixRobustBufferAccess = 0;
  if (!q->v12.shaderFloat16 || !q->v11.storageBuffer16BitAccess) return fsr_no("this graphics chip has no 16 bit numbers in shaders");
  return 0; }

#ifdef _WIN32
static void *fsr_lib(const char *dir) { char p[1024]; wchar_t w[1024]; snprintf(p, sizeof p, "%s\\amd_fidelityfx_loader_vk.dll", dir); if (!MultiByteToWideChar(CP_UTF8, 0, p, -1, w, 1024)) return NULL; wchar_t full[1024]; if (!GetFullPathNameW(w, 1024, full, NULL)) return NULL; return (void *)LoadLibraryExW(full, NULL, LOAD_WITH_ALTERED_SEARCH_PATH); }
#define FSR_SYM(f, n) *(void **)&fsr.f = (void *)GetProcAddress((HMODULE)fsr.lib, n)
#endif

/* the versions this machine can run, best first as AMD orders them; copies up to max names of 64 letters. After fsr_open has loaded the library once */
static int fsr_versions(char (*name)[64], uint64_t *id, int max) {
  if (!fsr.query) return 0; uint64_t n = 16, ids[16]; const char *nm[16]; memset(nm, 0, sizeof nm); fsr_versions_t v = { { FSR_T_VERSIONS, NULL }, FSR_T_CREATE, &fsr.dev, &n, ids, nm }; if (fsr.query(NULL, &v.h)) return 0; int k = 0;
  for (; k < (int)n && k < max && k < 16; k++) { snprintf(name[k], 64, "%s", nm[k] ? nm[k] : "?"); id[k] = ids[k]; } return k; }

static void fsr_close(void) { if (fsr.ctx) fsr.destroy(&fsr.ctx, NULL); fsr.ctx = NULL; fsr.bytes = 0; fsr_no("closed"); }   /* the device must be idle */

/* dir: where AMD's libraries are. rw x rh is what you draw, w x h what comes out; the same size means smoothing only.
 * want: the start of a version ("3."), or NULL for the best this machine can run. 0: running. The library stays loaded, so sizes can change with close and open */
static int fsr_open(const char *dir, PFN_vkGetInstanceProcAddr gipa, VkInstance inst, VkPhysicalDevice pd, VkDevice dev, uint32_t rw, uint32_t rh, uint32_t w, uint32_t h, uint32_t flags, const char *want) {
#ifndef _WIN32
  (void)dir; (void)gipa; (void)inst; (void)pd; (void)dev; (void)rw; (void)rh; (void)w; (void)h; (void)flags; (void)want; return fsr_no("AMD ships it for Windows only");
#else
  if (fsr.ctx) fsr_close();
  if (!fsr.lib) { fsr.lib = fsr_lib(dir); if (!fsr.lib) return fsr_no("AMD's libraries are not in its folder"); FSR_SYM(create, "ffxCreateContext"); FSR_SYM(destroy, "ffxDestroyContext"); FSR_SYM(query, "ffxQuery"); FSR_SYM(dispatch, "ffxDispatch"); }
  if (!fsr.create || !fsr.destroy || !fsr.query || !fsr.dispatch) return fsr_no("AMD's library is not the one expected");
  fsr.dev.dev = dev; fsr.dev.pd = pd; fsr.dev.gdpa = (PFN_vkGetDeviceProcAddr)gipa(inst, "vkGetDeviceProcAddr"); fsr.rw = rw; fsr.rh = rh; fsr.w = w; fsr.h = h; fsr.flags = flags; fsr.n = 0;
  char nm[16][64]; uint64_t id[16]; int nv = fsr_versions(nm, id, 16), pick = -1; if (nv < 1) return fsr_no("no version runs on this graphics chip and driver");
  if (want && want[0]) { for (int i = 0; i < nv && pick < 0; i++) if (!strncmp(nm[i], want, strlen(want))) pick = i; if (pick < 0) return fsr_no("that version does not run on this graphics chip and driver"); }
  fsr_backend_t b = { { FSR_T_BACKEND, NULL }, fsr.dev }; fsr_ver_t ver = { { FSR_T_VERSION, &b.h }, FSR_API }; fsr_override_t ov = { { FSR_T_OVERRIDE, &ver.h }, pick < 0 ? 0 : id[pick] };
  flags |= 1 << 5; fsr.flags = flags;      /* automatic exposure, always: there is no exposure picture here, and without either FSR 4 starts but refuses every picture (answer 6) */
  fsr_create_t c; memset(&c, 0, sizeof c); c.h.type = FSR_T_CREATE; c.h.next = pick < 0 ? &ver.h : &ov.h; c.flags = flags; c.rw = rw; c.rh = rh; c.w = w; c.hh = h; if (getenv("FSR_LOUD")) { c.msg = fsr_note; c.flags |= 1 << 7; }
  uint32_t r = fsr.create(&fsr.ctx, &c.h, NULL); if (r) { fsr.ctx = NULL; char s[96]; snprintf(s, sizeof s, "it would not start (AMD's answer %u)", r); return fsr_no(s); }
  fsr_which_t wh = { { FSR_T_WHICH, NULL }, 0, NULL }; if (!fsr.query(&fsr.ctx, &wh.h) && wh.name) snprintf(fsr.name, sizeof fsr.name, "%s", wh.name); else snprintf(fsr.name, sizeof fsr.name, "?");
  uint64_t use[2] = { 0, 0 }; fsr_mem_t me = { { FSR_T_MEM, NULL }, use }; if (!fsr.query(&fsr.ctx, &me.h)) fsr.bytes = (int64_t)use[0];
  fsr.phases = 0; fsr_phases_t ph = { { FSR_T_PHASES, NULL }, rw, w, &fsr.phases }; fsr.query(&fsr.ctx, &ph.h); if (fsr.phases < 1) fsr.phases = 8;
  snprintf(fsr.says, sizeof fsr.says, "FSR %s: %ux%u to %ux%u, %lld MB", fsr.name, rw, rh, w, h, (long long)(fsr.bytes >> 20)); return 0;
#endif
}

/* where in its pixel the next picture samples: move the whole picture so that what was at (px + x, py + y) lands on the pixel's middle (px, py), y down.
 * With clip space y down (Vulkan): position.xy -= 2 * (x / rw, y / rh) * position.w */
static void fsr_jitter(float *x, float *y) { *x = *y = 0; if (!fsr.ctx) return; fsr_offset_t o = { { FSR_T_OFFSET, NULL }, fsr.n++ % fsr.phases, fsr.phases, x, y }; if (fsr.query(&fsr.ctx, &o.h)) *x = *y = 0; }

static uint32_t fsr_format(VkFormat f) {
  switch (f) { case VK_FORMAT_R32G32B32A32_SFLOAT: return 3; case VK_FORMAT_R16G16B16A16_SFLOAT: return 4; case VK_FORMAT_R32G32_SFLOAT: return 6; case VK_FORMAT_R8G8B8A8_UNORM: return 10; case VK_FORMAT_R8G8B8A8_SRGB: return 12; case VK_FORMAT_B8G8R8A8_UNORM: return 14;
    case VK_FORMAT_B10G11R11_UFLOAT_PACK32: return 16; case VK_FORMAT_A2B10G10R10_UNORM_PACK32: return 17; case VK_FORMAT_R16G16_SFLOAT: return 18; case VK_FORMAT_R32_SFLOAT: case VK_FORMAT_D32_SFLOAT: return 28; default: return 0; } }
static fsr_res_t fsr_res(const fsr_img *m, int out) { fsr_res_t r; memset(&r, 0, sizeof r); r.resource = (void *)m->image; r.d.type = 2; r.d.format = fsr_format(m->format); r.d.w = m->w; r.d.h = m->h; r.d.depth = r.d.mips = 1; r.d.usage = out ? 2 : m->format == VK_FORMAT_D32_SFLOAT ? 4 : 0; r.state = out ? 2 : 4; return r; }

/* writes the work into cb, outside any render pass. Afterwards every picture is in the layout it came in; bind your own pipelines and sets again. 0: done */
static int fsr_run(VkCommandBuffer cb, const fsr_frame *f) {
  if (!fsr.ctx) return -1; const VkFormat fm[4] = { f->colour.format, f->depth.format, f->motion.format, f->out.format }; static const char *const what[4] = { "colour", "depth", "motion", "result" };
  for (int i = 0; i < 4; i++) if (!fsr_format(fm[i])) { snprintf(fsr.says, sizeof fsr.says, "FSR: the %s picture has a format this header does not know (VkFormat %d), see fsr_format", what[i], (int)fm[i]); return -1; }
  fsr_dispatch_t d; memset(&d, 0, sizeof d); d.h.type = FSR_T_DISPATCH; d.cb = (void *)cb; d.colour = fsr_res(&f->colour, 0); d.depth = fsr_res(&f->depth, 0); d.motion = fsr_res(&f->motion, 0); d.out = fsr_res(&f->out, 1);
  d.jx = -f->jx; d.jy = -f->jy; d.mx = (float)fsr.rw; d.my = (float)fsr.rh; d.rw = fsr.rw; d.rh = fsr.rh; d.w = fsr.w; d.hh = fsr.h; d.sharpen = f->sharpen > 0; d.sharpness = f->sharpen; d.ms = f->ms; d.pre = 1; d.reset = f->reset != 0; d.znear = f->znear; d.zfar = f->zfar; d.fovy = f->fovy; d.metres = 1; if (fsr.flags & FSR_COLOUR_SRGB) d.flags = 2;
  uint32_t r = fsr.dispatch(&fsr.ctx, &d.h); if (r) { char s[96]; snprintf(s, sizeof s, "it failed on a picture (AMD's answer %u)", r); snprintf(fsr.says, sizeof fsr.says, "FSR: %s", s); return -1; } return 0; }
#endif
