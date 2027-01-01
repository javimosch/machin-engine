"""What a browser wants changed: Vulkan's GLSL for WebGL2, and wasm without its notes. For build-patch-web.py"""
import re
def names(s, way): return {int(m[1]): m[2] for m in re.finditer(r'layout\(location = (\d+)\)\s+(?:flat\s+)?%s\s+\w+\s+(\w+)' % way, s)}
def es(s, frag, p, die):                                       # Vulkan's GLSL 450 -> WebGL2's GLSL ES 3.00
    s = re.sub(r'//[^\n]*', '', s); off = 'depth' in p['how'] or 'bake' in p['how']
    s = s.replace('#version 450', '#version 300 es\n#define BROWSER 1\nprecision highp float; precision highp int; precision highp sampler2D; precision highp sampler2DShadow; precision highp sampler2DArray;', 1)
    s = re.sub(r'layout\(std140[^)]*\)\s*uniform\s+(\w+)', r'layout(std140) uniform \1', s)
    def sam(m): p['tex'][m[3]] = int(m[1]); return 'uniform %s %s;' % (m[2], m[3])
    s = re.sub(r'layout\([^)]*binding\s*=\s*(\d+)[^)]*\)\s*uniform\s+(\w+)\s+(\w+)\s*;', sam, s)
    s = re.sub(r'layout\(location = \d+\)(\s+(?:flat\s+)?%s\s)' % ('in' if frag else 'out'), r'\1', s)
    s = s.replace('gl_VertexIndex', 'gl_VertexID').replace('gl_InstanceIndex', 'gl_InstanceID')
    if not frag:                                               # a picture for the screen stands on its head in GL, a picture to be read again does not; and depth runs from -1
        s, k = re.subn(r'void\s+main\s*\(\s*(?:void)?\s*\)', 'void main_()', s); k or die(p['n'] + '.vert: no main()')
        s += '\nvoid main() { main_(); gl_Position = vec4(gl_Position.x, %sgl_Position.y, 2.0 * gl_Position.z - gl_Position.w, gl_Position.w); }\n' % ('' if off else '-')
    return s
def bare(b):                                                   # wasm without its notes (names, debugging): they carry the folders of whoever built it
    def num(i):
        v = k = 0
        while True:
            c = b[i]; i += 1; v |= (c & 127) << k; k += 7
            if c < 128: return v, i
    o, i = b[:8], 8
    while i < len(b):
        n, j = num(i + 1); o += b'' if b[i] == 0 else b[i:j + n]; i = j + n
    return o
