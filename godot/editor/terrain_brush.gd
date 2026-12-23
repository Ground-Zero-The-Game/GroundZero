extends RefCounted
# Terrain brush maths (no nodes, no renderer): the heights of one 128 m cell as a flat array of (N+1) x (N+1) floats at `res` metres,
# row-major (z rows, x columns). A terrain map object is {kind "terrain", extra {size 128.0, res 1.0, heights [...], water}} (see docs/map-editor.md).
# Every function edits the array in place and returns the dirty Rect2i (in grid cells), so only those rows need a mesh rebuild.
const MODES := ["raise", "lower", "flatten", "smooth", "paint"]      # paint = texture layers (below); Shift erases the layer

static func grid_n(size: float, res: float) -> int: return roundi(size / res) + 1
# A cell's heights; a cell saved without them (World's compact flat cell) is flat.
static func heights_of(ex: Dictionary) -> PackedFloat32Array:
	if ex.has("heights"): return from_array(ex["heights"] as Array)
	return flat(float(ex.get("size", 128.0)), float(ex.get("res", 1.0)))

static func flat(size: float = 128.0, res: float = 1.0, h: float = 0.0) -> PackedFloat32Array:
	var n := grid_n(size, res); var a := PackedFloat32Array(); a.resize(n * n); a.fill(h); return a

static func falloff(d: float, r: float) -> float:       # 1 in the middle, 0 at the rim, smooth
	if d >= r: return 0.0
	var t := 1.0 - d / r; return t * t * (3.0 - 2.0 * t)

# Applies one dab centred on local metres (lx, lz) inside the cell (0..size). strength: metres per dab at the centre (raise/lower) or 0..1 blend (flatten/smooth).
static func dab(heights: PackedFloat32Array, size: float, res: float, mode: String, lx: float, lz: float, radius: float, strength: float, target: float = 0.0) -> Rect2i:
	var n := grid_n(size, res)
	var x0 := maxi(0, floori((lx - radius) / res)); var x1 := mini(n - 1, ceili((lx + radius) / res))
	var z0 := maxi(0, floori((lz - radius) / res)); var z1 := mini(n - 1, ceili((lz + radius) / res))
	if x1 < x0 or z1 < z0: return Rect2i()
	var src := heights.duplicate() if mode == "smooth" else heights        # smooth reads the old values
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var w := falloff(Vector2(x * res - lx, z * res - lz).length(), radius)
			if w <= 0.0: continue
			var i := z * n + x
			match mode:
				"raise": heights[i] += strength * w
				"lower": heights[i] -= strength * w
				"flatten": heights[i] = lerpf(heights[i], target, clampf(strength * w, 0.0, 1.0))
				"smooth":
					var sum := 0.0; var cnt := 0
					for dz: int in [-1, 0, 1]:
						for dx: int in [-1, 0, 1]:
							var xx := x + dx; var zz := z + dz
							if xx < 0 or zz < 0 or xx >= n or zz >= n: continue
							sum += src[zz * n + xx]; cnt += 1
					heights[i] = lerpf(src[i], sum / cnt, clampf(strength * w, 0.0, 1.0))
	return Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1)

static func height_at(heights: PackedFloat32Array, size: float, res: float, lx: float, lz: float) -> float:
	var n := grid_n(size, res)
	var fx := clampf(lx / res, 0.0, n - 1.0); var fz := clampf(lz / res, 0.0, n - 1.0)
	var x := mini(int(fx), n - 2); var z := mini(int(fz), n - 2); var tx := fx - x; var tz := fz - z
	var a := lerpf(heights[z * n + x], heights[z * n + x + 1], tx); var b := lerpf(heights[(z + 1) * n + x], heights[(z + 1) * n + x + 1], tx)
	return lerpf(a, b, tz)

# JSON-friendly copy (2 decimals) and back.
static func to_array(heights: PackedFloat32Array) -> Array:
	var out: Array = []; out.resize(heights.size())
	for i in heights.size(): out[i] = snappedf(heights[i], 0.01)
	return out
static func from_array(a: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(a.size())
	for i in a.size(): out[i] = float(a[i])
	return out

# ---------- texture layers (paint): a splat map per cell ----------
# `extra.splat_b64` = base64 of SPLAT x SPLAT texels x LAYERS bytes (row-major z then x, one byte per layer, the weights of a texel sum to 255; 2 m per
# texel on a 128 m cell). The layer colours are the Synty atlas colours of the pack's own ground pieces (average of the UVs of SM_Generic_Ground_01,
# SM_Env_Dirt_Flat_01, SM_Env_Beach_01, SM_Env_Rock_01 in PolygonApocalypse_01_A): nothing invented. Snow and mud come with the Alpine / Woodland packs
# (docs/missing-assets.md).
const SPLAT := 64
const LAYERS := ["grass", "dirt", "sand", "rock"]
const LAYER_COLORS := {"grass": Color("656f45"), "dirt": Color("686050"), "sand": Color("ad9a84"), "rock": Color("5a5d5a")}

static func layer_index(name: String) -> int: return maxi(LAYERS.find(name), 0)

static func splat_flat(layer: String = "grass") -> PackedByteArray:
	var n := LAYERS.size(); var a := PackedByteArray(); a.resize(SPLAT * SPLAT * n)
	var li := layer_index(layer)
	for t in SPLAT * SPLAT: a[t * n + li] = 255
	return a

# One dab of paint at local metres (lx, lz) on a cell of `size` metres. strength 0..1 is the share of the texel moved to `layer` at the centre.
# erase = take the layer away again (the weight goes back to the other layers in proportion; if none is left, to grass).
static func paint(splat: PackedByteArray, size: float, layer: String, lx: float, lz: float, radius: float, strength: float, erase: bool = false) -> Rect2i:
	var n := LAYERS.size(); var li := layer_index(layer); var tex := size / SPLAT
	var x0 := maxi(0, floori((lx - radius) / tex)); var x1 := mini(SPLAT - 1, ceili((lx + radius) / tex))
	var z0 := maxi(0, floori((lz - radius) / tex)); var z1 := mini(SPLAT - 1, ceili((lz + radius) / tex))
	if x1 < x0 or z1 < z0: return Rect2i()
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var w := falloff(Vector2((x + 0.5) * tex - lx, (z + 0.5) * tex - lz).length(), radius) * strength
			if w <= 0.0: continue
			var base := (z * SPLAT + x) * n
			var f: Array = []
			for k in n: f.append(float(splat[base + k]) / 255.0)
			if erase:
				var take := float(f[li]) * clampf(w, 0.0, 1.0); f[li] = float(f[li]) - take
				var rest := 0.0
				for k in n: if k != li: rest += float(f[k])
				if rest > 0.0001: for k in n: if k != li: f[k] = float(f[k]) + take * float(f[k]) / rest
				else: f[0 if li != 0 else 1] = take
			else:
				var gain := (1.0 - float(f[li])) * clampf(w, 0.0, 1.0)
				var others := 1.0 - float(f[li])
				f[li] = float(f[li]) + gain
				if others > 0.0001: for k in n: if k != li: f[k] = float(f[k]) * (others - gain) / others
			var sum := 0.0
			for k in n: sum += float(f[k])
			var ints: Array = []; var tot := 0
			for k in n: var v := roundi(float(f[k]) / sum * 255.0); ints.append(v); tot += v
			ints[li if not erase else int(ints.find(ints.max()))] += 255 - tot                # the bytes of a texel always sum to exactly 255
			for k in n: splat[base + k] = clampi(int(ints[k]), 0, 255)
	return Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1)

static func weights_at(splat: PackedByteArray, size: float, lx: float, lz: float) -> Array:
	var n := LAYERS.size(); var tex := size / SPLAT
	var x := clampi(int(lx / tex), 0, SPLAT - 1); var z := clampi(int(lz / tex), 0, SPLAT - 1); var out: Array = []
	for k in n: out.append(float(splat[(z * SPLAT + x) * n + k]) / 255.0)
	return out

static func dominant(splat: PackedByteArray) -> String:      # the layer with the most total weight (the cell's "surface")
	var n := LAYERS.size(); var tot: Array = []; tot.resize(n); tot.fill(0)
	for t in SPLAT * SPLAT: for k in n: tot[k] = int(tot[k]) + splat[t * n + k]
	return LAYERS[int(tot.find(tot.max()))] as String

static func splat_to_b64(splat: PackedByteArray) -> String: return Marshalls.raw_to_base64(splat)
static func splat_from_b64(s: String, fallback: String = "grass") -> PackedByteArray:
	var a := Marshalls.base64_to_raw(s) if s != "" else PackedByteArray()
	return a if a.size() == SPLAT * SPLAT * LAYERS.size() else splat_flat(fallback)

static func vertex_color(splat: PackedByteArray, size: float, lx: float, lz: float) -> Color:      # blended layer colour (the editor's preview mesh)
	var w := weights_at(splat, size, lx, lz); var c := Color(0, 0, 0, 1)
	for k in LAYERS.size(): c += (LAYER_COLORS[LAYERS[k]] as Color) * float(w[k])
	c.a = 1.0; return c
