#!/bin/sh
# restart the machin-engine viewer (server + chrome app window) on :0
pkill -x eng-read
pkill -f 'user-data-dir=/tmp/mg-chrome'
sleep 1
export PATH=$HOME/.local/bin:$PATH
cd ~/ai/mg-share/me/machin-engine && ./build.sh >/dev/null 2>&1
setsid nohup ./eng-read serve alley/alley.dec alley/out --port 8791 > /tmp/mg-serve.log 2>&1 < /dev/null &
sleep 2
curl -s -o /dev/null -w "server %{http_code}\n" "http://127.0.0.1:8791/step?bits=0&n=1"
export DISPLAY=:0 XAUTHORITY=/run/user/1000/gdm/Xauthority
setsid nohup google-chrome --user-data-dir=/tmp/mg-chrome --no-first-run --app=http://127.0.0.1:8791/ --window-size=1408,800 > /tmp/mg-chrome.log 2>&1 < /dev/null &
sleep 7
xwininfo -root -tree 2>/dev/null | grep -i "machin engine" | head -2
