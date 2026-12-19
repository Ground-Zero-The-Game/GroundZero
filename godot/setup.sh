#!/bin/bash
# One-time setup in a fresh checkout or cloud session: Godot 4.6.2, the Synty link, first import.
set -e
cd "$(dirname "$0")"
[ -e Assets ] || ln -s ../synty/apocalypse-godot/Assets Assets
[ -e CityZombies ] || ln -s ../synty/city-zombies-fbx CityZombies
[ -e BossZombies ] || ln -s ../synty/boss-zombies-fbx BossZombies
G=${GODOT:-$HOME/godot462/Godot_v4.6.2-stable_linux.x86_64}
if [ ! -x "$G" ]; then
  mkdir -p "$HOME/godot462"
  curl -sL -o "$HOME/godot462/g.zip" https://github.com/godotengine/godot/releases/download/4.6.2-stable/Godot_v4.6.2-stable_linux.x86_64.zip
  unzip -qo "$HOME/godot462/g.zip" -d "$HOME/godot462"
fi
"$G" --headless --import --path . >/dev/null 2>&1 || true
echo "Godot ready: $G"
