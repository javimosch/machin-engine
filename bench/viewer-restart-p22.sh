#!/bin/sh
# restart the machin-engine viewer on p22: 6 renderer processes (ports 8791-8796) + one chrome app window on :0
pkill -x eng-read
pkill -f 'user-data-dir=/tmp/mg-chrome'
sleep 1
export PATH=$HOME/.local/bin:$PATH
cd ~/ai/mg-share/me/machin-engine && ./build.sh >/dev/null 2>&1
for p in 8791 8792 8793 8794 8795 8796; do
  setsid nohup ./eng-read serve alley/alley.dec alley/out --port $p --peers 8791,8792,8793,8794,8795,8796 > /tmp/mg-serve-$p.log 2>&1 < /dev/null &
done
sleep 3
curl -s -o /dev/null -w "server %{http_code}\n" "http://127.0.0.1:8791/"
export DISPLAY=:0 XAUTHORITY=/run/user/1000/gdm/Xauthority
setsid nohup google-chrome --user-data-dir=/tmp/mg-chrome --no-first-run --app=http://127.0.0.1:8791/ --window-size=1408,800 > /tmp/mg-chrome.log 2>&1 < /dev/null &
sleep 7
xwininfo -root -tree 2>/dev/null | grep -i "machin engine" | head -2
