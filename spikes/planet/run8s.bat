@echo off
cd /d C:\ai\mg-planet
if not exist out-splat mkdir out-splat
del /q out-splat\*.png out-splat\log_*.txt 2>nul
start "" /b cmd /c "planet.exe splat-flight --out out-splat --frames 240 --from 0 --to 29 > out-splat\log_0.txt 2>&1"
start "" /b cmd /c "planet.exe splat-flight --out out-splat --frames 240 --from 30 --to 59 > out-splat\log_1.txt 2>&1"
start "" /b cmd /c "planet.exe splat-flight --out out-splat --frames 240 --from 60 --to 89 > out-splat\log_2.txt 2>&1"
start "" /b cmd /c "planet.exe splat-flight --out out-splat --frames 240 --from 90 --to 119 > out-splat\log_3.txt 2>&1"
start "" /b cmd /c "planet.exe splat-flight --out out-splat --frames 240 --from 120 --to 149 > out-splat\log_4.txt 2>&1"
start "" /b cmd /c "planet.exe splat-flight --out out-splat --frames 240 --from 150 --to 179 > out-splat\log_5.txt 2>&1"
start "" /b cmd /c "planet.exe splat-flight --out out-splat --frames 240 --from 180 --to 209 > out-splat\log_6.txt 2>&1"
start "" /b cmd /c "planet.exe splat-flight --out out-splat --frames 240 --from 210 --to 239 > out-splat\log_7.txt 2>&1"
