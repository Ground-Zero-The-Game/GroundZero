extends RefCounted
# Terrain brush maths (no nodes, no renderer): the heights of one 128 m cell as a flat array of (N+1) x (N+1) floats at `res` metres,
# row-major (z rows, x columns). A terrain map object is {kind "terrain", extra {size 128.0, res 1.0, heights [...], water}} (see docs/map-editor.md).
# Every function edits the array in place and returns the dirty Rect2i (in grid cells), so only those rows need a mesh rebuild.
const MODES := ["raise", "lower", "flatten", "smooth"]

static func grid_n(size: float, res: float) -> int: return roundi(size / res) + 1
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
