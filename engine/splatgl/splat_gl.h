/* splats on the graphics card: OpenGL 4.5, loaded at run time (opengl32.dll, or libEGL without a screen on Linux, for tests).
   No headers, no libraries at link time: a machine without it gets sg_open() = 0 and a reason, and the program goes on without. Header-only. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#else
#include <dlfcn.h>
#endif

#define SG_FNS(X) \
 X(void, glViewport, (int, int, int, int)) X(void, glEnable, (unsigned)) X(void, glDisable, (unsigned)) X(void, glDepthFunc, (unsigned)) \
 X(void, glDepthMask, (unsigned char)) X(void, glClipControl, (unsigned, unsigned)) X(const unsigned char *, glGetString, (unsigned)) \
 X(void, glGetIntegerv, (unsigned, int *)) X(unsigned, glGetError, (void)) X(void, glFinish, (void)) X(void, glPixelStorei, (unsigned, int)) \
 X(void, glReadPixels, (int, int, int, int, unsigned, unsigned, void *)) X(void, glDrawArrays, (unsigned, int, int)) \
 X(void, glMultiDrawArraysIndirect, (unsigned, const void *, int, int)) X(void, glEnableVertexAttribArray, (unsigned)) \
 X(void, glVertexAttribPointer, (unsigned, int, unsigned, unsigned char, int, const void *)) X(void, glVertexAttribDivisor, (unsigned, unsigned)) X(void, glClearColor, (float, float, float, float)) X(void, glClear, (unsigned)) \
 X(void, glGenBuffers, (int, unsigned *)) X(void, glBindBuffer, (unsigned, unsigned)) X(void, glBufferData, (unsigned, ptrdiff_t, const void *, unsigned)) \
 X(void, glBufferSubData, (unsigned, ptrdiff_t, ptrdiff_t, const void *)) X(void, glBufferStorage, (unsigned, ptrdiff_t, const void *, unsigned)) \
 X(void, glBindBufferBase, (unsigned, unsigned, unsigned)) \
 X(void, glGenVertexArrays, (int, unsigned *)) X(void, glBindVertexArray, (unsigned)) \
 X(void, glGenTextures, (int, unsigned *)) X(void, glBindTexture, (unsigned, unsigned)) X(void, glDeleteTextures, (int, const unsigned *)) \
 X(void, glTexImage2D, (unsigned, int, int, int, int, int, unsigned, unsigned, const void *)) X(void, glTexParameteri, (unsigned, unsigned, int)) \
 X(void, glActiveTexture, (unsigned)) X(void, glGenFramebuffers, (int, unsigned *)) X(void, glBindFramebuffer, (unsigned, unsigned)) \
 X(void, glFramebufferTexture2D, (unsigned, unsigned, unsigned, unsigned, int)) X(unsigned, glCheckFramebufferStatus, (unsigned)) \
 X(void, glClearBufferuiv, (unsigned, int, const unsigned *)) X(void, glClearBufferfv, (unsigned, int, const float *)) \
 X(void, glBlitFramebuffer, (int, int, int, int, int, int, int, int, unsigned, unsigned)) \
 X(unsigned, glCreateShader, (unsigned)) X(void, glShaderSource, (unsigned, int, const char *const *, const int *)) X(void, glCompileShader, (unsigned)) \
 X(void, glGetShaderiv, (unsigned, unsigned, int *)) X(void, glGetShaderInfoLog, (unsigned, int, int *, char *)) X(unsigned, glCreateProgram, (void)) \
 X(void, glAttachShader, (unsigned, unsigned)) X(void, glLinkProgram, (unsigned)) X(void, glGetProgramiv, (unsigned, unsigned, int *)) \
 X(void, glGetProgramInfoLog, (unsigned, int, int *, char *)) X(void, glUseProgram, (unsigned)) X(int, glGetUniformLocation, (unsigned, const char *)) \
 X(void, glUniform1i, (int, int)) X(void, glUniform1fv, (int, int, const float *)) \
 X(void, glGenQueries, (int, unsigned *)) X(void, glBeginQuery, (unsigned, unsigned)) X(void, glEndQuery, (unsigned)) \
 X(void, glGetQueryObjectiv, (unsigned, unsigned, int *)) X(void, glGetQueryObjectui64v, (unsigned, unsigned, unsigned long long *))
#define SG_DECL(r, n, a) static r (*sg_##n) a;
SG_FNS(SG_DECL)

static char sg_err[2048] = "";
static int sg_ok = 0, sg_w = 0, sg_h = 0, sg_nq = 0, sg_us = 0;
static int sg_n1 = 0, sg_n2 = 1;
static unsigned sg_cmds, sg_splats, sg_more, sg_runs, sg_org, sg_vao, sg_draw, sg_res, sg_tid, sg_tz, sg_tc, sg_thud, sg_tback, sg_fsplat, sg_fcol, sg_q[4];

/* the camera is u[0..15]: fwd 3, rgt 3, upv 3, th, tv, foc, width, height, pixels per hole, hud on */
#define SG_TEXT(...) #__VA_ARGS__
static const char *sg_head = "#version 450\n";
static const char *sg_vs = SG_TEXT(
  struct Sp { vec4 p; uvec4 c; };
  layout(std430, binding = 0) readonly buffer A { Sp sp[]; };
  layout(std430, binding = 2) readonly buffer C { Sp sq[]; };
  uniform int nfirst;
  uniform int nslot;
  layout(std430, binding = 3) readonly buffer D { vec4 org[]; };
  layout(location = 0) in vec2 awin;
  uniform float u[16];
  flat out vec3 disc;
  flat out vec2 win;
  flat out uint id;
  void main() {
    int e = gl_VertexID / 3;
    int k = gl_VertexID % 3;
    vec4 s = e < nfirst ? sp[e].p : sq[e - nfirst].p;
    vec3 p = s.xyz + org[e < nfirst ? e / 1024 : (e - nfirst) / nslot].xyz;
    float zc = dot(p, vec3(u[0], u[1], u[2]));
    disc = vec3(0.0);
    win = awin;
    id = uint(e) + 1u;
    if (s.w <= 0.0 || zc <= 0.05) { gl_Position = vec4(2.0, 2.0, 2.0, 1.0); return; }
    vec2 res = vec2(u[12], u[13]);
    vec2 c = (vec2(dot(p, vec3(u[3], u[4], u[5])) / u[9], dot(p, vec3(u[6], u[7], u[8])) / u[10]) / zc + 1.0) * 0.5 * res;
    float rp = s.w * u[11] / zc;
    if (rp < 0.7) { c = floor(c) + 0.5; rp = 0.5; }
    disc = vec3(c, rp);
    vec2 o = k == 0 ? vec2(0.0, 2.0) : (k == 1 ? vec2(-1.7321, -1.0) : vec2(1.7321, -1.0));
    gl_Position = vec4(((c + o * rp) / res * 2.0 - 1.0) * zc, 0.05, zc);
  });
static const char *sg_fs = SG_TEXT(
  uniform float u[16];
  flat in vec3 disc;
  flat in vec2 win;
  flat in uint id;
  layout(location = 0) out uint o;
  const float bay[16] = float[16](0., 8., 2., 10., 12., 4., 14., 6., 3., 11., 1., 9., 15., 7., 13., 5.);
  void main() {
    vec2 q = gl_FragCoord.xy - disc.xy;
    if (dot(q, q) > disc.z * disc.z) discard;
    if (win.x > 0.0 || win.y < 1.0) {
      int x = int(gl_FragCoord.x) & 3;
      int y = (int(u[13]) - 1 - int(gl_FragCoord.y)) & 3;
      float m = (bay[y * 4 + x] + 0.5) / 16.0;
      if (m < win.x || m >= win.y) discard;
    }
    o = id;
  });
static const char *sg_fullvs = SG_TEXT(void main() { gl_Position = vec4(gl_VertexID == 1 ? 3.0 : -1.0, gl_VertexID == 2 ? 3.0 : -1.0, 0.5, 1.0); });
/* the game's text goes between these two: vec3 sg_surface(vec3 d, float dist, uvec4 c) and vec3 sg_sky(vec3 d, vec4 back), linear colour */
static const char *sg_resa = SG_TEXT(
  struct Sp { vec4 p; uvec4 c; };
  layout(std430, binding = 0) readonly buffer A { Sp sp[]; };
  layout(std430, binding = 2) readonly buffer C { Sp sq[]; };
  uniform int nfirst;
  uniform int nslot;
  layout(std430, binding = 3) readonly buffer D { vec4 org[]; };
  uniform float u[16];
  uniform float g[48];
  layout(binding = 0) uniform usampler2D tid;
  layout(binding = 1) uniform sampler2D tz;
  layout(binding = 2) uniform usampler2D thud;
  layout(binding = 3) uniform sampler2D tback;
  layout(location = 0) out vec4 o;);
static const char *sg_resb = SG_TEXT(
  void main() {
    ivec2 q = ivec2(gl_FragCoord.xy);
    ivec2 res = ivec2(u[12], u[13]);
    if (u[15] > 0.0) {
      ivec2 hs = textureSize(thud, 0);
      uint v = texelFetch(thud, ivec2(q.x * hs.x / res.x, (res.y - 1 - q.y) * hs.y / res.y), 0).r;
      if (v != 0xffffffffu) { o = vec4(float((v >> 16) & 255u), float((v >> 8) & 255u), float(v & 255u), 255.0) / 255.0; return; }
    }
    uint e = texelFetch(tid, q, 0).r;
    float z = texelFetch(tz, q, 0).r;
    if (e == 0u) {
      /* a gap between splats: filled when there is something near on three sides */
      int n = int(u[14]);
      int found = 0;
      ivec2 dirs[4] = ivec2[4](ivec2(1, 0), ivec2(-1, 0), ivec2(0, 1), ivec2(0, -1));
      for (int i = 0; i < 4; i++) for (int j = 1; j <= n; j++) {
        ivec2 a = q + dirs[i] * j;
        if (a.x < 0 || a.y < 0 || a.x >= res.x || a.y >= res.y) break;
        uint ea = texelFetch(tid, a, 0).r;
        if (ea != 0u) { found++; float za = texelFetch(tz, a, 0).r; if (za > z) { z = za; e = ea; } break; }
      }
      if (found < 3) e = 0u;
    }
    vec2 s = gl_FragCoord.xy / vec2(res) * 2.0 - 1.0;
    vec3 f = vec3(u[0], u[1], u[2]);
    vec3 d = normalize(f + vec3(u[3], u[4], u[5]) * s.x * u[9] + vec3(u[6], u[7], u[8]) * s.y * u[10]);
    vec3 c;
    if (e == 0u) c = sg_sky(d, texture(tback, vec2(gl_FragCoord.x / float(res.x), 1.0 - gl_FragCoord.y / float(res.y))));
    else {
      /* the air is measured to the middle of the splat, not to the pixel: from far away a splat covers kilometres */
      int i = int(e) - 1;
      Sp s1;
      if (i < nfirst) s1 = sp[i]; else s1 = sq[i - nfirst];
      vec3 p = s1.p.xyz + org[i < nfirst ? i / 1024 : (i - nfirst) / nslot].xyz;
      c = sg_surface(normalize(p), length(p), s1.c);
    }
    o = vec4(pow(1.0 - exp(-clamp(c, 0.002, 7.99) * 1.1), vec3(0.4545)), 1.0);
  });

static unsigned sg_shader(unsigned kind, int n, const char **t) {
    unsigned s = sg_glCreateShader(kind); int ok = 0, l = 0;
    sg_glShaderSource(s, n, t, 0); sg_glCompileShader(s); sg_glGetShaderiv(s, 0x8B81, &ok);
    if (!ok) { strcpy(sg_err, "shader: "); sg_glGetShaderInfoLog(s, 1900, &l, sg_err + 8); return 0; }
    return s;
}
static unsigned sg_program(unsigned v, unsigned f) {
    if (!v || !f) return 0;
    unsigned p = sg_glCreateProgram(); int ok = 0, l = 0;
    sg_glAttachShader(p, v); sg_glAttachShader(p, f); sg_glLinkProgram(p); sg_glGetProgramiv(p, 0x8B82, &ok);
    if (!ok) { strcpy(sg_err, "link: "); sg_glGetProgramInfoLog(p, 1900, &l, sg_err + 6); return 0; }
    return p;
}

#ifdef _WIN32
static BOOL (WINAPI *sg_swap)(HDC) = 0;
static HWND sg_hw = 0, sg_parent = 0; static HDC sg_dc = 0;
static LRESULT CALLBACK sg_proc(HWND h, UINT m, WPARAM w, LPARAM l) {
    if (m == WM_NCHITTEST) return HTTRANSPARENT;      /* the mouse belongs to the window behind */
    if (m == WM_ERASEBKGND) return 1;
    return DefWindowProcA(h, m, w, l);
}
static void *sg_sym(const char *n) {
    static HMODULE m = 0; static PROC (WINAPI *g)(LPCSTR) = 0;
    if (!m) { m = LoadLibraryA("opengl32.dll"); if (m) g = (PROC (WINAPI *)(LPCSTR))(void *)GetProcAddress(m, "wglGetProcAddress"); }
    if (!m) return 0;
    void *p = g ? (void *)g(n) : 0;
    if (!p || p == (void *)1 || p == (void *)2 || p == (void *)3 || p == (void *)-1) p = (void *)GetProcAddress(m, n);
    return p;
}
static int sg_context(void *parent) {
    WNDCLASSA wc; ZeroMemory(&wc, sizeof wc);
    wc.style = CS_OWNDC; wc.lpfnWndProc = sg_proc; wc.hInstance = GetModuleHandleA(0); wc.lpszClassName = "SplatGL";
    RegisterClassA(&wc);
    sg_parent = (HWND)parent;
    /* never shown without a parent (tests) */
    sg_hw = CreateWindowExA(0, "SplatGL", "", parent ? WS_CHILD : WS_POPUP, 0, 0, 64, 64, sg_parent, 0, wc.hInstance, 0);
    if (!sg_hw) { strcpy(sg_err, "no window"); return 0; }
    sg_dc = GetDC(sg_hw);
    PIXELFORMATDESCRIPTOR p; ZeroMemory(&p, sizeof p);
    p.nSize = sizeof p; p.nVersion = 1; p.dwFlags = PFD_DRAW_TO_WINDOW | PFD_SUPPORT_OPENGL | PFD_DOUBLEBUFFER; p.cColorBits = 32;
    HMODULE gd = LoadLibraryA("gdi32.dll");
    int (WINAPI *choose)(HDC, const PIXELFORMATDESCRIPTOR *) = (int (WINAPI *)(HDC, const PIXELFORMATDESCRIPTOR *))(void *)GetProcAddress(gd, "ChoosePixelFormat");
    BOOL (WINAPI *setpf)(HDC, int, const PIXELFORMATDESCRIPTOR *) = (BOOL (WINAPI *)(HDC, int, const PIXELFORMATDESCRIPTOR *))(void *)GetProcAddress(gd, "SetPixelFormat");
    sg_swap = (BOOL (WINAPI *)(HDC))(void *)GetProcAddress(gd, "SwapBuffers");
    int f = choose ? choose(sg_dc, &p) : 0;
    HGLRC (WINAPI *mk)(HDC) = (HGLRC (WINAPI *)(HDC))sg_sym("wglCreateContext");
    BOOL (WINAPI *cur)(HDC, HGLRC) = (BOOL (WINAPI *)(HDC, HGLRC))sg_sym("wglMakeCurrent");
    if (!f || !setpf || !sg_swap || !setpf(sg_dc, f, &p) || !mk || !cur) { strcpy(sg_err, "no OpenGL pixel format"); return 0; }
    HGLRC g = mk(sg_dc);
    if (!g || !cur(sg_dc, g)) { strcpy(sg_err, "no OpenGL context"); return 0; }
    BOOL (WINAPI *iv)(int) = (BOOL (WINAPI *)(int))sg_sym("wglSwapIntervalEXT");
    if (iv) iv(0);
    return 1;
}
#else
static void *(*sg_egp)(const char *) = 0;
static void *sg_sym(const char *n) { return sg_egp ? sg_egp(n) : 0; }
static int sg_context(void *parent) {
    (void)parent;
    void *l = dlopen("libEGL.so.1", RTLD_NOW);
    if (!l) { strcpy(sg_err, "no libEGL.so.1"); return 0; }
    sg_egp = (void *(*)(const char *))dlsym(l, "eglGetProcAddress");
    void *(*disp)(unsigned, void *, const long *) = (void *(*)(unsigned, void *, const long *))dlsym(l, "eglGetPlatformDisplay");
    unsigned (*init)(void *, int *, int *) = (unsigned (*)(void *, int *, int *))dlsym(l, "eglInitialize");
    unsigned (*api)(unsigned) = (unsigned (*)(unsigned))dlsym(l, "eglBindAPI");
    void *(*mk)(void *, void *, void *, const int *) = (void *(*)(void *, void *, void *, const int *))dlsym(l, "eglCreateContext");
    unsigned (*cur)(void *, void *, void *, void *) = (unsigned (*)(void *, void *, void *, void *))dlsym(l, "eglMakeCurrent");
    int a, b, at[] = {0x3098, 4, 0x30FB, 5, 0x30FD, 1, 0x3038};
    void *d = disp ? disp(0x31DD, 0, 0) : 0;          /* EGL_PLATFORM_SURFACELESS_MESA */
    if (!d || !init(d, &a, &b)) { strcpy(sg_err, "EGL without a screen does not start"); return 0; }
    api(0x30A2);
    void *c = mk(d, 0, 0, at);
    if (!c || !cur(d, 0, 0, c)) { strcpy(sg_err, "no OpenGL 4.5 context"); return 0; }
    return 1;
}
#endif

static unsigned sg_tex(int filter) {
    unsigned t; sg_glGenTextures(1, &t); sg_glBindTexture(0x0DE1, t);
    sg_glTexParameteri(0x0DE1, 0x2801, filter); sg_glTexParameteri(0x0DE1, 0x2800, filter);
    sg_glTexParameteri(0x0DE1, 0x2802, 0x812F); sg_glTexParameteri(0x0DE1, 0x2803, 0x812F);
    return t;
}

/* parent: the window to draw in, 0 = none (tests). glsl: the game's shading. nsplat + nmore, nrun: room on the card (two buffers: cards limit
   the size of one). 1 = ready */
int sg_open(void *parent, const char *glsl, int nsplat, int nmore, int nrun) {
    if (sg_ok) return 1;
    if (sg_err[0]) return 0;
    if (!sg_context(parent)) return 0;
#define SG_LOAD(r, n, a) *(void **)&sg_##n = sg_sym(#n); if (!sg_##n) { strcpy(sg_err, "OpenGL 4.5 needed, missing " #n); return 0; }
    SG_FNS(SG_LOAD)
    int big = 0; sg_glGetIntegerv(0x90DE, &big);
    if (big > 0 && ((long long)nsplat * 32 > big || (long long)nmore * 32 > big)) { strcpy(sg_err, "the card allows no buffer of this size"); return 0; }
    const char *v[] = {sg_head, sg_vs}, *f[] = {sg_head, sg_fs}, *w[] = {sg_head, sg_fullvs}, *r[] = {sg_head, sg_resa, glsl, sg_resb};
    sg_draw = sg_program(sg_shader(0x8B31, 2, v), sg_shader(0x8B30, 2, f));
    if (!sg_draw) return 0;
    sg_res = sg_program(sg_shader(0x8B31, 2, w), sg_shader(0x8B30, 4, r));
    if (!sg_res) return 0;
    while (sg_glGetError()) {}
    /* fixed storage, written only by glBufferSubData, so that it lies in the card's own memory */
    sg_glGenBuffers(1, &sg_splats); sg_glBindBuffer(0x90D2, sg_splats); sg_glBufferStorage(0x90D2, (ptrdiff_t)nsplat * 32, 0, 0x100);
    sg_glGenBuffers(1, &sg_more); sg_glBindBuffer(0x90D2, sg_more); sg_glBufferStorage(0x90D2, (ptrdiff_t)nmore * 32, 0, 0x100);
    sg_n1 = nsplat; sg_n2 = nmore / (nsplat / 1024);
    sg_glGenBuffers(1, &sg_org);
    sg_glGenBuffers(1, &sg_runs); sg_glBindBuffer(0x90D2, sg_runs); sg_glBufferData(0x90D2, (ptrdiff_t)nrun * 8, 0, 0x88E8);
    if (sg_glGetError()) { strcpy(sg_err, "not enough memory on the card"); return 0; }
    sg_glGenBuffers(1, &sg_cmds);
    sg_glGenVertexArrays(1, &sg_vao); sg_glBindVertexArray(sg_vao);
    /* the dither window of a run, one per "instance": each draw starts at its own. (gl_DrawID would do, but gave wrong numbers on an Intel driver) */
    sg_glBindBuffer(0x8892, sg_runs); sg_glEnableVertexAttribArray(0); sg_glVertexAttribPointer(0, 2, 0x1406, 0, 8, 0); sg_glVertexAttribDivisor(0, 1);
    sg_thud = sg_tex(0x2600); sg_tback = sg_tex(0x2601);
    sg_glGenFramebuffers(1, &sg_fsplat); sg_glGenFramebuffers(1, &sg_fcol); sg_glGenQueries(4, sg_q);
    sg_glPixelStorei(0x0CF5, 4);
    sg_ok = 1;
    return 1;
}
const char *sg_error(void) { return sg_err; }
const char *sg_name(void) { return sg_ok ? (const char *)sg_glGetString(0x1F01) : ""; }
void sg_upload(void *p, int first, int n) {
    if (first >= sg_n1) { sg_glBindBuffer(0x90D2, sg_more); first -= sg_n1; } else sg_glBindBuffer(0x90D2, sg_splats);
    sg_glBufferSubData(0x90D2, (ptrdiff_t)first * 32, (ptrdiff_t)n * 32, p);
}
static void sg_size(int w, int h) {
    if (w == sg_w && h == sg_h) return;
    if (sg_tid) { sg_glDeleteTextures(1, &sg_tid); sg_glDeleteTextures(1, &sg_tz); sg_glDeleteTextures(1, &sg_tc); }
    sg_tid = sg_tex(0x2600); sg_glTexImage2D(0x0DE1, 0, 0x8236, w, h, 0, 0x8D94, 0x1405, 0);
    sg_tz = sg_tex(0x2600); sg_glTexImage2D(0x0DE1, 0, 0x8CAC, w, h, 0, 0x1902, 0x1406, 0);
    sg_tc = sg_tex(0x2600); sg_glTexImage2D(0x0DE1, 0, 0x8058, w, h, 0, 0x1908, 0x1401, 0);
    sg_glBindFramebuffer(0x8D40, sg_fsplat);
    sg_glFramebufferTexture2D(0x8D40, 0x8CE0, 0x0DE1, sg_tid, 0); sg_glFramebufferTexture2D(0x8D40, 0x8D00, 0x0DE1, sg_tz, 0);
    sg_glBindFramebuffer(0x8D40, sg_fcol); sg_glFramebufferTexture2D(0x8D40, 0x8CE0, 0x0DE1, sg_tc, 0);
    sg_w = w; sg_h = h;
}
/* one picture of u[12] x u[13] pixels. cmds: per run 4 ints: vertices (3 per splat), 1, first vertex, run; runs: 2 floats each (dither window); org: 4 floats per brick,
   its origin seen from the eye; hud: hw x hh pixels, 0xffffffff = clear;
   back: bw x bh x 4 floats, what the game knows about pixels without a splat */
void sg_frame(void *u, void *g, void *cmds, void *runs, void *org, int n, void *hud, int hw, int hh, void *back, int bw, int bh) {
    const float *uf = (const float *)u; int w = (int)uf[12], h = (int)uf[13]; const unsigned none[4] = {0, 0, 0, 0}; const float farz = 0.0f;
    sg_size(w, h);
    sg_glBeginQuery(0x88BF, sg_q[sg_nq & 3]);
    sg_glBindBuffer(0x90D2, sg_runs); sg_glBufferData(0x90D2, (ptrdiff_t)(n > 0 ? n : 1) * 8, runs, 0x88E0);
    sg_glBindBuffer(0x90D2, sg_org); sg_glBufferData(0x90D2, (ptrdiff_t)(sg_n1 / 1024) * 16, org, 0x88E0);
    sg_glBindBufferBase(0x90D2, 0, sg_splats); sg_glBindBufferBase(0x90D2, 2, sg_more); sg_glBindBufferBase(0x90D2, 3, sg_org);
    sg_glBindFramebuffer(0x8D40, sg_fsplat); sg_glViewport(0, 0, w, h);
    sg_glClipControl(0x8CA1, 0x935F); sg_glEnable(0x0B71); sg_glDepthFunc(0x0204); sg_glDepthMask(1);
    sg_glClearBufferuiv(0x1800, 0, none); sg_glClearBufferfv(0x1801, 0, &farz);
    sg_glUseProgram(sg_draw); sg_glUniform1fv(sg_glGetUniformLocation(sg_draw, "u"), 16, uf); sg_glUniform1i(sg_glGetUniformLocation(sg_draw, "nfirst"), sg_n1); sg_glUniform1i(sg_glGetUniformLocation(sg_draw, "nslot"), sg_n2);
    sg_glBindBuffer(0x8F3F, sg_cmds); sg_glBufferData(0x8F3F, (ptrdiff_t)(n > 0 ? n : 1) * 16, cmds, 0x88E0);
    sg_glMultiDrawArraysIndirect(4, 0, n, 0);
    sg_glDisable(0x0B71);
    sg_glBindFramebuffer(0x8D40, sg_fcol);
    sg_glUseProgram(sg_res); sg_glUniform1fv(sg_glGetUniformLocation(sg_res, "u"), 16, uf); sg_glUniform1fv(sg_glGetUniformLocation(sg_res, "g"), 48, (const float *)g); sg_glUniform1i(sg_glGetUniformLocation(sg_res, "nfirst"), sg_n1); sg_glUniform1i(sg_glGetUniformLocation(sg_res, "nslot"), sg_n2);
    sg_glActiveTexture(0x84C2); sg_glBindTexture(0x0DE1, sg_thud); if (hud) sg_glTexImage2D(0x0DE1, 0, 0x8236, hw, hh, 0, 0x8D94, 0x1405, hud);
    sg_glActiveTexture(0x84C3); sg_glBindTexture(0x0DE1, sg_tback); sg_glTexImage2D(0x0DE1, 0, 0x8814, bw, bh, 0, 0x1908, 0x1406, back);
    sg_glActiveTexture(0x84C1); sg_glBindTexture(0x0DE1, sg_tz);
    sg_glActiveTexture(0x84C0); sg_glBindTexture(0x0DE1, sg_tid);
    sg_glDrawArrays(4, 0, 3);
    sg_glEndQuery(0x88BF);
    sg_nq++;
    if (sg_nq >= 4) { int ready = 0; unsigned long long ns = 0; sg_glGetQueryObjectiv(sg_q[sg_nq & 3], 0x8867, &ready); if (ready) { sg_glGetQueryObjectui64v(sg_q[sg_nq & 3], 0x8866, &ns); sg_us = (int)(ns / 1000); } }
}
/* microseconds the card needed for a recent frame */
int sg_time(void) { return sg_us; }
void sg_finish(void) { sg_glFinish(); }
/* the last picture as 0x00RRGGBB, top row first */
void sg_read(void *p) {
    int n = sg_w * sg_h; unsigned *o = (unsigned *)p, *t = (unsigned *)malloc((size_t)n * 4);
    sg_glBindFramebuffer(0x8CA8, sg_fcol); sg_glReadPixels(0, 0, sg_w, sg_h, 0x80E1, 0x1401, t);
    for (int y = 0; y < sg_h; y++) for (int x = 0; x < sg_w; x++) o[y * sg_w + x] = t[(sg_h - 1 - y) * sg_w + x] & 0xffffff;
    free(t);
}
/* show or hide the picture over its parent window; present the last picture, scaled by whole numbers when it fits */
void sg_show(int on) {
#ifdef _WIN32
    if (sg_ok && sg_parent) ShowWindow(sg_hw, on ? SW_SHOWNA : SW_HIDE);
#else
    (void)on;
#endif
}
/* 1 = sg_present shows the picture; 0 = it has no window: use sg_read */
int sg_direct(void) {
#ifdef _WIN32
    return sg_ok && sg_parent;
#else
    return 0;
#endif
}
void sg_present(void) {
#ifdef _WIN32
    if (!sg_ok || !sg_parent) return;
    RECT c; GetClientRect(sg_parent, &c); int cw = c.right, ch = c.bottom;
    if (cw < 1 || ch < 1) return;
    MoveWindow(sg_hw, 0, 0, cw, ch, FALSE);
    int s = cw / sg_w, dw, dh; if (ch / sg_h < s) s = ch / sg_h;
    if (s >= 1) { dw = sg_w * s; dh = sg_h * s; } else { dw = cw; dh = cw * sg_h / sg_w; if (dh > ch) { dh = ch; dw = ch * sg_w / sg_h; } }
    int x = (cw - dw) / 2, y = (ch - dh) / 2;
    sg_glBindFramebuffer(0x8CA9, 0); sg_glBindFramebuffer(0x8CA8, sg_fcol);
    sg_glClearColor(0, 0, 0, 1); sg_glClear(0x4000);
    sg_glBlitFramebuffer(0, 0, sg_w, sg_h, x, y, x + dw, y + dh, 0x4000, 0x2600);
    sg_swap(sg_dc);
#endif
}
