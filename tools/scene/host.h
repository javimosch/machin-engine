/* tools/scene/host.h: the still of a scene snapshot on the graphics card. Loader, device and mapped buffers are
 * engine/vk/still.h's; this adds a card-only work buffer, a pipeline cache beside the shader, the passes of
 * shaders/still.comp and a JPEG. View only: nothing here may feed the sim or world_hash. */
#ifndef SCENE_HOST_H
#define SCENE_HOST_H
#include "@STILL_H@"
#include <math.h>
#ifndef _WIN32
#include <time.h>
#endif

#define SC_FNS(X) X(vkCreatePipelineCache) X(vkGetPipelineCacheData) X(vkCmdCopyBuffer)
#define SC_DECL(f) static PFN_##f st_##f;
SC_FNS(SC_DECL)

typedef struct { int w, h, tx, ty, base, spp, pass, step; float exposure; int src; } sc_push;
static struct { double stat[8], bloom_ms; VkBuffer work; VkDeviceMemory mem; VkBuffer tex; VkDeviceMemory texm; } sc;

static double sc_now(void) {
#ifdef _WIN32
  LARGE_INTEGER f, c; QueryPerformanceFrequency(&f); QueryPerformanceCounter(&c); return 1000.0 * (double)c.QuadPart / (double)f.QuadPart;
#else
  struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return 1000.0 * (double)t.tv_sec + (double)t.tv_nsec * 1e-6;
#endif
}

static unsigned char *sc_slurp(const char *path, long *n) {
  FILE *f = fopen(path, "rb"); if (!f) return NULL;
  fseek(f, 0, SEEK_END); *n = ftell(f); fseek(f, 0, SEEK_SET);
  unsigned char *b = (unsigned char *)malloc((size_t)*n + 4);
  if (fread(b, 1, (size_t)*n, f) != (size_t)*n) { fclose(f); free(b); return NULL; }
  fclose(f); return b;
}

/* one submit: a barrier against the one before, one dispatch */
static int sc_submit(const void *push, uint32_t push_size, uint32_t gx, uint32_t gy) {
  ST_CK(st_vkResetCommandBuffer(st.cb, 0));
  VkCommandBufferBeginInfo cbi = { VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO };
  ST_CK(st_vkBeginCommandBuffer(st.cb, &cbi));
  VkMemoryBarrier a = { VK_STRUCTURE_TYPE_MEMORY_BARRIER }; a.srcAccessMask = VK_ACCESS_SHADER_WRITE_BIT; a.dstAccessMask = VK_ACCESS_SHADER_READ_BIT | VK_ACCESS_SHADER_WRITE_BIT;
  st_vkCmdPipelineBarrier(st.cb, VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT, VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT, 0, 1, &a, 0, NULL, 0, NULL);
  st_vkCmdBindPipeline(st.cb, VK_PIPELINE_BIND_POINT_COMPUTE, st.pipe);
  st_vkCmdBindDescriptorSets(st.cb, VK_PIPELINE_BIND_POINT_COMPUTE, st.pl, 0, 1, &st.ds, 0, NULL);
  st_vkCmdPushConstants(st.cb, st.pl, VK_SHADER_STAGE_COMPUTE_BIT, 0, push_size, push);
  st_vkCmdDispatch(st.cb, gx, gy, 1);
  VkMemoryBarrier b = { VK_STRUCTURE_TYPE_MEMORY_BARRIER }; b.srcAccessMask = VK_ACCESS_SHADER_WRITE_BIT; b.dstAccessMask = VK_ACCESS_HOST_READ_BIT;
  st_vkCmdPipelineBarrier(st.cb, VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT, VK_PIPELINE_STAGE_HOST_BIT, 0, 1, &b, 0, NULL, 0, NULL);
  ST_CK(st_vkEndCommandBuffer(st.cb));
  VkSubmitInfo si = { VK_STRUCTURE_TYPE_SUBMIT_INFO }; si.commandBufferCount = 1; si.pCommandBuffers = &st.cb;
  ST_CK(st_vkQueueSubmit(st.q, 1, &si, VK_NULL_HANDLE));
  ST_CK(st_vkQueueWaitIdle(st.q));
  return 0;
}
static int sc_dispatch(const sc_push *p, uint32_t gx, uint32_t gy) { return sc_submit(p, sizeof *p, gx, gy); }

#define SC_TILE 128
static int sc_every(sc_push *p) {
  for (p->ty = 0; p->ty < p->h; p->ty += SC_TILE)
    for (p->tx = 0; p->tx < p->w; p->tx += SC_TILE)
      if (sc_dispatch(p, SC_TILE / 8, SC_TILE / 8)) return -1;
  return 0;
}

/* The textures a snapshot names (word 59: how many, word 60: where their 32-letter names are), read from dir and laid
 * one after another behind a table: 4 words of header, then 8 a texture (where its points start, size, levels, flags,
 * tile, mean colour: a .tex file's header with the start in place of its magic), then the points. NULL: one is missing */
static uint32_t *sc_textures(const unsigned char *snap, long sz, const char *dir, long *words) {
  uint32_t n, at; memcpy(&n, snap + 59 * 4, 4); memcpy(&at, snap + 60 * 4, 4);
  if (n > 16 || (n && (long)(at + n * 8) * 4 > sz)) return NULL;
  unsigned char *file[16]; long len[16]; long total = 4 + (long)n * 8; int ok = 1;
  for (uint32_t i = 0; i < n; i++) {
    char name[33], path[900]; memcpy(name, snap + (at + i * 8) * 4, 32); name[32] = 0;
    if (strspn(name, "0123456789abcdef") != 32) { n = i; ok = 0; break; }
    snprintf(path, sizeof path, "%s/%s.tex", dir, name);
    file[i] = sc_slurp(path, &len[i]);
    if (!file[i] || len[i] < 48 || memcmp(file[i], "TEX1", 4)) { fprintf(stderr, "scene: no texture %s\n", path); free(file[i]); n = i; ok = 0; break; }
    total += (len[i] - 32) / 4;
  }
  uint32_t *out = ok ? (uint32_t *)calloc((size_t)total, 4) : NULL;
  if (out) {
    out[0] = n; long used = 4 + (long)n * 8;
    for (uint32_t i = 0; i < n; i++) {
      memcpy(out + 4 + i * 8, file[i], 32); out[4 + i * 8] = (uint32_t)used;
      memcpy(out + used, file[i] + 32, (size_t)(len[i] - 32)); used += (len[i] - 32) / 4;
    }
    *words = total;
  }
  for (uint32_t i = 0; i < n; i++) free(file[i]);
  return out;
}

/* 0 done, 4 cannot write, 6 a texture is missing */
static int64_t sc_texpack(const char *snap, const char *dir, const char *out) {
  long sz = 0, words = 0; unsigned char *bytes = sc_slurp(snap, &sz); if (!bytes || sz < 256) return 4;
  uint32_t *t = sc_textures(bytes, sz, dir, &words); free(bytes); if (!t) return 6;
  FILE *f = fopen(out, "wb"); if (!f) { free(t); return 4; }
  int bad = fwrite(t, 4, (size_t)words, f) != (size_t)words; free(t); if (fclose(f)) bad = 1;
  return bad ? 4 : 0;
}

/* a card-only buffer holding data, by way of a mapped one */
static int sc_upload(const void *data, VkDeviceSize n) {
  VkBuffer b[2]; VkDeviceMemory m[2];
  for (int i = 0; i < 2; i++) {
    VkBufferCreateInfo bci = { VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO }; bci.size = n;
    bci.usage = i ? VK_BUFFER_USAGE_STORAGE_BUFFER_BIT | VK_BUFFER_USAGE_TRANSFER_DST_BIT : VK_BUFFER_USAGE_TRANSFER_SRC_BIT;
    ST_CK(st_vkCreateBuffer(st.dev, &bci, NULL, &b[i]));
    VkMemoryRequirements mr; st_vkGetBufferMemoryRequirements(st.dev, b[i], &mr);
    int mt = st_memtype(mr.memoryTypeBits, i ? VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT : VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT | VK_MEMORY_PROPERTY_HOST_COHERENT_BIT);
    if (mt < 0) return -1;
    VkMemoryAllocateInfo mai = { VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO }; mai.allocationSize = mr.size; mai.memoryTypeIndex = (uint32_t)mt;
    ST_CK(st_vkAllocateMemory(st.dev, &mai, NULL, &m[i]));
    ST_CK(st_vkBindBufferMemory(st.dev, b[i], m[i], 0));
  }
  void *map; ST_CK(st_vkMapMemory(st.dev, m[0], 0, VK_WHOLE_SIZE, 0, &map)); memcpy(map, data, (size_t)n);
  VkCommandBufferBeginInfo cbi = { VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO };
  ST_CK(st_vkBeginCommandBuffer(st.cb, &cbi));
  VkBufferCopy r = { 0, 0, n }; st_vkCmdCopyBuffer(st.cb, b[0], b[1], 1, &r);
  VkMemoryBarrier mb = { VK_STRUCTURE_TYPE_MEMORY_BARRIER }; mb.srcAccessMask = VK_ACCESS_TRANSFER_WRITE_BIT; mb.dstAccessMask = VK_ACCESS_SHADER_READ_BIT;
  st_vkCmdPipelineBarrier(st.cb, VK_PIPELINE_STAGE_TRANSFER_BIT, VK_PIPELINE_STAGE_COMPUTE_SHADER_BIT, 0, 1, &mb, 0, NULL, 0, NULL);
  ST_CK(st_vkEndCommandBuffer(st.cb));
  VkSubmitInfo si = { VK_STRUCTURE_TYPE_SUBMIT_INFO }; si.commandBufferCount = 1; si.pCommandBuffers = &st.cb;
  ST_CK(st_vkQueueSubmit(st.q, 1, &si, VK_NULL_HANDLE));
  ST_CK(st_vkQueueWaitIdle(st.q));
  sc.tex = b[1]; sc.texm = m[1];
  return 0;
}

/* binds: 3, or 4 with the textures */
static int sc_pipeline(const char *spv, int binds, uint32_t push_size) {
  long cs; unsigned char *code = sc_slurp(spv, &cs); if (!code) { fprintf(stderr, "scene: cannot read %s\n", spv); return -1; }
  VkShaderModuleCreateInfo smi = { VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO }; smi.codeSize = (size_t)cs; smi.pCode = (uint32_t *)code;
  VkShaderModule sm; ST_CK(st_vkCreateShaderModule(st.dev, &smi, NULL, &sm)); free(code);
  VkDescriptorSetLayoutBinding b[4]; memset(b, 0, sizeof b);
  for (int i = 0; i < binds; i++) { b[i].binding = (uint32_t)i; b[i].descriptorType = VK_DESCRIPTOR_TYPE_STORAGE_BUFFER; b[i].descriptorCount = 1; b[i].stageFlags = VK_SHADER_STAGE_COMPUTE_BIT; }
  VkDescriptorSetLayoutCreateInfo dli = { VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO }; dli.bindingCount = (uint32_t)binds; dli.pBindings = b;
  ST_CK(st_vkCreateDescriptorSetLayout(st.dev, &dli, NULL, &st.dsl));
  VkPushConstantRange pr = { VK_SHADER_STAGE_COMPUTE_BIT, 0, push_size };
  VkPipelineLayoutCreateInfo pli = { VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO }; pli.setLayoutCount = 1; pli.pSetLayouts = &st.dsl; pli.pushConstantRangeCount = 1; pli.pPushConstantRanges = &pr;
  ST_CK(st_vkCreatePipelineLayout(st.dev, &pli, NULL, &st.pl));
  /* the compiled card code is kept beside the shader, so only the first still after a new shader waits for it */
  char path[900]; snprintf(path, sizeof path, "%s.cache", spv);
  long had = 0; unsigned char *old = sc_slurp(path, &had);
  VkPipelineCacheCreateInfo pci = { VK_STRUCTURE_TYPE_PIPELINE_CACHE_CREATE_INFO }; pci.initialDataSize = old ? (size_t)had : 0; pci.pInitialData = old;
  VkPipelineCache cache = VK_NULL_HANDLE; st_vkCreatePipelineCache(st.dev, &pci, NULL, &cache);
  VkComputePipelineCreateInfo cp = { VK_STRUCTURE_TYPE_COMPUTE_PIPELINE_CREATE_INFO };
  cp.stage.sType = VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO; cp.stage.stage = VK_SHADER_STAGE_COMPUTE_BIT; cp.stage.module = sm; cp.stage.pName = "main"; cp.layout = st.pl;
  ST_CK(st_vkCreateComputePipelines(st.dev, cache, 1, &cp, NULL, &st.pipe));
  size_t n = 0;
  if (cache && st_vkGetPipelineCacheData(st.dev, cache, &n, NULL) == VK_SUCCESS && n > 0 && n != (size_t)had) {
    void *d = malloc(n);
    if (d && st_vkGetPipelineCacheData(st.dev, cache, &n, d) == VK_SUCCESS) { FILE *f = fopen(path, "wb"); if (f) { fwrite(d, 1, n, f); fclose(f); } }
    free(d);
  }
  free(old);
  return 0;
}

/* ---------- bloom (engine/vk/bloom.comp, beside the still shader as bloom.spv): takes the place of the last pass, so a
 * still without it is drawn by the same code as ever. b: strength, threshold, radius in percent of the height ---------- */
typedef struct { int w, h, sw, sh, tx, ty, pass, mode, src, f, curve; float exposure, strength, threshold, sigma, vignette; } sc_bloom_push;
static int sc_bloom(const char *still_spv, const float *b, int w, int h, int mode, int src, float exposure) {
  double t0 = sc_now();
  char spv[900]; snprintf(spv, sizeof spv, "%s", still_spv);
  char *cut = strrchr(spv, '/'), *back = strrchr(spv, '\\'); if (back > cut) cut = back; cut = cut ? cut + 1 : spv;
  snprintf(cut, sizeof spv - (size_t)(cut - spv), "bloom.spv");
  float sigma = b[2] * 0.01f * (float)h;
  sc_bloom_push p; memset(&p, 0, sizeof p); p.w = w; p.h = h; p.mode = mode; p.src = src; p.exposure = exposure; p.strength = b[0]; p.threshold = b[1]; p.vignette = 0.28f;
  p.f = (int)ceilf(sigma / 4.0f); if (p.f < 2) p.f = 2; p.sw = (w + p.f - 1) / p.f; p.sh = (h + p.f - 1) / p.f; p.sigma = sigma / (float)p.f; if (p.sigma < 0.5f) p.sigma = 0.5f;
  VkBuffer small; VkDeviceMemory smallm;
  VkBufferCreateInfo bci = { VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO }; bci.size = (VkDeviceSize)p.sw * p.sh * 48; bci.usage = VK_BUFFER_USAGE_STORAGE_BUFFER_BIT;
  ST_CK(st_vkCreateBuffer(st.dev, &bci, NULL, &small));
  VkMemoryRequirements mr; st_vkGetBufferMemoryRequirements(st.dev, small, &mr);
  int mt = st_memtype(mr.memoryTypeBits, VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT); if (mt < 0) mt = st_memtype(mr.memoryTypeBits, 0);
  VkMemoryAllocateInfo mai = { VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO }; mai.allocationSize = mr.size; mai.memoryTypeIndex = (uint32_t)mt;
  ST_CK(st_vkAllocateMemory(st.dev, &mai, NULL, &smallm)); ST_CK(st_vkBindBufferMemory(st.dev, small, smallm, 0));
  if (sc_pipeline(spv, 3, sizeof p)) return -1;
  VkDescriptorPoolSize ps = { VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, 3 };
  VkDescriptorPoolCreateInfo dpi = { VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO }; dpi.maxSets = 1; dpi.poolSizeCount = 1; dpi.pPoolSizes = &ps;
  VkDescriptorPool dp; ST_CK(st_vkCreateDescriptorPool(st.dev, &dpi, NULL, &dp));
  VkDescriptorSetAllocateInfo dai = { VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO }; dai.descriptorPool = dp; dai.descriptorSetCount = 1; dai.pSetLayouts = &st.dsl;
  ST_CK(st_vkAllocateDescriptorSets(st.dev, &dai, &st.ds));
  VkBuffer bufs[3] = { st.buf[0], sc.work, small }; VkDescriptorBufferInfo bi[3]; VkWriteDescriptorSet wr[3]; memset(wr, 0, sizeof wr);
  for (int i = 0; i < 3; i++) { bi[i].buffer = bufs[i]; bi[i].offset = 0; bi[i].range = VK_WHOLE_SIZE;
    wr[i].sType = VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET; wr[i].dstSet = st.ds; wr[i].dstBinding = (uint32_t)i; wr[i].descriptorCount = 1; wr[i].descriptorType = VK_DESCRIPTOR_TYPE_STORAGE_BUFFER; wr[i].pBufferInfo = &bi[i]; }
  st_vkUpdateDescriptorSets(st.dev, 3, wr, 0, NULL);
  for (p.pass = 0; p.pass <= 5; p.pass++) {
    int pw = p.pass < 5 ? p.sw : w, ph = p.pass < 5 ? p.sh : h;
    for (p.ty = 0; p.ty < ph; p.ty += SC_TILE)
      for (p.tx = 0; p.tx < pw; p.tx += SC_TILE)
        if (sc_submit(&p, sizeof p, SC_TILE / 8, SC_TILE / 8)) return -1;
  }
  sc.bloom_ms = sc_now() - t0;
  return 0;
}

/* ---------- a baseline JPEG, 4:4:4 ---------- */
typedef struct { FILE *f; uint32_t bits; int n; } sc_bw;
static void sc_put(sc_bw *w, uint32_t code, int len) {
  w->bits = (w->bits << len) | (code & ((1u << len) - 1u)); w->n += len;
  while (w->n >= 8) { int c = (int)(w->bits >> (w->n - 8)) & 255; fputc(c, w->f); if (c == 255) fputc(0, w->f); w->n -= 8; }
}
static const unsigned char sc_zz[64] = { 0,1,8,16,9,2,3,10,17,24,32,25,18,11,4,5,12,19,26,33,40,48,41,34,27,20,13,6,7,14,21,28,35,42,49,56,57,50,43,36,29,22,15,23,30,37,44,51,58,59,52,45,38,31,39,46,53,60,61,54,47,55,62,63 };
static const unsigned char sc_q0[64] = { 16,11,10,16,24,40,51,61,12,12,14,19,26,58,60,55,14,13,16,24,40,57,69,56,14,17,22,29,51,87,80,62,18,22,37,56,68,109,103,77,24,35,55,64,81,104,113,92,49,64,78,87,103,121,120,101,72,92,95,98,112,100,103,99 };
static const unsigned char sc_q1[64] = { 17,18,24,47,99,99,99,99,18,21,26,66,99,99,99,99,24,26,56,99,99,99,99,99,47,66,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99 };
static const unsigned char sc_dcn[2][16] = { { 0,1,5,1,1,1,1,1,1,0,0,0,0,0,0,0 }, { 0,3,1,1,1,1,1,1,1,1,1,0,0,0,0,0 } };
static const unsigned char sc_dcv[12] = { 0,1,2,3,4,5,6,7,8,9,10,11 };
static const unsigned char sc_acn[2][16] = { { 0,2,1,3,3,2,4,3,5,5,4,4,0,0,1,125 }, { 0,2,1,2,4,4,3,4,7,5,4,4,0,1,2,119 } };
static const unsigned char sc_acv[2][162] = { {
  0x01,0x02,0x03,0x00,0x04,0x11,0x05,0x12,0x21,0x31,0x41,0x06,0x13,0x51,0x61,0x07,0x22,0x71,0x14,0x32,0x81,0x91,0xa1,0x08,0x23,0x42,0xb1,0xc1,0x15,0x52,0xd1,0xf0,0x24,0x33,0x62,0x72,0x82,0x09,0x0a,0x16,0x17,0x18,0x19,0x1a,0x25,0x26,0x27,0x28,0x29,0x2a,0x34,0x35,0x36,0x37,0x38,0x39,0x3a,0x43,0x44,0x45,0x46,0x47,0x48,0x49,0x4a,0x53,0x54,0x55,0x56,0x57,0x58,0x59,0x5a,0x63,0x64,0x65,0x66,0x67,0x68,0x69,0x6a,0x73,0x74,0x75,0x76,0x77,0x78,0x79,0x7a,0x83,0x84,0x85,0x86,0x87,0x88,0x89,0x8a,0x92,0x93,0x94,0x95,0x96,0x97,0x98,0x99,0x9a,0xa2,0xa3,0xa4,0xa5,0xa6,0xa7,0xa8,0xa9,0xaa,0xb2,0xb3,0xb4,0xb5,0xb6,0xb7,0xb8,0xb9,0xba,0xc2,0xc3,0xc4,0xc5,0xc6,0xc7,0xc8,0xc9,0xca,0xd2,0xd3,0xd4,0xd5,0xd6,0xd7,0xd8,0xd9,0xda,0xe1,0xe2,0xe3,0xe4,0xe5,0xe6,0xe7,0xe8,0xe9,0xea,0xf1,0xf2,0xf3,0xf4,0xf5,0xf6,0xf7,0xf8,0xf9,0xfa }, {
  0x00,0x01,0x02,0x03,0x11,0x04,0x05,0x21,0x31,0x06,0x12,0x41,0x51,0x07,0x61,0x71,0x13,0x22,0x32,0x81,0x08,0x14,0x42,0x91,0xa1,0xb1,0xc1,0x09,0x23,0x33,0x52,0xf0,0x15,0x62,0x72,0xd1,0x0a,0x16,0x24,0x34,0xe1,0x25,0xf1,0x17,0x18,0x19,0x1a,0x26,0x27,0x28,0x29,0x2a,0x35,0x36,0x37,0x38,0x39,0x3a,0x43,0x44,0x45,0x46,0x47,0x48,0x49,0x4a,0x53,0x54,0x55,0x56,0x57,0x58,0x59,0x5a,0x63,0x64,0x65,0x66,0x67,0x68,0x69,0x6a,0x73,0x74,0x75,0x76,0x77,0x78,0x79,0x7a,0x82,0x83,0x84,0x85,0x86,0x87,0x88,0x89,0x8a,0x92,0x93,0x94,0x95,0x96,0x97,0x98,0x99,0x9a,0xa2,0xa3,0xa4,0xa5,0xa6,0xa7,0xa8,0xa9,0xaa,0xb2,0xb3,0xb4,0xb5,0xb6,0xb7,0xb8,0xb9,0xba,0xc2,0xc3,0xc4,0xc5,0xc6,0xc7,0xc8,0xc9,0xca,0xd2,0xd3,0xd4,0xd5,0xd6,0xd7,0xd8,0xd9,0xda,0xe2,0xe3,0xe4,0xe5,0xe6,0xe7,0xe8,0xe9,0xea,0xf2,0xf3,0xf4,0xf5,0xf6,0xf7,0xf8,0xf9,0xfa } };
typedef struct { uint16_t code[256]; unsigned char len[256]; } sc_huff;
static void sc_mkhuff(sc_huff *h, const unsigned char *counts, const unsigned char *vals) {
  uint32_t code = 0; int k = 0; memset(h, 0, sizeof *h);
  for (int len = 1; len <= 16; len++) { for (int i = 0; i < counts[len - 1]; i++) { h->code[vals[k]] = (uint16_t)code; h->len[vals[k]] = (unsigned char)len; code++; k++; } code <<= 1; }
}
static void sc_value(sc_bw *w, const sc_huff *h, int run, int v) {
  int a = v < 0 ? -v : v, n = 0; while (a >> n) n++;
  int sym = (run << 4) | n; sc_put(w, h->code[sym], h->len[sym]);
  if (n) sc_put(w, (uint32_t)(v < 0 ? v - 1 : v), n);
}
static int sc_jpeg(const char *path, int wd, int ht, const unsigned char *rgba, int quality) {
  FILE *f = fopen(path, "wb"); if (!f) return -1;
  unsigned char q[2][64]; int sc_ = quality < 50 ? 5000 / quality : 200 - quality * 2;
  for (int i = 0; i < 64; i++) { int a = (sc_q0[i] * sc_ + 50) / 100, b = (sc_q1[i] * sc_ + 50) / 100; q[0][i] = (unsigned char)(a < 1 ? 1 : a > 255 ? 255 : a); q[1][i] = (unsigned char)(b < 1 ? 1 : b > 255 ? 255 : b); }
  static const unsigned char head[] = { 0xFF,0xD8,0xFF,0xE0,0,16,'J','F','I','F',0,1,1,0,0,1,0,1,0,0 };
  fwrite(head, 1, sizeof head, f);
  for (int t = 0; t < 2; t++) { unsigned char h[5] = { 0xFF, 0xDB, 0, 67, (unsigned char)t }; fwrite(h, 1, 5, f); for (int i = 0; i < 64; i++) fputc(q[t][sc_zz[i]], f); }
  unsigned char sof[19] = { 0xFF,0xC0,0,17,8, (unsigned char)(ht >> 8),(unsigned char)ht,(unsigned char)(wd >> 8),(unsigned char)wd, 3, 1,0x11,0, 2,0x11,1, 3,0x11,1 };
  fwrite(sof, 1, sizeof sof, f);
  for (int cls = 0; cls < 2; cls++) for (int t = 0; t < 2; t++) {
    const unsigned char *n = cls ? sc_acn[t] : sc_dcn[t], *v = cls ? sc_acv[t] : sc_dcv; int total = 0; for (int i = 0; i < 16; i++) total += n[i];
    unsigned char h[5] = { 0xFF, 0xC4, 0, (unsigned char)(19 + total), (unsigned char)(cls * 16 + t) }; h[2] = (unsigned char)((19 + total) >> 8); fwrite(h, 1, 5, f); fwrite(n, 1, 16, f); fwrite(v, 1, (size_t)total, f); }
  static const unsigned char sos[] = { 0xFF,0xDA,0,12,3,1,0,2,0x11,3,0x11,0,63,0 };
  fwrite(sos, 1, sizeof sos, f);
  sc_huff dc[2], ac[2]; for (int t = 0; t < 2; t++) { sc_mkhuff(&dc[t], sc_dcn[t], sc_dcv); sc_mkhuff(&ac[t], sc_acn[t], sc_acv[t]); }
  float cs[8][8]; for (int u = 0; u < 8; u++) for (int x = 0; x < 8; x++) cs[u][x] = (float)(cos((2 * x + 1) * u * 3.14159265358979 / 16.0) * (u ? 0.5 : 0.353553390593));
  sc_bw w = { f, 0, 0 }; int last[3] = { 0, 0, 0 };
  for (int by = 0; by < ht; by += 8) for (int bx = 0; bx < wd; bx += 8) {
    float ch[3][64];
    for (int y = 0; y < 8; y++) for (int x = 0; x < 8; x++) {
      int px = bx + x < wd ? bx + x : wd - 1, py = by + y < ht ? by + y : ht - 1; const unsigned char *p = rgba + ((size_t)py * wd + px) * 4;
      float r = p[0], g = p[1], b = p[2];
      ch[0][y * 8 + x] = 0.299f * r + 0.587f * g + 0.114f * b - 128.0f;
      ch[1][y * 8 + x] = -0.168736f * r - 0.331264f * g + 0.5f * b;
      ch[2][y * 8 + x] = 0.5f * r - 0.418688f * g - 0.081312f * b;
    }
    for (int c = 0; c < 3; c++) {
      int t = c ? 1 : 0; float tmp[64]; int out[64];
      for (int y = 0; y < 8; y++) for (int u = 0; u < 8; u++) { float s = 0; for (int x = 0; x < 8; x++) s += cs[u][x] * ch[c][y * 8 + x]; tmp[y * 8 + u] = s; }
      for (int v = 0; v < 8; v++) for (int u = 0; u < 8; u++) { float s = 0; for (int y = 0; y < 8; y++) s += cs[v][y] * tmp[y * 8 + u]; out[v * 8 + u] = (int)lrintf(s / (float)q[t][v * 8 + u]); }
      sc_value(&w, &dc[t], 0, out[0] - last[c]); last[c] = out[0];
      int run = 0;
      for (int i = 1; i < 64; i++) {
        int v = out[sc_zz[i]];
        if (!v) { run++; continue; }
        while (run > 15) { sc_put(&w, ac[t].code[0xF0], ac[t].len[0xF0]); run -= 16; }
        sc_value(&w, &ac[t], run, v); run = 0;
      }
      if (run) sc_put(&w, ac[t].code[0], ac[t].len[0]);
    }
  }
  if (w.n) sc_put(&w, 0x7F, 8 - w.n);
  fputc(0xFF, f); fputc(0xD9, f);
  int bad = ferror(f); if (fclose(f)) bad = 1;
  return bad ? -1 : 0;
}

static int sc_cmp(const void *a, const void *b) { float x = *(const float *)a, y = *(const float *)b; return x < y ? -1 : x > y; }

/* snap -> out (.jpg). 0 done, 1 no Vulkan, 2 setup, 3 a pass failed, 4 cannot write, 6 a texture is missing.
 * texdir holds the .tex files of a snapshot that names textures; spv is then the textured shader. stats: sc_stat() */
static int64_t sc_draw(const char *snap, const char *spv, const char *out, int64_t w, int64_t h, int64_t spp, int64_t quality, const char *texdir) {
  double t0 = sc_now();
  if (st_init()) return 1;
#define SC_LOAD(f) st_##f = (PFN_##f)st_gipa(st_inst, #f); if (!st_##f) return 1;
  SC_FNS(SC_LOAD)
  long sz = 0; unsigned char *bytes = sc_slurp(snap, &sz); if (!bytes || sz < 256) return 2;
  int64_t n = w * h, out_bytes = n * 4;
  if (st_alloc(0, out_bytes, VK_MEMORY_PROPERTY_HOST_CACHED_BIT)) return 2;
  if (st_alloc(1, sz, VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT)) return 2;
  memcpy(st.map[1], bytes, (size_t)sz);
  float stops; memcpy(&stops, bytes + 60, 4);
  int outdoor = (bytes[40] & 4) != 0;
  /* word 63: where the bloom line's three numbers are; 0 in a scene without one */
  float bloom[3] = { 0, 0, 0 }; uint32_t at_bloom; memcpy(&at_bloom, bytes + 63 * 4, 4);
  int blooms = at_bloom != 0 && ((long)at_bloom + 3) * 4 <= sz; if (blooms) memcpy(bloom, bytes + (size_t)at_bloom * 4, 12);
  uint32_t ntex; memcpy(&ntex, bytes + 59 * 4, 4);
  if (ntex) {
    long words = 0; uint32_t *t = sc_textures(bytes, sz, texdir, &words); if (!t) return 6;
    if ((VkDeviceSize)words * 4 > st.props.limits.maxStorageBufferRange || sc_upload(t, (VkDeviceSize)words * 4)) return 2;
    free(t);
  }
  free(bytes);
  int binds = ntex ? 4 : 3;
  /* the sums live on the card only: 8 planes of 16 bytes a point */
  VkBufferCreateInfo bci = { VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO }; bci.size = (VkDeviceSize)(n * 128); bci.usage = VK_BUFFER_USAGE_STORAGE_BUFFER_BIT;
  if (st_vkCreateBuffer(st.dev, &bci, NULL, &sc.work)) return 2;
  VkMemoryRequirements mr; st_vkGetBufferMemoryRequirements(st.dev, sc.work, &mr);
  int mt = st_memtype(mr.memoryTypeBits, VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT); if (mt < 0) mt = st_memtype(mr.memoryTypeBits, 0);
  VkMemoryAllocateInfo mai = { VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO }; mai.allocationSize = mr.size; mai.memoryTypeIndex = (uint32_t)mt;
  if (st_vkAllocateMemory(st.dev, &mai, NULL, &sc.mem) || st_vkBindBufferMemory(st.dev, sc.work, sc.mem, 0)) return 2;
  if (sc_pipeline(spv, binds, sizeof(sc_push))) return 2;
  double t2 = sc_now();
  VkDescriptorPoolSize ps = { VK_DESCRIPTOR_TYPE_STORAGE_BUFFER, (uint32_t)binds };
  VkDescriptorPoolCreateInfo dpi = { VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO }; dpi.maxSets = 1; dpi.poolSizeCount = 1; dpi.pPoolSizes = &ps;
  VkDescriptorPool dp; if (st_vkCreateDescriptorPool(st.dev, &dpi, NULL, &dp)) return 2;
  VkDescriptorSetAllocateInfo dai = { VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO }; dai.descriptorPool = dp; dai.descriptorSetCount = 1; dai.pSetLayouts = &st.dsl;
  if (st_vkAllocateDescriptorSets(st.dev, &dai, &st.ds)) return 2;
  VkBuffer bufs[4] = { st.buf[0], st.buf[1], sc.work, sc.tex }; VkDescriptorBufferInfo bi[4]; VkWriteDescriptorSet wr[4]; memset(wr, 0, sizeof wr);
  for (int i = 0; i < binds; i++) { bi[i].buffer = bufs[i]; bi[i].offset = 0; bi[i].range = VK_WHOLE_SIZE;
    wr[i].sType = VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET; wr[i].dstSet = st.ds; wr[i].dstBinding = (uint32_t)i; wr[i].descriptorCount = 1; wr[i].descriptorType = VK_DESCRIPTOR_TYPE_STORAGE_BUFFER; wr[i].pBufferInfo = &bi[i]; }
  st_vkUpdateDescriptorSets(st.dev, (uint32_t)binds, wr, 0, NULL);

  sc_push p; memset(&p, 0, sizeof p); p.w = (int)w; p.h = (int)h;
  /* trace, tile by tile; as many samples a submit as fit in about 60 ms, so the system's watchdog never fires */
  int batch = 1;
  for (p.ty = 0; p.ty < p.h; p.ty += SC_TILE)
    for (p.tx = 0; p.tx < p.w; p.tx += SC_TILE)
      for (p.base = 0; p.base < spp; p.base += p.spp) {
        p.spp = batch < spp - p.base ? batch : (int)spp - p.base;
        double a = sc_now();
        if (sc_dispatch(&p, SC_TILE / 8, SC_TILE / 8)) return 3;
        double ms = sc_now() - a; if (ms < 0.2) ms = 0.2;
        int next = (int)(p.spp * 60.0 / ms); if (next > batch * 2) next = batch * 2;
        batch = next < 1 ? 1 : next > 64 ? 64 : next;
      }
  double t3 = sc_now();
  if (outdoor) {
    /* the light is already worked out: nothing to smooth, and a fixed exposure that the file moves by stops */
    p.base = 0; p.pass = 4; p.exposure = stops;
    if (blooms ? sc_bloom(spv, bloom, p.w, p.h, 1, 0, stops) : sc_every(&p)) return 3;
    double a = sc_now();
    if (sc_jpeg(out, (int)w, (int)h, (const unsigned char *)st.map[0], (int)quality)) return 4;
    sc.stat[0] = t2 - t0; sc.stat[1] = t3 - t2; sc.stat[2] = a - t3; sc.stat[3] = sc_now() - a; sc.stat[4] = stops; sc.stat[5] = sc.stat[6] = sc.stat[7] = 0;
    return 0;
  }
  p.base = 0; p.pass = 1; if (sc_every(&p)) return 3;
  p.pass = 2; p.src = 5;
  for (int i = 0; i < 5; i++) { p.step = 1 << i; if (sc_every(&p)) return 3; p.src = 11 - p.src; }
  p.pass = 3; p.tx = p.ty = 0; if (sc_dispatch(&p, 8, 5)) return 3;
  /* expose for the middle of the picture: the darkest and the brightest cells left out */
  const float *cell = (const float *)st.map[0];
  static float lg[64 * 36]; double br[3] = { 0, 0, 0 };
  for (int i = 0; i < 64 * 36; i++) { lg[i] = cell[i * 4]; for (int k = 0; k < 3; k++) br[k] += cell[i * 4 + 1 + k] / (64.0 * 36.0); }
  qsort(lg, 64 * 36, sizeof *lg, sc_cmp);
  double mean = 0; int lo = 64 * 36 / 20, hi = 64 * 36 * 90 / 100;
  for (int i = lo; i < hi; i++) mean += lg[i] / (hi - lo);
  float ex = (float)(0.24 / (exp(mean) + 1e-4)); if (ex > 60.0f) ex = 60.0f; if (ex < 0.01f) ex = 0.01f;
  p.pass = 4; p.exposure = ex * stops;
  if (blooms ? sc_bloom(spv, bloom, p.w, p.h, 0, p.src, p.exposure) : sc_every(&p)) return 3;
  double t4 = sc_now();
  if (sc_jpeg(out, (int)w, (int)h, (const unsigned char *)st.map[0], (int)quality)) return 4;
  double t5 = sc_now();
  sc.stat[0] = t2 - t0; sc.stat[1] = t3 - t2; sc.stat[2] = t4 - t3; sc.stat[3] = t5 - t4; sc.stat[4] = ex; sc.stat[5] = br[0]; sc.stat[6] = br[1]; sc.stat[7] = br[2];
  return 0;
}
static double sc_stat(int64_t i) { return i == 8 ? sc.bloom_ms : sc.stat[i & 7]; }
#endif
