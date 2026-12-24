"""PALISADE Astra B03 - one modular Yard ground patch (4 x 4 tiles, tileable) with dry and wet variants, a yard-level
mask for paired wheel ruts, damp spots, boot scuffs and broad wear, proved on the 16 x 16 Yard against the current
flat tile colours and the game's own code-drawn grid.

blender -b --factory-startup -P yard_ground.py -- --lib <art/3d> --runs <dir> [--stages build,export,render,verify] [--only a,b]

Everything is generated here from fixed seeds (numpy height field, stamps and paths). No scans, photos or generated imagery.
Conventions as B01/B02: 1 Blender unit = 1 library metre, tile T = 1/0.52 m, game tile (i, j) -> Blender (i T, -j T).
"""
import bpy, bmesh, sys, os, json, math, hashlib, time, struct
import numpy as np
from mathutils import Vector, Matrix

SQ2 = math.sqrt(2.0); COS30 = math.cos(math.radians(30))
PXV = 1.0 / (32.0 * SQ2 * COS30); PXH = 1.0 / (32.0 * SQ2); WALL_H = 27.2 * PXV
T = 1.0 / 0.52
W, H = 1920, 1080
N_YARD, BAND = 16, 7
CAM_DIR = Vector((0.612372, -0.612372, 0.5))
SCR_R = Vector((1 / SQ2, 1 / SQ2, 0))
LAYER_H = 5 * PXV * T
PATCH = 4                       # tiles per patch side
RES = 1024                      # patch texels per side -> 256 per tile, 133 per metre
YRES = 1024                     # yard mask texels over 16 tiles -> 64 per tile
GRID = 0.2                      # v3_world.gd: mat_ground grid 0.2 on the yard maps

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
def arg(n, d=None): return argv[argv.index(n) + 1] if n in argv else d
LIB = os.path.abspath(arg("--lib", "."))
RUNS = os.path.abspath(arg("--runs", "."))
STAGES = arg("--stages", "build,export,render,verify").split(",")
ONLY = [s for s in arg("--only", "").split(",") if s]
P_SRC = os.path.join(LIB, "source", "astra", "yard", "yard_ground_A_v001.blend")
P_TEX = os.path.join(LIB, "textures", "astra", "ground_A")
P_VER = os.path.join(LIB, "verification", "astra", "B03")
P_STG = os.path.join(LIB, "staging", "astra", "B03")
P_TIMBER = os.path.join(LIB, "staging", "astra", "B01", "yard_timber_A.glb")
P_FOREST = os.path.join(LIB, "source", "astra", "yard", "yard_forest_A_v001.blend")
for p in (os.path.dirname(P_SRC), P_TEX, P_VER, P_STG, RUNS):
    os.makedirs(p, exist_ok=True)

def zoom_numbers(zoom):
    S = round(max(0.72, min(1.35, min(W, H * 1.15) / 560.0)) * zoom * 20.0) / 20.0
    TW2 = 40.0 * S
    return {"zoom": zoom, "S": S, "TW2": TW2, "ortho_m": W * T / (TW2 * SQ2)}

def s2l(x): return ((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92
def hexlin(h):
    h = h.lstrip("#"); return tuple(s2l(int(h[i:i + 2], 16) / 255) for i in (0, 2, 4))
def kelvin_lin(k):
    t = k / 100.0
    r = 255.0 if t <= 66 else 329.698727446 * (t - 60) ** -0.1332047592
    g = 99.4708025861 * math.log(t) - 161.1195681661 if t <= 66 else 288.1221695283 * (t - 60) ** -0.0755148492
    b = 255.0 if t >= 66 else (0.0 if t <= 19 else 138.5177312231 * math.log(t - 10) - 305.0447927307)
    c = tuple(s2l(max(0, min(255, v)) / 255) for v in (r, g, b)); m = max(c)
    return tuple(v / m for v in c)

M32 = 0xFFFFFFFF
def _i32(v):
    v &= M32; return v - 0x100000000 if v >= 0x80000000 else v
def hash2(i, j):
    h = _i32(i * 374761393 + j * 668265263)
    h = _i32(((h ^ ((h & M32) >> 13)) & M32) * 1274126177)
    return ((h ^ ((h & M32) >> 16)) & M32) / 4294967295.0

def g2b(x, y, z=0.0): return Vector((x * T, -y * T, z))

# ------------------------------------------------------------------ periodic noise
def pnoise(res, cells, seed):
    """Smooth value noise that wraps exactly at the texture edge (cells per side, integer)."""
    g = np.random.default_rng(seed).random((cells, cells))
    x = (np.arange(res) + 0.5) * cells / res
    xi = np.floor(x).astype(int); f = x - xi; f = f * f * f * (f * (f * 6 - 15) + 10)
    x0 = xi % cells; x1 = (xi + 1) % cells
    a = g[np.ix_(x0, x0)]; b = g[np.ix_(x0, x1)]; c = g[np.ix_(x1, x0)]; d = g[np.ix_(x1, x1)]
    fy = f[:, None]; fx = f[None, :]
    out = (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy
    sh = np.random.default_rng(seed + 99991).integers(0, res, 2)        # lattice lines never sit on the patch edge or the tile grid
    return np.roll(out, (int(sh[0]), int(sh[1])), (0, 1))

def fbm(res, cells, octaves, seed, gain=0.5):
    out = np.zeros((res, res)); amp = 1.0; tot = 0.0
    for o in range(octaves):
        out += amp * pnoise(res, cells * 2 ** o, seed + 17 * o); tot += amp; amp *= gain
    return out / tot

def ss(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1); return t * t * (3 - 2 * t)

def blur(a, r):
    out = a.copy()
    for _ in range(r):
        for ax in (0, 1):
            out = (np.roll(out, 1, ax) + 2 * out + np.roll(out, -1, ax)) / 4
    return out

def stamp_disc(arr, cy, cx, ry, rx, val, mode="max", ang=0.0, soft=1.0):
    """Wrapped elliptical stamp with a soft edge (texel units)."""
    R = int(math.ceil(max(rx, ry) + 2))
    ys = np.arange(-R, R + 1); xs = np.arange(-R, R + 1)
    Y, X = np.meshgrid(ys + (cy - math.floor(cy)), xs + (cx - math.floor(cx)), indexing="ij")
    ca, sa = math.cos(ang), math.sin(ang)
    u = (X * ca + Y * sa) / rx; v = (-X * sa + Y * ca) / ry
    d = np.sqrt(u * u + v * v)
    w = np.clip((1 - d) / max(soft * 0.35, 1e-3), 0, 1) if soft > 0 else (d <= 1).astype(float)
    iy = (np.floor(cy).astype(int) + ys) % arr.shape[0]; ix = (np.floor(cx).astype(int) + xs) % arr.shape[1]
    sub = arr[np.ix_(iy, ix)]
    if mode == "max":
        arr[np.ix_(iy, ix)] = np.maximum(sub, w * val)
    elif mode == "add":
        arr[np.ix_(iy, ix)] = sub + w * val
    return w, (iy, ix)

def stroke(arr_h, arr_c, col, p0, p1, width, hval, rng=None):
    n = int(max(2, np.hypot(p1[0] - p0[0], p1[1] - p0[1]) * 1.5))
    for t in np.linspace(0, 1, n):
        cy = p0[0] + (p1[0] - p0[0]) * t; cx = p0[1] + (p1[1] - p0[1]) * t
        w, idx = stamp_disc(arr_h, cy, cx, width, width, hval, "max")
        m = w[..., None] > 0.5
        arr_c[idx[0][:, None], idx[1][None, :]] = np.where(m, col, arr_c[idx[0][:, None], idx[1][None, :]])

# ------------------------------------------------------------------ the patch (4 x 4 tiles)
LOW_E0, LOW_E1 = 0.45, 0.80                     # local-relief rank: below 45 % wets most, above 80 % (raised grit) least
WET_BASE, WET_LOW = 0.22, 0.14                  # darkening at full wetness: everywhere / extra in local dips
SOIL = np.array([0.405, 0.262, 0.160])          # sRGB base, calibrated so dusk renders match V4's soil (median ~ 102,63,39)
def build_patch():
    rng = np.random.default_rng(3031)
    broad = 0.6 * pnoise(RES, 2, 301) + 0.4 * pnoise(RES, 3, 302)                   # 2 and 1.3 tile forms
    comp = fbm(RES, 6, 3, 310)                                                       # 0.7 .. 0.17 tile wear
    clod = ss(0.58, 0.80, fbm(RES, 40, 2, 320))                                      # raised dry crumbs
    grit = fbm(RES, 96, 2, 330)                                                      # < 0.05 tile, normal/rough only
    h = 0.34 * broad + 0.30 * comp + 0.16 * clod + 0.06 * grit
    col = np.empty((RES, RES, 3)); col[:] = SOIL
    low = 1 - ss(0.35, 0.62, 0.5 * broad + 0.5 * comp)
    col *= (0.90 + 0.14 * (0.6 * broad + 0.4 * comp))[..., None]                     # broad value variation
    col = col * (1 - 0.10 * low[..., None]) + np.array([0.40, 0.22, 0.15]) * 0.10 * low[..., None]   # compacted lows redder
    dry = np.array([0.50, 0.38, 0.27])
    col = col * (1 - 0.14 * clod[..., None]) + dry * 0.14 * clod[..., None]            # dry crumb tops
    col *= (0.96 + 0.08 * grit)[..., None]
    rough = 0.82 + 0.06 * clod + 0.04 * (grit - 0.5) - 0.06 * low
    extra_h = np.zeros((RES, RES))
    # aggregate shoulder: sparse small stones (3-6 cm) and a dust of grit stones
    for k in range(140):
        cy, cx = rng.uniform(0, RES, 2); r = rng.uniform(3.0, 7.0)
        w, idx = stamp_disc(extra_h, cy, cx, r * rng.uniform(0.6, 0.9), r, 0.55 + 0.25 * rng.random(), "max", rng.uniform(0, 3.14))
        sc = np.array([0.42, 0.37, 0.31]) * rng.uniform(0.8, 1.1)
        m = (w > 0.35)[..., None]
        sub = col[idx[0][:, None], idx[1][None, :]]
        col[idx[0][:, None], idx[1][None, :]] = np.where(m, sc * (0.85 + 0.2 * w[..., None]), sub)
        rough[idx[0][:, None], idx[1][None, :]] = np.where(m[..., 0], 0.72, rough[idx[0][:, None], idx[1][None, :]])
    for k in range(1800):
        cy, cx = rng.uniform(0, RES, 2); r = rng.uniform(0.8, 1.8)
        stamp_disc(extra_h, cy, cx, r, r, 0.3, "max")
    # sparse organic litter: needles and twigs from the perimeter trees
    for k in range(170):
        cy, cx = rng.uniform(0, RES, 2); a = rng.uniform(0, 6.283); L = rng.uniform(6, 15)
        c = np.array([0.20, 0.13, 0.08]) * rng.uniform(0.8, 1.3)
        stroke(extra_h, col, c, (cy, cx), (cy + math.sin(a) * L, cx + math.cos(a) * L), 0.7, 0.25)
    for k in range(18):
        cy, cx = rng.uniform(0, RES, 2); a = rng.uniform(0, 6.283); L = rng.uniform(22, 48)
        c = np.array([0.24, 0.17, 0.11]) * rng.uniform(0.85, 1.2)
        stroke(extra_h, col, c, (cy, cx), (cy + math.sin(a) * L, cx + math.cos(a) * L), 1.3, 0.45)
    hraw = h + 0.18 * extra_h
    hraw = (hraw - hraw.min()) / (hraw.max() - hraw.min())
    hp = hraw - blur(hraw, 10)                                                       # local relief only
    hn = np.empty_like(hp); hn.ravel()[np.argsort(hp, axis=None, kind="stable")] = (np.arange(hp.size) + 0.5) / hp.size
    # normals (wrapped): relief about 18 mm over the range
    px_m = (PATCH * T) / RES; relief = 0.018
    hb = blur(hraw, 1)
    dx = (np.roll(hb, -1, 1) - np.roll(hb, 1, 1)) * relief / (2 * px_m)
    dy = (np.roll(hb, -1, 0) - np.roll(hb, 1, 0)) * relief / (2 * px_m)
    nrm = np.dstack([-dx, -dy, np.ones_like(dx)]); nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    ao = np.clip(1 - np.maximum(0, blur(hraw, 6) - hraw) * 3.5, 0.62, 1)
    # basins: thin, discontinuous low pockets where water would stand
    bl = blur(hraw, 4)
    basin = ss(np.percentile(bl, 12), np.percentile(bl, 3), bl) * ss(0.45, 0.6, pnoise(RES, 5, 340))
    # wet bake (full rain): lows wet and darker/smoother, raised grit stays dry, basins hold water
    lowmask = 1 - ss(LOW_E0, LOW_E1, hn)
    pud = ss(0.25, 0.55, basin)
    colw = col * (1 - (WET_BASE + WET_LOW * lowmask))[..., None] * (1 - 0.42 * pud[..., None])
    wa = 0.6 + 0.4 * lowmask
    roughw = rough * (1 - wa) + 0.36 * wa
    roughw = roughw * (1 - pud) + 0.09 * pud
    return {"bc": np.clip(col, 0, 1), "n": nrm * 0.5 + 0.5, "orm": np.dstack([ao, np.clip(rough, 0, 1), np.zeros_like(ao)]),
            "h": np.dstack([hn, np.clip(basin, 0, 1), np.zeros_like(hn)]),
            "bc_wet": np.clip(colw, 0, 1), "orm_wet": np.dstack([ao, np.clip(roughw, 0, 1), np.zeros_like(ao)]),
            "stats": {"rough_dry": [round(float(np.percentile(rough, 5)), 3), round(float(np.percentile(rough, 95)), 3)],
                      "rough_wet_pockets": [round(float(np.percentile(roughw[lowmask > 0.8], 5)), 3), round(float(np.percentile(roughw[lowmask > 0.8], 95)), 3)],
                      "puddle_cover": round(float((pud > 0.5).mean()), 4), "wet_cover": round(float((lowmask > 0.5).mean()), 3)}}

def seam_ratio(a):
    """Mean |difference| across the wrap edge / mean |difference| between interior neighbours (1.0 = invisible seam)."""
    a = a if a.ndim == 2 else a.mean(axis=2)
    inner_x = np.abs(np.diff(a, axis=1)).mean(); inner_y = np.abs(np.diff(a, axis=0)).mean()
    edge_x = np.abs(a[:, 0] - a[:, -1]).mean(); edge_y = np.abs(a[0, :] - a[-1, :]).mean()
    return round(float(edge_x / inner_x), 3), round(float(edge_y / inner_y), 3)

# ------------------------------------------------------------------ the yard-level mask (16 x 16 tiles)
CORE = (4, 11)                                          # pal_maps.gd yard: L.core
WOOD = [(2, 7), (7, 13), (6, 6), (9, 9), (1, 13), (10, 4), (13, 14)]
KILN = (11, 11); SCRAP = (12, 7)
def build_yard_mask():
    rng = np.random.default_rng(3041)
    tpx = YRES / N_YARD
    yy, xx = np.meshgrid((np.arange(YRES) + 0.5) / tpx, (np.arange(YRES) + 0.5) / tpx, indexing="ij")   # tile coords (j, i)
    R = np.zeros((YRES, YRES)); G = np.zeros((YRES, YRES)); B = np.zeros((YRES, YRES))
    # paired ruts along the outside lane: two offset wheel paths on a rounded rectangle, varied pressure and gaps
    cx, cy = 8.0, 8.1
    th = np.arctan2(yy - cy, xx - cx)
    def lane(half, rad, gauge, wander, pr_scale, seed):
        g = np.random.default_rng(seed); ph = g.uniform(0, 6.283, 8)
        qx = np.abs(xx - cx) - (half[0] - rad); qy = np.abs(yy - cy) - (half[1] - rad)
        sd = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - rad
        wv = wander * (np.sin(3 * th + ph[0]) * 0.6 + np.sin(7 * th + ph[1]) * 0.4)
        pr = 0.62 + 0.22 * np.sin(2 * th + ph[2]) + 0.14 * np.sin(5 * th + ph[3]) + 0.08 * np.sin(13 * th + ph[4])
        gap = ss(-0.15, 0.25, np.sin(3 * th + ph[5]) + 0.75) * ss(-0.1, 0.3, np.sin(5 * th + ph[6]) + 0.85)
        pr = np.clip(pr, 0, 1) * gap * pr_scale
        out = np.zeros_like(sd); pud = np.zeros_like(sd)
        for o in (-gauge / 2, gauge / 2):
            d = sd - o - wv
            out = np.maximum(out, pr * np.exp(-(d / 0.085) ** 2))
            pud = np.maximum(pud, np.exp(-(d / 0.06) ** 2) * ss(0.70, 0.85, pr / max(pr_scale, 1e-3)))
        return out, pud
    r1, p1 = lane((6.25, 6.0), 2.7, 0.74, 0.06, 1.0, 3051)
    r2, p2 = lane((6.05, 5.85), 2.5, 0.74, 0.08, 0.45, 3052)                          # a lighter second pass
    R = np.maximum(r1, r2)
    # damp spots: in the deepest rut stretches and a few broad shallow lows (none under the stake)
    edge = pnoise(YRES, 40, 3061)
    G = np.maximum(G, p1 * ss(0.35, 0.6, edge))
    for k in range(7):
        while True:
            sy, sx = rng.uniform(2.0, 14.0), rng.uniform(2.0, 14.0)
            if math.hypot(sx - CORE[0] - 0.5, sy - CORE[1] - 0.5) > 2.0: break
        rr = rng.uniform(0.35, 0.8); a = rng.uniform(0, 3.14)
        u = ((xx - sx) * math.cos(a) + (yy - sy) * math.sin(a)) / rr; v = (-(xx - sx) * math.sin(a) + (yy - sy) * math.cos(a)) / (rr * 0.55)
        d = np.sqrt(u * u + v * v) + 0.35 * (edge - 0.5)
        G = np.maximum(G, ss(1.0, 0.55, d) * 0.85)
    # boot scuffs: soft heel/toe impressions round the stake, fading over the construction cells
    for k in range(46):
        ang = rng.uniform(0, 6.283); dist = abs(rng.normal(0, 1.1)) + 0.55
        px_, py_ = CORE[0] + 0.5 + math.cos(ang) * dist, CORE[1] + 0.5 + math.sin(ang) * dist
        if not (0.2 < px_ < 15.8 and 0.2 < py_ < 15.8): continue
        face = rng.uniform(0, 6.283); strength = (1.0 if dist < 1.3 else 0.5) * rng.uniform(0.6, 1.0)
        fx, fy = math.cos(face), math.sin(face)
        for (off, ry, rx) in ((-0.045, 0.030, 0.040), (0.055, 0.036, 0.054)):          # heel, toe (tiles)
            stamp_disc(B, (py_ + fy * off) * tpx - 0.5, (px_ + fx * off) * tpx - 0.5, ry * tpx * 1.0, rx * tpx * 1.0,
                       strength, "max", math.atan2(fy, fx), soft=1.0)
    # broad wear: 4-8 tile value drift, compacted (darker) round the stake and the pile mouths
    A = 0.5 + 0.30 * (pnoise(YRES, 3, 3071) - 0.5) + 0.20 * (pnoise(YRES, 4, 3072) - 0.5)
    A -= 0.22 * np.exp(-(((xx - CORE[0] - 0.5) ** 2 + (yy - CORE[1] - 0.5) ** 2) / 2.2 ** 2))
    for (i, j) in WOOD + [KILN, SCRAP]:
        A -= 0.08 * np.exp(-(((xx - i - 0.5) ** 2 + (yy - j - 0.5) ** 2) / 0.9 ** 2))
    return {"R": np.clip(R, 0, 1), "G": np.clip(G, 0, 1), "B": np.clip(B, 0, 1), "A": np.clip(A, 0, 1)}

def save_png(name, arr, colorspace, alpha=False):
    res_y, res_x = arr.shape[:2]
    img = bpy.data.images.get(name) or bpy.data.images.new(name, res_x, res_y, alpha=alpha)
    rgba = arr if arr.shape[2] == 4 else np.dstack([arr, np.ones((res_y, res_x))])
    img.pixels.foreach_set(rgba.astype(np.float32).ravel())
    img.filepath_raw = os.path.join(P_TEX, name + ".png"); img.file_format = "PNG"
    img.save(); img.colorspace_settings.name = colorspace; img.alpha_mode = "STRAIGHT" if alpha else "NONE"; img.reload()
    return img

def build_textures():
    p = build_patch(); y = build_yard_mask()
    imgs = {
        "BC": save_png("T_Soil_A_1K_BC", p["bc"], "sRGB"),
        "N": save_png("T_Soil_A_1K_N", p["n"], "Non-Color"),
        "ORM": save_png("T_Soil_A_1K_ORM", p["orm"], "Non-Color"),
        "H": save_png("T_Soil_A_1K_H", p["h"], "Non-Color"),
        "BCW": save_png("T_Soil_A_Wet_1K_BC", p["bc_wet"], "sRGB"),
        "ORMW": save_png("T_Soil_A_Wet_1K_ORM", p["orm_wet"], "Non-Color"),
        "Y": save_png("T_Yard_A_1K_MASK", np.dstack([y["R"], y["G"], y["B"], y["A"]]), "Non-Color", alpha=True),
    }
    seams = {k: seam_ratio(v) for k, v in (("bc", p["bc"]), ("height", p["h"][..., 0]), ("rough", p["orm"][..., 1]), ("normal", p["n"]))}
    info = {"patch_tiles": PATCH, "patch_res": RES, "texels_per_tile": RES // PATCH, "texels_per_m": round(RES / (PATCH * T), 1),
            "yard_mask_res": YRES, "yard_texels_per_tile": YRES // N_YARD, "stats": p["stats"], "seam_ratio_xy": seams,
            "yard_mask_cover": {k: round(float((y[k] > 0.3).mean()), 4) for k in ("R", "G", "B")},
            "channels": {"T_Soil_A_1K_H": "R height rank 0-1 (uniform; 18 mm relief in the normals), G basin (where water stands)",
                         "T_Yard_A_1K_MASK": "R rut depth, G damp spot, B boot scuff, A broad wear (0.5 neutral)",
                         "ORM": "R occlusion, G roughness, B metallic 0"},
            "seeds": "patch 3031, noise 301-340; yard 3041, lanes 3051/3052, edges 3061, wear 3071/3072"}
    json.dump(info, open(os.path.join(P_TEX, "ground_A_textures.json"), "w"), indent=1)
    return imgs, info

# ------------------------------------------------------------------ materials
class NT:
    def __init__(self, m):
        m.use_nodes = True; self.t = m.node_tree
        for n in list(self.t.nodes): self.t.nodes.remove(n)
    def n(self, kind, **kw):
        nd = self.t.nodes.new(kind)
        for k, v in kw.items(): setattr(nd, k, v)
        return nd
    def l(self, a, b): self.t.links.new(a, b)
    def math(self, op, a, b=None, clamp=False):
        nd = self.n("ShaderNodeMath", operation=op, use_clamp=clamp)
        for k, x in enumerate((a, b)):
            if x is None: continue
            if isinstance(x, (int, float)): nd.inputs[k].default_value = x
            else: self.l(x, nd.inputs[k])
        return nd.outputs[0]
    def smooth(self, x, e0, e1):
        nd = self.n("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP")
        nd.inputs["From Min"].default_value = e0; nd.inputs["From Max"].default_value = e1
        self.l(x, nd.inputs["Value"]); return nd.outputs["Result"]
    def mixf(self, f, a, b):
        nd = self.n("ShaderNodeMix", data_type="FLOAT")
        for ident, x in (("Factor_Float", f), ("A_Float", a), ("B_Float", b)):
            s = next(i for i in nd.inputs if i.identifier == ident)
            if isinstance(x, (int, float)): s.default_value = x
            else: self.l(x, s)
        return next(o for o in nd.outputs if o.identifier == "Result_Float")
    def mixc(self, f, a, b, blend="MIX"):
        nd = self.n("ShaderNodeMix", data_type="RGBA", blend_type=blend)
        for ident, x in (("Factor_Float", f), ("A_Color", a), ("B_Color", b)):
            s = next(i for i in nd.inputs if i.identifier == ident)
            if isinstance(x, (int, float)): s.default_value = x
            elif isinstance(x, tuple): s.default_value = x
            else: self.l(x, s)
        return next(o for o in nd.outputs if o.identifier == "Result_Color")
    def tex(self, img, vec, interp="Linear"):
        nd = self.n("ShaderNodeTexImage", interpolation=interp); nd.image = img; nd.extension = "REPEAT"
        self.l(vec, nd.inputs["Vector"]); return nd
    def sep(self, col):
        nd = self.n("ShaderNodeSeparateColor"); self.l(col, nd.inputs["Color"]); return nd.outputs

def gltf_group():
    g = bpy.data.node_groups.get("glTF Material Output")
    if g is None:
        g = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        g.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
        g.interface.new_socket("Thickness", in_out="INPUT", socket_type="NodeSocketFloat")
    return g

def export_material(name, bc, n, orm):
    """Plain exporter-friendly soil: BC, N, ORM on UVMap."""
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name); t = NT(m)
    out = t.n("ShaderNodeOutputMaterial"); b = t.n("ShaderNodeBsdfPrincipled"); uv = t.n("ShaderNodeUVMap", uv_map="UVMap")
    tb = t.tex(bc, uv.outputs["UV"]); tn = t.tex(n, uv.outputs["UV"]); to = t.tex(orm, uv.outputs["UV"])
    nm = t.n("ShaderNodeNormalMap"); t.l(tn.outputs["Color"], nm.inputs["Color"]); t.l(nm.outputs["Normal"], b.inputs["Normal"])
    s = t.sep(to.outputs["Color"]); t.l(tb.outputs["Color"], b.inputs["Base Color"])
    t.l(s["Green"], b.inputs["Roughness"]); t.l(s["Blue"], b.inputs["Metallic"])
    g = t.n("ShaderNodeGroup"); g.node_tree = gltf_group(); t.l(s["Red"], g.inputs["Occlusion"])
    t.l(b.outputs["BSDF"], out.inputs["Surface"]); m.use_backface_culling = True
    return m

def grid_line(t, uv_tiles_x, uv_tiles_y, wnode):
    """world.gdshader: l = max(1 - smoothstep(0, w, g.x), 1 - smoothstep(0, w, g.y)), g = distance to the tile edge."""
    def one(v):
        g = t.math("PINGPONG", v, 0.5)
        r = t.math("DIVIDE", g, wnode)
        return t.math("SUBTRACT", 1.0, t.smooth(r, 0.0, 1.0))
    return t.math("MAXIMUM", one(uv_tiles_x), one(uv_tiles_y))

def yard_material(name, imgs, wet, grid=True, masks=True, debug_patch=False):
    """The demo yard: patch maps on UVMap (one unit = one patch), yard mask on UV/4, live wet blend, the code grid."""
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name); t = NT(m)
    out = t.n("ShaderNodeOutputMaterial"); b = t.n("ShaderNodeBsdfPrincipled")
    uv = t.n("ShaderNodeUVMap", uv_map="UVMap").outputs["UV"]
    yuv = t.n("ShaderNodeVectorMath", operation="SCALE"); t.l(uv, yuv.inputs[0]); yuv.inputs["Scale"].default_value = PATCH / N_YARD
    tb = t.tex(imgs["BC"], uv); tn = t.tex(imgs["N"], uv); to = t.tex(imgs["ORM"], uv); th = t.tex(imgs["H"], uv)
    ty = t.tex(imgs["Y"], yuv.outputs[0])
    hs = t.sep(th.outputs["Color"]); os_ = t.sep(to.outputs["Color"]); ys = t.sep(ty.outputs["Color"]); ya = ty.outputs["Alpha"]
    h, basin = hs["Red"], hs["Green"]
    if masks:
        Ry, Gy, By, Ay = ys["Red"], ys["Green"], ys["Blue"], ya
    else:
        Ry = Gy = By = 0.0; Ay = 0.5
    wv = t.n("ShaderNodeValue", label="wetness"); wv.outputs[0].default_value = wet; wv.name = "WETNESS"
    lows = t.math("SUBTRACT", 1.0, t.smooth(h, LOW_E0, LOW_E1))
    wsrc = t.math("MAXIMUM", t.math("MULTIPLY", Gy, 0.9) if masks else 0.0, wv.outputs[0])
    wet_amt = t.math("MULTIPLY", t.math("ADD", 0.6, t.math("MULTIPLY", lows, 0.4)), wsrc, clamp=True)
    wdark = t.math("MULTIPLY", wsrc, t.math("ADD", WET_BASE, t.math("MULTIPLY", lows, WET_LOW)))
    pud_src = t.math("ADD", t.math("MULTIPLY", wv.outputs[0], t.math("ADD", basin, t.math("MULTIPLY", Ry, 0.55) if masks else 0.0)),
                     t.math("MULTIPLY", Gy, t.math("ADD", basin, 0.25)) if masks else 0.0)
    pud = t.smooth(t.math("MULTIPLY", pud_src, t.math("ADD", 0.5, t.math("MULTIPLY", lows, 0.5))), 0.32, 0.6)
    # colour
    f = t.math("MULTIPLY", t.math("SUBTRACT", 1.0, t.math("MULTIPLY", Ry, 0.42) if masks else 0.0),
               t.math("SUBTRACT", 1.0, t.math("MULTIPLY", By, 0.32) if masks else 0.0))
    f = t.math("MULTIPLY", f, t.math("ADD", 0.9, t.math("MULTIPLY", Ay, 0.2)) if masks else 1.0)
    f = t.math("MULTIPLY", f, t.math("SUBTRACT", 1.0, wdark))
    f = t.math("MULTIPLY", f, t.math("SUBTRACT", 1.0, t.math("MULTIPLY", pud, 0.45)))
    if grid:
        gw = t.n("ShaderNodeValue"); gw.name = "GRID_W"; gw.outputs[0].default_value = 0.025
        sx = t.n("ShaderNodeSeparateXYZ"); t.l(uv, sx.inputs["Vector"])
        ux = t.math("MULTIPLY", sx.outputs["X"], float(PATCH)); vy = t.math("MULTIPLY", sx.outputs["Y"], float(PATCH))
        line = grid_line(t, ux, vy, gw.outputs[0])
        f = t.math("MULTIPLY", f, t.math("SUBTRACT", 1.0, t.math("MULTIPLY", line, GRID)))
    col = t.mixc(1.0, tb.outputs["Color"], (1, 1, 1, 1), "MULTIPLY")
    fc = t.n("ShaderNodeCombineColor"); [t.l(f, fc.inputs[k]) for k in ("Red", "Green", "Blue")]
    col = t.mixc(1.0, tb.outputs["Color"], fc.outputs["Color"], "MULTIPLY")
    if debug_patch:                                    # patch boundary every 4 tiles, magenta
        sx2 = t.n("ShaderNodeSeparateXYZ"); t.l(uv, sx2.inputs["Vector"])
        pv = t.n("ShaderNodeValue"); pv.outputs[0].default_value = 0.012
        pl = grid_line(t, sx2.outputs["X"], sx2.outputs["Y"], pv.outputs[0])
        col = t.mixc(pl, col, (0.9, 0.05, 0.8, 1.0))
    t.l(col, b.inputs["Base Color"])
    rough = t.math("SUBTRACT", os_["Green"], t.math("MULTIPLY", Ry, 0.08) if masks else 0.0)
    rough = t.mixf(wet_amt, rough, 0.36); rough = t.mixf(pud, rough, 0.08)
    t.l(rough, b.inputs["Roughness"])
    nm = t.n("ShaderNodeNormalMap"); t.l(tn.outputs["Color"], nm.inputs["Color"])
    bump = t.n("ShaderNodeBump"); bump.inputs["Distance"].default_value = 0.012
    bump.inputs["Strength"].default_value = 1.0
    hgt = t.math("ADD", t.math("MULTIPLY", Ry, -1.0) if masks else 0.0, t.math("MULTIPLY", By, -0.6) if masks else 0.0)
    t.l(hgt, bump.inputs["Height"]); t.l(nm.outputs["Normal"], bump.inputs["Normal"])
    geo = t.n("ShaderNodeNewGeometry")
    nmix = t.n("ShaderNodeMix", data_type="VECTOR")
    t.l(pud, next(i for i in nmix.inputs if i.identifier == "Factor_Float"))
    t.l(bump.outputs["Normal"], next(i for i in nmix.inputs if i.identifier == "A_Vector"))
    t.l(geo.outputs["Normal"], next(i for i in nmix.inputs if i.identifier == "B_Vector"))
    t.l(next(o for o in nmix.outputs if o.identifier == "Result_Vector"), b.inputs["Normal"])
    t.l(b.outputs["BSDF"], out.inputs["Surface"])
    m.use_backface_culling = True
    return m

def principled(name, rgb, rough=0.8, emit=None):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True; b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*rgb, 1); b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*emit[0], 1); b.inputs["Emission Strength"].default_value = emit[1]
    return m

def vcol_material(name, grid):
    """Flat per-tile colours (current game) with the same code grid."""
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name); t = NT(m)
    out = t.n("ShaderNodeOutputMaterial"); b = t.n("ShaderNodeBsdfPrincipled"); b.inputs["Roughness"].default_value = 0.9
    vc = t.n("ShaderNodeVertexColor", layer_name="Col")
    col = vc.outputs["Color"]
    if grid:
        uv = t.n("ShaderNodeUVMap", uv_map="UVMap").outputs["UV"]
        gw = t.n("ShaderNodeValue"); gw.name = "GRID_W"; gw.outputs[0].default_value = 0.025
        sx = t.n("ShaderNodeSeparateXYZ"); t.l(uv, sx.inputs["Vector"])
        line = grid_line(t, t.math("MULTIPLY", sx.outputs["X"], float(PATCH)), t.math("MULTIPLY", sx.outputs["Y"], float(PATCH)), gw.outputs[0])
        f = t.math("SUBTRACT", 1.0, t.math("MULTIPLY", line, GRID))
        fc = t.n("ShaderNodeCombineColor"); [t.l(f, fc.inputs[k]) for k in ("Red", "Green", "Blue")]
        col = t.mixc(1.0, col, fc.outputs["Color"], "MULTIPLY")
    t.l(col, b.inputs["Base Color"]); t.l(b.outputs["BSDF"], out.inputs["Surface"])
    return m

# ------------------------------------------------------------------ meshes
def coll(name, parent=None):
    c = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    par = parent or bpy.context.scene.collection
    if c.name not in [x.name for x in par.children]: par.children.link(c)
    return c

def link(ob, c):
    for u in ob.users_collection: u.objects.unlink(ob)
    c.objects.link(ob); return ob

def tile_mesh(name, i0, j0, n, cols=None):
    """n x n tile quads from tile (i0, j0); UV in patch units (tile / 4); optional per-tile colours (split corners)."""
    verts, faces, uvs, vc = [], [], [], []
    for j in range(j0, j0 + n):
        for i in range(i0, i0 + n):
            k = len(verts)
            for (a, b) in ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)):
                verts.append(tuple(g2b(a - i0, b - j0))); uvs.append(((a - i0) / PATCH, (b - j0) / PATCH))
                if cols: vc.append(cols[(i, j)] + (1.0,))
            faces.append((k, k + 1, k + 2, k + 3))
    me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces)
    uvl = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        for l in poly.loop_indices:
            uvl.data[l].uv = uvs[me.loops[l].vertex_index]
    for poly in me.polygons:
        if poly.normal.z < 0: poly.flip()
    if cols:
        a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", np.array(vc, dtype=np.float32).ravel())
    return me

def old_cols():
    out = {}
    for j in range(N_YARD):
        for i in range(N_YARD):
            h = hash2(i, j)
            out[(i, j)] = hexlin("#3d3528") if h < 0.2 else (hexlin("#352e23") if h < 0.75 else hexlin("#2f291f"))
    return out

def band_mesh():
    N = N_YARD; verts, faces, cols = [], [], []
    def mixc(a, b, t): A = hexlin(a); B = hexlin(b); return tuple(A[q] + (B[q] - A[q]) * t for q in range(3))
    for j in range(-BAND - 2, N + BAND + 2):
        for i in range(-BAND - 2, N + BAND + 2):
            if 0 <= i < N and 0 <= j < N: continue
            dx = -i if i < 0 else (i - N + 1 if i >= N else 0); dy = -j if j < 0 else (j - N + 1 if j >= N else 0); d = max(dx, dy)
            h = hash2(i + 400, j + 77)
            if d > BAND: c = hexlin("#151a12")
            elif d == 1: c = hexlin("#342d21") if h < 0.5 else hexlin("#2f2a1e")
            else:
                a = mixc("#1f2518", "#262c1b", h); b = hexlin("#171c13"); t = max(0, min(1, (d - 2) / 6)); c = tuple(a[q] + (b[q] - a[q]) * t for q in range(3))
            k = len(verts)
            verts += [tuple(g2b(i, j, -0.002)), tuple(g2b(i + 1, j, -0.002)), tuple(g2b(i + 1, j + 1, -0.002)), tuple(g2b(i, j + 1, -0.002))]
            faces.append((k, k + 3, k + 2, k + 1)); cols += [c + (1.0,)] * 4
    me = bpy.data.meshes.new("STAGE_Band"); me.from_pydata(verts, [], faces)
    for poly in me.polygons:
        if poly.normal.z < 0: poly.flip()
    a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", np.array(cols, dtype=np.float32).ravel())
    me.materials.append(vcol_material("M_Band", False))
    return me

def prism(bm, x, y, r, z0, z1, sides, rot=0.0):
    vb = [bm.verts.new((x + math.cos(rot + 2 * math.pi * s / sides) * r, y + math.sin(rot + 2 * math.pi * s / sides) * r, z0)) for s in range(sides)]
    vt = [bm.verts.new((x + math.cos(rot + 2 * math.pi * s / sides) * r, y + math.sin(rot + 2 * math.pi * s / sides) * r, z1)) for s in range(sides)]
    for s in range(sides): bm.faces.new((vb[s], vb[(s + 1) % sides], vt[(s + 1) % sides], vt[s]))
    bm.faces.new(vt); bm.faces.new(vb[::-1])

def bar(bm, a, b, r, sides=5):
    d = b - a; L = d.length
    m = Matrix.Translation(a) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    vb = [bm.verts.new(m @ Vector((math.cos(2 * math.pi * s / sides) * r, math.sin(2 * math.pi * s / sides) * r, 0))) for s in range(sides)]
    vt = [bm.verts.new(m @ Vector((math.cos(2 * math.pi * s / sides) * r, math.sin(2 * math.pi * s / sides) * r, L))) for s in range(sides)]
    for s in range(sides): bm.faces.new((vb[s], vb[(s + 1) % sides], vt[(s + 1) % sides], vt[s]))

def fence_mesh():
    bm = bmesh.new(); WH = WALL_H * T; pw = 1.6 * PXH * T; N = N_YARD; pts = set()
    for s in range(N):
        for (A, B) in (((s, 0), (s + 1, 0)), ((0, s), (0, s + 1)), ((s, N), (s + 1, N)), ((N, s), (N, s + 1))):
            pts.add(A); pts.add(B)
            for hh in (0.32, 0.62): bar(bm, g2b(*A, WH * hh), g2b(*B, WH * hh), 1.1 * PXH * T)
    for (x, y) in pts:
        p = g2b(x, y); prism(bm, p.x, p.y, pw * SQ2, 0, WH * 0.85, 4, rot=math.pi / 4)
    me = bpy.data.meshes.new("STAGE_Fence"); bm.to_mesh(me); bm.free()
    me.materials.append(principled("M_Fence", hexlin("#5d4832"), 0.85)); return me

def box(bm, x0, x1, y0, y1, z0, z1):
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)) @ Matrix.Diagonal((x1 - x0, y1 - y0, z1 - z0, 1)))

def stake_obj(c):
    """Scale proxy only (B01's stake numbers): green post, yellow band, pennant."""
    WH = WALL_H * T; bm = bmesh.new()
    box(bm, -0.36 * T, 0.36 * T, -0.36 * T, 0.36 * T, 0, WH * 1.15); n0 = len(bm.faces)
    box(bm, -0.37 * T, 0.37 * T, -0.37 * T, 0.37 * T, WH * 0.62, WH * 0.8)
    bm.faces.ensure_lookup_table()
    for k, f in enumerate(bm.faces): f.material_index = 0 if k < n0 else 1
    me = bpy.data.meshes.new("PROXY_Stake"); bm.to_mesh(me); bm.free()
    me.materials.append(principled("M_Stake", hexlin("#4f7a33"), 0.7)); me.materials.append(principled("M_StakeBand", hexlin("#d9b43a"), 0.6))
    ob = link(bpy.data.objects.new("PROXY_Stake", me), c); ob.location = g2b(CORE[0] + 0.5, CORE[1] + 0.5); return ob

def block(name, i, j, size, hgt, rgb, c):
    bm = bmesh.new(); s = size * T / 2; box(bm, -s, s, -s, s, 0, hgt)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); me.materials.append(principled("M_" + name, rgb, 0.85))
    ob = link(bpy.data.objects.new(name, me), c); ob.location = g2b(i + 0.5, j + 0.5); return ob

def actor(name, x, y, rgb, c):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.2, radius2=0.24, depth=1.4, matrix=Matrix.Translation((0, 0, 0.7)))
    bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.19, matrix=Matrix.Translation((0, 0, 1.6)))
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    me.materials.append(principled("M_" + name, rgb, 0.75))
    ob = link(bpy.data.objects.new(name, me), c); ob.location = g2b(x, y); return ob

# ------------------------------------------------------------------ scene
def build_scene():
    for ob in list(bpy.data.objects): bpy.data.objects.remove(ob)
    C = {n: coll(n) for n in ("EXPORT", "YARD_NEW", "YARD_NEW_WET", "YARD_OLD", "YARD_REPEAT", "YARD_DEBUG", "STAGE", "PROPS", "TIMBER",
                              "ACTORS", "FOREST", "FENCE", "LIGHT_NEUTRAL", "LIGHT_DUSK", "LIGHT_FLAT")}
    # import B01's approved timber first: the glTF importer owns the full 'glTF Material Output' group
    bpy.ops.import_scene.gltf(filepath=P_TIMBER)
    timber_src = [o for o in bpy.context.selected_objects if o.type == "MESH"][0]
    timber_me = timber_src.data
    for o in list(bpy.context.selected_objects): bpy.data.objects.remove(o)
    imgs, info = build_textures()
    # export candidates: one 4 x 4 patch, dry and wet
    m_dry = export_material("M_Soil_A", imgs["BC"], imgs["N"], imgs["ORM"])
    m_wet = export_material("M_Soil_A_Wet", imgs["BCW"], imgs["N"], imgs["ORMW"])
    for nm, mt in (("YD_GroundPatch_A", m_dry), ("YD_GroundPatch_A_Wet", m_wet)):
        me = tile_mesh(nm, 0, 0, PATCH); me.materials.append(mt)
        ob = link(bpy.data.objects.new(nm, me), C["EXPORT"]); ob.location = (0, 600, 0)
    # the yard, four ways
    variants = (("YARD_NEW", yard_material("M_Yard_Dry", imgs, 0.0)), ("YARD_NEW_WET", yard_material("M_Yard_Wet", imgs, 1.0)),
                ("YARD_REPEAT", yard_material("M_Yard_PatchOnly", imgs, 0.0, masks=False)),
                ("YARD_DEBUG", yard_material("M_Yard_Debug", imgs, 0.0, grid=False, masks=False, debug_patch=True)))
    for cname, mt in variants:
        me = tile_mesh("G_" + cname, 0, 0, N_YARD); me.materials.append(mt)
        link(bpy.data.objects.new("G_" + cname, me), C[cname])
    me = tile_mesh("G_YARD_OLD", 0, 0, N_YARD, old_cols()); me.materials.append(vcol_material("M_Yard_Old", True))
    link(bpy.data.objects.new("G_YARD_OLD", me), C["YARD_OLD"])
    me = tile_mesh("G_YARD_OLD_NOGRID", 0, 0, N_YARD, old_cols()); me.materials.append(vcol_material("M_Yard_Old_NoGrid", False))
    link(bpy.data.objects.new("G_YARD_OLD_NOGRID", me), coll("YARD_OLD_NOGRID"))
    mng = yard_material("M_Yard_Dry_NoGrid", imgs, 0.0, grid=False)
    me = tile_mesh("G_YARD_NEW_NOGRID", 0, 0, N_YARD); me.materials.append(mng)
    link(bpy.data.objects.new("G_YARD_NEW_NOGRID", me), coll("YARD_NEW_NOGRID"))
    for m in bpy.data.materials: m.use_fake_user = True
    # stage, props and scale proxies at the game's own Yard positions
    link(bpy.data.objects.new("STAGE_Band", band_mesh()), C["STAGE"])
    link(bpy.data.objects.new("STAGE_Fence", fence_mesh()), C["FENCE"])
    bmf = bmesh.new(); bmesh.ops.create_grid(bmf, x_segments=1, y_segments=1, size=400.0)
    for v in bmf.verts: v.co.z = -0.02
    mef = bpy.data.meshes.new("STAGE_Far"); bmf.to_mesh(mef); bmf.free(); mef.materials.append(principled("M_Far", hexlin("#151a12"), 0.95))
    link(bpy.data.objects.new("STAGE_Far", mef), C["STAGE"]).location = g2b(8, 8)
    stake_obj(C["PROPS"])
    block("PROXY_Kiln", *KILN, 0.8, 0.95, hexlin("#a0533a"), C["PROPS"])
    block("PROXY_Scrap", *SCRAP, 0.7, 0.45, hexlin("#7d8288"), C["PROPS"])
    for (i, j) in WOOD:
        for k in range(3):
            o = link(bpy.data.objects.new("TIMBER_%d_%d_L%d" % (i, j, k), timber_me), C["TIMBER"])
            o.location = g2b(i + 0.5, j + 0.5, k * LAYER_H)
    for (nm, x, y, col) in (("A_Builder", 5.6, 11.2, "#6b6a3a"), ("A_Second", 3.3, 12.4, "#6b6a3a"), ("A_Third", 8.6, 10.2, "#5f6a3e")):
        actor(nm, x, y, hexlin(col), C["ACTORS"])
    # B02's approved forest, appended read-only for context renders
    try:
        with bpy.data.libraries.load(P_FOREST, link=False) as (src_d, dst_d):
            dst_d.collections = [n for n in src_d.collections if n == "NEW_FOREST"]
        for cc in dst_d.collections:
            if cc is None: continue
            for o in list(cc.objects): link(o, C["FOREST"])
    except Exception as e:
        print("FOREST_APPEND_FAILED", e)
    # lights
    def sun(name, col, strength, elev, az, angle, c):
        ld = bpy.data.lights.new(name, "SUN"); ld.color = col; ld.energy = strength; ld.angle = math.radians(angle)
        ob = link(bpy.data.objects.new(name, ld), c); a = math.radians(az); e = math.radians(elev)
        ob.rotation_euler = (-Vector((-math.cos(a) * math.cos(e), -math.sin(a) * math.cos(e), math.sin(e)))).to_track_quat("-Z", "Y").to_euler()
    sun("KEY_Neutral", (1, 1, 1), 3.2, 50.0, 20.0, 4.0, C["LIGHT_NEUTRAL"])
    sun("KEY_Dusk", kelvin_lin(3800), 5.0, 26.0, 20.0, 3.0, C["LIGHT_DUSK"])
    sun("KEY_Flat", (1, 1, 1), 3.0, 90.0, 0.0, 10.0, C["LIGHT_FLAT"])
    return info

# ------------------------------------------------------------------ camera / renders
def camera(focus, zoom=None, ortho=None, top=False):
    cd = bpy.data.cameras.get("CAM_Game") or bpy.data.cameras.new("CAM_Game")
    zn = zoom_numbers(zoom or 1.0)
    cd.type = "ORTHO"; cd.ortho_scale = ortho or zn["ortho_m"]; cd.sensor_fit = "HORIZONTAL"; cd.clip_start = 0.1; cd.clip_end = 250
    cam = bpy.data.objects.get("CAM_Game") or bpy.data.objects.new("CAM_Game", cd)
    if cam.name not in bpy.context.scene.collection.objects: bpy.context.scene.collection.objects.link(cam)
    if top:
        cam.location = focus + Vector((0, 0, 80)); cam.rotation_euler = (0, 0, 0)
    else:
        cam.location = focus + 80 * CAM_DIR; cam.rotation_euler = (-CAM_DIR).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam; bpy.context.view_layer.update()
    return cam, zn

def setup(light):
    sc = bpy.context.scene
    for nm, on in (("LIGHT_NEUTRAL", light == "neutral"), ("LIGHT_DUSK", light == "dusk"), ("LIGHT_FLAT", light == "flat")):
        bpy.data.collections[nm].hide_render = not on
    w = bpy.data.worlds.get("WORLD_Review") or bpy.data.worlds.new("WORLD_Review"); sc.world = w
    w.use_nodes = True; bg = w.node_tree.nodes["Background"]
    if light == "dusk":
        bg.inputs["Color"].default_value = (*kelvin_lin(7500), 1); bg.inputs["Strength"].default_value = 0.32
    else:
        bg.inputs["Color"].default_value = (1, 1, 1, 1); bg.inputs["Strength"].default_value = 0.55

def render_settings(transparent=False):
    sc = bpy.context.scene
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            sc.render.engine = eng; break
        except TypeError:
            pass
    sc.render.resolution_x = W; sc.render.resolution_y = H; sc.render.resolution_percentage = 100
    sc.render.film_transparent = transparent; sc.eevee.taa_render_samples = 64
    sc.view_settings.view_transform = "Standard"; sc.view_settings.look = "None"; sc.view_settings.exposure = 0
    sc.render.image_settings.file_format = "PNG"; sc.render.image_settings.color_mode = "RGBA" if transparent else "RGB"

ALLC = ("EXPORT", "YARD_NEW", "YARD_NEW_WET", "YARD_OLD", "YARD_REPEAT", "YARD_DEBUG", "YARD_OLD_NOGRID", "YARD_NEW_NOGRID",
        "STAGE", "PROPS", "TIMBER", "ACTORS", "FOREST", "FENCE")
def show(cols):
    for c in ALLC:
        if c in bpy.data.collections: bpy.data.collections[c].hide_render = c not in cols

def set_grid_w(tw2):
    for m in bpy.data.materials:
        if m.node_tree and "GRID_W" in m.node_tree.nodes:
            m.node_tree.nodes["GRID_W"].outputs[0].default_value = 1.35 / tw2   # 0.9 x fwidth(x) in tiles, iso view

CTR = g2b(8.0, 8.0); STAKE = g2b(CORE[0] + 0.5, CORE[1] + 0.5)
SCN = ("STAGE", "FENCE", "PROPS", "TIMBER", "ACTORS")
RENDERS = [
    # name, focus, zoom|ortho, light, collections, top, transparent
    ("yard_old_dusk_z100", CTR, 1.0, "dusk", ("YARD_OLD",) + SCN, False, False),
    ("yard_new_dry_dusk_z100", CTR, 1.0, "dusk", ("YARD_NEW",) + SCN, False, False),
    ("yard_new_wet_dusk_z100", CTR, 1.0, "dusk", ("YARD_NEW_WET",) + SCN, False, False),
    ("yard_new_dry_neutral_z100", CTR, 1.0, "neutral", ("YARD_NEW",) + SCN, False, False),
    ("yard_new_dry_dusk_z070", CTR, 0.7, "dusk", ("YARD_NEW",) + SCN, False, False),
    ("yard_new_wet_dusk_z070", CTR, 0.7, "dusk", ("YARD_NEW_WET",) + SCN, False, False),
    ("yard_patchonly_dusk_z070", CTR, 0.7, "dusk", ("YARD_REPEAT", "STAGE", "FENCE"), False, False),
    ("stake_new_dry_dusk_z140", STAKE, 1.4, "dusk", ("YARD_NEW",) + SCN, False, False),
    ("stake_new_wet_dusk_z140", STAKE, 1.4, "dusk", ("YARD_NEW_WET",) + SCN, False, False),
    ("stake_old_dusk_z140", STAKE, 1.4, "dusk", ("YARD_OLD",) + SCN, False, False),
    ("top_patch_debug", CTR, ("ortho", 16 * T * 1920 / 1080 * 1.02), "flat", ("YARD_DEBUG",), True, False),
    ("top_yard_dry", CTR, ("ortho", 16 * T * 1920 / 1080 * 1.02), "flat", ("YARD_NEW",), True, False),
    ("close_dusk_dry", g2b(3.2, 13.2), ("ortho", 9.0), "dusk", ("YARD_NEW",) + SCN, False, False),
    ("close_dusk_wet", g2b(3.2, 13.2), ("ortho", 9.0), "dusk", ("YARD_NEW_WET",) + SCN, False, False),
    ("context_dry_dusk_z100", CTR, 1.0, "dusk", ("YARD_NEW", "FOREST") + SCN, False, False),
    # measurement passes
    ("m_new_nogrid_dusk_z100", CTR, 1.0, "dusk", ("YARD_NEW_NOGRID",) + SCN, False, False),
    ("m_old_nogrid_dusk_z100", CTR, 1.0, "dusk", ("YARD_OLD_NOGRID",) + SCN, False, False),
    ("m_timber_matte_z100", CTR, 1.0, "dusk", ("TIMBER",), False, True),
    ("m_props_matte_z100", CTR, 1.0, "dusk", ("PROPS", "TIMBER", "ACTORS", "FENCE"), False, True),
    ("m_yard_matte_z100", CTR, 1.0, "dusk", ("YARD_NEW",), False, True),
]

def do_renders():
    log = []
    for (name, focus, z, light, cols, top, transp) in RENDERS:
        if ONLY and name not in ONLY: continue
        render_settings(transp); setup(light); show(cols)
        if isinstance(z, tuple):
            cam, zn = camera(focus, ortho=z[1], top=top)
            tw2 = W * T / (z[1] * SQ2)
        else:
            cam, zn = camera(focus, z); tw2 = zn["TW2"]
        set_grid_w(tw2)
        t0 = time.time(); bpy.context.scene.render.filepath = os.path.join(RUNS, name + ".png")
        bpy.ops.render.render(write_still=True)
        log.append({"name": name, "ortho_m": round(cam.data.ortho_scale, 3), "tw2": round(tw2, 2), "light": light, "collections": cols,
                    "seconds": round(time.time() - t0, 2)})
        print("RENDERED", name, log[-1]["seconds"])
    show(("YARD_NEW",) + SCN); render_settings(False); setup("dusk"); camera(CTR, 1.0); set_grid_w(54.0)
    return log

def tri_count(ob):
    ob.data.calc_loop_triangles(); return len(ob.data.loop_triangles)

def do_export():
    out = {}
    props = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    for fn, nm in (("yard_ground_patch_A.glb", "YD_GroundPatch_A"), ("yard_ground_patch_A_wet.glb", "YD_GroundPatch_A_Wet")):
        bpy.ops.object.select_all(action="DESELECT"); o = bpy.data.objects[nm]; keep = o.location.copy(); o.location = (0, 0, 0)
        o.hide_set(False); o.select_set(True); bpy.context.view_layer.objects.active = o
        path = os.path.join(P_STG, fn)
        kw = dict(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_texcoords=True,
                  export_normals=True, export_tangents=True, export_materials="EXPORT", export_vertex_color="NONE",
                  export_attributes=False, export_cameras=False, export_lights=False, export_extras=False, export_animations=False)
        kw = {k: v for k, v in kw.items() if k in props or k == "filepath"}
        bpy.ops.export_scene.gltf(**kw); o.location = keep
        out[fn] = {"node": nm, "sha256": hashlib.sha256(open(path, "rb").read()).hexdigest(), "bytes": os.path.getsize(path),
                   "triangles": tri_count(o), "export_kwargs": {k: v for k, v in kw.items() if k != "filepath"}}
    return out

def do_verify(exp):
    def glb_json(p):
        b = open(p, "rb").read(); ln = struct.unpack_from("<I", b, 12)[0]; return json.loads(b[20:20 + ln])
    rep = {}
    for fn, info in exp.items():
        p = os.path.join(P_STG, fn); g = glb_json(p)
        mats = [{"name": m["name"], "alphaMode": m.get("alphaMode", "OPAQUE"), "doubleSided": m.get("doubleSided", False),
                 "maps": sorted(k for k in ("baseColorTexture", "metallicRoughnessTexture") if k in m.get("pbrMetallicRoughness", {})) +
                         sorted(k for k in ("normalTexture", "occlusionTexture") if k in m)} for m in g["materials"]]
        prim = g["meshes"][0]["primitives"][0]; acc = g["accessors"][prim["attributes"]["POSITION"]]
        uvacc = g["accessors"][prim["attributes"]["TEXCOORD_0"]]
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=p)
        o = [x for x in bpy.context.scene.objects if x.type == "MESH"][0]
        o.data.calc_loop_triangles()
        uvs = [tuple(round(c, 4) for c in d.uv) for d in o.data.uv_layers[0].data]
        rep[fn] = {"sha256": info["sha256"], "materials": mats, "attributes": sorted(prim["attributes"]), "pos_min": acc["min"], "pos_max": acc["max"],
                   "uv_min": uvacc.get("min"), "uv_max": uvacc.get("max"), "images": [i.get("name") for i in g.get("images", [])],
                   "reimport_tris": len(o.data.loop_triangles), "triangles_match": len(o.data.loop_triangles) == info["triangles"],
                   "reimport_uv_range": [min(u[0] for u in uvs), max(u[0] for u in uvs), min(u[1] for u in uvs), max(u[1] for u in uvs)],
                   "reimport_dims_m": [round(v, 4) for v in o.dimensions]}
    return rep

report = {"blender": bpy.app.version_string, "argv": argv}
if "build" in STAGES:
    report["textures"] = build_scene()
    report["triangles"] = {n: tri_count(bpy.data.objects[n]) for n in ("YD_GroundPatch_A", "YD_GroundPatch_A_Wet")}
    show(("YARD_NEW",) + SCN); render_settings(False); setup("dusk"); camera(CTR, 1.0)
    bpy.ops.wm.save_as_mainfile(filepath=P_SRC, relative_remap=True, compress=True)
else:
    bpy.ops.wm.open_mainfile(filepath=P_SRC)
if "export" in STAGES:
    report["export"] = do_export()
if "render" in STAGES:
    report["renders"] = do_renders()
if "verify" in STAGES:
    exp = report.get("export") or json.load(open(os.path.join(RUNS, "run_build_export.json")))["export"]
    report["roundtrip"] = do_verify(exp)
with open(os.path.join(RUNS, "run_%s.json" % "_".join(STAGES)), "w") as f:
    json.dump(report, f, indent=1, default=str)
print("ASTRA_B03_DONE", json.dumps({k: report.get(k) for k in ("triangles",)}, default=str))
if "textures" in report: print("TEX", json.dumps(report["textures"], default=str)[:2000])
