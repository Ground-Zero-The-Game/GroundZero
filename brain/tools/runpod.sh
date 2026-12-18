#!/bin/bash
# Paste-able overnight run for a CPU pod (RunPod). Needs: the repo folder uploaded or cloned, then:  bash brain/tools/runpod.sh 8
# The argument is hours to run (default 8). Results: brain/out/tune/ (progress.md, best.json, history.jsonl) and brain/out/tune.tar.gz
set -e
HOURS=${1:-8}
command -v node >/dev/null || { apt-get update -y && apt-get install -y nodejs npm; }
cd "$(dirname "$0")/../.."
nohup node brain/tuner.js --hours "$HOURS" --pop 24 --seeds 4 --days 3 --people 40 --resume > brain/out/tuner.log 2>&1 &
echo "Started. Watch it with:  tail -f brain/out/tuner.log   (or: cat brain/out/tune/progress.md)"
echo "When it ends:  tar czf brain/out/tune.tar.gz brain/out/tune  and download that file."
