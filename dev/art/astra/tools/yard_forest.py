"""PALISADE Astra B02 - one original pine (LOD0/1/2 + far card), one dead snag, one base-cover fern clump,
proved against the game's forest layout, front-tree fade rule and the near fence.

blender -b --factory-startup -P yard_forest.py -- --lib <art/3d> --runs <dir> [--stages build,export,render] [--only a,b]

Everything is generated from code and fixed seeds: needle sprays are 3D twigs built here and rendered top-down into
the atlas; bark, needle mass and stone maps are numpy. No imported meshes, scans, photos or generated imagery.
Conventions as B01: 1 Blender unit = 1 library metre, tile T = 1/0.52 m, Godot (x, y, z) <-> Blender (x, -z, y).
"""
import bpy, bmesh, sys, os, json, math, hashlib, time
import numpy as np
from mathutils import Vector, Matrix
from bpy_extras.object_utils import world_to_camera_view

SQ2 = math.sqrt(2.0); COS30 = math.cos(math.radians(30))
PXV = 1.0 / (32.0 * SQ2 * COS30); PXH = 1.0 / (32.0 * SQ2); WALL_H = 27.2 * PXV
T = 1.0 / 0.52
W, H = 1920, 1080
N_YARD, BAND = 16, 7
CAM_DIR = Vector((0.612372, -0.612372, 0.5))
SCR_R = Vector((1 / SQ2, 1 / SQ2, 0))          # screen-right on the ground (= game CAM_R)

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
def arg(n, d=None): return argv[argv.index(n) + 1] if n in argv else d
LIB = os.path.abspath(arg("--lib", "."))
RUNS = os.path.abspath(arg("--runs", "."))
STAGES = arg("--stages", "build,export,render").split(",")
ONLY = [s for s in arg("--only", "").split(",") if s]
P_SRC = os.path.join(LIB, "source", "astra", "yard", "yard_forest_A_v001.blend")
P_TEX = os.path.join(LIB, "textures", "astra", "forest_A")
P_VER = os.path.join(LIB, "verification", "astra", "B02")
P_STG = os.path.join(LIB, "staging", "astra", "B02")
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

# ------------------------------------------------------------------ the game's forest, replicated (scenery.gd gen_forest, pal.gd hash2)
M32 = 0xFFFFFFFF
def _i32(v):
    v &= M32; return v - 0x100000000 if v >= 0x80000000 else v
def _imul(a, b): return _i32((a & M32) * (b & M32))
def hash2(i, j):
    h = _i32(i * 374761393 + j * 668265263)
    h = _imul(h ^ ((h & M32) >> 13), 1274126177)
    return ((h ^ ((h & M32) >> 16)) & M32) / 4294967295.0

def gen_forest(N=N_YARD):
    back, front = [], []
    for j in range(-BAND, N + BAND):
        for i in range(-BAND, N + BAND):
            if 0 <= i < N and 0 <= j < N:
                continue
            dx = -i if i < 0 else (i - N + 1 if i >= N else 0)
            dy = -j if j < 0 else (j - N + 1 if j >= N else 0)
            d = max(dx, dy); fr = i >= N or j >= N
            h = hash2(i * 3 + 101, j * 7 + 13); v = hash2(i + 57, j + 211)
            x = i + 0.2 + hash2(i + 5, j + 9) * 0.6; y = j + 0.2 + hash2(i + 17, j + 3) * 0.6
            t = None
            if d >= (3 if fr else 2) and h > 0.3:
                t = {"x": x, "y": y, "kind": 1 if v > 0.93 else 0, "v": v, "h": 56 + v * 30 + (d - 2) * 2}
            elif d >= 1 and h > 0.8:
                t = {"x": x, "y": y, "kind": 2 if v > 0.35 else 3, "v": v, "h": 0.0}
            if t:
                t.update({"i": i, "j": j, "d": d, "front": fr})
                (front if fr else back).append(t)
    return back, front

FADE_DEPTH, FADE_LAT = 5.5, 1.6        # v3_world.gd mat_front = _world_mat(5.5, 1.6); world.gdshader keeps 32 %
def fades(tree, who):
    if tree["kind"] >= 2 or not tree["front"]:
        return False
    for (wx, wy) in who:
        dd = tree["x"] + tree["y"] - (wx + wy); lat = (tree["x"] - tree["y"]) - (wx - wy)
        if 0 < dd < FADE_DEPTH and abs(lat) < FADE_LAT:
            return True
    return False

def g2b(x, y, z=0.0): return Vector((x * T, -y * T, z))

# ------------------------------------------------------------------ representative dimensions (old pine at h 70, v 0.5)
H_REF, V_REF = 70.0, 0.5
PINE_H = (9 + 0.84 * H_REF) * PXV * T             # 3.327 m to the tip
CROWN_R = 19 * (0.9 + 0.3 * V_REF) * PXH * T      # 0.892 m, the old lowest tier's radius
CROWN_BASE = 9 * PXV * T                           # 0.442 m
SNAG_H = 0.8 * (56 + 0.965 * 30) * PXV * T         # dead tree at a typical v (> .93)

# ------------------------------------------------------------------ atlas
RES = 1024
REG = {"bark": (8, 8, 112, 1008), "dead": (136, 8, 48, 1008), "mass": (200, 8, 176, 496), "stone": (200, 520, 176, 496)}
SLOT_W, SLOT_H = 304, 330
SLOTS = ["dense", "medium", "sparse", "broken", "fern", "leader"]
for k, nm in enumerate(SLOTS):
    REG[nm] = (392 + (k % 2) * 320, 8 + (k // 2) * 338, SLOT_W, SLOT_H)

def _vn(x, y, seed):
    g = np.random.default_rng(seed).random((64, 64))
    xi = np.floor(x).astype(int); yi = np.floor(y).astype(int); fx = x - xi; fy = y - yi
    fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy)
    a = g[yi % 64, xi % 64]; b = g[yi % 64, (xi + 1) % 64]; c = g[(yi + 1) % 64, xi % 64]; d = g[(yi + 1) % 64, (xi + 1) % 64]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy

def _ss(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1); return t * t * (3 - 2 * t)

def region_grid(key, pad=0):
    x0, y0, w, h = REG[key]
    xs = np.arange(x0 - pad, x0 + w + pad); ys = np.arange(y0 - pad, y0 + h + pad)
    U, V = np.meshgrid((xs - x0 + 0.5) / w, (ys - y0 + 0.5) / h)
    return U, V, (slice(y0 - pad, y0 + h + pad), slice(x0 - pad, x0 + w + pad))

def paint_bark(bc, hg, ro, key, dead):
    U, V, sl = region_grid(key, 8)
    circ = 0.75; tall = 3.4                          # metres the strip stands for (u around, v up)
    x = U * circ; y = V * tall
    n1 = _vn(x * 26, y * 5.5, 11 if not dead else 31); n2 = _vn(x * 70, y * 14, 12 if not dead else 32)
    plate = _ss(0.32, 0.5, n1 * 0.8 + n2 * 0.2)
    if dead:
        base = np.array([0.47, 0.45, 0.41]); crack = np.array([0.19, 0.17, 0.15])
        streak = _vn(x * 120, y * 3, 33)
        col = base * (0.88 + 0.2 * streak[..., None])
        col = col * plate[..., None] + crack * (1 - plate[..., None])
        h_ = 0.004 * plate + 0.001 * streak; r_ = 0.78 + 0.08 * (1 - plate)
    else:
        base = np.array([0.33, 0.23, 0.16]); fiss = np.array([0.12, 0.085, 0.06]); flake = np.array([0.47, 0.31, 0.20])
        fl = _ss(0.6, 0.75, _vn(x * 40, y * 18, 13))
        col = base * (0.85 + 0.3 * n2[..., None])
        col = col * (1 - fl[..., None] * 0.6) + flake * fl[..., None] * 0.6
        col = col * plate[..., None] + fiss * (1 - plate[..., None])
        h_ = 0.006 * plate + 0.0015 * n2; r_ = 0.86 + 0.06 * (1 - plate)
    bc[sl][..., :3] = col; bc[sl][..., 3] = 1; hg[sl] = h_; ro[sl] = r_
    return 3.4 / REG[key][3]                          # metres per pixel vertically, for the normal strength

def paint_mass(bc, hg, ro, rng):
    """Opaque needle mass: thousands of short strokes over a dark understory."""
    x0, y0, w, h = REG["mass"]; p = 8
    sl = (slice(y0 - p, y0 + h + p), slice(x0 - p, x0 + w + p))
    hh, ww = h + 2 * p, w + 2 * p
    img = np.zeros((hh, ww, 3)); img[:] = (0.075, 0.115, 0.065)
    hgt = np.zeros((hh, ww))
    for _ in range(5200):
        cx, cy = rng.uniform(0, ww), rng.uniform(0, hh)
        ang = rng.normal(math.pi / 2, 0.55); L = rng.uniform(6, 13)
        t = rng.random()
        c0 = np.array([0.10, 0.18, 0.085]) * (0.8 + 0.4 * rng.random())
        c1 = np.array([0.20 + 0.08 * t, 0.34 + 0.08 * t, 0.16]) * (0.85 + 0.3 * rng.random())
        for s in np.linspace(0, 1, int(L * 1.5)):
            px = int(cx + math.cos(ang) * L * s); py = int(cy + math.sin(ang) * L * s)
            if 0 <= px < ww and 0 <= py < hh:
                img[py, px] = c0 * (1 - s) + c1 * s; hgt[py, px] = 0.002 * (0.5 + s)
    bc[sl][..., :3] = img; bc[sl][..., 3] = 1; hg[sl] = hgt; ro[sl] = 0.88

def paint_stone(bc, hg, ro):
    U, V, sl = region_grid("stone", 8)
    n = _vn(U * 9, V * 20, 41); m = _vn(U * 30, V * 60, 42)
    moss = _ss(0.55, 0.7, _vn(U * 6, V * 14, 43)) * _ss(0.4, 0.9, V)
    col = np.array([0.40, 0.38, 0.34]) * (0.8 + 0.35 * n[..., None]) * (0.92 + 0.12 * m[..., None])
    col = col * (1 - moss[..., None]) + np.array([0.20, 0.27, 0.12]) * moss[..., None]
    bc[sl][..., :3] = col; bc[sl][..., 3] = 1; hg[sl] = 0.003 * n + 0.001 * m; ro[sl] = 0.86 - 0.1 * moss

# ---- 3D sprays rendered into the slots
def _col_attr(me, name="Col"):
    a = me.color_attributes.get(name) or me.color_attributes.new(name, "FLOAT_COLOR", "POINT")
    return a

def spray_mesh(name, kind, seed):
    """A twig spray in local units: card width 1, height SLOT_H/SLOT_W, base at the bottom centre, tip up (+Y)."""
    rng = np.random.default_rng(seed)
    Hs = SLOT_H / SLOT_W
    verts, faces, cols = [], [], []
    def tri(a, b, c, ca, cb, cc):
        k = len(verts); verts.extend([a, b, c]); faces.append((k, k + 1, k + 2)); cols.extend([ca, cb, cc])
    def quad(a, b, c, d, col):
        k = len(verts); verts.extend([a, b, c, d]); faces.append((k, k + 1, k + 2, k + 3)); cols.extend([col] * 4)
    def lin(c): return tuple(s2l(x) for x in c) + (1.0,)
    twig = lin((0.30, 0.20, 0.12)); pale = lin((0.66, 0.56, 0.40))
    def curve(p0, ang, L, bend, n=12):
        pts = []; a = ang
        p = Vector(p0)
        for k in range(n + 1):
            pts.append(p.copy()); a += bend / n; p = p + Vector((math.cos(a), math.sin(a), 0)) * (L / n)
        return pts
    def stem(pts, w0, w1, col):
        for k in range(len(pts) - 1):
            d = (pts[k + 1] - pts[k]).normalized(); nrm = Vector((-d.y, d.x, 0))
            wa = w0 + (w1 - w0) * k / (len(pts) - 1); wb = w0 + (w1 - w0) * (k + 1) / (len(pts) - 1)
            quad(pts[k] - nrm * wa, pts[k + 1] - nrm * wb, pts[k + 1] + nrm * wb, pts[k] + nrm * wa, col)
    def needles(pts, spacing, Lmin, Lmax, spread, zjit=0.02):
        acc = 0.0
        for k in range(len(pts) - 1):
            seg = pts[k + 1] - pts[k]; L = seg.length; d = seg.normalized()
            acc += L
            while acc > spacing:
                acc -= spacing
                p = pts[k] + seg * rng.random()
                for side in (-1, 1):
                    a = math.atan2(d.y, d.x) + side * rng.uniform(spread[0], spread[1])
                    nl = rng.uniform(Lmin, Lmax)
                    dirn = Vector((math.cos(a), math.sin(a), 0)); perp = Vector((-dirn.y, dirn.x, 0))
                    tip = p + dirn * nl + Vector((0, 0, rng.uniform(-zjit, zjit)))
                    t = rng.random()
                    base_c = lin((0.09 + 0.03 * t, 0.18 + 0.04 * t, 0.085))
                    tip_c = lin((0.28 + 0.12 * t, 0.43 + 0.08 * t, 0.17 + 0.03 * t))
                    tri(p - perp * 0.0045, p + perp * 0.0045, tip, base_c, base_c, tip_c)
    base = Vector((0, -Hs / 2 + 0.03, 0))
    if kind in ("dense", "medium", "sparse", "broken"):
        dens = {"dense": 0.0052, "medium": 0.0075, "sparse": 0.011, "broken": 0.0075}[kind]
        nsec = {"dense": 9, "medium": 7, "sparse": 5, "broken": 5}[kind]
        Lm = Hs * (0.92 if kind != "broken" else 0.6)
        main = curve(base, math.pi / 2 + rng.uniform(-0.12, 0.12), Lm, rng.uniform(-0.25, 0.25))
        stem(main, 0.012, 0.004 if kind != "broken" else 0.009, twig)
        needles(main, dens, 0.10, 0.15, (0.6, 1.05))
        for s in range(nsec):
            t = 0.12 + 0.8 * s / max(1, nsec - 1)
            if kind == "broken" and t > 0.9:
                continue
            idx = int(t * (len(main) - 1)); p0 = main[idx]
            d = (main[min(idx + 1, len(main) - 1)] - main[max(idx - 1, 0)]).normalized()
            side = 1 if s % 2 else -1
            a = math.atan2(d.y, d.x) + side * rng.uniform(0.65, 0.95)
            L = (0.52 - 0.30 * t) * (1.1 if kind == "dense" else 1.0) * rng.uniform(0.85, 1.15)
            sec = curve(p0, a, L, -side * rng.uniform(0.2, 0.5), 8)
            stem(sec, 0.006, 0.002, twig)
            needles(sec, dens * 1.1, 0.085, 0.125, (0.55, 1.0))
        if kind == "broken":                                       # a pale split end where the twig snapped
            tip = main[-1]; d = (main[-1] - main[-2]).normalized(); nrm = Vector((-d.y, d.x, 0))
            tri(tip - nrm * 0.012, tip + nrm * 0.012, tip + d * 0.05 + nrm * 0.004, pale, pale, pale)
            tri(tip - nrm * 0.010, tip + nrm * 0.002, tip + d * 0.035 - nrm * 0.006, pale, pale, pale)
    elif kind == "leader":
        main = curve(base, math.pi / 2, Hs * 0.94, rng.uniform(-0.08, 0.08))
        stem(main, 0.016, 0.003, twig)
        needles(main, 0.005, 0.09, 0.13, (0.35, 0.9))
        for s in range(4):                                          # short laterals near the bottom
            p0 = main[2 + s]; side = 1 if s % 2 else -1
            sec = curve(p0, math.pi / 2 + side * 0.9, 0.18 - 0.03 * s, -side * 0.3, 6)
            stem(sec, 0.005, 0.002, twig); needles(sec, 0.007, 0.07, 0.1, (0.5, 0.9))
    else:                                                           # fern frond
        rach = curve(base, math.pi / 2 + rng.uniform(-0.1, 0.1), Hs * 0.93, rng.uniform(-0.3, 0.3), 16)
        stem(rach, 0.010, 0.002, lin((0.18, 0.26, 0.10)))
        npin = 21
        for s in range(npin):
            t = 0.08 + 0.88 * s / (npin - 1)
            idx = int(t * (len(rach) - 1)); p0 = rach[idx]
            d = (rach[min(idx + 1, len(rach) - 1)] - rach[max(idx - 1, 0)]).normalized()
            L = 0.40 * math.sin(math.pi * (t * 0.85 + 0.08)) ** 0.8
            for side in (-1, 1):
                a = math.atan2(d.y, d.x) + side * 1.05
                dirn = Vector((math.cos(a), math.sin(a), 0)); perp = Vector((-dirn.y, dirn.x, 0))
                w = 0.055 * (L / 0.4) + 0.012
                c0 = lin((0.09, 0.17, 0.06)); c1 = lin((0.20 + 0.06 * t, 0.33, 0.11))
                tri(p0 - perp * w * 0.3, p0 + perp * w * 0.3, p0 + dirn * L, c0, c0, c1)
                tri(p0 + dirn * L * 0.35 - perp * w, p0 + dirn * L * 0.35 + perp * w, p0 + dirn * L, c0, c0, c1)
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    a = _col_attr(me)
    a.data.foreach_set("color", np.array(cols, dtype=np.float32).ravel())
    ob = bpy.data.objects.new(name, me)
    return ob

def render_sprays(scene_main):
    sc = bpy.data.scenes.get("ATLAS") or bpy.data.scenes.new("ATLAS")
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            sc.render.engine = eng; break
        except TypeError:
            pass
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"; sc.view_settings.look = "None"
    sc.eevee.taa_render_samples = 16
    sc.render.resolution_x = SLOT_W * 2; sc.render.resolution_y = SLOT_H * 2; sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"; sc.render.image_settings.color_mode = "RGBA"
    sc.world = bpy.data.worlds.get("W_Atlas") or bpy.data.worlds.new("W_Atlas")
    sc.world.use_nodes = True; sc.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.0
    m = bpy.data.materials.get("M_SprayAlbedo") or bpy.data.materials.new("M_SprayAlbedo")
    m.use_nodes = True; nt = m.node_tree
    for n in list(nt.nodes): nt.nodes.remove(n)
    ca = nt.nodes.new("ShaderNodeVertexColor"); ca.layer_name = "Col"
    em = nt.nodes.new("ShaderNodeEmission"); out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(ca.outputs["Color"], em.inputs["Color"]); nt.links.new(em.outputs[0], out.inputs["Surface"])
    m.use_backface_culling = False
    cd = bpy.data.cameras.new("CAM_Atlas"); cd.type = "ORTHO"; cd.ortho_scale = SLOT_H / SLOT_W; cd.sensor_fit = "VERTICAL"
    cam = bpy.data.objects.new("CAM_Atlas", cd); sc.collection.objects.link(cam)
    cam.location = (0, 0, 5); sc.camera = cam
    hi = bpy.data.collections.get("HIGH") or bpy.data.collections.new("HIGH")
    if hi.name not in [c.name for c in scene_main.collection.children]:
        scene_main.collection.children.link(hi)
    if hi.name not in [c.name for c in sc.collection.children]:
        sc.collection.children.link(hi)
    out = {}
    for k, nm in enumerate(SLOTS):
        ob = spray_mesh("HI_Spray_" + nm, nm, 500 + k * 17)
        ob.data.materials.append(m)
        hi.objects.link(ob)
        ob.location = (k * 10.0, 0, 0)
    for k, nm in enumerate(SLOTS):
        cam.location = (k * 10.0, 0, 5)
        sc.render.filepath = os.path.join(RUNS, "atlas_" + nm + ".png")
        bpy.ops.render.render(write_still=True, scene=sc.name)
        img = bpy.data.images.load(sc.render.filepath, check_existing=False)
        a = np.array(img.pixels[:], dtype=np.float32).reshape(img.size[1], img.size[0], 4)
        bpy.data.images.remove(img)
        out[nm] = down2(a, SLOT_H, SLOT_W)
    hi.hide_render = True
    return out

def down2(a, h, w):
    """2x box downsample of a straight-alpha RGBA render, averaged premultiplied, returned straight."""
    pm = np.dstack([a[..., :3] * a[..., 3:4], a[..., 3:4]]).reshape(h, 2, w, 2, 4).mean(axis=(1, 3))
    rgb = np.where(pm[..., 3:4] > 1e-4, pm[..., :3] / np.maximum(pm[..., 3:4], 1e-4), 0)
    return np.dstack([np.clip(rgb, 0, 1), pm[..., 3]])

def dilate_rgb(arr, passes=12):
    """Bleed opaque colour into transparent texels so mips do not pull in black fringes (alpha untouched)."""
    rgb = arr[..., :3].copy(); a = arr[..., 3]; known = a > 0.02
    for _ in range(passes):
        acc = np.zeros_like(rgb); cnt = np.zeros(a.shape)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            k = np.roll(known, (dy, dx), (0, 1)); acc += np.roll(rgb, (dy, dx), (0, 1)) * k[..., None]; cnt += k
        new = (~known) & (cnt > 0)
        rgb[new] = acc[new] / cnt[new][:, None]; known = known | new
    arr[..., :3] = rgb
    return arr

def build_atlas():
    rng = np.random.default_rng(2026)
    bc = np.zeros((RES, RES, 4)); bc[..., :3] = (0.06, 0.09, 0.05)
    hg = np.zeros((RES, RES)); ro = np.full((RES, RES), 0.7)
    paint_bark(bc, hg, ro, "bark", False); paint_bark(bc, hg, ro, "dead", True)
    paint_mass(bc, hg, ro, rng); paint_stone(bc, hg, ro)
    sprays = render_sprays(bpy.context.scene)
    for nm, a in sprays.items():
        x0, y0, w, h = REG[nm]
        bc[y0:y0 + h, x0:x0 + w] = a
        ro[y0:y0 + h, x0:x0 + w] = 0.86
    bc = dilate_rgb(bc, 14)
    hb = hg.copy()
    for ax in (0, 1):
        hb = (np.roll(hb, 1, ax) + 2 * hb + np.roll(hb, -1, ax)) / 4
    k = 300.0                                          # pixels per metre, about the bark strip density
    dx = (np.roll(hb, -1, 1) - np.roll(hb, 1, 1)) * k / 2; dy = (np.roll(hb, -1, 0) - np.roll(hb, 1, 0)) * k / 2
    n = np.dstack([-dx, -dy, np.ones_like(dx)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    ao = np.clip(1 - np.maximum(0, -(hg - hb)) * 120, 0.6, 1)
    orm = np.dstack([ao, np.clip(ro, 0, 1), np.zeros_like(ro)])
    imgs = {}
    for name, arr, cs, alpha in (("T_Forest_A_1K_BC", bc, "sRGB", True), ("T_Forest_A_1K_N", n * 0.5 + 0.5, "Non-Color", False),
                                 ("T_Forest_A_1K_ORM", orm, "Non-Color", False)):
        img = bpy.data.images.get(name) or bpy.data.images.new(name, RES, RES, alpha=alpha)
        rgba = arr if arr.shape[2] == 4 else np.dstack([arr, np.ones((RES, RES))])
        img.pixels.foreach_set(rgba.astype(np.float32).ravel())
        img.filepath_raw = os.path.join(P_TEX, name + ".png"); img.file_format = "PNG"
        img.save(); img.colorspace_settings.name = cs; img.alpha_mode = "STRAIGHT" if alpha else "NONE"; img.reload()
        imgs[name] = img
    with open(os.path.join(P_TEX, "forest_A_textures.json"), "w") as f:
        json.dump({"res": RES, "regions": REG, "slots": SLOTS, "seeds": "spray seeds 500+17k, atlas rng 2026, bark 11-13/31-33, stone 41-43",
                   "alpha": "BC alpha = spray coverage (cutoff 0.5); RGB bled into transparent texels", "orm": "R occl, G rough, B metal 0"}, f, indent=1)
    return imgs

# ------------------------------------------------------------------ materials
def gltf_group():
    g = bpy.data.node_groups.get("glTF Material Output")
    if g is None:
        g = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        g.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
        g.interface.new_socket("Thickness", in_out="INPUT", socket_type="NodeSocketFloat")
    return g

def forest_material(name, imgs, cards, fade=1.0, unlit=False):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True; nt = m.node_tree
    for n in list(nt.nodes): nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    tb = nt.nodes.new("ShaderNodeTexImage"); tb.image = imgs["T_Forest_A_1K_BC"]
    to = nt.nodes.new("ShaderNodeTexImage"); to.image = imgs["T_Forest_A_1K_ORM"]
    tint = nt.nodes.new("ShaderNodeVertexColor"); tint.layer_name = "Tint"
    mul = nt.nodes.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"
    sock = lambda socks, i: next(x for x in socks if x.identifier == i)
    sock(mul.inputs, "Factor_Float").default_value = 1.0
    nt.links.new(tb.outputs["Color"], sock(mul.inputs, "A_Color")); nt.links.new(tint.outputs["Color"], sock(mul.inputs, "B_Color"))
    sep = nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(to.outputs["Color"], sep.inputs["Color"])
    alpha_sock = None
    if cards:
        rnd = nt.nodes.new("ShaderNodeMath"); rnd.operation = "ROUND"
        nt.links.new(tb.outputs["Alpha"], rnd.inputs[0]); alpha_sock = rnd.outputs[0]
    if fade < 1.0:
        fm = nt.nodes.new("ShaderNodeMath"); fm.operation = "MULTIPLY"; fm.inputs[1].default_value = fade
        if alpha_sock is not None:
            nt.links.new(alpha_sock, fm.inputs[0])
        else:
            fm.inputs[0].default_value = 1.0
        alpha_sock = fm.outputs[0]
    if unlit:
        em = nt.nodes.new("ShaderNodeEmission"); nt.links.new(sock(mul.outputs, "Result_Color"), em.inputs["Color"])
        if alpha_sock is not None:
            tr = nt.nodes.new("ShaderNodeBsdfTransparent"); mx = nt.nodes.new("ShaderNodeMixShader")
            nt.links.new(alpha_sock, mx.inputs[0]); nt.links.new(tr.outputs[0], mx.inputs[1]); nt.links.new(em.outputs[0], mx.inputs[2])
            nt.links.new(mx.outputs[0], out.inputs["Surface"])
        else:
            nt.links.new(em.outputs[0], out.inputs["Surface"])
    else:
        b = nt.nodes.new("ShaderNodeBsdfPrincipled")
        nt.links.new(sock(mul.outputs, "Result_Color"), b.inputs["Base Color"])
        nt.links.new(sep.outputs["Green"], b.inputs["Roughness"]); nt.links.new(sep.outputs["Blue"], b.inputs["Metallic"])
        grp = nt.nodes.new("ShaderNodeGroup"); grp.node_tree = gltf_group(); nt.links.new(sep.outputs["Red"], grp.inputs["Occlusion"])
        if not cards:
            tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = imgs["T_Forest_A_1K_N"]
            nm = nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
        if alpha_sock is not None:
            nt.links.new(alpha_sock, b.inputs["Alpha"])
        nt.links.new(b.outputs["BSDF"], out.inputs["Surface"])
    m.use_backface_culling = not cards
    return m

def principled(name, rgb, rough=0.8, emit=None, alpha=1.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True; b = m.node_tree.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*rgb, 1); b.inputs["Roughness"].default_value = rough
    b.inputs["Alpha"].default_value = alpha
    if emit:
        b.inputs["Emission Color"].default_value = (*emit[0], 1); b.inputs["Emission Strength"].default_value = emit[1]
    return m

# ------------------------------------------------------------------ mesh builder with uv, tint, wind and custom normals
class MB:
    def __init__(self):
        self.v, self.f, self.uv, self.tint, self.wind, self.nrm, self.mat = [], [], [], [], [], [], []
        self.keep_winding = False
    def vert(self, co, tint=(1, 1, 1), wind=0.0, nrm=None):
        self.v.append(Vector(co)); self.tint.append(tint); self.wind.append(wind); self.nrm.append(nrm)
        return len(self.v) - 1
    def face(self, idx, uvs, mat=0):
        self.f.append(tuple(idx)); self.uv.append([tuple(u) for u in uvs]); self.mat.append(mat)
    def tris(self):
        return sum(len(f) - 2 for f in self.f)
    def build(self, name, mats, coll):
        me = bpy.data.meshes.get(name) or bpy.data.meshes.new(name)
        me.clear_geometry()
        me.from_pydata([tuple(v) for v in self.v], [], self.f)
        me.materials.clear()
        for m in mats: me.materials.append(m)          # slots first: indices beyond the slot count are clamped
        uvl = me.uv_layers.new(name="UVMap")
        li = 0
        for pi, poly in enumerate(me.polygons):
            for k, l in enumerate(poly.loop_indices):
                uvl.data[l].uv = self.uv[pi][k]
            poly.material_index = self.mat[pi]
            poly.use_smooth = True
        bm = bmesh.new(); bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces if f.material_index == 0 and not self.keep_winding])
        bm.to_mesh(me); bm.free()
        ca = me.color_attributes.new("Tint", "FLOAT_COLOR", "POINT")
        ca.data.foreach_set("color", np.array([tuple(t) + (1.0,) for t in self.tint], dtype=np.float32).ravel())
        me.color_attributes.active_color = ca
        wa = me.attributes.new("_WIND", "FLOAT", "POINT"); wa.data.foreach_set("value", np.array(self.wind, dtype=np.float32))
        if any(n is not None for n in self.nrm):
            loops = []
            for poly in me.polygons:
                fn = poly.normal
                for vi in poly.vertices:
                    n = self.nrm[vi]; loops.append(tuple(n.normalized()) if n is not None else tuple(fn))
            me.normals_split_custom_set(loops)
        ob = bpy.data.objects.get(name) or bpy.data.objects.new(name, me)
        ob.data = me
        for c in ob.users_collection: c.objects.unlink(ob)
        coll.objects.link(ob)
        return ob

def ruv(key, u, v):
    x0, y0, w, h = REG[key]
    return ((x0 + 0.5 + u * (w - 1)) / RES, (y0 + 0.5 + v * (h - 1)) / RES)

def trunk(mb, path, radii, sides, key, wind_scale=0.0, mat=0, tint_base=0.75):
    """Tapered tube along path points with radii; bark UVs: u around, v up the full strip."""
    ztop = path[-1].z
    rings = []
    for k, (p, r) in enumerate(zip(path, radii)):
        ring = []
        for s in range(sides + 1):                       # duplicate seam column for clean UVs
            a = 2 * math.pi * s / sides
            co = p + Vector((math.cos(a) * r, math.sin(a) * r, 0))
            t = tint_base + (1 - tint_base) * min(1, p.z / 1.2)
            ring.append((mb.vert(co, (t, t, t), wind_scale * (p.z / max(ztop, 1e-3)) ** 2,
                                 Vector((math.cos(a), math.sin(a), 0.15))), s / sides, min(0.999, p.z / 3.4)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        for s in range(sides):
            a, b = rings[k][s], rings[k][s + 1]; c, d = rings[k + 1][s + 1], rings[k + 1][s]
            mb.face([a[0], b[0], c[0], d[0]], [ruv(key, a[1], a[2]), ruv(key, b[1], b[2]), ruv(key, c[1], c[2]), ruv(key, d[1], d[2])], mat)
    top = rings[-1]
    if radii[-1] > 0.004:
        tip = mb.vert(path[-1] + Vector((0, 0, radii[-1] * 1.5)), (1, 1, 1), wind_scale, Vector((0, 0, 1)))
        for s in range(sides):
            mb.face([top[s][0], top[s + 1][0], tip], [ruv(key, top[s][1], 0.99), ruv(key, top[s + 1][1], 0.99), ruv(key, (top[s][1] + top[s + 1][1]) / 2, 0.999)], mat)

def lean_path(height, n, rng, lean=0.08):
    ph1, ph2 = rng.uniform(0, 6.28, 2)
    pts = []
    for k in range(n):
        z = height * (k / (n - 1)) ** 1.0
        x = lean * math.sin(z / height * 2.4 + ph1) * (z / height); y = lean * 0.6 * math.sin(z / height * 3.7 + ph2) * (z / height)
        pts.append(Vector((x, y, z)))
    return pts

def bough(mb, root, azim, L, rng, lod, crown_c, mat_mass=0):
    """An opaque, flattened, drooping needle mass from the trunk outwards. Returns the bough's centreline."""
    d = Vector((math.cos(azim), math.sin(azim), 0)); side = Vector((-d.y, d.x, 0))
    secs = [0.0, 0.3, 0.65, 1.0] if lod == 0 else [0.0, 0.55, 1.0]
    wf = [0.45, 1.0, 1.0, 0.55] if lod == 0 else [0.5, 1.0, 0.6]
    tf = [0.6, 1.0, 0.9, 0.35] if lod == 0 else [0.6, 1.0, 0.4]
    ring_a = [90, 18, -54, -126, 162] if lod == 0 else [90, 0, -90, 180]
    wb = 0.62 * L + 0.10; tb = 0.24 * L + 0.06
    sag = 0.12 * L; up = 0.06 * L
    centre = []
    rings = []
    for k, s in enumerate(secs):
        c = root + d * (L * s + 0.02) + Vector((0, 0, -sag * math.sin(math.pi * s) + up * s * s - 0.02))
        centre.append(c)
        ring = []
        for a in ring_a:
            ar = math.radians(a)
            off = side * math.cos(ar) * wb * wf[k] * 0.5 + Vector((0, 0, math.sin(ar) * tb * tf[k] * (0.4 if math.sin(ar) > 0 else 0.6)))
            co = c + off
            shade = (0.42 + 0.58 * s) * (0.62 if math.sin(ar) < -0.3 else 1.0)
            outward = (co - crown_c); outward.z *= 0.35
            n = (outward.normalized() * 0.65 + Vector((0, 0, 0.55))) if outward.length > 1e-4 else Vector((0, 0, 1))
            ring.append((mb.vert(co, (shade, shade, shade), 0.15 + 0.85 * s, n), math.cos(ar) * 0.5 + 0.5, s))
        rings.append(ring)
    nr = len(ring_a)
    for k in range(len(rings) - 1):
        for q in range(nr):
            a, b = rings[k][q], rings[k][(q + 1) % nr]; c, e = rings[k + 1][(q + 1) % nr], rings[k + 1][q]
            mb.face([a[0], b[0], c[0], e[0]], [ruv("mass", a[1], a[2]), ruv("mass", b[1], b[2]), ruv("mass", c[1], c[2]), ruv("mass", e[1], e[2])], mat_mass)
    last = rings[-1]
    cap = [last[q][0] for q in range(nr)][::-1]; cuv = [ruv("mass", 0.5 + 0.3 * math.cos(2 * math.pi * q / nr), 0.98) for q in range(nr)][::-1]
    for q in range(1, nr - 1):                                  # fan of triangles: tangents need tris or quads
        mb.face([cap[0], cap[q], cap[q + 1]], [cuv[0], cuv[q], cuv[q + 1]], mat_mass)
    return centre, d

def card(mb, centre, along, length, width, tilt_deg, slot, crown_c, wind, mat_card=1, tint=1.0, roll=0.0):
    """One alpha-clipped spray quad: base at centre, pointing along (horizontal), pitched up by tilt."""
    a = Vector(along).normalized()
    tl = math.radians(tilt_deg)
    fwd = Vector((a.x * math.cos(tl), a.y * math.cos(tl), math.sin(tl)))
    side = Vector((-a.y, a.x, 0))
    if roll:
        side = (side * math.cos(roll) + Vector((0, 0, 1)) * math.sin(roll)).normalized()
    p0 = centre - side * width / 2; p1 = centre + side * width / 2
    p2 = p1 + fwd * length; p3 = p0 + fwd * length
    idx = []
    for p, w in ((p0, wind), (p1, wind), (p2, wind + 0.3), (p3, wind + 0.3)):
        o = p - crown_c; o.z *= 0.35
        n = o.normalized() * 0.6 + Vector((0, 0, 0.6)) if o.length > 1e-4 else Vector((0, 0, 1))
        idx.append(mb.vert(p, (tint, tint, tint), min(1.0, w), n))
    mb.face(idx, [ruv(slot, 0, 0), ruv(slot, 1, 0), ruv(slot, 1, 1), ruv(slot, 0, 1)], mat_card)

def build_pine(lod, mats, coll, name):
    rng = np.random.default_rng(7001)               # same seed for every LOD: same tree, fewer pieces
    mb = MB()
    path = lean_path(PINE_H * 0.97, 8 if lod == 0 else 5, np.random.default_rng(71), 0.07)
    radii = []
    for p in path:
        r = 0.105 * max(0.0, 1 - p.z / PINE_H) ** 0.85 + 0.010
        radii.append(r)
    path.insert(0, Vector((0, 0, 0))); radii.insert(0, 0.17)        # root flare
    if lod == 0:
        path.insert(1, Vector((0, 0, 0.10))); radii.insert(1, 0.125)
    trunk(mb, path, radii, 8 if lod == 0 else 6, "bark", 0.0, mat=0)
    if lod == 0:                                                     # one broken limb stub low on the stem
        a = 2.2; base = Vector((0, 0, 1.02)); d = Vector((math.cos(a), math.sin(a), 0.25)).normalized()
        trunk(mb, [base, base + d * 0.22], [0.028, 0.012], 5, "dead", 0.0, mat=0)
    crown_c = Vector((0, 0, PINE_H * 0.42))
    # whorls: uneven spacing, 2-4 boughs each, gaps left between them
    z = CROWN_BASE + 0.10; k = 0; whorls = []
    while z < PINE_H - 0.42:
        whorls.append(z); z += rng.uniform(0.20, 0.30); k += 1
    n_cards = 0
    for wi, z in enumerate(whorls):
        f = max(0.12, (1 - (z - CROWN_BASE) / (PINE_H - CROWN_BASE)) ** 0.85)
        nb = 5 if f > 0.6 else (4 if f > 0.35 else 3)
        rot = wi * 2.399 + rng.uniform(-0.3, 0.3)
        for b in range(nb):
            skip = rng.random() < (0.12 if f > 0.3 else 0.05)
            az = rot + b * 2 * math.pi / nb + rng.uniform(-0.35, 0.35)
            L = CROWN_R * 0.84 * f * rng.uniform(0.85, 1.10) * (1.0 + 0.10 * math.cos(az - 0.6))   # mild lee-side bias
            jit = rng.uniform(-0.05, 0.05)
            if skip:
                continue
            tr = path[min(range(len(path)), key=lambda q: abs(path[q].z - z))]
            root = Vector((tr.x, tr.y, z + jit))
            centre, d = bough(mb, root, az, L, rng, lod, crown_c)
            # spray cards: a fringe along the top and past the tip (fewer at LOD1)
            spots = [(0.35, 0.7, 24), (0.75, 0.85, 16), (1.0, 0.8, 8)] if lod == 0 else [(0.85, 1.0, 14)]
            for (s, ln, tilt) in spots:
                if lod == 0 and s == 0.45 and L < 0.35:
                    continue
                q = min(len(centre) - 1, int(round(s * (len(centre) - 1))))
                yaw = rng.uniform(-0.45, 0.45)
                along = Vector((d.x * math.cos(yaw) - d.y * math.sin(yaw), d.x * math.sin(yaw) + d.y * math.cos(yaw), 0))
                slot = ["dense", "medium", "sparse", "broken"][int(rng.integers(0, 4)) if rng.random() < 0.25 else (0 if f > 0.5 else 1)]
                cl = (0.26 + 0.44 * L) * ln * (1.12 if lod == 1 else 1.0)
                card(mb, centre[q] + Vector((0, 0, 0.03)) - along * cl * 0.25, along, cl, cl * 0.92, tilt + rng.uniform(-6, 6), slot, crown_c,
                     0.4 + 0.6 * s, tint=0.9 + 0.2 * s, roll=rng.uniform(-0.25, 0.25))
                n_cards += 1
    # the leader: two crossed vertical sprays for a soft spire
    top = path[-1]
    for k2 in range(2):
        a = Vector((math.cos(0.4 + k2 * math.pi / 2), math.sin(0.4 + k2 * math.pi / 2), 0))
        p0 = top + Vector((0, 0, -0.38)) - a * 0.17; p1 = top + Vector((0, 0, -0.38)) + a * 0.17
        idx = [mb.vert(p0, (1, 1, 1), 0.7, Vector((a.x, a.y, 0.6))), mb.vert(p1, (1, 1, 1), 0.7, Vector((a.x, a.y, 0.6))),
               mb.vert(p1 + Vector((0, 0, 0.56)), (1.05, 1.05, 1.05), 1.0, Vector((0, 0, 1))), mb.vert(p0 + Vector((0, 0, 0.56)), (1.05, 1.05, 1.05), 1.0, Vector((0, 0, 1)))]
        mb.face(idx, [ruv("leader", 0, 0), ruv("leader", 1, 0), ruv("leader", 1, 1), ruv("leader", 0, 1)], 1)
        n_cards += 1
    ob = mb.build(name, mats, coll)
    return ob, {"tris": mb.tris(), "cards": n_cards, "whorls": len(whorls)}

L2_SECTORS, L2_BANDS, L2_PCT = 8, 7, 85
L2_CONE = (1.099, -0.2914)   # radius (m) = a + b*z: fitted to L0's rendered outline (tier-tip envelope x 0.95, B02 rev 2026-12-16)

def build_pine_l2(mats, coll, name, ref):
    """Far opaque crown (doubles as the far shadow caster): one conical shell fitted to L0's outline, so the L1 -> L2
    switch keeps the shape. Radius follows L2_CONE (fitted to L0's rendered silhouette); round each ring it keeps L0's
    own lopsidedness (the 85th percentile of L0's card-vertex radius per sector, relative to the ring mean, held to
    +-15%). The top ring sits 0.3 m under the tip so the crown ends in a point. A 4-sided trunk below.
    (B02 revision 2026-12-16: replaces the stepped six-lump stack, which was wider at the base than L0.)"""
    mb = MB()
    path = [Vector((0, 0, 0)), Vector((0, 0, PINE_H * 0.5)), Vector((0, 0, PINE_H * 0.95))]
    trunk(mb, path, [0.12, 0.07, 0.02], 4, "bark", 0.0, mat=0)
    me = ref.data
    pts = set()
    for poly in me.polygons:
        if poly.material_index == 1:
            pts.update(poly.vertices)
    P = np.array([tuple(me.vertices[i].co) for i in pts])
    z0 = max(CROWN_BASE, float(np.percentile(P[:, 2], 1))); z1 = float(P[:, 2].max())
    az = np.mod(np.arctan2(P[:, 1], P[:, 0]), 2 * math.pi); rad = np.hypot(P[:, 0], P[:, 1])
    edges = np.linspace(z0, z1, L2_BANDS + 1)
    R = np.zeros((L2_BANDS, L2_SECTORS)); Z = np.zeros(L2_BANDS)
    for b in range(L2_BANDS):
        inb = (P[:, 2] >= edges[b]) & (P[:, 2] <= edges[b + 1])
        Z[b] = float(np.mean(P[inb, 2])) if inb.any() else 0.5 * (edges[b] + edges[b + 1])
        for k in range(L2_SECTORS):
            a0 = 2 * math.pi * k / L2_SECTORS - math.pi / L2_SECTORS
            ins = inb & (np.mod(az - a0, 2 * math.pi) < 2 * math.pi / L2_SECTORS)
            R[b, k] = float(np.percentile(rad[ins], L2_PCT)) if ins.sum() >= 3 else 0.0
        if (R[b] == 0).any():                              # empty sectors (a skipped bough): the ring's lower values
            R[b, R[b] == 0] = float(np.percentile(R[b, R[b] > 0], 30)) if (R[b] > 0).any() else 0.05
    R = 0.25 * np.roll(R, 1, 1) + 0.5 * R + 0.25 * np.roll(R, -1, 1)   # soften sector steps
    Z[-1] = min(Z[-1], z1 - 0.30)
    lop = np.clip(R / np.maximum(R.mean(1, keepdims=True), 1e-3), 0.85, 1.15)
    R = np.maximum((L2_CONE[0] + L2_CONE[1] * Z)[:, None] * lop, 0.04)
    rings = []
    for b in range(L2_BANDS):
        ring = []
        for k in range(L2_SECTORS):
            a = 2 * math.pi * k / L2_SECTORS
            co = Vector((math.cos(a) * R[b, k], math.sin(a) * R[b, k], Z[b]))
            shade = 0.45 + 0.55 * b / max(1, L2_BANDS - 1)
            ring.append(mb.vert(co, (shade, shade, shade), 0.5, Vector((math.cos(a), math.sin(a), 0.35))))
        rings.append(ring)
    tip = mb.vert(Vector((0, 0, z1)), (1, 1, 1), 0.8, Vector((0, 0, 1)))
    bot = mb.vert(Vector((0, 0, Z[0] + 0.06)), (0.4, 0.4, 0.4), 0.4, Vector((0, 0, -1)))
    S = L2_SECTORS
    for b in range(L2_BANDS - 1):
        v0, v1 = b / (L2_BANDS - 1) * 0.9 + 0.05, (b + 1) / (L2_BANDS - 1) * 0.9 + 0.05
        for k in range(S):
            a, c = rings[b][k], rings[b][(k + 1) % S]; d, e = rings[b + 1][(k + 1) % S], rings[b + 1][k]
            mb.face([a, c, d, e], [ruv("mass", k / S, v0), ruv("mass", (k + 1) / S, v0), ruv("mass", (k + 1) / S, v1), ruv("mass", k / S, v1)], 0)
    for k in range(S):
        a, c = rings[-1][k], rings[-1][(k + 1) % S]
        mb.face([a, c, tip], [ruv("mass", k / S, 0.95), ruv("mass", (k + 1) / S, 0.95), ruv("mass", 0.5, 0.99)], 0)
        a, c = rings[0][k], rings[0][(k + 1) % S]
        mb.face([c, a, bot], [ruv("mass", (k + 1) / S, 0.05), ruv("mass", k / S, 0.05), ruv("mass", 0.5, 0.01)], 0)
    return mb.build(name, mats, coll), {"tris": mb.tris(), "bands": L2_BANDS, "sectors": S, "pct": L2_PCT, "cone": L2_CONE, "z_tip": round(z1, 3),
                                        "z": [round(float(z), 3) for z in Z], "r_mean": [round(float(r), 3) for r in R.mean(1)]}

def build_snag(mats, coll, name):
    mb = MB(); rng = np.random.default_rng(7101)
    Hs = SNAG_H
    path = lean_path(Hs, 6, np.random.default_rng(72), 0.10)
    radii = [0.095 * max(0.0, 1 - p.z / Hs) ** 0.6 + 0.02 for p in path]
    path.insert(0, Vector((0, 0, 0))); radii.insert(0, 0.15)
    trunk(mb, path, radii, 7, "dead", 0.0, mat=0, tint_base=0.8)
    # jagged broken top: three splinters
    top = path[-1]
    for k in range(3):
        a = k * 2.1 + 0.3; off = Vector((math.cos(a), math.sin(a), 0)) * radii[-1] * 0.6
        trunk(mb, [top + off * 0.5, top + off + Vector((0, 0, 0.12 + 0.1 * k))], [radii[-1] * 0.55, 0.004], 3, "dead", 0.0, mat=0)
    # broken limbs: short spurs angled up, longer one low (the old dead tree's three branches, plus two stubs)
    for (zf, az, ln) in ((0.45, -0.9, 0.62), (0.60, 2.0, 0.48), (0.72, -0.5, 0.36), (0.34, 1.2, 0.18), (0.82, 2.8, 0.15)):
        tr = path[min(range(len(path)), key=lambda q: abs(path[q].z - zf * Hs))]
        base = Vector((tr.x, tr.y, zf * Hs)); d = Vector((math.cos(az), math.sin(az), 0.55)).normalized()
        mid = base + d * ln * 0.55 + Vector((0, 0, 0.04))
        trunk(mb, [base, mid, base + d * ln + Vector((0, 0, 0.08))], [0.03, 0.018, 0.006], 4, "dead", 0.0, mat=0)
    return mb.build(name, mats, coll), {"tris": mb.tris()}

def build_fern(mats, coll, name):
    """Base cover: an arching fern group round one mossy stone; stays under the old bush's 0.58 m."""
    mb = MB(); rng = np.random.default_rng(7201)
    cc = Vector((0, 0, 0.15))
    for k in range(9):
        az = k * 2 * math.pi / 9 + rng.uniform(-0.3, 0.3)
        d = Vector((math.cos(az), math.sin(az), 0)); side = Vector((-d.y, d.x, 0))
        L = rng.uniform(0.42, 0.58); w = L * 0.55
        # two-segment arching frond card: rises then droops
        p0 = Vector((0, 0, 0.02)) + d * 0.04; p1 = p0 + d * L * 0.5 + Vector((0, 0, L * 0.62)); p2 = p0 + d * L + Vector((0, 0, L * 0.38))
        ids = []
        for (p, v, wd) in ((p0, 0.0, 0.35), (p1, 0.5, 1.0), (p2, 1.0, 0.6)):
            for sgn in (-1, 1):
                co = p + side * sgn * w * 0.5 * wd
                o = co - cc
                ids.append((mb.vert(co, (0.7 + 0.3 * v,) * 3, 0.2 + 0.8 * v, o.normalized() * 0.5 + Vector((0, 0, 0.7))), 0.5 + sgn * 0.5 * wd, v))
        for q in (0, 2):
            a, b, c, e = ids[q], ids[q + 1], ids[q + 3], ids[q + 2]
            mb.face([a[0], b[0], c[0], e[0]], [ruv("fern", 0.5 + (a[1] - 0.5), a[2]), ruv("fern", 0.5 + (b[1] - 0.5), b[2]),
                                               ruv("fern", 0.5 + (c[1] - 0.5), c[2]), ruv("fern", 0.5 + (e[1] - 0.5), e[2])], 1)
    # a low mossy stone, partly under the fronds
    sides = 6; ring = []; top = mb.vert(Vector((0.16, -0.10, 0.17)), (1, 1, 1), 0, Vector((0, 0, 1)))
    for s in range(sides):
        a = 2 * math.pi * s / sides; r = 0.17 * rng.uniform(0.8, 1.2)
        ring.append(mb.vert(Vector((0.16 + math.cos(a) * r, -0.10 + math.sin(a) * r * 0.8, 0.0)), (0.85,) * 3, 0, Vector((math.cos(a), math.sin(a), 0.5))))
    mid = [mb.vert(Vector((0.16 + math.cos(2 * math.pi * s / sides + 0.4) * 0.12, -0.10 + math.sin(2 * math.pi * s / sides + 0.4) * 0.1, 0.11)),
                   (1, 1, 1), 0, Vector((math.cos(2 * math.pi * s / sides), math.sin(2 * math.pi * s / sides), 1.0))) for s in range(sides)]
    for s in range(sides):
        a, b = ring[s], ring[(s + 1) % sides]; c, e = mid[(s + 1) % sides], mid[s]
        mb.face([a, b, c, e], [ruv("stone", s / sides, 0.0), ruv("stone", (s + 1) / sides, 0.0), ruv("stone", (s + 1) / sides, 0.6), ruv("stone", s / sides, 0.6)], 0)
        mb.face([e, c, top], [ruv("stone", s / sides, 0.6), ruv("stone", (s + 1) / sides, 0.6), ruv("stone", 0.5, 1.0)], 0)
    return mb.build(name, mats, coll), {"tris": mb.tris()}

# ------------------------------------------------------------------ old proxies (v3_scenery.gd _tree and _edge, lit flat)
def prism(bm, x, y, r, z0, z1, sides, r_top=None, rot=0.0):
    rt = r if r_top is None else r_top
    vb = [bm.verts.new((x + math.cos(rot + 2 * math.pi * s / sides) * r, y + math.sin(rot + 2 * math.pi * s / sides) * r, z0)) for s in range(sides)]
    vt = [bm.verts.new((x + math.cos(rot + 2 * math.pi * s / sides) * rt, y + math.sin(rot + 2 * math.pi * s / sides) * rt, z1)) for s in range(sides)]
    for s in range(sides):
        bm.faces.new((vb[s], vb[(s + 1) % sides], vt[(s + 1) % sides], vt[s]))
    bm.faces.new(vt); bm.faces.new(vb[::-1])

def cone(bm, x, y, r, z0, z1, sides):
    vb = [bm.verts.new((x + math.cos(2 * math.pi * s / sides) * r, y + math.sin(2 * math.pi * s / sides) * r, z0)) for s in range(sides)]
    tip = bm.verts.new((x, y, z1))
    for s in range(sides):
        bm.faces.new((vb[s], vb[(s + 1) % sides], tip))
    bm.faces.new(vb[::-1])

def bar(bm, a, b, r, sides=6):
    d = (b - a); L = d.length
    if L < 1e-6: return
    m = Matrix.Translation(a) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    vb = [bm.verts.new(m @ Vector((math.cos(2 * math.pi * s / sides) * r, math.sin(2 * math.pi * s / sides) * r, 0))) for s in range(sides)]
    vt = [bm.verts.new(m @ Vector((math.cos(2 * math.pi * s / sides) * r, math.sin(2 * math.pi * s / sides) * r, L))) for s in range(sides)]
    for s in range(sides):
        bm.faces.new((vb[s], vb[(s + 1) % sides], vt[(s + 1) % sides], vt[s]))

def mixc(a, b, t):
    A = hexlin(a); B = hexlin(b); return tuple(A[i] + (B[i] - A[i]) * t for i in range(3))

def old_tree_mesh(t, name, cache):
    """Mesh in local metres (origin at the foot) for one old scenery piece; returns (mesh, materials)."""
    P = PXV * T; Hh = PXH * T
    kind = t["kind"]; v = t["v"]
    key = (kind, round(v, 3), round(t["h"], 2))
    if key in cache: return cache[key]
    bm = bmesh.new(); mats = []
    def mat(nm, rgb):
        m = bpy.data.materials.get(nm) or principled(nm, rgb, 0.85); return m
    if kind == 0:
        prism(bm, 0, 0, 2.6 * Hh, 0, 13 * P, 5); n_tr = len(bm.faces)
        for k in range(3):
            by = 9 + k * t["h"] * 0.2; w = (19 - k * 4.8) * (0.9 + v * 0.3); ty = by + t["h"] * 0.44
            cone(bm, 0, 0, w * Hh, by * P, ty * P, 7)
        for i, f in enumerate(bm.faces): f.material_index = 0 if i < n_tr else 1
        mats = [mat("M_Old_Trunk", hexlin("#45301f")), mat("M_Old_Pine_%02d" % int(v * 10), mixc("#3d5a35", "#4b5d34", int(v * 10) / 10))]
    elif kind == 1:
        top = Vector((0, 0, t["h"] * 0.8 * P)); bar(bm, Vector((0, 0, 0)), top, 1.9 * Hh)
        for b in ((0.45, -1, 10), (0.6, 1, 8), (0.72, -1, 6)):
            p0 = Vector((0, 0, t["h"] * 0.8 * b[0] * P)); p1 = p0 + SCR_R * b[1] * b[2] * Hh + Vector((0, 0, b[2] * 0.7 * P))
            bar(bm, p0, p1, 1.0 * Hh)
        mats = [mat("M_Old_Dead", hexlin("#3d3326"))]
    elif kind == 2:
        for b in ((-4, 4, 6), (4, 3.5, 5.5), (0, 7, 6)):
            bx = SCR_R * b[0] * Hh
            prism(bm, bx.x, bx.y, b[2] * Hh, max(0.0, (b[1] - b[2]) * P), (b[1] + b[2] * 0.8) * P, 6, b[2] * Hh * 0.55)
        mats = [mat("M_Old_Bush_%02d" % int(v * 10), mixc("#2c4127", "#394a2a", int(v * 10) / 10))]
    else:
        prism(bm, 0, 0, 5 * Hh, 0, 6 * P, 7); mats = [mat("M_Old_Stump", hexlin("#3a2b1c"))]
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(m)
    cache[key] = me
    return me

def fence_mesh():
    bm = bmesh.new(); WH = WALL_H * T; pw = 1.6 * PXH * T; N = N_YARD
    pts = set()
    for s in range(N):
        for (A, B) in (((s, 0), (s + 1, 0)), ((0, s), (0, s + 1)), ((s, N), (s + 1, N)), ((N, s), (N, s + 1))):
            pts.add(A); pts.add(B)
            for hh in (0.32, 0.62):
                bar(bm, g2b(*A, WH * hh), g2b(*B, WH * hh), 1.1 * PXH * T, 5)
    for (x, y) in pts:
        p = g2b(x, y)
        prism(bm, p.x, p.y, pw * SQ2, 0, WH * 0.85, 4, rot=math.pi / 4)
    me = bpy.data.meshes.new("OLD_Fence"); bm.to_mesh(me); bm.free()
    me.materials.append(principled("M_Old_Fence", hexlin("#5d4832"), 0.85))
    return me

def ground_mesh():
    """Yard soil inside, the band's own colours outside (scenery.gd _outside), one quad per tile."""
    N = N_YARD; verts, faces, cols = [], [], []
    for j in range(-BAND - 2, N + BAND + 2):
        for i in range(-BAND - 2, N + BAND + 2):
            inside = 0 <= i < N and 0 <= j < N
            dx = -i if i < 0 else (i - N + 1 if i >= N else 0); dy = -j if j < 0 else (j - N + 1 if j >= N else 0); d = max(dx, dy)
            h = hash2(i + 400, j + 77)
            if inside:
                c = mixc("#6e4630", "#65402c", hash2(i, j))
            elif d > BAND:
                c = hexlin("#151a12")
            elif d == 1:
                c = hexlin("#342d21") if h < 0.5 else hexlin("#2f2a1e")
            else:
                a = mixc("#1f2518", "#262c1b", h); b = hexlin("#171c13"); t = max(0, min(1, (d - 2) / 6))
                c = tuple(a[q] + (b[q] - a[q]) * t for q in range(3))
            k = len(verts)
            verts += [tuple(g2b(i, j, -0.002)), tuple(g2b(i + 1, j, -0.002)), tuple(g2b(i + 1, j + 1, -0.002)), tuple(g2b(i, j + 1, -0.002))]
            faces.append((k, k + 3, k + 2, k + 1)); cols += [c + (1.0,)] * 4
    me = bpy.data.meshes.new("STAGE_Ground"); me.from_pydata(verts, [], faces)
    a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", np.array(cols, dtype=np.float32).ravel())
    m = bpy.data.materials.get("M_Ground_Tiles") or bpy.data.materials.new("M_Ground_Tiles")
    m.use_nodes = True; nt = m.node_tree; b = nt.nodes.get("Principled BSDF")
    vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
    nz = nt.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 1.2
    mr = nt.nodes.new("ShaderNodeMapRange"); mr.inputs["To Min"].default_value = 0.8; mr.inputs["To Max"].default_value = 1.15
    nt.links.new(nz.outputs["Fac"], mr.inputs["Value"])
    mul = nt.nodes.new("ShaderNodeVectorMath"); mul.operation = "SCALE"
    nt.links.new(vc.outputs["Color"], mul.inputs[0]); nt.links.new(mr.outputs["Result"], mul.inputs["Scale"])
    nt.links.new(mul.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = 0.9
    me.materials.append(m)
    return me

# ------------------------------------------------------------------ scene
def coll(name, parent=None):
    c = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    par = parent or bpy.context.scene.collection
    if c.name not in [x.name for x in par.children]: par.children.link(c)
    return c

def link(ob, c):
    for u in ob.users_collection: u.objects.unlink(ob)
    c.objects.link(ob); return ob

def actor(name, x, y, rgb, c):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.2, radius2=0.24, depth=1.4, matrix=Matrix.Translation((0, 0, 0.7)))
    bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.19, matrix=Matrix.Translation((0, 0, 1.6)))
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    me.materials.append(principled("M_" + name, rgb, 0.75))
    ob = link(bpy.data.objects.new(name, me), c); ob.location = g2b(x, y); return ob

# actors used for the fade emulation and overlap review (game tile coordinates)
WHO = [("P_Soldier", 9.5, 14.6, "#6b6a3a"), ("P_Second", 12.6, 13.2, "#5f6a3e"), ("P_Third", 14.6, 9.5, "#6b6a3a"),
       ("P_Corner", 15.4, 15.3, "#6b6a3a"), ("P_West", 5.5, 15.5, "#5f6a3e"), ("R_Raider_E", 17.4, 11.5, "#7a3a2c"),
       ("R_Raider_S", 11.2, 17.4, "#7a3a2c")]

CLOSE_O = Vector((300.0, 0.0, 0.0))

def build_scene():
    sc = bpy.context.scene
    for ob in list(bpy.data.objects): bpy.data.objects.remove(ob)
    C = {n: coll(n) for n in ("REF", "HIGH", "PROXY", "EXPORT", "STAGE", "OLD_FOREST", "NEW_FOREST", "NEW_FOREST_FAR", "ACTORS",
                              "TEST", "LIGHT_NEUTRAL", "LIGHT_DUSK", "WIRE")}
    imgs = build_atlas()
    mo = forest_material("M_Forest_Opaque", imgs, False); mc = forest_material("M_Forest_Cards", imgs, True)
    mof = forest_material("M_Forest_Opaque_FADE", imgs, False, fade=0.32); mcf = forest_material("M_Forest_Cards_FADE", imgs, True, fade=0.32)
    mou = forest_material("M_Forest_Opaque_UNLIT", imgs, False, unlit=True); mcu = forest_material("M_Forest_Cards_UNLIT", imgs, True, unlit=True)
    for m in (mof, mcf, mou, mcu): m.use_fake_user = True
    stats = {}
    l0, stats["YD_Pine_A_LOD0"] = build_pine(0, [mo, mc], C["EXPORT"], "YD_Pine_A_LOD0")
    l1, stats["YD_Pine_A_LOD1"] = build_pine(1, [mo, mc], C["EXPORT"], "YD_Pine_A_LOD1")
    l2, stats["YD_Pine_A_LOD2"] = build_pine_l2([mo], C["EXPORT"], "YD_Pine_A_LOD2", l0)
    sn, stats["YD_Snag_A_LOD0"] = build_snag([mo], C["EXPORT"], "YD_Snag_A_LOD0")
    fe, stats["YD_FernClump_A_LOD0"] = build_fern([mo, mc], C["EXPORT"], "YD_FernClump_A_LOD0")
    far, stats["YD_Pine_A_FAR"] = build_far_card(l0, imgs, C)
    for o in (l0, l1, l2, sn, fe, far):
        o.location = (0, -600, 0)
    sc_tag = {"pine_h_m": PINE_H, "crown_r_m": CROWN_R, "crown_base_m": CROWN_BASE, "snag_h_m": SNAG_H}
    # stage
    link(bpy.data.objects.new("STAGE_Ground", ground_mesh()), C["STAGE"])
    link(bpy.data.objects.new("STAGE_Fence", fence_mesh()), C["STAGE"])
    bmf = bmesh.new(); bmesh.ops.create_grid(bmf, x_segments=1, y_segments=1, size=400.0)
    for v in bmf.verts: v.co.z = -0.02
    mef = bpy.data.meshes.new("STAGE_Far"); bmf.to_mesh(mef); bmf.free(); mef.materials.append(principled("M_Ground_Far", hexlin("#151a12"), 0.95))
    link(bpy.data.objects.new("STAGE_Far", mef), C["STAGE"]).location = g2b(N_YARD / 2, N_YARD / 2)
    for (nm, x, y, col) in WHO:
        actor(nm, x, y, hexlin(col), C["ACTORS"])
    who = [(x, y) for (_, x, y, _) in WHO]
    back, front = gen_forest()
    cache = {}; placed = []
    for t in back + front:
        f = fades(t, who)
        # old
        me = old_tree_mesh(t, "OLD_%d_%d" % (t["kind"], len(cache)), cache)
        o = link(bpy.data.objects.new("OLD_T_%d_%d" % (t["i"], t["j"]), me), C["OLD_FOREST"]); o.location = g2b(t["x"], t["y"])
        if f:
            for k, s in enumerate(o.material_slots):
                s.link = "OBJECT"; s.material = principled(me.materials[k].name + "_FADE", tuple(me.materials[k].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value)[:3], 0.85, alpha=0.32)
        # new
        rot = (int(hash2(t["i"] + 900, t["j"] + 31) * 4) % 4) * math.pi / 2
        if t["kind"] == 0:
            sy = (9 + 0.84 * t["h"]) / (9 + 0.84 * H_REF); sxy = (0.9 + 0.3 * t["v"]) / (0.9 + 0.3 * V_REF)
            for src, cname in ((l1, "NEW_FOREST"), (far if t["d"] >= 5 else l1, "NEW_FOREST_FAR")):
                n = link(bpy.data.objects.new("NEW_T_%s_%d_%d" % (cname[-3:], t["i"], t["j"]), src.data), C[cname])
                n.location = g2b(t["x"], t["y"]); n.scale = (sxy, sxy, sy)
                n.rotation_euler = (0, 0, rot if src is l1 else 0.0)
                if f:
                    for k, s in enumerate(n.material_slots):
                        s.link = "OBJECT"; s.material = mof if k == 0 else mcf
                        if src is far: s.material = bpy.data.materials["M_Far_FADE"]
                if src is far:   # the far card casts no shadow of its own: L2 under it, shadow only (never seen)
                    sc = link(bpy.data.objects.new("NEW_T_SHD_%d_%d" % (t["i"], t["j"]), l2.data), C[cname])
                    sc.location = n.location; sc.scale = n.scale; sc.rotation_euler = (0, 0, rot)
                    sc.visible_camera = False; sc.visible_diffuse = False; sc.visible_glossy = False
                    sc.visible_transmission = False; sc.visible_volume_scatter = False; sc.visible_shadow = True
                    n.visible_shadow = False
        else:
            src = sn if t["kind"] == 1 else (fe if t["kind"] == 2 else None)
            if src is None:
                for cname in ("NEW_FOREST", "NEW_FOREST_FAR"):
                    link(bpy.data.objects.new("NEW_STUMP_%s_%d_%d" % (cname[-3:], t["i"], t["j"]), me), C[cname]).location = g2b(t["x"], t["y"])
            else:
                for cname in ("NEW_FOREST", "NEW_FOREST_FAR"):
                    n = link(bpy.data.objects.new("NEW_K%d_%s_%d_%d" % (t["kind"], cname[-3:], t["i"], t["j"]), src.data), C[cname])
                    n.location = g2b(t["x"], t["y"]); n.rotation_euler = (0, 0, rot)
                    if t["kind"] == 1:
                        n.scale = (1, 1, (0.8 * t["h"]) / (0.8 * (56 + 0.965 * 30)))
                    if f and t["kind"] == 1:
                        n.material_slots[0].link = "OBJECT"; n.material_slots[0].material = mof
        placed.append({k: t[k] for k in ("i", "j", "x", "y", "kind", "v", "h", "d", "front")} | {"fades": f})
    # close row: old pine, L0, L1, L2, far card, old snag, new snag, old bush, fern, actor
    row = [("old_pine", None), ("l0", l0), ("l1", l1), ("l2", l2), ("far", far), ("old_snag", None), ("snag", sn), ("old_bush", None), ("fern", fe)]
    tref = {"x": 0, "y": 0, "v": V_REF, "h": H_REF, "d": 3, "front": True}
    for k, (nm, src) in enumerate(row):
        p = CLOSE_O + SCR_R * (k - 4.5) * 2.05
        if src is None:
            kind = {"old_pine": 0, "old_snag": 1, "old_bush": 2}[nm]
            me = old_tree_mesh(dict(tref, kind=kind, v=0.965 if kind == 1 else V_REF, h=56 + 0.965 * 30 if kind == 1 else H_REF), "OLDC_" + nm, cache)
            o = link(bpy.data.objects.new("CLOSE_" + nm, me), C["TEST"])
        else:
            o = link(bpy.data.objects.new("CLOSE_" + nm, src.data), C["TEST"])
        o.location = p
        if nm in ("l0", "l1", "l2", "snag", "fern"):
            w = link(bpy.data.objects.new("WIRE_" + nm, src.data), C["WIRE"]); w.location = p
            md = w.modifiers.new("w", "WIREFRAME"); md.thickness = 0.006; md.use_replace = True
            for s in w.material_slots:
                s.link = "OBJECT"; s.material = principled("M_Wire", (0, 0, 0), 1.0, emit=((0.15, 0.95, 1.0), 2.5))
    actor("CLOSE_Actor", 0, 0, hexlin("#6b6a3a"), C["TEST"]).location = CLOSE_O + SCR_R * (9 - 4.5) * 2.05
    # lights
    def sun(name, col, strength, elev, az, angle, c):
        ld = bpy.data.lights.new(name, "SUN"); ld.color = col; ld.energy = strength; ld.angle = math.radians(angle)
        ob = link(bpy.data.objects.new(name, ld), c)
        a = math.radians(az); e = math.radians(elev)
        ob.rotation_euler = (-Vector((-math.cos(a) * math.cos(e), -math.sin(a) * math.cos(e), math.sin(e)))).to_track_quat("-Z", "Y").to_euler()
    sun("KEY_Neutral", (1, 1, 1), 3.2, 50.0, 20.0, 4.0, C["LIGHT_NEUTRAL"])
    sun("KEY_Dusk", kelvin_lin(3800), 5.0, 26.0, 20.0, 3.0, C["LIGHT_DUSK"])
    C["REF"]["note"] = "current.png and version-4.png are viewed beside the viewport, never rendered or exported"
    return stats, placed, sc_tag

def build_far_card(l0, imgs, C):
    """Render LOD0 (unlit albedo, alpha) from the game camera, put it on a camera-facing quad through the foot."""
    sc = bpy.context.scene
    tmp = bpy.data.objects.new("TMP_Impostor", l0.data); sc.collection.objects.link(tmp)
    tmp.location = (0, 0, 0)
    for k, s in enumerate(tmp.material_slots):
        s.link = "OBJECT"; s.material = bpy.data.materials["M_Forest_Opaque_UNLIT" if k == 0 else "M_Forest_Cards_UNLIT"]
    cam_d = bpy.data.cameras.new("CAM_Imp"); cam_d.type = "ORTHO"
    cam = bpy.data.objects.new("CAM_Imp", cam_d); sc.collection.objects.link(cam)
    cam.location = CAM_DIR * 40; cam.rotation_euler = (-CAM_DIR).to_track_quat("-Z", "Y").to_euler()
    bpy.context.view_layer.update()
    R = cam.matrix_world.to_3x3(); right = R.col[0]; up = R.col[1]
    pts = [tmp.matrix_world @ v.co for v in l0.data.vertices]
    us = [p.dot(right) for p in pts]; vs = [p.dot(up) for p in pts]
    u0, u1, v0, v1 = min(us) - 0.04, max(us) + 0.04, min(vs) - 0.04, max(vs) + 0.04
    wm, hm = u1 - u0, v1 - v0
    cam.location = right * (u0 + u1) / 2 + up * (v0 + v1) / 2 + CAM_DIR * 40
    cam_d.ortho_scale = max(wm, hm); cam_d.sensor_fit = "VERTICAL" if hm >= wm else "HORIZONTAL"
    cam_d.clip_start = 0.1; cam_d.clip_end = 150
    RH = 512; RW = int(math.ceil(wm / hm * RH / 32.0)) * 32
    old = (sc.render.resolution_x, sc.render.resolution_y, sc.render.film_transparent, sc.camera, sc.view_settings.view_transform)
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            sc.render.engine = eng; break
        except TypeError:
            pass
    hidden = [c for c in bpy.data.collections if c.name in ("STAGE", "OLD_FOREST", "NEW_FOREST", "NEW_FOREST_FAR", "ACTORS", "TEST", "WIRE", "HIGH", "EXPORT", "PROXY")]
    for c in hidden: c.hide_render = True
    sc.world = bpy.data.worlds.get("W_Atlas"); sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"; sc.eevee.taa_render_samples = 32
    # fit the render aspect to the card: 256 wide x 512 high pixels, scale chosen so the tree fills the height
    ortho = hm
    cam_d.sensor_fit = "VERTICAL"; cam_d.ortho_scale = ortho
    sc.render.resolution_x = RW * 2; sc.render.resolution_y = RH * 2; sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"; sc.render.image_settings.color_mode = "RGBA"
    sc.camera = cam
    path = os.path.join(RUNS, "impostor_pine_A.png"); sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    for c in hidden: c.hide_render = False
    sc.render.resolution_x, sc.render.resolution_y, sc.render.film_transparent, sc.camera, sc.view_settings.view_transform = old
    img = bpy.data.images.load(path, check_existing=False)
    a = np.array(img.pixels[:], dtype=np.float32).reshape(RH * 2, RW * 2, 4); bpy.data.images.remove(img)
    arr = dilate_rgb(down2(a, RH, RW), 10)
    fimg = bpy.data.images.new("T_Pine_A_FAR_BC", RW, RH, alpha=True)
    fimg.pixels.foreach_set(arr.astype(np.float32).ravel()); fimg.filepath_raw = os.path.join(P_TEX, "T_Pine_A_FAR_BC.png")
    fimg.file_format = "PNG"; fimg.save(); fimg.alpha_mode = "STRAIGHT"; fimg.reload()
    bpy.data.objects.remove(tmp); bpy.data.objects.remove(cam)
    # card: plane through the foot, perpendicular to the view; its width covers the rendered frame width
    half_w = ortho * RW / RH / 2; half_h = ortho / 2; uc = (u0 + u1) / 2; vc = (v0 + v1) / 2
    ys, xs = np.nonzero(arr[..., 3] >= 0.5)
    px = np.stack([(xs + 0.5) / RW, (ys + 0.5) / RH], 1)          # texel centres in uv (v up)
    pad = np.array([1.0 / RW, 1.0 / RH])
    pts = np.concatenate([px + pad * np.array(o) for o in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    dirs = [(0, -1), (0.6, -0.8), (1, 0), (0.9, 0.44), (0.42, 0.91), (-0.42, 0.91), (-0.9, 0.44), (-1, 0), (-0.6, -0.8)]
    dirs = sorted([np.array(d) / np.linalg.norm(d) for d in dirs], key=lambda n: math.atan2(n[1], n[0]))
    lim = [float((pts @ n).max()) for n in dirs]
    poly = []
    for k in range(len(dirs)):
        n1, d1, n2, d2 = dirs[k], lim[k], dirs[(k + 1) % len(dirs)], lim[(k + 1) % len(dirs)]
        p = np.linalg.solve(np.array([n1, n2]), np.array([d1, d2]))
        if not poly or np.linalg.norm(p - poly[-1]) > 1e-4: poly.append(p)
    if np.linalg.norm(poly[0] - poly[-1]) < 1e-4: poly.pop()
    mb = MB(); mb.keep_winding = True
    nrm = Vector((CAM_DIR.x, CAM_DIR.y, 0)).normalized() * 0.5 + Vector((0, 0, 0.8))
    ids = []
    for (pu, pv) in poly:
        co = right * (uc - half_w + pu * 2 * half_w) + up * (vc - half_h + pv * 2 * half_h)
        ids.append(mb.vert(co, (1, 1, 1), 0.6 * pv, nrm))
    mb.face(ids, [tuple(p) for p in poly], 0)
    poly_cover = float(len(xs)) / (RW * RH)
    m = bpy.data.materials.get("M_Pine_Far") or bpy.data.materials.new("M_Pine_Far")
    m.use_nodes = True; nt = m.node_tree
    for n in list(nt.nodes): nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial"); b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = fimg; t.extension = "CLIP"
    rnd = nt.nodes.new("ShaderNodeMath"); rnd.operation = "ROUND"
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"]); nt.links.new(t.outputs["Alpha"], rnd.inputs[0])
    nt.links.new(rnd.outputs[0], b.inputs["Alpha"]); b.inputs["Roughness"].default_value = 0.8
    nt.links.new(b.outputs["BSDF"], out.inputs["Surface"]); m.use_backface_culling = False
    mf = m.copy(); mf.name = "M_Far_FADE"; mf.use_fake_user = True
    nf = mf.node_tree; mm = nf.nodes.new("ShaderNodeMath"); mm.operation = "MULTIPLY"; mm.inputs[1].default_value = 0.32
    r2 = next(n for n in nf.nodes if n.type == "MATH" and n.operation == "ROUND"); bb = next(n for n in nf.nodes if n.type == "BSDF_PRINCIPLED")
    nf.links.new(r2.outputs[0], mm.inputs[0]); nf.links.new(mm.outputs[0], bb.inputs["Alpha"])
    ob = mb.build("YD_Pine_A_FAR", [m], C["EXPORT"])
    me = ob.data
    for p in me.polygons: p.use_smooth = True
    return ob, {"tris": len(poly) - 2, "vertices": len(poly), "texture": [RW, RH], "frame_m": [round(2 * half_w, 3), round(2 * half_h, 3)],
               "alpha_cover_of_frame": round(poly_cover, 3)}

# ------------------------------------------------------------------ camera / renders / measurements
def camera(focus, zoom, ortho=None):
    zn = zoom_numbers(zoom)
    cd = bpy.data.cameras.get("CAM_Game") or bpy.data.cameras.new("CAM_Game")
    cd.type = "ORTHO"; cd.ortho_scale = ortho or zn["ortho_m"]; cd.sensor_fit = "HORIZONTAL"; cd.clip_start = 0.1; cd.clip_end = 200
    cam = bpy.data.objects.get("CAM_Game") or bpy.data.objects.new("CAM_Game", cd)
    if cam.name not in bpy.context.scene.collection.objects: bpy.context.scene.collection.objects.link(cam)
    cam.location = focus + 60 * CAM_DIR; cam.rotation_euler = (-CAM_DIR).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam; bpy.context.view_layer.update()
    return cam, zn

def setup(light):
    sc = bpy.context.scene
    for nm, on in (("LIGHT_NEUTRAL", light == "neutral"), ("LIGHT_DUSK", light == "dusk")):
        bpy.data.collections[nm].hide_render = not on
    if sc.world is None or sc.world.name == "W_Atlas":
        sc.world = bpy.data.worlds.get("WORLD_Review") or bpy.data.worlds.new("WORLD_Review")
    w = sc.world; w.use_nodes = True; bg = w.node_tree.nodes["Background"]
    if light == "neutral":
        bg.inputs["Color"].default_value = (1, 1, 1, 1); bg.inputs["Strength"].default_value = 0.55
    else:
        bg.inputs["Color"].default_value = (*kelvin_lin(7500), 1); bg.inputs["Strength"].default_value = 0.32

def render_settings(transparent=False):
    sc = bpy.context.scene
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            sc.render.engine = eng; break
        except TypeError:
            pass
    sc.render.resolution_x = W; sc.render.resolution_y = H; sc.render.resolution_percentage = 100
    sc.render.film_transparent = transparent; sc.render.use_motion_blur = False
    sc.eevee.taa_render_samples = 64
    sc.view_settings.view_transform = "Standard"; sc.view_settings.look = "None"; sc.view_settings.exposure = 0
    sc.render.image_settings.file_format = "PNG"; sc.render.image_settings.color_mode = "RGBA" if transparent else "RGB"

FOCUS = g2b(16.0, 16.0)                         # the yard's south-east corner: both near fences and the front band
RENDERS = [
    # name, focus, zoom or ortho, light, visible collections, transparent
    ("forest_old_dusk_z100", "fence", 1.0, "dusk", ("STAGE", "OLD_FOREST", "ACTORS"), False),
    ("forest_new_dusk_z100", "fence", 1.0, "dusk", ("STAGE", "NEW_FOREST", "ACTORS"), False),
    ("forest_new_neutral_z100", "fence", 1.0, "neutral", ("STAGE", "NEW_FOREST", "ACTORS"), False),
    ("forest_old_dusk_z070", "fence", 0.7, "dusk", ("STAGE", "OLD_FOREST", "ACTORS"), False),
    ("forest_new_dusk_z070", "fence", 0.7, "dusk", ("STAGE", "NEW_FOREST_FAR", "ACTORS"), False),
    ("forest_new_dusk_z140", "fence", 1.4, "dusk", ("STAGE", "NEW_FOREST", "ACTORS"), False),
    ("close_dusk", "close", 22.0, "dusk", ("TEST",), False),
    ("close_neutral", "close", 22.0, "neutral", ("TEST",), False),
    ("close_alpha", "close", 22.0, "neutral", ("TEST",), True),
    ("close_wire", "close", 22.0, "neutral", ("TEST", "WIRE"), False),
    ("detail_pine_l0", "row:1", 4.6, "dusk", ("TEST",), False),
    ("detail_fern", "row:8", 1.6, "neutral", ("TEST",), False),
]
ALLC = ("STAGE", "OLD_FOREST", "NEW_FOREST", "NEW_FOREST_FAR", "ACTORS", "TEST", "WIRE", "HIGH", "EXPORT", "PROXY")

def show(cols):
    for c in ALLC:
        if c in bpy.data.collections: bpy.data.collections[c].hide_render = c not in cols

def do_renders():
    log = []
    for (name, area, z, light, cols, transp) in RENDERS:
        if ONLY and name not in ONLY: continue
        render_settings(transp); setup(light); show(cols)
        if area == "fence":
            cam, zn = camera(FOCUS, z)
        elif area.startswith("row:"):
            k = int(area[4:]); pos = CLOSE_O + SCR_R * (k - 4.5) * 2.05
            cam, zn = camera(pos + Vector((0, 0, 1.4 if k < 8 else 0.15)), 1.0, ortho=z)
        else:
            cam, zn = camera(CLOSE_O + Vector((0, 0, 1.4)), 1.0, ortho=z)
        t0 = time.time(); bpy.context.scene.render.filepath = os.path.join(RUNS, name + ".png")
        bpy.ops.render.render(write_still=True)
        log.append({"name": name, "zoom": z if area == "fence" else None, "ortho_m": round(cam.data.ortho_scale, 3), "light": light,
                    "collections": cols, "seconds": round(time.time() - t0, 2)})
        print("RENDERED", name, log[-1]["seconds"])
    show(("STAGE", "NEW_FOREST", "ACTORS")); render_settings(False); setup("dusk"); camera(FOCUS, 1.0)
    return log

# --- measurements: projected silhouettes, blind spots, overdraw
def proj(cam, p):
    co = world_to_camera_view(bpy.context.scene, cam, p); return (co.x * W, (1 - co.y) * H)

def hull(pts):
    pts = sorted(set((round(x, 3), round(y, 3)) for x, y in pts))
    if len(pts) < 3: return pts
    def cr(o, a, b): return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, up = [], []
    for p in pts:
        while len(lo) >= 2 and cr(lo[-2], lo[-1], p) <= 0: lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(up) >= 2 and cr(up[-2], up[-1], p) <= 0: up.pop()
        up.append(p)
    return lo[:-1] + up[:-1]

def area(poly):
    return abs(sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1] for i in range(len(poly)))) / 2 if len(poly) > 2 else 0.0

def clip_rect(poly, x0, y0, x1, y1):
    def clip(p, inside, inter):
        out = []
        for i in range(len(p)):
            a, b = p[i - 1], p[i]
            if inside(b):
                if not inside(a): out.append(inter(a, b))
                out.append(b)
            elif inside(a): out.append(inter(a, b))
        return out
    def ix(x): return lambda a, b: (x, a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0]))
    def iy(y): return lambda a, b: (a[0] + (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]), y)
    for ins, inter in ((lambda p: p[0] >= x0, ix(x0)), (lambda p: p[0] <= x1, ix(x1)), (lambda p: p[1] >= y0, iy(y0)), (lambda p: p[1] <= y1, iy(y1))):
        poly = clip(poly, ins, inter)
        if not poly: return []
    return poly

def measure(placed):
    cam, zn = camera(FOCUS, 1.0)
    bpy.context.view_layer.update()
    hulls = {"old": [], "new": []}
    fronts = [t for t in placed if t["front"] and t["kind"] < 2]
    for t in fronts:
        for key, prefix in (("old", "OLD_T_%d_%d"), ("new", "NEW_T_EST_%d_%d" if False else None)):
            if key == "old":
                ob = bpy.data.objects["OLD_T_%d_%d" % (t["i"], t["j"])]
            else:
                ob = bpy.data.objects.get("NEW_T_EST_%d_%d" % (t["i"], t["j"])) or bpy.data.objects.get("NEW_K1_EST_%d_%d" % (t["i"], t["j"]))
            mw = ob.matrix_world
            hulls[key].append(hull([proj(cam, mw @ v.co) for v in ob.data.vertices]))
    # actor grid: every cell centre inside the yard and the first two band rows, skipping tree cells
    occupied = {(t["i"], t["j"]) for t in placed}
    res = {"old": {"covered_no_fade": 0, "covered_fading": 0}, "new": {"covered_no_fade": 0, "covered_fading": 0}, "cells": 0, "new_only": []}
    for i in range(0, N_YARD + 2):
        for j in range(0, N_YARD + 2):
            if (i, j) in occupied: continue
            x, y = i + 0.5, j + 0.5
            ft = g2b(x, y); hd = g2b(x, y, 1.8)
            a = proj(cam, ft); b = proj(cam, hd)
            rect = (min(a[0], b[0]) - 7, min(a[1], b[1]), max(a[0], b[0]) + 7, max(a[1], b[1]))
            rarea = (rect[2] - rect[0]) * (rect[3] - rect[1])
            res["cells"] += 1
            flags = {}
            for key in ("old", "new"):
                worst_nf = 0.0; worst_f = 0.0
                for t, hp in zip(fronts, hulls[key]):
                    cov = area(clip_rect(hp, *rect)) / rarea if hp else 0.0
                    if cov <= 0: continue
                    if fades(t, [(x, y)]): worst_f = max(worst_f, cov)
                    else: worst_nf = max(worst_nf, cov)
                if worst_nf > 0.25: res[key]["covered_no_fade"] += 1
                if worst_f > 0.25: res[key]["covered_fading"] += 1
                flags[key] = worst_nf > 0.25
            if flags["new"] and not flags["old"]:
                res["new_only"].append([i, j])
    # silhouette sizes at 1.0x for the representative and the extremes the game generates (h 56..96)
    sizes = {}
    for nm in ("YD_Pine_A_LOD0", "YD_Pine_A_LOD1", "YD_Pine_A_LOD2", "YD_Pine_A_FAR", "YD_Snag_A_LOD0", "YD_FernClump_A_LOD0"):
        ob = bpy.data.objects[nm]
        P = [proj(cam, FOCUS + v.co) for v in ob.data.vertices]
        xs = [p[0] for p in P]; ys = [p[1] for p in P]
        sizes[nm] = {"w_px": round(max(xs) - min(xs), 1), "h_px": round(max(ys) - min(ys), 1)}
    old = {}
    for kind, h in ((0, 56), (0, H_REF), (0, 96), (1, 85)):
        tt = {"kind": kind, "v": 0.5 if kind == 0 else 0.965, "h": h, "x": 0, "y": 0}
        me = old_tree_mesh(tt, "OLDM_%d_%d" % (kind, h), {})
        P = [proj(cam, FOCUS + v.co) for v in me.vertices]
        xs = [p[0] for p in P]; ys = [p[1] for p in P]
        old["old_kind%d_h%d" % (kind, h)] = {"w_px": round(max(xs) - min(xs), 1), "h_px": round(max(ys) - min(ys), 1)}
    # overdraw: projected area of cards / opaque per LOD at 1.0x vs its hull (upper bound of coverage)
    od = {}
    for nm in ("YD_Pine_A_LOD0", "YD_Pine_A_LOD1", "YD_Pine_A_LOD2", "YD_Pine_A_FAR"):
        ob = bpy.data.objects[nm]; me = ob.data; me.calc_loop_triangles()
        card_a = 0.0; opq_a = 0.0
        for lt in me.loop_triangles:
            p = [proj(cam, FOCUS + me.vertices[i].co) for i in lt.vertices]
            a_ = area(p)
            if me.materials[lt.material_index].name in ("M_Forest_Cards", "M_Pine_Far"): card_a += a_
            else: opq_a += a_
        hp = hull([proj(cam, FOCUS + v.co) for v in me.vertices])
        od[nm] = {"card_px": round(card_a, 1), "opaque_px_both_faces": round(opq_a, 1), "hull_px": round(area(hp), 1)}
    return {"blind_spots": res, "sizes_1x": sizes, "old_sizes_1x": old, "overdraw_1x": od,
            "fade_rule": {"depth_tiles": FADE_DEPTH, "lat_tiles": FADE_LAT, "keep": 0.32}}

def tri_count(ob):
    ob.data.calc_loop_triangles(); return len(ob.data.loop_triangles)

def do_export():
    out = {}
    sets = (("yard_pine_A.glb", ["YD_Pine_A_LOD0", "YD_Pine_A_LOD1", "YD_Pine_A_LOD2", "YD_Pine_A_FAR"]),
            ("yard_snag_A.glb", ["YD_Snag_A_LOD0"]), ("yard_fern_clump_A.glb", ["YD_FernClump_A_LOD0"]))
    props = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
    for fn, names in sets:
        bpy.ops.object.select_all(action="DESELECT"); keep = {}
        for n in names:
            o = bpy.data.objects[n]; keep[n] = o.location.copy(); o.location = (0, 0, 0); o.select_set(True)
        bpy.context.view_layer.objects.active = bpy.data.objects[names[0]]
        path = os.path.join(P_STG, fn)
        kw = dict(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_texcoords=True,
                  export_normals=True, export_tangents=True, export_materials="EXPORT", export_vertex_color="ACTIVE",
                  export_attributes=True, export_cameras=False, export_lights=False, export_extras=False, export_animations=False)
        kw = {k: v for k, v in kw.items() if k in props or k == "filepath"}
        bpy.ops.export_scene.gltf(**kw)
        for n in names: bpy.data.objects[n].location = keep[n]
        out[fn] = {"nodes": names, "sha256": hashlib.sha256(open(path, "rb").read()).hexdigest(), "bytes": os.path.getsize(path),
                   "triangles": {n: tri_count(bpy.data.objects[n]) for n in names}, "export_kwargs": {k: v for k, v in kw.items() if k != "filepath"}}
    return out

report = {"blender": bpy.app.version_string, "argv": argv}
if "build" in STAGES:
    stats, placed, tag = build_scene()
    report.update({"stats": stats, "dims": tag, "forest_count": len(placed), "front_fading": sum(1 for t in placed if t["fades"])})
    report["triangles"] = {n: tri_count(bpy.data.objects[n]) for n in stats}
    report["measure"] = measure(placed)
    with open(os.path.join(RUNS, "placed.json"), "w") as f: json.dump(placed, f)
    show(("STAGE", "NEW_FOREST", "ACTORS")); render_settings(False); setup("dusk"); camera(FOCUS, 1.0)
    bpy.ops.wm.save_as_mainfile(filepath=P_SRC, relative_remap=True, compress=True)
else:
    bpy.ops.wm.open_mainfile(filepath=P_SRC)
if "export" in STAGES:
    report["export"] = do_export()
if "render" in STAGES:
    report["renders"] = do_renders()
with open(os.path.join(RUNS, "run_%s.json" % "_".join(STAGES)), "w") as f:
    json.dump(report, f, indent=1, default=str)
print("ASTRA_B02_DONE", json.dumps({k: report.get(k) for k in ("triangles", "front_fading", "forest_count")}, default=str))
if "measure" in report:
    print("MEASURE", json.dumps(report["measure"], default=str)[:4000])
