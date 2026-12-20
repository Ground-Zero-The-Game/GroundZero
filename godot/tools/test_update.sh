#!/bin/bash
# End-to-end test of the in-game updater against a LOCAL web server (no Cloudflare needed):
#   builds patch 0.3.2, serves it with latest.json, runs the game as v0.3.1 with GZ_UPDATE_URL pointing at it, and checks
#   that it finds the update, downloads, verifies the hash, stages user://patch.pck and would relaunch.
# Usage (from godot/): tools/test_update.sh     Needs the Godot binary in $GODOT or ~/godot462.
set -e
cd "$(dirname "$0")/.."
G=${GODOT:-$HOME/godot462/Godot_v4.6.2-stable_linux.x86_64}
T=$(mktemp -d); HOME_DIR=$T/home; mkdir -p $T/www $HOME_DIR
echo "0.3.2" > version.txt
"$G" --headless --export-pack "Patch" $T/www/patch-0.3.2.pck >/dev/null 2>&1
SHA=$(sha256sum $T/www/patch-0.3.2.pck | cut -d' ' -f1)
printf '{"version":"0.3.2","file":"patch-0.3.2.pck","sha256":"%s"}\n' "$SHA" > $T/www/latest.json
echo "0.3.1" > version.txt        # the running game claims to be older
(cd $T/www && python3 -m http.server 8765 >/dev/null 2>&1 & echo $! > $T/pid)
sleep 1
cat > $T/run.gd <<'GD'
extends SceneTree
func _init() -> void:
	var m: Node = load("res://main.tscn").instantiate(); root.add_child(m)
	var t := 0.0
	while m.get("player") == null and t < 60.0: await create_timer(0.5).timeout; t += 0.5
	var u: Node = m.get("updater"); u.call("check"); await create_timer(2.0).timeout
	print("T available: ", (u.get("available") as Dictionary).get("version", "none"))
	u.call("install")
	await create_timer(6.0).timeout
	print("T staged: ", FileAccess.file_exists("user://patch.pck"), " meta ", FileAccess.get_file_as_string("user://patch.json"))
	quit()
GD
XDG_DATA_HOME=$HOME_DIR GZ_NOCITY=1 GZ_NOMENU=1 GZ_UPDATE_URL=http://127.0.0.1:8765 GZ_UPDATE_NO_RELAUNCH=1 timeout 120 "$G" --headless --path . -s $T/run.gd 2>&1 | grep -E "^T |GZ update" || true
kill $(cat $T/pid) 2>/dev/null || true
rm -f version.txt; rm -rf $T
