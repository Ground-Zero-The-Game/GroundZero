#!/usr/bin/env python3
"""Builds godot/ui/globe_data.json (base64 RGBA PNG, 1024x512 equirectangular) for the home-menu globe (ui/globe.gd).
All inputs are Natural Earth vector data (public domain), fetched from GitHub raw:
  land (110m), geography_regions_polys (50m: ranges/plateaus/deserts), glaciated_areas (110m), bathymetry (10m, 6 depth levels), populated_places (110m).
Channels: R = land height 0..1 (blurred ranges/plateaus on top of distance-from-coast), G = ocean depth 0..1 (0 = shelf, 1 = trench),
          B = biome (0 none, 120 desert, 255 ice), A = city lights (dots sized by population).
Usage: python3 tools/make_globe_data.py <folder with the downloaded geojson files>   (see FILES below)"""
import json, sys, base64, io, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
W, H = 1024, 512
src = sys.argv[1] if len(sys.argv) > 1 else "."
def load(n): return json.load(open(os.path.join(src, n + ".json")))
def pt(c): return ((c[0] + 180) / 360 * W, (90 - c[1]) / 180 * H)
def polys(feat):
    g = feat["geometry"]
    return g["coordinates"] if g["type"] == "MultiPolygon" else [g["coordinates"]]
def draw(img, fc, value, hole_value=None, pred=None):
    dr = ImageDraw.Draw(img)
    for f in fc["features"]:
        if pred and not pred(f["properties"]): continue
        for p in polys(f):
            dr.polygon([pt(c) for c in p[0]], fill=value)
            if hole_value is not None:
                for h in p[1:]: dr.polygon([pt(c) for c in h], fill=hole_value)
def blur(a, r): return np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), dtype=np.float32) / 255.0
land_i = Image.new("L", (W, H), 0); draw(land_i, load("ne_110m_land"), 255)
land = np.asarray(land_i, dtype=np.float32) / 255.0
# ---- land height: inland distance proxy + real ranges / plateaus from Natural Earth regions
inland = np.clip(blur(land, 14) * 1.6 - 0.35, 0, 1) * land
reg = load("ne_50m_geography_regions_polys")
def cls(img, names, v):
    draw(img, reg, v, pred=lambda p: p["FEATURECLA"] in names)
rng = Image.new("L", (W, H), 0); cls(rng, ("Range/mtn",), 255)
plat = Image.new("L", (W, H), 0); cls(plat, ("Plateau",), 255)
low = Image.new("L", (W, H), 0); cls(low, ("Plain", "Lowland", "Basin", "Delta", "Valley", "Wetlands"), 255)
des = Image.new("L", (W, H), 0); cls(des, ("Desert",), 255)
rng_a = blur(np.asarray(rng, dtype=np.float32) / 255, 3.0); plat_a = blur(np.asarray(plat, dtype=np.float32) / 255, 3.0)
low_a = blur(np.asarray(low, dtype=np.float32) / 255, 3.0)
rough = np.asarray(Image.effect_noise((W, H), 90), dtype=np.float32) / 255.0                      # a little grain so mountains are not smooth blobs
rough = np.asarray(Image.fromarray((rough * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2)), dtype=np.float32) / 255.0
h = 0.10 + 0.22 * inland + 0.30 * plat_a + 0.46 * rng_a * (0.75 + 0.5 * (rough - 0.5) * 2) - 0.10 * low_a
h = np.clip(h, 0, 1) * land
h = np.maximum(h, land * 0.06)
# ---- ocean depth from Natural Earth bathymetry (deeper-than-X polygons, drawn shallow to deep)
dep = Image.new("L", (W, H), 0)
levels = [("ne_10m_bathymetry_K_200", 28), ("ne_10m_bathymetry_J_1000", 80), ("ne_10m_bathymetry_I_2000", 125), ("ne_10m_bathymetry_G_4000", 185), ("ne_10m_bathymetry_E_6000", 240)]
prev = 0
for n, v in levels:
    draw(dep, load(n), v, hole_value=prev); prev = v
depth = np.asarray(dep, dtype=np.float32) / 255.0
depth = blur(depth, 1.5) * (1 - land)
# ---- biome: desert 120, ice 255
bio = np.zeros((H, W), dtype=np.float32)
bio[(np.asarray(des) > 0) & (land > 0.5)] = 120
gl = Image.new("L", (W, H), 0); draw(gl, load("ne_110m_glaciated_areas"), 255)
ice = (np.asarray(gl) > 0) & (land > 0.5)
lat = 90 - (np.arange(H)[:, None] + 0.5) / H * 180
ice |= (np.abs(lat) > 74) & (land > 0.5)
bio[ice] = 255
# ---- cities
city = Image.new("L", (W, H), 0); cd = ImageDraw.Draw(city)
for f in load("ne_110m_populated_places_simple")["features"]:
    x, y = pt(f["geometry"]["coordinates"]); pop = float(f["properties"].get("pop_max") or 0)
    r = 0.7 + min(2.0, pop / 8e6); cd.ellipse([x - r, y - r, x + r, y + r], fill=255)
city_a = blur(np.asarray(city, dtype=np.float32) / 255, 0.9); city_a = np.clip(city_a * 2.0, 0, 1) * (land > 0.5)
rgba = np.dstack([h, depth, bio / 255.0, city_a]); img = Image.fromarray((rgba * 255).astype(np.uint8), "RGBA")
buf = io.BytesIO(); img.save(buf, "PNG", optimize=True)
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "globe_data.json")
json.dump({"_doc": "1024x512 RGBA: R land height, G ocean depth, B biome (120 desert, 255 ice), A city lights. Natural Earth (public domain), made by tools/make_globe_data.py. PNG as base64 so it ships in patches.", "png": base64.b64encode(buf.getvalue()).decode()}, open(out, "w"))
print("wrote", out, len(buf.getvalue()) // 1024, "KB png; land %.2f" % land.mean())
img.convert("RGB").save(os.path.join(src, "preview_rgb.png"))

# ---- territories: the regions of ui/regions.json painted onto a 2048x1024 RGBA map, shipped as ui/globe_territory.json
#   R = region index + 1 (dilated a few pixels so it also covers the outline band), G = blurred "inside any territory" mask (the shader draws smooth fills and outlines from it)
TW, TH = 2048, 1024
def tpt(c): return ((c[0] + 180) / 360 * TW, (90 - c[1]) / 180 * TH)
regions = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "regions.json")))["regions"]
terr = Image.new("L", (TW, TH), 0); td = ImageDraw.Draw(terr)
import math
for i, r in enumerate(regions):                           # a small organic blob around the region pin (radius in degrees), edge wobbled per region
    lat0, lon0 = r["pin"]; rad = float(r.get("territory", {}).get("radius", 5.0)); ph = [i * 1.7 + 0.3, i * 2.9 + 1.1, i * 0.7 + 2.0]
    pts = []
    for k in range(96):
        th = k / 96 * math.tau
        rr = rad * (1 + 0.20 * math.sin(2 * th + ph[0]) + 0.12 * math.sin(3 * th + ph[1]) + 0.07 * math.sin(5 * th + ph[2]))
        pts.append(tpt((lon0 + rr * math.cos(th) / max(0.35, math.cos(math.radians(lat0))), lat0 + rr * math.sin(th))))
    td.polygon(pts, fill=i + 1)
mask = terr.point(lambda v: 255 if v > 0 else 0).filter(ImageFilter.GaussianBlur(3.0))
ids = terr.filter(ImageFilter.MaxFilter(9))
rgba = Image.merge("RGBA", (ids, mask, Image.new("L", (TW, TH), 0), Image.new("L", (TW, TH), 255)))
buf2 = io.BytesIO(); rgba.save(buf2, "PNG", optimize=True)
out2 = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "globe_territory.json")
json.dump({"_doc": "2048x1024 RGBA: R = region index + 1 in ui/regions.json order (0 none), G = blurred inside mask. Made by tools/make_globe_data.py (blobs around the region pins).", "png": base64.b64encode(buf2.getvalue()).decode()}, open(out2, "w"))
print("wrote", out2, len(buf2.getvalue()) // 1024, "KB")
