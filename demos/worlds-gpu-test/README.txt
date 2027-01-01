Whole planets, made by your processor and drawn by your graphics card (WebGPU, compatibility mode). An experiment.
Static files: put the folder on any https host, or
  python3 -m http.server 8000 --bind 127.0.0.1 --directory .
and open http://127.0.0.1:8000/ . The corner shows pictures a second, splats, and the time the card takes.
DRAWN BY switches between card and processor. ?scale=1 draws fewer points, ?size=176 fewer splats.
Machin Engine, MIT licence.
