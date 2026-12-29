/* engine/vk/still.h: minimal Vulkan compute host for offscreen stills. Trimmed from machin-vk/vkshim.h (MIT).
 * Two storage buffers, one pipeline, one tile per dispatch. The Vulkan loader is opened at run time: nothing to link.
 * View only: nothing here may feed the sim or world_hash. Used by tools/still (docs/STILL.md). */
#ifndef ENGINE_VK_STILL_H
#define ENGINE_VK_STILL_H
#define VK_NO_PROTOTYPES
#include "@VKINC@/vulkan/vulkan.h"
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#ifdef _WIN32
#include <windows.h>
#include <psapi.h>
#define ST_OPEN() ((void*)LoadLibraryA("vulkan-1.dll"))
#define ST_SYM(h, n) ((void*)GetProcAddress((HMODULE)(h), n))
#else
#include <dlfcn.h>
#include <sys/resource.h>
#define ST_OPEN() dlopen("libvulkan.so.1", RTLD_NOW)
#define ST_SYM(h, n) dlsym(h, n)
#endif

#define ST_FNS(X) X(vkCreateInstance) X(vkEnumeratePhysicalDevices) X(vkGetPhysicalDeviceProperties) \
 X(vkGetPhysicalDeviceQueueFamilyProperties) X(vkGetPhysicalDeviceMemoryProperties) X(vkCreateDevice) \
 X(vkGetDeviceQueue) X(vkCreateBuffer) X(vkGetBufferMemoryRequirements) X(vkAllocateMemory) X(vkBindBufferMemory) \
 X(vkMapMemory) X(vkCreateShaderModule) X(vkCreateDescriptorSetLayout) X(vkCreatePipelineLayout) \
 X(vkCreateComputePipelines) X(vkCreateDescriptorPool) X(vkAllocateDescriptorSets) X(vkUpdateDescriptorSets) \
 X(vkCreateCommandPool) X(vkAllocateCommandBuffers) X(vkBeginCommandBuffer) X(vkCmdBindPipeline) \
 X(vkCmdBindDescriptorSets) X(vkCmdPushConstants) X(vkCmdDispatch) X(vkCmdPipelineBarrier) X(vkEndCommandBuffer) X(vkQueueSubmit) \
 X(vkQueueWaitIdle) X(vkResetCommandBuffer)
#define ST_DECL(f) static PFN_##f st_##f;
ST_FNS(ST_DECL)

static struct {
  VkPhysicalDevice pd; VkDevice dev; VkQueue q; VkPhysicalDeviceMemoryProperties mp; VkPhysicalDeviceProperties props;
  VkCommandBuffer cb; VkBuffer buf[2]; VkDeviceMemory mem[2]; void *map[2]; int64_t bytes, devbytes, snap_bytes;
  VkPipeline pipe; VkPipelineLayout pl; VkDescriptorSet ds; VkDescriptorSetLayout dsl;
} st;
/* kept for a tool that loads more of the card's functions than the host uses (tools/scene) */
static VkInstance st_inst; static PFN_vkGetInstanceProcAddr st_gipa;

#define ST_CK(x) do { VkResult r_ = (x); if (r_ != VK_SUCCESS) { fprintf(stderr, "still: %s = %d\n", #x, (int)r_); return -1; } } while (0)

static int64_t st_init(void) {
  void *lib = ST_OPEN(); if (!lib) { fprintf(stderr, "still: no vulkan loader\n"); return -1; }
  PFN_vkGetInstanceProcAddr gipa = (PFN_vkGetInstanceProcAddr)ST_SYM(lib, "vkGetInstanceProcAddr");
  if (!gipa) return -2;
  st_vkCreateInstance = (PFN_vkCreateInstance)gipa(NULL, "vkCreateInstance");
  VkApplicationInfo ai = { VK_STRUCTURE_TYPE_APPLICATION_INFO }; ai.apiVersion = VK_API_VERSION_1_1;
  VkInstanceCreateInfo ici = { VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO }; ici.pApplicationInfo = &ai;
  VkInstance inst; ST_CK(st_vkCreateInstance(&ici, NULL, &inst)); st_inst = inst; st_gipa = gipa;
#define ST_LOAD(f) st_##f = (PFN_##f)gipa(inst, #f); if (!st_##f) { fprintf(stderr, "still: missing %s\n", #f); return -3; }
  ST_FNS(ST_LOAD)
  uint32_t n = 16; VkPhysicalDevice pds[16]; st_vkEnumeratePhysicalDevices(inst, &n, pds); if (!n) return -4;
  st.pd = pds[0];
  for (uint32_t i = 0; i < n; i++) { VkPhysicalDeviceProperties p; st_vkGetPhysicalDeviceProperties(pds[i], &p);
    if (p.deviceType == VK_PHYSICAL_DEVICE_TYPE_DISCRETE_GPU) { st.pd = pds[i]; break; } }
  st_vkGetPhysicalDeviceProperties(st.pd, &st.props);
  st_vkGetPhysicalDeviceMemoryProperties(st.pd, &st.mp);
  uint32_t nq = 32, qf = UINT32_MAX; VkQueueFamilyProperties fam[32]; st_vkGetPhysicalDeviceQueueFamilyProperties(st.pd, &nq, fam);
  for (uint32_t i = 0; i < nq; i++) if (fam[i].queueFlags & VK_QUEUE_COMPUTE_BIT) { qf = i; break; }
  if (qf == UINT32_MAX) return -5;
  float prio = 1.0f;
  VkDeviceQueueCreateInfo qci = { VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO }; qci.queueFamilyIndex = qf; qci.queueCount = 1; qci.pQueuePriorities = &prio;
  VkDeviceCreateInfo dci = { VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO }; dci.queueCreateInfoCount = 1; dci.pQueueCreateInfos = &qci;
  ST_CK(st_vkCreateDevice(st.pd, &dci, NULL, &st.dev));
  st_vkGetDeviceQueue(st.dev, qf, 0, &st.q);
  VkCommandPoolCreateInfo cpi = { VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO }; cpi.flags = VK_COMMAND_POOL_CREATE_RESET_COMMAND_BUFFER_BIT; cpi.queueFamilyIndex = qf;
  VkCommandPool pool; ST_CK(st_vkCreateCommandPool(st.dev, &cpi, NULL, &pool));
  VkCommandBufferAllocateInfo cai = { VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO }; cai.commandPool = pool; cai.commandBufferCount = 1;
  ST_CK(st_vkAllocateCommandBuffers(st.dev, &cai, &st.cb));
  return 0;
}

static const char *st_device_name(void) { return st.props.deviceName; }

static int st_memtype(uint32_t bits, VkMemoryPropertyFlags want) {
  for (uint32_t i = 0; i < st.mp.memoryTypeCount; i++)
    if ((bits & (1u << i)) && (st.mp.memoryTypes[i].propertyFlags & want) == want) return (int)i;
  return -1;
}

/* mapped storage buffer in slot s. prefer: extra property bits to try first. */
static int st_alloc(int s, int64_t size, VkMemoryPropertyFlags prefer) {
  VkBufferCreateInfo bci = { VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO }; bci.size = (VkDeviceSize)size; bci.usage = VK_BUFFER_USAGE_STORAGE_BUFFER_BIT;
  ST_CK(st_vkCreateBuffer(st.dev, &bci, NULL, &st.buf[s]));
  VkMemoryRequirements mr; st_vkGetBufferMemoryRequirements(st.dev, st.buf[s], &mr);
  VkMemoryPropertyFlags hv = VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT | VK_MEMORY_PROPERTY_HOST_COHERENT_BIT;
  int mt = st_memtype(mr.memoryTypeBits, hv | prefer); if (mt < 0) mt = st_memtype(mr.memoryTypeBits, hv); if (mt < 0) return -1;
  VkMemoryAllocateInfo mai = { VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO }; mai.allocationSize = mr.size; mai.memoryTypeIndex = (uint32_t)mt;
  ST_CK(st_vkAllocateMemory(st.dev, &mai, NULL, &st.mem[s]));
  ST_CK(st_vkBindBufferMemory(st.dev, st.buf[s], st.mem[s], 0));
  ST_CK(st_vkMapMemory(st.dev, st.mem[s], 0, VK_WHOLE_SIZE, 0, &st.map[s]));
  st.bytes += (int64_t)mr.size;
  if (st.mp.memoryTypes[mt].propertyFlags & VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT) st.devbytes += (int64_t)mr.size;
  return 0;
}

/* buffer 0 = the frame (RGB9E5 while rendering, RGBA8 at the end) plus five quarter-size bloom images
 *             (cached host memory: fast readback, no VRAM on a discrete card),
 * buffer 1 = the snapshot file (VRAM when the BAR allows it). */
static int64_t st_setup(int64_t w, int64_t h, const char *snap, const char *spv, int64_t pushsz) {
  FILE *f = fopen(snap, "rb"); if (!f) { fprintf(stderr, "still: cannot open %s\n", snap); return -1; }
  fseek(f, 0, SEEK_END); long sz = ftell(f); fseek(f, 0, SEEK_SET);
  if (sz < 256) { fclose(f); return -2; }
  if (st_alloc(0, w * h * 4 + 5 * (w / 4) * (h / 4) * 4, VK_MEMORY_PROPERTY_HOST_CACHED_BIT)) { fclose(f); return -3; }
  if (st_alloc(1, sz, VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT)) { fclose(f); return -4; }
  size_t got = fread(st.map[1], 1, (size_t)sz, f); fclose(f); if ((long)got != sz) return -5;
  st.snap_bytes = sz;

  f = fopen(spv, "rb"); if (!f) { fprintf(stderr, "still: cannot open %s\n", spv); return -6; }
  fseek(f, 0, SEEK_END); long cs = ftell(f); fseek(f, 0, SEEK_SET);
  uint32_t *code = (uint32_t*)malloc((size_t)cs); got = fread(code, 1, (size_t)cs, f); fclose(f);
  if ((long)got != cs) { free(code); return -7; }
  VkShaderModuleCreateInfo smi = { VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO }; smi.codeSize = (size_t)cs; smi.pCode = code;
  VkShaderModule sm; ST_CK(st_vkCreateShaderModule(st.dev, &smi, NULL, &sm)); free(code);
  VkDescriptorSetLayoutBinding b[2]; memset(b, 0, sizeof b);
  for (int i = 0; i < 2; i++) { b[i].binding = (uint32_t)i; b[i].descriptorType = VK_DESCRIPTOR_TYPE_STORAGE_BUFFER; b[i].descriptorCount = 1; b[i].stageFlags = VK_SHADER_STAGE_COMPUTE_BIT; }
  VkDescriptorSetLayoutCreateInfo dli = { VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO }; dli.bindingCount = 2; dli.pBindings = b;
  ST_CK(st_vkCreateDescriptorSetLayout(st.dev, &dli, NULL, &st.dsl));
  VkPushConstantRange pr = { VK_SHADER_STAGE_COMPUTE_BIT, 0, (uint32_t)pushsz };
  VkPipelineLayoutCreateInfo pli = { VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO }; pli.setLayoutCount = 1; pli.pSetLayouts = &st.dsl; pli.pushConstantRangeCount = 1; pli.pPushConstantRanges = &pr;
  ST_CK(st_vkCreatePipelineLayout(st.dev, &pli, NULL, &st.pl));
  VkComputePipelineCreateInfo cp = { VK_STRUCTURE_TYPE_COMPUTE_PIPELINE_CREATE_INFO };
  cp.stage.sType = VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO; cp.stage.stage = VK_SHADER_STAGE_COMPUTE_BIT; cp.stage.module = sm; cp.stage.pName = "main"; cp.layout = st.pl;
  /* AMD's compiler took ~30 s on a large shader with optimisation and ~7 s without, for the same render time. */
  if (!getenv("STILL_OPT")) cp.flags = VK_PIPELINE_CREATE_DISABLE_OPTIMIZATION_BIT;
  ST_CK(st_vkCreateComputePipelines(st.dev, VK_NULL_HANDLE, 1, &cp, NULL, &st.pipe));
  VkDescriptorPoolSize ps = { VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, 2 };
  VkDescriptorPoolCreateInfo dpi = { VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO }; dpi.maxSets = 1; dpi.poolSizeCount = 1; dpi.pPoolSizes = &ps;
  VkDescriptorPool dp; ST_CK(st_vkCreateDescriptorPool(st.dev, &dpi, NULL, &dp));
  VkDescriptorSetAllocateInfo dai = { VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO }; dai.descriptorPool = dp; dai.descriptorSetCount = 1; dai.pSetLayouts = &st.dsl;
  ST_CK(st_vkAllocateDescriptorSets(st.dev, &dai, &st.ds));
  VkDescriptorBufferInfo bi[2]; VkWriteDescriptorSet wr[2]; memset(wr, 0, sizeof wr);
  for (int i = 0; i < 2; i++) { bi[i].buffer = st.buf[i]; bi[i].offset = 0; bi[i].range = VK_WHOLE_SIZE;
    wr[i].sType = VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET; wr[i].dstSet = st.ds; wr[i].dstBinding = (uint32_t)i; wr[i].descriptorCount = 1; wr[i].descriptorType = VK_DESCRIPTOR_TYPE_STORAGE_BUFFER; wr[i].pBufferInfo = &bi[i]; }
  st_vkUpdateDescriptorSets(st.dev, 2, wr, 0, NULL);
  return 0;
}

/* one submit per tile so the Windows watchdog (TDR) never sees a long dispatch */
static int64_t st_tile(int64_t push_ptr, int64_t pushsz, int64_t gx, int64_t gy) {
  ST_CK(st_vkResetCommandBuffer(st.cb, 0));
  VkCommandBufferBeginInfo cbi = { VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO };
  ST_CK(st_vkBeginCommandBuffer(st.cb, &cbi));
  st_vkCmdBindPipeline(st.cb, VK_PIPELINE_BIND_POINT_COMPUTE, st.pipe);
  st_vkCmdBindDescriptorSets(st.cb, VK_PIPELINE_BIND_POINT_COMPUTE, st.pl, 0, 1, &st.ds, 0, NULL);
  st_vkCmdPushConstants(st.cb, st.pl, VK_SHADER_STAGE_COMPUTE_BIT, 0, (uint32_t)pushsz, (const void*)(intptr_t)push_ptr);
  st_vkCmdDispatch(st.cb, (uint32_t)gx, (uint32_t)gy, 1);
  /* the host reads the picture from mapped memory: make the shader's writes visible to it */
  VkMemoryBarrier mb = { VK_STRUCTURE_TYPE_MEMORY_BARRIER }; mb.srcAccessMask = VK_ACCESS_SHADER_WRITE_BIT; mb.dstAccessMask = VK_ACCESS_HOST_READ_BIT;
  st_vkCmdPipelineBarrier(st.cb, VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT, VK_PIPELINE_STAGE_HOST_BIT, 0, 1, &mb, 0, NULL, 0, NULL);
  ST_CK(st_vkEndCommandBuffer(st.cb));
  VkSubmitInfo si = { VK_STRUCTURE_TYPE_SUBMIT_INFO }; si.commandBufferCount = 1; si.pCommandBuffers = &st.cb;
  ST_CK(st_vkQueueSubmit(st.q, 1, &si, VK_NULL_HANDLE));
  ST_CK(st_vkQueueWaitIdle(st.q));
  return 0;
}

/* the mapped frame buffer: after the last pass, w x h x 4 bytes of RGBA8 */
static int64_t st_pixels(void) { return (int64_t)(intptr_t)st.map[0]; }
/* peak resident memory of this process, driver included */
static int64_t st_peak_ram(void) {
#ifdef _WIN32
  typedef BOOL (WINAPI *fn_t)(HANDLE, PPROCESS_MEMORY_COUNTERS, DWORD);
  fn_t fn = (fn_t)GetProcAddress(GetModuleHandleA("kernel32.dll"), "K32GetProcessMemoryInfo");
  PROCESS_MEMORY_COUNTERS c; if (!fn || !fn(GetCurrentProcess(), &c, sizeof c)) return -1;
  return (int64_t)c.PeakWorkingSetSize;
#else
  struct rusage u; getrusage(RUSAGE_SELF, &u); return (int64_t)u.ru_maxrss * 1024;
#endif
}
/* overwrite part of the snapshot between frames (nothing is in flight: every submit is waited for) */
static int64_t st_poke(int64_t at, int64_t src, int64_t n) { if (at < 0 || n < 0 || at + n > st.snap_bytes) return -1; memcpy((char*)st.map[1] + at, (const void*)(intptr_t)src, (size_t)n); return 0; }
static int64_t st_buffer_bytes(void) { return st.bytes; }
static int64_t st_device_local_bytes(void) { return st.devbytes; }
#endif
