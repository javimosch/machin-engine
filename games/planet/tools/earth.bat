@echo off
rem Windows twin of earth.sh (run it in the folder that holds planet.exe): curl.exe fetches the tiles and the Blue Marble, planet.exe bakes data\earth.
rem Nothing big travels over remotecmd: the PC downloads straight from AWS and NASA. Output: data\earth\{height.i16,color.rgb,meta.txt}
cd /d "%~dp0"
planet.exe earth-urls --out data\earth-urls.cfg --z 5 --dir data/earth-src
curl.exe --create-dirs --parallel --parallel-max 24 --retry 3 --fail -s -K data\earth-urls.cfg
planet.exe bake-earth --src data/earth-src --out data/earth
echo EARTH_DONE
