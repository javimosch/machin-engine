#!/bin/sh
# restart the flight viewer on p22: 4 renderers (ports 8821-8824) + one chrome app window on :0
pkill -x eng-read
pkill -f 'user-data-dir=/tmp/mg-chrome'
sleep 1
export PATH=$HOME/.local/bin:$PATH
cd ~/ai/mg-share/me/machin-engine && ./build.sh >/dev/null 2>&1
for p in 8821 8822 8823 8824; do
  setsid nohup ./eng-read fly-serve x y --port $p --peers 8821,8822,8823,8824 > /tmp/mg-fly-$p.log 2>&1 < /dev/null &
done
sleep 3
curl -s -o /dev/null -w "server %{http_code}\n" "http://127.0.0.1:8821/"
export DISPLAY=:0 XAUTHORITY=/run/user/1000/gdm/Xauthority
setsid nohup google-chrome --user-data-dir=/tmp/mg-chrome --no-first-run --app=http://127.0.0.1:8821/ --window-size=1408,800 > /tmp/mg-chrome.log 2>&1 < /dev/null &
sleep 7
xwininfo -root -tree 2>/dev/null | grep -i "machin engine" | head -2
