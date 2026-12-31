/* the same window as win_shim.h on Linux: X11 (also under Wayland, through XWayland). libX11 is loaded at run time, so nothing is needed to build.
   Keys are Windows key codes, as in win_shim.h. ME_NO_WINDOW=1: no window and no keys, for tests without a screen. */
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef struct { int width, height, xoffset, format; char *data; } ps_image;      /* the start of XImage */
typedef union {                                                                   /* the start of the events used here */
    int type; long pad[24];
    struct { int type; unsigned long serial; int sent; void *dpy; unsigned long win, root, sub, time; int x, y, xr, yr; unsigned state, code; } key;
    struct { int type; unsigned long serial; int sent; void *dpy; unsigned long win, kind; int format; long l[5]; } msg;
    struct { int type; unsigned long serial; int sent; void *dpy; unsigned long event, win; int x, y, w, h; } conf;
} ps_event;
#define PS_FNS(X) \
 X(void *, XOpenDisplay, (const char *)) X(int, XDefaultScreen, (void *)) X(unsigned long, XRootWindow, (void *, int)) X(void *, XDefaultVisual, (void *, int)) \
 X(int, XDefaultDepth, (void *, int)) X(void *, XDefaultGC, (void *, int)) \
 X(unsigned long, XCreateSimpleWindow, (void *, unsigned long, int, int, unsigned, unsigned, unsigned, unsigned long, unsigned long)) \
 X(int, XSelectInput, (void *, unsigned long, long)) X(int, XMapWindow, (void *, unsigned long)) X(int, XStoreName, (void *, unsigned long, const char *)) \
 X(unsigned long, XInternAtom, (void *, const char *, int)) X(int, XSetWMProtocols, (void *, unsigned long, unsigned long *, int)) \
 X(int, XSetClassHint, (void *, unsigned long, char **)) X(int, XPending, (void *)) X(int, XNextEvent, (void *, ps_event *)) X(int, XFlush, (void *)) \
 X(int, XSync, (void *, int)) X(int, XDestroyWindow, (void *, unsigned long)) X(int, XClearWindow, (void *, unsigned long)) \
 X(unsigned char, XKeysymToKeycode, (void *, unsigned long)) X(int, XkbSetDetectableAutoRepeat, (void *, int, int *)) \
 X(ps_image *, XCreateImage, (void *, void *, unsigned, int, int, char *, unsigned, unsigned, int, int)) X(int, XFree, (void *)) \
 X(int, XPutImage, (void *, unsigned long, void *, ps_image *, int, int, int, int, unsigned, unsigned)) \
 X(unsigned long, XCreateBitmapFromData, (void *, unsigned long, const char *, unsigned, unsigned)) \
 X(unsigned long, XCreatePixmapCursor, (void *, unsigned long, unsigned long, void *, void *, unsigned, unsigned)) \
 X(int, XGrabPointer, (void *, unsigned long, int, unsigned, int, int, unsigned long, unsigned long, unsigned long)) X(int, XUngrabPointer, (void *, unsigned long)) \
 X(int, XWarpPointer, (void *, unsigned long, unsigned long, int, int, unsigned, unsigned, int, int)) \
 X(int, XQueryPointer, (void *, unsigned long, unsigned long *, unsigned long *, int *, int *, int *, int *, unsigned *))
#define PS_DECL(r, n, a) static r (*ps_##n) a;
PS_FNS(PS_DECL)

static void *ps_d = 0, *ps_buf = 0;
static ps_image *ps_im = 0;
static unsigned long ps_w = 0, ps_del = 0, ps_nocur = 0;
static int ps_alive = 0, ps_cap = 0, ps_foc = 0, ps_ddx = 0, ps_ddy = 0, ps_cw = 0, ps_ch = 0;
static unsigned char ps_down[256], ps_hit[256];      /* held now; pressed since the last ps_poll (a short tap is not lost) */

static void ps_capture_set(int on) {
    if (!ps_d || on == ps_cap) return;
    if (on) {
        /* pointer events 0: only the grab itself and its hidden cursor are wanted */
        if (ps_XGrabPointer(ps_d, ps_w, 1, 4, 1, 1, ps_w, ps_nocur, 0) != 0) return;
        ps_XWarpPointer(ps_d, 0, ps_w, 0, 0, 0, 0, ps_cw / 2, ps_ch / 2);
        ps_XSync(ps_d, 0);
        ps_ddx = 0; ps_ddy = 0;
    } else ps_XUngrabPointer(ps_d, 0);
    ps_cap = on;
}

int ps_open(int w, int h, const char *title) {
    ps_cw = w; ps_ch = h;
    const char *no = getenv("ME_NO_WINDOW");
    if (no && no[0] == '1') { ps_alive = 1; return 1; }
    void *l = dlopen("libX11.so.6", RTLD_NOW);
    if (!l) { fprintf(stderr, "no libX11.so.6\n"); return 0; }
#define PS_LOAD(r, n, a) *(void **)&ps_##n = dlsym(l, #n); if (!ps_##n) { fprintf(stderr, "libX11 has no " #n "\n"); return 0; }
    PS_FNS(PS_LOAD)
    ps_d = ps_XOpenDisplay(0);
    if (!ps_d) { fprintf(stderr, "no X display (DISPLAY is not set or refused)\n"); return 0; }
    int s = ps_XDefaultScreen(ps_d);
    if (ps_XDefaultDepth(ps_d, s) < 24) { fprintf(stderr, "the screen has less than 24 bits per pixel\n"); ps_d = 0; return 0; }
    ps_w = ps_XCreateSimpleWindow(ps_d, ps_XRootWindow(ps_d, s), 0, 0, w, h, 0, 0, 0);
    ps_XStoreName(ps_d, ps_w, title);
    char *cls[2] = {(char *)title, (char *)title}; ps_XSetClassHint(ps_d, ps_w, cls);
    ps_del = ps_XInternAtom(ps_d, "WM_DELETE_WINDOW", 0); ps_XSetWMProtocols(ps_d, ps_w, &ps_del, 1);
    ps_XSelectInput(ps_d, ps_w, 1 | 2 | 4 | 1L << 17 | 1L << 21);       /* keys, button, size, focus */
    ps_XkbSetDetectableAutoRepeat(ps_d, 1, 0);
    static const char zero[8] = {0}; char col[16] = {0};
    unsigned long bm = ps_XCreateBitmapFromData(ps_d, ps_w, zero, 8, 8);
    ps_nocur = ps_XCreatePixmapCursor(ps_d, bm, bm, col, col, 0, 0);
    ps_XMapWindow(ps_d, ps_w); ps_XFlush(ps_d);
    ps_alive = 1;
    return 1;
}

int ps_poll(void) {
    memset(ps_hit, 0, sizeof ps_hit);
    if (!ps_d) return ps_alive;
    while (ps_alive && ps_XPending(ps_d)) {
        ps_event e; ps_XNextEvent(ps_d, &e);
        if (e.type == 2) { ps_down[e.key.code & 255] = 1; ps_hit[e.key.code & 255] = 1; }
        else if (e.type == 3) ps_down[e.key.code & 255] = 0;
        else if (e.type == 4 && e.key.code == 1) ps_capture_set(1);
        else if (e.type == 9) ps_foc = 1;
        else if (e.type == 10) { if (!ps_cap || !ps_foc) ps_foc = 0; else { ps_capture_set(0); ps_foc = 0; } memset(ps_down, 0, sizeof ps_down); }
        else if (e.type == 22 && (e.conf.w != ps_cw || e.conf.h != ps_ch)) { ps_cw = e.conf.w; ps_ch = e.conf.h; ps_XClearWindow(ps_d, ps_w); }
        else if (e.type == 33 && (unsigned long)e.msg.l[0] == ps_del) { ps_capture_set(0); ps_XDestroyWindow(ps_d, ps_w); ps_XFlush(ps_d); ps_alive = 0; }
    }
    if (ps_cap && ps_alive) {
        unsigned long a, b; int xr, yr, x = ps_cw / 2, y = ps_ch / 2; unsigned m;
        ps_XQueryPointer(ps_d, ps_w, &a, &b, &xr, &yr, &x, &y, &m);
        if (x != ps_cw / 2 || y != ps_ch / 2) {
            ps_ddx += x - ps_cw / 2; ps_ddy += y - ps_ch / 2;
            ps_XWarpPointer(ps_d, 0, ps_w, 0, 0, 0, 0, ps_cw / 2, ps_ch / 2); ps_XFlush(ps_d);
        }
    }
    return ps_alive;
}

/* buf: w*h 32-bit pixels, 0x00RRGGBB, top row first. Integer scale when the window is big enough, else fit. */
void ps_blit(void *buf, int w, int h) {
    if (!ps_d || !ps_alive || ps_cw < 1 || ps_ch < 1) return;
    int s = ps_cw / w, dw, dh; if (ps_ch / h < s) s = ps_ch / h;
    if (s >= 1) { dw = w * s; dh = h * s; }
    else { dw = ps_cw; dh = ps_cw * h / w; if (dh > ps_ch) { dh = ps_ch; dw = ps_ch * w / h; } }
    if (dw < 1 || dh < 1) return;
    if (!ps_im || ps_im->width != dw || ps_im->height != dh) {
        int sc = ps_XDefaultScreen(ps_d);
        if (ps_im) ps_XFree(ps_im);
        free(ps_buf); ps_buf = malloc((size_t)dw * dh * 4);
        ps_im = ps_XCreateImage(ps_d, ps_XDefaultVisual(ps_d, sc), ps_XDefaultDepth(ps_d, sc), 2, 0, (char *)ps_buf, dw, dh, 32, dw * 4);
        if (!ps_im) return;
        ps_XClearWindow(ps_d, ps_w);
    }
    unsigned *o = (unsigned *)ps_buf; const unsigned *in = (const unsigned *)buf;
    for (int y = 0; y < dh; y++) {
        const unsigned *r = in + (size_t)(y * h / dh) * w; unsigned *q = o + (size_t)y * dw;
        if (y > 0 && y * h / dh == (y - 1) * h / dh) { memcpy(q, q - dw, (size_t)dw * 4); continue; }
        if (dw == w) memcpy(q, r, (size_t)dw * 4);
        else if (s >= 1) { for (int x = 0; x < w; x++) for (int k = 0; k < s; k++) *q++ = r[x]; }
        else for (int x = 0; x < dw; x++) q[x] = r[x * w / dw];
    }
    ps_XPutImage(ps_d, ps_w, ps_XDefaultGC(ps_d, ps_XDefaultScreen(ps_d)), ps_im, 0, 0, (ps_cw - dw) / 2, (ps_ch - dh) / 2, dw, dh);
    ps_XSync(ps_d, 0);        /* not faster than the screen server takes the pictures */
}

static int ps_code(unsigned long sym) { int c = ps_XKeysymToKeycode(ps_d, sym); return c && (ps_down[c] || ps_hit[c]); }
int ps_key(int vk) {
    if (!ps_d || !ps_foc) return 0;
    if (vk >= 'A' && vk <= 'Z') return ps_code(vk + 32);
    if ((vk >= '0' && vk <= '9') || vk == 32) return ps_code(vk);
    if (vk >= 112 && vk <= 123) return ps_code(0xffbe + vk - 112);      /* F1 .. F12 */
    switch (vk) {
    case 8: return ps_code(0xff08); case 9: return ps_code(0xff09); case 13: return ps_code(0xff0d) || ps_code(0xff8d); case 27: return ps_code(0xff1b);
    case 16: return ps_code(0xffe1) || ps_code(0xffe2); case 17: return ps_code(0xffe3) || ps_code(0xffe4); case 18: return ps_code(0xffe9);
    case 33: return ps_code(0xff55); case 34: return ps_code(0xff56); case 35: return ps_code(0xff57); case 36: return ps_code(0xff50);
    case 37: return ps_code(0xff51); case 38: return ps_code(0xff52); case 39: return ps_code(0xff53); case 40: return ps_code(0xff54);
    case 187: return ps_code('='); case 188: return ps_code(','); case 189: return ps_code('-'); case 190: return ps_code('.');
    }
    return 0;
}
int ps_dx(void) { int v = ps_ddx; ps_ddx = 0; return v; }
int ps_dy(void) { int v = ps_ddy; ps_ddy = 0; return v; }
void ps_capture(int on) { ps_capture_set(on); }
int ps_captured(void) { return ps_cap; }
int ps_cpus(void) { return (int)sysconf(_SC_NPROCESSORS_ONLN); }
void ps_title(const char *t) { if (ps_d && ps_alive) ps_XStoreName(ps_d, ps_w, t); }
void ps_sleep(int ms) { usleep((unsigned)ms * 1000); }
/* no window that a graphics library could draw in: read the picture back and ps_blit it */
void *ps_window(void) { return 0; }
int ps_width(void) { return ps_cw; }
int ps_height(void) { return ps_ch; }
int ps_focused(void) { return ps_d == 0 || ps_foc; }
