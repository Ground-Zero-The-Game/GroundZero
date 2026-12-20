#!/bin/bash
# Download one file from the shared Google Drive "Assets" folder (public link, no login needed).
# Usage: tools/drive_fetch.sh <file id from docs/drive-assets.md> <output path>
# Licensed art: save under synty/ (private, git-ignored by path rules) or a scratch dir. NEVER commit or publish the zips.
set -e
[ $# -eq 2 ] || { echo "usage: $0 <drive file id> <out file>"; exit 1; }
curl -sS -L --fail -m 600 -o "$2" "https://drive.usercontent.google.com/download?id=$1&export=download&confirm=t"
file "$2" | head -1
