#!/bin/sh
# renderer-status: which renderers this engine has, looked up in the repo and not typed from memory. usage: tools/renderer-status.sh [REF] [--html]
# REF: what to look at (default origin/main, else main, else HEAD). A renderer is "on main" when every file and word below is found there; if not, it has the
# status written beside it: local (works on the authors' machines, not in the public repo), spike (one example, somebody trying it out), none.
# It proves that the code is there, not that it runs on your computer: the last column says where it was tried. --html: the table of docs/renderers.html,
# and tools/site.sh puts it there. Exit status: 0, 92 no such REF, 80 a wrong option.
cd "$(dirname "$0")/.." || exit 110
REF=; HTML=
for a in "$@"; do case "$a" in --html) HTML=1 ;; -h|--help) sed -n '2,/^[^#]/s/^# \{0,1\}//p' "$0"; exit 0 ;; -*) echo "unknown option: $a (see $0 --help)" >&2; exit 80 ;; *) REF=$a ;; esac; done
[ -n "$REF" ] || for r in origin/main main HEAD; do git rev-parse -q --verify "$r^{commit}" > /dev/null 2>&1 && { REF=$r; break; }; done
AT=$(git rev-parse -q --verify --short "$REF^{commit}" 2>/dev/null) || { echo "no such commit here: $REF" >&2; exit 92; }
DAY=$(git log -1 --format=%cs "$AT"); BLOB=https://github.com/javimosch/machin-engine/blob/main
has(){ git grep -qE "$2" "$AT" -- "$1" 2>/dev/null; }                 # FILE WORDS
any(){ git grep -liE "$1" "$AT" -- '*.src' '*.h' '*.in' '*.js' '*.c' 2>/dev/null | grep -q .; }
[ -n "$HTML" ] && echo "<table><thead><tr><th>Renderer</th><th>Status</th><th>What it is</th><th>Tried on</th></tr></thead><tbody>" || echo "renderers at $REF = $AT ($DAY)"
# NAME | GRAPHICS CARD | STATUS IF NOT FOUND | WHAT | TRIED ON | DOC | FILE=WORDS; FILE=WORDS ...
row(){
  s=main; o=$IFS; IFS=';'
  for e in $7; do f=${e%%=*}; w=${e#*=}; has "$f" "$w" || s=$3; done; IFS=$o; [ -n "$7" ] || s=$3
  case $s in main) t="on main" ;; *) t=$s ;; esac
  if [ -n "$HTML" ]; then
    [ "$s" = main ] && [ -n "$6" ] && d=" <a href=\"$BLOB/$6\">How</a>" || d=
    echo "<tr class=\"$s\"><th scope=\"row\">$1<small>$2</small></th><td data-l=\"Status\"><b class=\"s\">$t</b></td><td data-l=\"What it is\">$4$d</td><td data-l=\"Tried on\">$5</td></tr>"
  else printf '%-42s %-9s %s\n' "$1" "$t" "$2"; fi
}
row "Software" "no graphics card" none "Draws on the processor, in whole numbers: the same input gives the same picture. In a window (Windows, Linux), streamed from a server, or as one web page." "Linux, Windows, browsers" starter/README.md "engine/20_soft.src=func;starter/web.src=export func;starter/app.src=func;engine/winapp/win_shim.h=StretchDIBits;engine/winapp/x11_shim.h=Display"
row "Software, whole planets" "no graphics card" none "A planet of 6,371 km as soft round points (splats), from orbit down to the grass." "Linux, Windows; on a phone as a stream" games/planet/README.md "engine/splat/20_draw.src=func;games/planet/serve.src=planet_serve_cmd"
row "Software, whole planets, in a page (wasm)" "no graphics card, no WebGL" local "The same planets drawn by the processor inside a web page, on one core or several. The worlds on this site are drawn with it." "Chrome on a desktop; speed on a phone not measured" docs/PLANET-WEB.md "build-planet-web.py=wasm32-wasi;games/planet/page/web.src=export func web_light"
row "Software, figures in a page" "no graphics card, no WebGL" none "Skinned, textured figures drawn by the processor inside a web page. A first try, for where there is no WebGL." "Chrome on a desktop; speed on a phone not measured" docs/CPU-MESH.md "examples/cpumesh/web.js=getContext\(.2d;tests/cpumesh.sh=."
row "OpenGL 4.5" "graphics card, optional" none "The planet's points drawn by the card, switched with one key. The processor stays the default." "Linux, Windows" games/planet/README.md "engine/splatgl/splat_gl.h=#version 450;games/planet/gpu.src=func"
row "Vulkan, meshes" "graphics card, optional" none "A small layer for games: meshes, shadows, sky, particles, bloom. First version." "Linux, Windows; Radeon RX 6600, Intel Iris Xe, a software driver" docs/RASTER.md "engine/vk/gp.h.in=vkCreateGraphicsPipelines;build-raster.sh=."
row "Vulkan, ray traced" "graphics card, optional" none "Stills and lit scenes from a short text file, traced in compute shaders." "Linux, Windows; Radeon RX 6600, a software driver" docs/SCENE.md "engine/vk/still.h=vkCreateComputePipelines;build-scene.sh=.;build-still.sh=."
row "WebGL2" "graphics card, in a page" local "The mesh layer in a browser, from the same shaders. The walks on this site are drawn with it." "Chrome, without a graphics card" docs/WORLDS.md "engine/web/gl.js=webgl2;build-patch-web.py=gl\.js"
row "WebGPU" "graphics card, in a page" spike "One example scene, with a way down to older cards. Somebody is trying it out; not decided." "one scene" "" "engine/web/gpu.js=navigator\.gpu"
row "raylib and r3d" "graphics card" local "An example that draws with these two libraries from an engine program. Not a part of the engine." "one example" "" "examples/r3dview/main.src=."
row "DirectX" "graphics card" none "Nothing exists. On Windows the engine draws with the processor, OpenGL or Vulkan." "-" "" "engine/dx/dx.h=ID3D1[12]"
[ -n "$HTML" ] && echo "</tbody></table><p class=\"by\">Looked up by <code>tools/renderer-status.sh</code> in the public repo at $AT ($DAY).</p>"
if any 'ID3D1[12]|dxgi'; then echo "note: DirectX words found at $AT: this list wants a look" >&2; fi
exit 0
