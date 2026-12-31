/* Win32 window for the planet app: a real window procedure, a software blit (no GL, no GPU), keyboard by polling, mouse look by recentring.
   Header-only so machin's extern block can include it. On Linux x11_shim.h does the same. */
#ifndef _WIN32
#include "x11_shim.h"
#else
#define WIN32_LEAN_AND_MEAN
#include <windows.h>

static HWND ps_hw = 0;
static int ps_alive = 0, ps_cap = 0, ps_cx = 0, ps_cy = 0, ps_ddx = 0, ps_ddy = 0;

static void ps_capture_set(int on) {
    if (!ps_hw || on == ps_cap) return;
    if (on) {
        RECT r; GetClientRect(ps_hw, &r);
        POINT c = { r.right / 2, r.bottom / 2 };
        ClientToScreen(ps_hw, &c);
        ps_cx = c.x; ps_cy = c.y;
        POINT tl = { 0, 0 }, br = { r.right, r.bottom };
        ClientToScreen(ps_hw, &tl); ClientToScreen(ps_hw, &br);
        RECT clip = { tl.x, tl.y, br.x, br.y };
        ClipCursor(&clip);
        SetCursorPos(ps_cx, ps_cy);
        ShowCursor(FALSE);
        ps_ddx = 0; ps_ddy = 0;
    } else {
        ClipCursor(NULL);
        ShowCursor(TRUE);
    }
    ps_cap = on;
}

static LRESULT CALLBACK ps_proc(HWND h, UINT m, WPARAM wp, LPARAM lp) {
    switch (m) {
    case WM_CLOSE: DestroyWindow(h); return 0;
    case WM_DESTROY: ps_capture_set(0); ps_alive = 0; return 0;
    case WM_ERASEBKGND: return 1;
    case WM_LBUTTONDOWN: ps_capture_set(1); return 0;
    case WM_KILLFOCUS: ps_capture_set(0); return 0;
    }
    return DefWindowProcA(h, m, wp, lp);
}

int ps_open(int w, int h, const char *title) {
    SetProcessDPIAware();
    WNDCLASSA wc; ZeroMemory(&wc, sizeof wc);
    wc.lpfnWndProc = ps_proc; wc.hInstance = GetModuleHandleA(0);
    wc.hCursor = LoadCursorA(0, IDC_ARROW); wc.lpszClassName = "PlanetSplatWnd";
    RegisterClassA(&wc);
    RECT r = { 0, 0, w, h };
    AdjustWindowRect(&r, WS_OVERLAPPEDWINDOW, 0);
    ps_hw = CreateWindowExA(0, "PlanetSplatWnd", title, WS_OVERLAPPEDWINDOW | WS_VISIBLE,
                            CW_USEDEFAULT, CW_USEDEFAULT, r.right - r.left, r.bottom - r.top, 0, 0, wc.hInstance, 0);
    ps_alive = ps_hw != 0;
    return ps_alive;
}

int ps_poll(void) {
    MSG msg;
    while (PeekMessageA(&msg, 0, 0, 0, PM_REMOVE)) {
        if (msg.message == WM_QUIT) ps_alive = 0;
        TranslateMessage(&msg); DispatchMessageA(&msg);
    }
    if (ps_cap && ps_alive && GetForegroundWindow() == ps_hw) {
        POINT p; GetCursorPos(&p);
        ps_ddx += p.x - ps_cx; ps_ddy += p.y - ps_cy;
        SetCursorPos(ps_cx, ps_cy);
    }
    return ps_alive;
}

/* buf: w*h 32-bit pixels, 0x00RRGGBB, top row first. Integer scale when the window is big enough, else fit. */
void ps_blit(void *buf, int w, int h) {
    if (!ps_hw || !ps_alive) return;
    BITMAPINFO bi; ZeroMemory(&bi, sizeof bi);
    bi.bmiHeader.biSize = sizeof(BITMAPINFOHEADER); bi.bmiHeader.biWidth = w; bi.bmiHeader.biHeight = -h;
    bi.bmiHeader.biPlanes = 1; bi.bmiHeader.biBitCount = 32; bi.bmiHeader.biCompression = BI_RGB;
    RECT cr; GetClientRect(ps_hw, &cr);
    int cw = cr.right, ch = cr.bottom;
    if (cw < 1 || ch < 1) return;
    int s = cw / w; if (ch / h < s) s = ch / h;
    int dw, dh;
    if (s >= 1) { dw = w * s; dh = h * s; }
    else { dw = cw; dh = cw * h / w; if (dh > ch) { dh = ch; dw = ch * w / h; } }
    int dx = (cw - dw) / 2, dy = (ch - dh) / 2;
    HDC dc = GetDC(ps_hw);
    SetStretchBltMode(dc, COLORONCOLOR);
    StretchDIBits(dc, dx, dy, dw, dh, 0, 0, w, h, buf, &bi, DIB_RGB_COLORS, SRCCOPY);
    if (dx > 0) { PatBlt(dc, 0, 0, dx, ch, BLACKNESS); PatBlt(dc, dx + dw, 0, cw - dx - dw, ch, BLACKNESS); }
    if (dy > 0) { PatBlt(dc, 0, 0, cw, dy, BLACKNESS); PatBlt(dc, 0, dy + dh, cw, ch - dy - dh, BLACKNESS); }
    ReleaseDC(ps_hw, dc);
}

int ps_key(int vk) { return ps_hw && GetForegroundWindow() == ps_hw && (GetAsyncKeyState(vk) & 0x8000) != 0; }
int ps_dx(void) { int v = ps_ddx; ps_ddx = 0; return v; }
int ps_dy(void) { int v = ps_ddy; ps_ddy = 0; return v; }
void ps_capture(int on) { ps_capture_set(on); }
int ps_captured(void) { return ps_cap; }
int ps_cpus(void) { SYSTEM_INFO si; GetSystemInfo(&si); return (int)si.dwNumberOfProcessors; }
void ps_title(const char *t) { if (ps_hw) SetWindowTextA(ps_hw, t); }
void ps_sleep(int ms) { Sleep(ms); }
/* the window itself, and the size of its inside */
void *ps_window(void) { return (void *)ps_hw; }
int ps_width(void) { RECT r = { 0, 0, 0, 0 }; if (ps_hw) GetClientRect(ps_hw, &r); return r.right; }
int ps_height(void) { RECT r = { 0, 0, 0, 0 }; if (ps_hw) GetClientRect(ps_hw, &r); return r.bottom; }
int ps_focused(void) { return ps_hw && GetForegroundWindow() == ps_hw; }
#endif
