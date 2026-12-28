// The smallest page the phone check can drive: one full-screen picture whose cost grows with `steps`.
const c = document.getElementById('c'), gl = c.getContext('webgl2', { antialias: false });
let scale = 1, steps = 64, eye = 0;
const program = gl.createProgram();
for (const [kind, text] of [
  [gl.VERTEX_SHADER, '#version 300 es\nvoid main(){gl_Position=vec4(vec2(gl_VertexID&1,gl_VertexID>>1)*4.-1.,0,1);}'],
  [gl.FRAGMENT_SHADER, '#version 300 es\nprecision highp float;uniform vec3 u;out vec4 o;void main(){vec2 p=gl_FragCoord.xy*.01+u.z;float v=0.;for(float i=0.;i<u.x;i++)v+=sin(p.x+i)*cos(p.y-i*.7)/u.x;o=vec4(vec3(.5+v*4.),1);}'],
]) { const s = gl.createShader(kind); gl.shaderSource(s, text); gl.compileShader(s); gl.attachShader(program, s); }
gl.linkProgram(program); gl.useProgram(program);
const u = gl.getUniformLocation(program, 'u');
function picture() {
  const w = Math.round(c.clientWidth * devicePixelRatio * scale), h = Math.round(c.clientHeight * devicePixelRatio * scale);
  if (c.width != w || c.height != h) { c.width = w; c.height = h; }
  gl.viewport(0, 0, w, h); gl.uniform3f(u, steps, 0, eye); gl.drawArrays(gl.TRIANGLES, 0, 3);
}
window.demo = { go: (n, at) => { steps = n; eye = at; picture(); return n; } };
picture();
