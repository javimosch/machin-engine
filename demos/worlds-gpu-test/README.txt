Whole planets, made by your processor and drawn by your graphics card (WebGPU, compatibility mode). An experiment.
Static files: put the folder on any https host, or
  python3 -m http.server 8000 --bind 127.0.0.1 --directory .
and open http://127.0.0.1:8000/ . The corner shows what a picture costs; COPY NUMBERS copies it in one line.
Buttons DETAIL, POINTS, DRAWN BY, BENCH (?bench=1): the same view in twelve ways, one table to copy, about a minute. In the address: ?lod=0|1|2 ?scale=auto|0.5|0.75|1 ?cap=300000 ?cull=0..3 ?corners=0|1|2 ?hide=0 ?flat=1 ?pull=0 ?demo=mesh
Machin Engine, MIT licence.
