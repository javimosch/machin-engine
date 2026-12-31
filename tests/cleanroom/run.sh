#!/bin/bash
# run.sh LEVEL: a fresh container, the common brief plus levels/LEVEL.md, Devin with SWE-2.1; results in runs/LEVEL-TIME/out
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); level=${1:?usage: run.sh LEVEL}
run=$here/runs/$level-$(date +%m%d-%H%M); home=$run/home; out=$run/out
devin=$(dirname "$(dirname "$(readlink -f "$(command -v devin)")")")
mkdir -p "$home/.local/share/devin" "$home/.config/colab-cli" "$out"
chmod 700 "$run" "$home"
# only the two sign-ins go in, as copies, and they are removed when the run ends
cleanup() {
  # stop any Colab machine the run left behind, keep the agent's history, drop its files and the sign-ins
  for s in $(jq -r 'keys[]?' "$home/.config/colab-cli/sessions.json" 2>/dev/null); do timeout 60 colab stop -s "$s" >/dev/null 2>&1 || true; done
  cp "$home"/.local/share/devin/cli/sessions.db* "$out/" 2>/dev/null || true
  rm -rf "$home"
}
trap cleanup EXIT
cp ~/.local/share/devin/credentials.toml "$home/.local/share/devin/"
cp ~/.config/colab-cli/token.json "$home/.config/colab-cli/"
cat "$here/levels/brief-common.md" "$here/levels/$level.md" > "$out/BRIEF.md"
start=$(date +%s)
docker run --rm --name "me-cleanroom-$level" --cpus 2 --memory 6g --pids-limit 2000 \
  -v "$home:/home/dev" -v "$out:/out" -v "$devin:/opt/devin:ro" -w /home/dev me-cleanroom \
  timeout "${LIMIT:-3600}" /opt/devin/bin/devin --model swe-2-1 --permission-mode dangerous --respect-workspace-trust false \
  --export /out/session.json --prompt-file /out/BRIEF.md -p > "$out/devin.log" 2>&1 && code=0 || code=$?
echo "exit=$code seconds=$(( $(date +%s) - start )) run=$run" | tee "$out/RUN.txt"
