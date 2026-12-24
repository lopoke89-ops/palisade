"""PALISADE Astra B01 - one original modular lumber layer and its scale proof.

Repeatable source for art/3d/source/astra/yard/yard_timber_A_v001.blend.
Everything here is built from code: no imported meshes, no photographs, no generated imagery.

Run (Blender 5.2, from any folder):
  blender -b --factory-startup -P yard_timber.py -- --lib <model-library-github/art/3d> --runs <bench run dir> [--stages build,export,render] [--only name,name] [--pct 100]

Conventions (proposed for new environment studies, see blender-production.md):
  1 Blender unit = 1 library metre, CHAR = 0.52 game units per metre, so one tile T = 1/0.52 m.
  Godot (x, y, z)  <->  Blender (x, -z, y).  The module's origin is the bottom centre of one layer.
"""
import bpy, bmesh, sys, os, json, math, hashlib, time
import numpy as np
from mathutils import Vector, Matrix
from bpy_extras.object_utils import world_to_camera_view

# ------------------------------------------------------------------ constants (from godot/scripts/view3d/view3d.gd)
SQ2 = math.sqrt(2.0)
COS30 = math.cos(math.radians(30))
PXV = 1.0 / (32.0 * SQ2 * COS30)      # game units per base px of height
PXH = 1.0 / (32.0 * SQ2)
WALL_H = 27.2 * PXV
CHAR = 0.52
T = 1.0 / CHAR                         # metres per tile (proposed adapter scale)
LAYER_H = 5 * PXV * T                  # 0.24534 m, the stacking contract
REM_H = 2 * PXV * T                    # the depleted remnant's height
W, H = 1920, 1080

def zoom_numbers(zoom):
    S = round(max(0.72, min(1.35, min(W, H * 1.15) / 560.0)) * zoom * 20.0) / 20.0
    TW2 = 40.0 * S
    return {"zoom": zoom, "S": S, "TW2": TW2, "TH2": TW2 / 2, "u": TW2 / 32,
            "ortho_m": W * T / (TW2 * SQ2)}

# ------------------------------------------------------------------ args
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
def arg(name, default=None):
    return argv[argv.index(name) + 1] if name in argv else default
LIB = os.path.abspath(arg("--lib", "."))
RUNS = os.path.abspath(arg("--runs", os.path.join(LIB, "verification", "astra", "B01", "_renders")))
STAGES = arg("--stages", "build,export,render").split(",")
ONLY = [s for s in arg("--only", "").split(",") if s]
PCT = int(arg("--pct", "100"))

P_SRC = os.path.join(LIB, "source", "astra", "yard", "yard_timber_A_v001.blend")
P_TEX = os.path.join(LIB, "textures", "astra", "timber_A")
P_VER = os.path.join(LIB, "verification", "astra", "B01")
P_STG = os.path.join(LIB, "staging", "astra", "B01")
for p in (os.path.dirname(P_SRC), P_TEX, P_VER, P_STG, RUNS):
    os.makedirs(p, exist_ok=True)

def srgb2lin(c):
    return tuple(((x / 255.0 + 0.055) / 1.055) ** 2.4 if x / 255.0 > 0.04045 else x / 255.0 / 12.92 for x in c)

def hexlin(h):
    h = h.lstrip("#")
    return srgb2lin(tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)))

def kelvin_lin(k):
    """Approximate blackbody colour (Tanner Helland fit), returned scene-linear, normalised to max 1."""
    t = k / 100.0
    r = 255.0 if t <= 66 else 329.698727446 * (t - 60) ** -0.1332047592
    g = 99.4708025861 * math.log(t) - 161.1195681661 if t <= 66 else 288.1221695283 * (t - 60) ** -0.0755148492
    b = 255.0 if t >= 66 else (0.0 if t <= 19 else 138.5177312231 * math.log(t - 10) - 305.0447927307)
    c = srgb2lin(tuple(max(0.0, min(255.0, v)) for v in (r, g, b)))
    m = max(c)
    return tuple(v / m for v in c)

# ------------------------------------------------------------------ module geometry (in metres, origin bottom centre)
L = 0.64 * T                      # 1.2308 m, the half-stack length (game X .18-.82)
HALF_D = 0.26 * T                 # 0.5 m, each half-stack's depth
GAP_HALF = 0.04 * T               # the 77 mm gap between the two half-stacks
BOARD_GAP = 0.021                 # 4 mm between boards in a half-stack
NB = 3
BOARD_W = (HALF_D - (NB - 1) * BOARD_GAP) / NB   # 0.164 m
BEVEL = 0.010
# end stagger per board (m) [low-x end, high-x end]: one board per half always spans the full length
STAGGER = [[(0.000, 0.000), (0.082, 0.024), (0.012, 0.096)],
           [(0.061, 0.000), (0.000, 0.000), (0.026, 0.067)]]

# ------------------------------------------------------------------ texture atlas
RES, D, PAD = 1024, 640.0, 16     # 640 px per metre, 16 px dilation on every island
TOP_PX = (int(math.ceil(L * D)), int(math.ceil(BOARD_W * D)))    # 788 x 105
SIDE_PX = (TOP_PX[0], int(math.ceil(LAYER_H * D)))              # 788 x 157
CAP_PX = (TOP_PX[1], SIDE_PX[1])                                 # 105 x 157
REG = {}
y = PAD
for k in range(4):                     # four top strips: strip 3 (the knot) is used by one visible board only
    REG[("top", k)] = (PAD, y, *TOP_PX); y += TOP_PX[1] + 2 * PAD
for k in range(2):
    REG[("side", k)] = (PAD, y, *SIDE_PX); y += SIDE_PX[1] + 2 * PAD
assert y - PAD <= RES
CAP_X = PAD + TOP_PX[0] + 2 * PAD
for k in range(5):                     # five end-grain cells in the right-hand column
    REG[("cap", k)] = (CAP_X, PAD + k * (CAP_PX[1] + 2 * PAD), *CAP_PX)
assert CAP_X + CAP_PX[0] + PAD <= RES and PAD + 5 * (CAP_PX[1] + 2 * PAD) - PAD <= RES
TOPMAP = [[0, 1, 2], [1, 3, 0]]
CAPMAP_POS = [0, 1, 2, 3, 4, 3]
CAPMAP_NEG = [3, 4, 0, 1, 2, 0]

def _vnoise(x, y, seed, cells=None):
    """Smooth value noise on a random lattice (deterministic)."""
    rng = np.random.default_rng(seed)
    g = rng.random((64, 64))
    xi = np.floor(x).astype(int); yi = np.floor(y).astype(int)
    fx = x - xi; fy = y - yi
    fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy)
    a = g[yi % 64, xi % 64]; b = g[yi % 64, (xi + 1) % 64]
    c = g[(yi + 1) % 64, xi % 64]; d = g[(yi + 1) % 64, (xi + 1) % 64]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy

def _ss(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)

PINE = np.array([0.72, 0.48, 0.285])     # sRGB albedo, dry sawn pine (no light baked in)
PINE_END = np.array([0.82, 0.605, 0.39])   # pale fresh-cut end grain (world atlas: "pale end grain"), reads in shade
LATE = np.array([0.58, 0.38, 0.20])

def long_grain(s, t, seed, span_t, tone):
    """Long-grain board face. s along the grain (m), t across (m)."""
    w = 0.0035 * np.sin(2 * np.pi * s / 0.93 + seed) + 0.0022 * np.sin(2 * np.pi * s / 0.37 + 2.1 * seed) \
        + 0.004 * (_vnoise(s * 4.0, t * 9.0, seed + 11) - 0.5)
    freq = 1.0 / 0.0068 * (1 + 0.22 * np.sin(2 * np.pi * t / 0.11 + seed))
    ring = 0.5 + 0.5 * np.sin(2 * np.pi * (t + w) * freq)
    late = _ss(0.62, 0.95, ring)
    fiber = _vnoise(s * 55.0, t * 1400.0, seed + 3)
    blot = _vnoise(s * 3.2, t * 7.0, seed + 5)
    col = PINE[None, None, :] * tone * (1 + 0.10 * (blot[..., None] - 0.5)) * (1 - 0.045 * fiber[..., None])
    col = col * (1 - late[..., None]) + LATE[None, None, :] * tone * late[..., None] * 0.55 + col * late[..., None] * 0.45
    # Broad curved growth bands survive downsampling to a few pixels per board.
    arc = t + w + 0.022 * np.sin(5*s + seed) + 0.009 * np.sin(9*s + 13*t + seed)
    bands = _ss(0.28, 0.98, np.cos(arc * 142 + seed))
    col *= 1 - 0.33 * bands[..., None]
    hgt = -0.00018 * late + 0.00006 * fiber
    rough = 0.63 + 0.06 * late + 0.03 * blot
    return col, hgt, rough, late

def knot(s, t, sk, tk, col, hgt, rough, ao):
    d = np.sqrt(((s - sk) / 0.020) ** 2 + ((t - tk) / 0.011) ** 2)
    core = (1 - _ss(0.55, 1.0, d)) * 0.7
    halo = np.exp(-(d / 2.0) ** 2) * (1 - core)
    col[:] = col * (1 - 0.16 * halo[..., None])
    col[:] = col * (1 - core[..., None]) + np.array([0.55, 0.36, 0.19]) * core[..., None]
    hgt += 0.0002 * core
    rough -= 0.06 * core
    ao *= 1 - 0.15 * core

def edge_band(s, t, ls, lt, width=0.008):
    e = np.minimum(np.minimum(s, ls - s), np.minimum(t, lt - t))
    return 1 - _ss(0.0, width, np.maximum(e, 0))

def build_textures():
    bc = np.ones((RES, RES, 3)) * PINE * 0.95
    hg = np.zeros((RES, RES))
    ao = np.ones((RES, RES))
    ro = np.ones((RES, RES)) * 0.7
    params = {"res": RES, "px_per_m": D, "pad": PAD, "regions": {f"{k[0]}{k[1]}": v for k, v in REG.items()}}

    def area(key):
        x0, y0, w, h = REG[key]
        xs = np.arange(x0 - PAD, x0 + w + PAD); ys = np.arange(y0 - PAD, y0 + h + PAD)
        s = (xs - x0 + 0.5) / D; t = (ys - y0 + 0.5) / D
        S_, T_ = np.meshgrid(s, t)
        sl = (slice(y0 - PAD, y0 + h + PAD), slice(x0 - PAD, x0 + w + PAD))
        return S_, T_, sl, w / D, h / D

    tones = [np.array([1.00, 1.00, 1.00]), np.array([0.72, 0.67, 0.64]), np.array([1.11, 1.14, 1.16])]
    for k in range(4):                                  # top strips (also bottoms): no seam
        S_, T_, sl, ls, lt = area(("top", k))
        col, h_, r_, _ = long_grain(S_, T_, 7 + k * 13, lt, tones[k % 3] * (0.99 if k == 3 else 1.0))
        a_ = np.ones_like(h_)
        if k == 3:
            knot(S_, T_, 0.47, 0.072, col, h_, r_, a_)
        e = edge_band(np.clip(S_, 0, ls), np.clip(T_, 0, lt), ls, lt)
        col *= 1 - 0.61 * edge_band(S_, T_, ls, lt, 0.024)[..., None]; a_ *= 1 - 0.10 * e; r_ += 0.05 * e
        col *= 1 - 0.56 * edge_band(S_, T_, S_.max(), T_.max(), 0.027)[..., None]; bc[sl] = col; hg[sl] = h_; ao[sl] = a_; ro[sl] = r_
    for k in range(2):                                  # long sides: two stacked planks with a seam between
        S_, T_, sl, ls, lt = area(("side", k))
        lo = T_ < lt / 2
        c1, h1, r1, _ = long_grain(S_, T_, 41 + k * 7, lt, tones[(k + 1) % 3] * 0.985)
        c2, h2, r2, _ = long_grain(S_ + 0.31, T_, 59 + k * 7, lt, tones[(k + 2) % 3])
        col = np.where(lo[..., None], c1, c2); h_ = np.where(lo, h1, h2); r_ = np.where(lo, r1, r2)
        seam = 1 - _ss(0.0, 0.012, np.abs(T_ - lt / 2))
        h_ -= 0.0016 * seam; col = col * (1 - 0.76 * seam[..., None]); r_ += 0.1 * seam
        a_ = 1 - 0.55 * seam
        if k == 1:                                      # compression marks on the outer visible board
            for (sc, tc) in ((0.21, 0.180), (0.29, 0.172), (0.84, 0.062)):
                dd = np.sqrt(((S_ - sc) / 0.011) ** 2 + ((T_ - tc) / 0.0045) ** 2)
                m = 1 - _ss(0.6, 1.0, dd)
                h_ -= 0.0009 * m; a_ *= 1 - 0.25 * m; col = col * (1 - 0.12 * m[..., None])
        e = edge_band(np.clip(S_, 0, ls), np.clip(T_, 0, lt), ls, lt)
        col = col * (1 + 0.035 * e[..., None]); a_ *= 1 - 0.10 * e; r_ += 0.05 * e
        col *= 1 - 0.56 * edge_band(S_, T_, S_.max(), T_.max(), 0.027)[..., None]; bc[sl] = col; hg[sl] = h_; ao[sl] = a_; ro[sl] = r_
    rng = np.random.default_rng(2026)
    for k in range(5):                                  # end grain: two plank ends per cap
        S_, T_, sl, la, lb = area(("cap", k))
        col = np.zeros(S_.shape + (3,)); h_ = np.zeros(S_.shape); r_ = np.zeros(S_.shape)
        for half in (0, 1):
            b0 = half * lb / 2
            ac = la * rng.uniform(0.15, 0.85); bc_ = b0 + (rng.choice([-0.07, -0.03, 0.17, 0.2]))
            rr = np.sqrt((S_ - ac) ** 2 + (T_ - bc_) ** 2) + 0.0018 * (_vnoise(S_ * 60, T_ * 60, 300 + k * 5 + half) - 0.5)
            ring = 0.5 + 0.5 * np.sin(2 * np.pi * rr / 0.026)
            late = _ss(0.55, 0.95, ring)
            saw = 0.5 + 0.5 * np.sin(2 * np.pi * (S_ * 0.55 + T_ * 0.83) / 0.0042)
            tone = 1 + 0.06 * (_vnoise(S_ * 8, T_ * 8, 400 + k) - 0.5)
            c = PINE_END[None, None, :] * tone[..., None] * (1 - 0.03 * saw[..., None])
            c = c * (1 - 0.63 * late[..., None]) + LATE * 0.63 * late[..., None]
            m = (T_ >= b0) if half else (T_ < lb / 2)
            col = np.where(m[..., None], c, col)
            h_ = np.where(m, -0.00012 * late + 0.00004 * saw, h_)
            r_ = np.where(m, 0.78 + 0.05 * late, r_)
            if k == 2 and half == 1:                    # one radial check from the pith
                ang = np.arctan2(T_ - bc_, S_ - ac)
                chk = (1 - _ss(0.0, 0.035, np.abs(ang - 1.1))) * _ss(0.01, 0.03, rr) * (1 - _ss(0.07, 0.09, rr))
                chk *= (1 - _ss(0.0, 0.0015, np.abs((T_ - bc_) * math.cos(1.1) - (S_ - ac) * math.sin(1.1))))
                col = col * (1 - 0.6 * chk[..., None]); h_ -= 0.0008 * chk
        seam = 1 - _ss(0.0, 0.012, np.abs(T_ - lb / 2))
        h_ -= 0.0016 * seam; col = col * (1 - 0.76 * seam[..., None])
        a_ = 1 - 0.55 * seam
        if k == 0:                                      # one small gouge cluster on an exposed end
            for (s0, t0, s1, t1) in ((0.095, 0.205, 0.128, 0.188), (0.104, 0.222, 0.140, 0.207), (0.088, 0.190, 0.108, 0.181)):
                px = S_ - s0; py = T_ - t0; dx = s1 - s0; dy = t1 - t0
                tt = np.clip((px * dx + py * dy) / (dx * dx + dy * dy), 0, 1)
                dist = np.sqrt((px - tt * dx) ** 2 + (py - tt * dy) ** 2)
                g = 1 - _ss(0.0007, 0.0022, dist)
                h_ -= 0.0012 * g; a_ *= 1 - 0.35 * g; col = col * (1 + 0.08 * g[..., None])
        e = edge_band(np.clip(S_, 0, la), np.clip(T_, 0, lb), la, lb, 0.006)
        a_ *= 1 - 0.12 * e; r_ += 0.04 * e
        col *= 1 - 0.56 * edge_band(S_, T_, S_.max(), T_.max(), 0.027)[..., None]; bc[sl] = col; hg[sl] = h_; ao[sl] = a_; ro[sl] = r_

    # light blur of the height before deriving normals (avoids aliasing on the 2-3 px seams)
    hb = hg.copy()
    for ax in (0, 1):
        hb = (np.roll(hb, 1, ax) + 2 * hb + np.roll(hb, -1, ax)) / 4
    dx = (np.roll(hb, -1, 1) - np.roll(hb, 1, 1)) * D / 2
    dy = (np.roll(hb, -1, 0) - np.roll(hb, 1, 0)) * D / 2
    n = np.dstack([-dx, -dy, np.ones_like(dx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    nrm = n * 0.5 + 0.5
    orm = np.dstack([np.clip(ao, 0, 1), np.clip(ro, 0, 1), np.zeros_like(ao)])

    out = {}
    for name, arr, cs in (("T_Wood_Pine_1K_BC", np.clip(bc, 0, 1), "sRGB"),
                          ("T_Wood_Pine_1K_N", nrm, "Non-Color"),
                          ("T_Wood_Pine_1K_ORM", orm, "Non-Color")):
        img = bpy.data.images.get(name) or bpy.data.images.new(name, RES, RES, alpha=False)
        rgba = np.dstack([arr, np.ones((RES, RES))]).astype(np.float32)
        img.pixels.foreach_set(rgba.ravel())
        path = os.path.join(P_TEX, name + ".png")
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
        img.colorspace_settings.name = cs
        img.reload()
        out[name] = img
    params.update({"albedo_srgb": {"long_grain": PINE.tolist(), "end_grain": PINE_END.tolist(), "latewood": LATE.tolist()},
                   "seeds": "fixed in yard_timber.py (7,20,33 tops; 41,48,59,66 sides; 2026 caps)",
                   "orm": "R occlusion, G roughness, B metallic (0)", "normal": "tangent space, OpenGL/glTF +Y"})
    with open(os.path.join(P_TEX, "timber_A_textures.json"), "w") as f:
        json.dump(params, f, indent=1)
    return out

# ------------------------------------------------------------------ materials
def principled(name, rgb_lin, rough=0.7, metal=0.0, emit=None):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes.get("Principled BSDF")
    b.inputs["Base Color"].default_value = (*rgb_lin, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*emit[0], 1)
        b.inputs["Emission Strength"].default_value = emit[1]
    return m

def gltf_output_group():
    g = bpy.data.node_groups.get("glTF Material Output")
    if g is None:
        g = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        g.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
        g.interface.new_socket("Thickness", in_out="INPUT", socket_type="NodeSocketFloat")
    return g

def wood_material(imgs):
    m = bpy.data.materials.get("M_Wood_Pine") or bpy.data.materials.new("M_Wood_Pine")
    m.use_nodes = True
    m.use_backface_culling = True        # closed solid boards: export single-sided
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial"); out.location = (600, 0)
    b = nt.nodes.new("ShaderNodeBsdfPrincipled"); b.location = (300, 0)
    tb = nt.nodes.new("ShaderNodeTexImage"); tb.image = imgs["T_Wood_Pine_1K_BC"]; tb.location = (-400, 250)
    tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = imgs["T_Wood_Pine_1K_N"]; tn.location = (-400, -350)
    to = nt.nodes.new("ShaderNodeTexImage"); to.image = imgs["T_Wood_Pine_1K_ORM"]; to.location = (-400, -50)
    sep = nt.nodes.new("ShaderNodeSeparateColor"); sep.location = (-100, -50)
    nm = nt.nodes.new("ShaderNodeNormalMap"); nm.location = (-100, -350)
    grp = nt.nodes.new("ShaderNodeGroup"); grp.node_tree = gltf_output_group(); grp.location = (300, -400)
    L_ = nt.links
    L_.new(tb.outputs["Color"], b.inputs["Base Color"])
    L_.new(to.outputs["Color"], sep.inputs["Color"])
    L_.new(sep.outputs["Green"], b.inputs["Roughness"])
    L_.new(sep.outputs["Blue"], b.inputs["Metallic"])
    L_.new(sep.outputs["Red"], grp.inputs["Occlusion"])
    L_.new(tn.outputs["Color"], nm.inputs["Color"])
    L_.new(nm.outputs["Normal"], b.inputs["Normal"])
    L_.new(b.outputs["BSDF"], out.inputs["Surface"])
    return m

def sock(socks, ident):
    return next(x for x in socks if x.identifier == ident)

def ground_material(name, base_hex, line_hex, noise_amt):
    """Review-stage ground: flat albedo + soft value noise + a 1-tile grid on exact cell boundaries."""
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    b.inputs["Roughness"].default_value = 0.88
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sx = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sx.inputs["Vector"])
    def line(sock):
        dv = nt.nodes.new("ShaderNodeMath"); dv.operation = "DIVIDE"; dv.inputs[1].default_value = T
        nt.links.new(sock, dv.inputs[0])
        fr = nt.nodes.new("ShaderNodeMath"); fr.operation = "PINGPONG"; fr.inputs[1].default_value = 0.5
        nt.links.new(dv.outputs[0], fr.inputs[0])                      # distance to nearest boundary, in tiles
        st = nt.nodes.new("ShaderNodeMapRange"); st.interpolation_type = "SMOOTHSTEP"
        st.inputs["From Min"].default_value = 0.006; st.inputs["From Max"].default_value = 0.013
        st.inputs["To Min"].default_value = 1.0; st.inputs["To Max"].default_value = 0.0
        nt.links.new(fr.outputs[0], st.inputs["Value"])
        return st.outputs["Result"]
    mx = nt.nodes.new("ShaderNodeMath"); mx.operation = "MAXIMUM"
    nt.links.new(line(sx.outputs["X"]), mx.inputs[0]); nt.links.new(line(sx.outputs["Y"]), mx.inputs[1])
    nz = nt.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 0.35; nz.inputs["Detail"].default_value = 4
    nt.links.new(tc.outputs["Object"], nz.inputs["Vector"])
    base = nt.nodes.new("ShaderNodeMix"); base.data_type = "RGBA"; base.blend_type = "MULTIPLY"
    sock(base.inputs, "Factor_Float").default_value = noise_amt
    sock(base.inputs, "A_Color").default_value = (*hexlin(base_hex), 1)
    rmp = nt.nodes.new("ShaderNodeMapRange"); rmp.inputs["To Min"].default_value = 0.75; rmp.inputs["To Max"].default_value = 1.25
    nt.links.new(nz.outputs["Fac"], rmp.inputs["Value"])
    cmb = nt.nodes.new("ShaderNodeCombineColor")
    for i in range(3):
        nt.links.new(rmp.outputs["Result"], cmb.inputs[i])
    nt.links.new(cmb.outputs["Color"], sock(base.inputs, "B_Color"))
    grid = nt.nodes.new("ShaderNodeMix"); grid.data_type = "RGBA"
    nt.links.new(mx.outputs[0], sock(grid.inputs, "Factor_Float"))
    nt.links.new(sock(base.outputs, "Result_Color"), sock(grid.inputs, "A_Color"))
    sock(grid.inputs, "B_Color").default_value = (*hexlin(line_hex), 1)
    nt.links.new(sock(grid.outputs, "Result_Color"), b.inputs["Base Color"])
    nt.links.new(b.outputs["BSDF"], out.inputs["Surface"])
    return m

# ------------------------------------------------------------------ mesh helpers
def coll(name, parent=None):
    c = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    par = parent or bpy.context.scene.collection
    if c.name not in [x.name for x in par.children]:
        par.children.link(c)
    return c

def obj_from_bm(name, bm, mats, collection):
    me = bpy.data.meshes.get(name) or bpy.data.meshes.new(name)
    bm.to_mesh(me); bm.free()
    me.materials.clear()
    for m in mats:
        me.materials.append(m)
    ob = bpy.data.objects.get(name) or bpy.data.objects.new(name, me)
    ob.data = me
    for c in ob.users_collection:
        c.objects.unlink(ob)
    collection.objects.link(ob)
    return ob

def add_box(bm, x0, x1, y0, y1, z0, z1, bevel=0.0, uvmap=None, mat=0):
    """A closed box with optional 1-segment chamfer. uvmap(face, center, normal) -> list of uv per loop."""
    ret = bmesh.ops.create_cube(bm, size=1.0)
    vs = ret["verts"]
    for v in vs:
        v.co = Vector((x0 if v.co.x < 0 else x1, y0 if v.co.y < 0 else y1, z0 if v.co.z < 0 else z1))
    faces = set(f for v in vs for f in v.link_faces)
    if bevel > 0:
        edges = list(set(e for f in faces for e in f.edges))
        r = bmesh.ops.bevel(bm, geom=edges + vs, offset=bevel, offset_type="OFFSET", segments=1,
                            profile=0.5, affect="EDGES", clamp_overlap=True)
        faces = set(r["faces"]) | set(f for v in r["verts"] for f in v.link_faces)
    for f in faces:
        f.material_index = mat
        f.smooth = False
    if uvmap:
        uvl = bm.loops.layers.uv.verify()
        for f in faces:
            f.normal_update()
            for loop in f.loops:
                loop[uvl].uv = uvmap(f.normal, loop.vert.co)
    return faces

def board_uv(x0, x1, y0, y1, z0, z1, top_k, side_k, cap_pos, cap_neg, rot):
    """Right-handed per-face projections into the atlas (no mirrored islands)."""
    def to_uv(key, a, b, la, lb):
        rx, ry, rw, rh = REG[key]
        if rot:
            a, b = la - a, lb - b
        return Vector(((rx + a * D) / RES, (ry + b * D) / RES))
    def f(nrm, co):
        ax, ay, az = abs(nrm.x), abs(nrm.y), abs(nrm.z)
        lx, ly, lz = x1 - x0, y1 - y0, z1 - z0
        if ax >= 0.75:
            if nrm.x > 0:
                return to_uv(("cap", cap_pos), co.y - y0, co.z - z0, ly, lz)
            return to_uv(("cap", cap_neg), y1 - co.y, co.z - z0, ly, lz)
        if az >= ay - 1e-4:
            if nrm.z > 0:
                return to_uv(("top", top_k), co.x - x0, co.y - y0, lx, ly)
            return to_uv(("top", (top_k + 1) % 4), co.x - x0, y1 - co.y, lx, ly)
        if nrm.y < 0:
            return to_uv(("side", side_k), co.x - x0, co.z - z0, lx, lz)
        return to_uv(("side", (side_k + 1) % 2), x1 - co.x, co.z - z0, lx, lz)
    return f

def build_candidate_layer(mat):
    bm = bmesh.new()
    boards = []
    for h in (0, 1):                     # h=0: game z .22-.48 (Blender +y), h=1: game z .52-.78 (Blender -y)
        sgn = 1 if h == 0 else -1
        inner = GAP_HALF / 2
        for k in range(NB):
            a = inner + k * (BOARD_W + BOARD_GAP)
            ylo, yhi = (a, a + BOARD_W) if sgn > 0 else (-(a + BOARD_W), -a)
            e0, e1 = STAGGER[h][k]
            x0, x1 = -L / 2 + e0, L / 2 - e1
            idx = h * NB + k
            # the visible outer face of half 1 is Blender -y: give it side strip 1 (compression marks)
            side_k = 1 if (h == 1 and k == NB - 1) else 0
            uvf = board_uv(x0, x1, ylo, yhi, 0, LAYER_H, top_k=TOPMAP[h][k], side_k=side_k,
                           cap_pos=CAPMAP_POS[idx], cap_neg=CAPMAP_NEG[idx], rot=(h == 1 and k != NB - 1))
            add_box(bm, x0, x1, ylo, yhi, 0.0, LAYER_H, BEVEL, uvf)
            boards.append({"half": h, "board": k, "x": [x0, x1], "y": [ylo, yhi]})
    return bm, boards

# remnant: two short offcuts and a split sliver inside the game's remnant footprint (x .3-.7, z .4-.55, 2 PXV high)
REM_BOX = (-0.2 * T, 0.2 * T, -0.05 * T, 0.10 * T)    # Blender x0, x1, y0, y1 (game z .4-.55 -> y +.1T .. -.05T)

def build_candidate_remnant():
    bm = bmesh.new()
    th = REM_H / 2 - 0.002                              # two thin pieces stacked = 2 PXV
    pieces = [(-0.36, 0.31, -0.085, 0.07, 0.0, th, 0, 0, 1, 3),
              (-0.30, 0.25, 0.0, 0.17, 0.0, th, 1, 1, 2, 4),
              (-0.33, 0.20, -0.06, 0.10, th + 0.002, REM_H, 2, 0, 4, 1)]
    for (x0, x1, y0, y1, z0, z1, tk, sk, cp, cn) in pieces:
        y0 = max(y0, REM_BOX[2] + 0.002); y1 = min(y1, REM_BOX[3] - 0.002)
        uvf = board_uv(x0, x1, y0, y1, z0, z1, tk, sk, cp, cn, rot=False)
        add_box(bm, x0, x1, y0, y1, z0, z1, 0.006, uvf)
    return bm

def build_proxy_layer(mat):
    bm = bmesh.new()
    # V3World._node: x .18-.82, z .22-.48 and .52-.78, height 5 PXV per layer
    for (z0, z1) in ((0.22, 0.48), (0.52, 0.78)):
        add_box(bm, -0.32 * T, 0.32 * T, -(z1 - 0.5) * T, -(z0 - 0.5) * T, 0.0, LAYER_H)
    return bm

def build_proxy_remnant():
    bm = bmesh.new()
    add_box(bm, -0.2 * T, 0.2 * T, -(0.55 - 0.5) * T, -(0.4 - 0.5) * T, 0.0, REM_H)
    return bm

# ------------------------------------------------------------------ scene assembly
def cell(i, j, z=0.0):
    return Vector(((i + 0.5) * T, -(j + 0.5) * T, z))

def place(src, name, loc, collection, rot_z=0.0):
    ob = bpy.data.objects.get(name) or bpy.data.objects.new(name, src.data)
    ob.data = src.data
    ob.location = loc
    ob.rotation_euler = (0, 0, rot_z)
    for c in ob.users_collection:
        c.objects.unlink(ob)
    collection.objects.link(ob)
    return ob

def stack(src, base, i, j, n, collection, z0=0.0):
    return [place(src, f"{base}_L{k}", cell(i, j, z0 + k * LAYER_H), collection) for k in range(n)]

def build_stake(name, loc, collection, mats):
    WH = WALL_H * T
    bm = bmesh.new()
    add_box(bm, -0.36 * T, 0.36 * T, -0.36 * T, 0.36 * T, 0, WH * 1.15, mat=0)
    add_box(bm, -0.37 * T, 0.37 * T, -0.37 * T, 0.37 * T, WH * 0.62, WH * 0.8, mat=1)
    add_box(bm, -0.018 * T, 0.018 * T, -0.018 * T, 0.018 * T, WH * 1.15, WH * 1.15 + 28 * PXV * T, mat=2)
    top = Vector((0, 0, WH * 1.15 + 28 * PXV * T))
    camr = Vector((1 / SQ2, 1 / SQ2, 0))
    tip = top + camr * 15 * PXH * T - Vector((0, 0, 4 * PXV * T))
    v = [bm.verts.new(top), bm.verts.new(tip), bm.verts.new(top - Vector((0, 0, 9 * PXV * T)))]
    f = bm.faces.new(v); f.material_index = 1
    v2 = [bm.verts.new(p.co.copy()) for p in reversed(v)]
    f2 = bm.faces.new(v2); f2.material_index = 1
    ob = obj_from_bm(name, bm, mats, collection)
    ob.location = loc
    return ob

def build_actor(name, loc, collection, mat):
    """1.8 m human scale proxy (CHAR 0.52 => 0.936 game units, ~62 px at zoom 1)."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.2, radius2=0.24, depth=1.4,
                          matrix=Matrix.Translation((0, 0, 0.7)))
    bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.19, matrix=Matrix.Translation((0, 0, 1.6)))
    for fc in bm.faces:
        fc.smooth = True
    ob = obj_from_bm(name, bm, [mat], collection)
    ob.location = loc
    return ob

def frame_strip(bm, a, b, w, z):
    d = (b - a); d.z = 0; n = Vector((-d.y, d.x, 0)).normalized() * w / 2
    vs = [bm.verts.new(a - n + Vector((0, 0, z))), bm.verts.new(b - n + Vector((0, 0, z))),
          bm.verts.new(b + n + Vector((0, 0, z))), bm.verts.new(a + n + Vector((0, 0, z)))]
    bm.faces.new(vs)

# board layout: rows r = i + j, columns c = i - j
def rc(r, c):
    return ((r + c) // 2, (r - c) // 2)

LAYOUT = {
    "proxy_1L": rc(-4, -6), "proxy_3L": rc(-4, 0), "proxy_rem": rc(-4, 6), "proxy_stake": rc(-4, -8), "proxy_actor": rc(-4, 2),
    "cand_1L": rc(4, -6), "cand_3L": rc(4, 0), "cand_rem": rc(4, 6), "cand_stake": rc(4, -8), "cand_actor": rc(4, 2),
}
CLOSE_O = Vector((140.0, 0.0, 0.0))
REPEAT_CELL = (60, -60)     # origin cell of the 4x4 repetition block (far from the board)

def build_scene():
    sc = bpy.context.scene
    sc.unit_settings.system = "METRIC"; sc.unit_settings.scale_length = 1.0
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    C = {n: coll(n) for n in ("REF", "PROXY", "LOW", "EXPORT", "STAGE", "TEST", "LIGHT_NEUTRAL", "LIGHT_DUSK", "GAUGE", "WIRE")}

    imgs = build_textures()
    m_wood = wood_material(imgs)
    m_proxy = principled("M_Proxy_Timber", hexlin("#c09058"), 0.7)
    m_stake = [principled("M_Proxy_Stake", hexlin("#4d5c40"), 0.8), principled("M_Proxy_Band", hexlin("#e2b436"), 0.6),
               principled("M_Proxy_Pole", hexlin("#1b1812"), 0.7)]
    m_actor = principled("M_Proxy_Actor", hexlin("#6b6a3a"), 0.75)
    m_g_neutral = ground_material("M_Ground_Neutral", "#777777", "#5a5a5a", 0.25)
    m_g_soil = ground_material("M_Ground_Soil", "#6e4630", "#4a3022", 0.55)
    m_frame = principled("M_Gauge_Frame", (0, 0, 0), 1.0, emit=((0.1, 0.9, 1.0), 3.0))
    m_xax = principled("M_Gauge_X", (0, 0, 0), 1.0, emit=((1.0, 0.1, 0.05), 3.0))
    m_zax = principled("M_Gauge_Z", (0, 0, 0), 1.0, emit=((0.1, 0.25, 1.0), 3.0))
    m_wire = principled("M_Wire", (0, 0, 0), 1.0, emit=((0.15, 0.95, 1.0), 2.5))
    m_white = principled("M_Chip_White", (0.85, 0.85, 0.85), 0.9)
    m_char = principled("M_Chip_Charcoal", (0.035, 0.035, 0.035), 0.9)
    m_sphere = principled("M_Rough_Sphere", (0.5, 0.5, 0.5), 0.5)
    for mt in (m_g_neutral, m_g_soil, m_wire, m_frame, m_xax, m_zax):
        mt.use_fake_user = True          # review-stage materials swapped in by setup(): keep them in the saved file

    # sources: the candidate module(s) at origin in EXPORT, the proxies in PROXY
    bm, boards = build_candidate_layer(m_wood)
    cand = obj_from_bm("YD_Timber_A_LOD0", bm, [m_wood], C["EXPORT"])
    cand_rem = obj_from_bm("YD_Timber_A_Remnant_LOD0", build_candidate_remnant(), [m_wood], C["EXPORT"])
    prox = obj_from_bm("PX_Timber_Layer", build_proxy_layer(m_proxy), [m_proxy], C["PROXY"])
    prox_rem = obj_from_bm("PX_Timber_Remnant", build_proxy_remnant(), [m_proxy], C["PROXY"])
    for o in (cand, cand_rem, prox, prox_rem):
        o.location = (0, -400.0, 0)          # parked out of every review frame; instances below are what renders
    cand["astra"] = "B01 candidate, origin bottom centre of one layer, 1 m = 1 library metre, T = 1/0.52 m"

    # ground
    bmg = bmesh.new()
    bmesh.ops.create_grid(bmg, x_segments=1, y_segments=1, size=400.0)
    for v in bmg.verts:
        v.co.z = -0.001
    ground = obj_from_bm("STAGE_Ground", bmg, [m_g_neutral], C["STAGE"])

    # gameplay board
    for side, src, rem in (("proxy", prox, prox_rem), ("cand", cand, cand_rem)):
        i, j = LAYOUT[f"{side}_1L"]; stack(src, f"{side.upper()}_1L", i, j, 1, C["STAGE"])
        i, j = LAYOUT[f"{side}_3L"]; stack(src, f"{side.upper()}_3L", i, j, 3, C["STAGE"])
        i, j = LAYOUT[f"{side}_rem"]; place(rem, f"{side.upper()}_REM", cell(i, j), C["STAGE"])
        i, j = LAYOUT[f"{side}_stake"]; build_stake(f"{side.upper()}_Stake", cell(i, j), C["STAGE"], m_stake)
        i, j = LAYOUT[f"{side}_actor"]; build_actor(f"{side.upper()}_Actor", cell(i, j), C["STAGE"], m_actor)

    # 4x4 repetition block: layer counts from a stable hash, all one module
    ri, rj = REPEAT_CELL
    for a in range(4):
        for b in range(4):
            n = 1 + ((a * 7 + b * 13 + 3) % 3)
            stack(cand, f"REP_{a}{b}", ri + a, rj + b, n, C["TEST"])
    build_actor("REP_Actor", cell(ri + 4, rj + 1), C["TEST"], m_actor)

    # close-up material line (screen-horizontal row): proxy, candidate 1L, 3L, remnant, sphere, chips
    rowdir = Vector((1 / SQ2, 1 / SQ2, 0))
    xs = [-3.5, -1.55, 0.45, 2.35, 3.55]
    place(prox, "CLOSE_PROXY_1L", CLOSE_O + rowdir * xs[0], C["TEST"])
    place(cand, "CLOSE_CAND_1L", CLOSE_O + rowdir * xs[1], C["TEST"])
    for k in range(3):
        place(cand, f"CLOSE_CAND_3L_{k}", CLOSE_O + rowdir * xs[2] + Vector((0, 0, k * LAYER_H)), C["TEST"])
    place(cand_rem, "CLOSE_CAND_REM", CLOSE_O + rowdir * xs[3], C["TEST"])
    bms = bmesh.new()
    bmesh.ops.create_uvsphere(bms, u_segments=32, v_segments=16, radius=0.25, matrix=Matrix.Translation((0, 0, 0.25)))
    for fc in bms.faces:
        fc.smooth = True
    sph = obj_from_bm("CLOSE_Sphere", bms, [m_sphere], C["TEST"]); sph.location = CLOSE_O + rowdir * xs[4] + Vector((0.35, 0.35, 0))
    for nm, mt, off in (("CLOSE_ChipWhite", m_white, (0.1, -0.5)), ("CLOSE_ChipCharcoal", m_char, (0.5, -0.1))):
        bmc = bmesh.new(); add_box(bmc, -0.15, 0.15, -0.15, 0.15, 0, 0.02)
        o = obj_from_bm(nm, bmc, [mt], C["TEST"]); o.location = CLOSE_O + rowdir * xs[4] + Vector((off[0], off[1], 0))
    # wire overlays for the close-up (hidden except in the wire render)
    for nm in ("CLOSE_CAND_1L", "CLOSE_CAND_3L_0", "CLOSE_CAND_3L_1", "CLOSE_CAND_3L_2", "CLOSE_CAND_REM", "CLOSE_PROXY_1L"):
        src = bpy.data.objects[nm]
        w = bpy.data.objects.new("WIRE_" + nm, src.data)
        C["WIRE"].objects.link(w)
        w.location = src.location.copy(); w.rotation_euler = src.rotation_euler.copy()   # matrix_world is stale before a depsgraph update
        md = w.modifiers.new("wire", "WIREFRAME"); md.thickness = 0.0035; md.use_replace = True
        md.material_offset = 0
        w.material_slots[0].link = "OBJECT"; w.material_slots[0].material = m_wire

    # gauge: one-tile measuring frame round the candidate 1L and +X (red) / +Z game (blue) edges
    bmf = bmesh.new()
    i, j = LAYOUT["cand_1L"]
    c0 = Vector((i * T, -j * T, 0)); cx = Vector((T, 0, 0)); cz = Vector((0, -T, 0))
    for a, b in ((c0, c0 + cz), (c0 + cz, c0 + cx + cz)):
        frame_strip(bmf, a, b, 0.035, 0.004)
    obj_from_bm("GAUGE_Frame", bmf, [m_frame], C["GAUGE"])
    bmx = bmesh.new(); frame_strip(bmx, c0, c0 + cx, 0.05, 0.005); obj_from_bm("GAUGE_PlusX", bmx, [m_xax], C["GAUGE"])
    bmz = bmesh.new(); frame_strip(bmz, c0 + cx, c0 + cx + cz, 0.05, 0.005); obj_from_bm("GAUGE_PlusZ", bmz, [m_zax], C["GAUGE"])

    # lights
    def sun(name, col, strength, elev, azim_from, angle, collection):
        ld = bpy.data.lights.get(name) or bpy.data.lights.new(name, "SUN")
        ld.color = col; ld.energy = strength; ld.angle = math.radians(angle)
        ob = bpy.data.objects.get(name) or bpy.data.objects.new(name, ld)
        if ob.name not in collection.objects:
            collection.objects.link(ob)
        # toward-sun direction: horizontal azimuth measured from Blender -X, rotating toward -Y
        a = math.radians(azim_from); e = math.radians(elev)
        to_sun = Vector((-math.cos(a) * math.cos(e), -math.sin(a) * math.cos(e), math.sin(e)))
        ob.rotation_euler = (-to_sun).to_track_quat("-Z", "Y").to_euler()
        ob["elev_deg"] = elev; ob["azimuth_from_minus_x_deg"] = azim_from
        return ob
    sun("KEY_Neutral", (1, 1, 1), 3.2, 50.0, 20.0, 4.0, C["LIGHT_NEUTRAL"])
    # 18 deg was the manual's starting target; 26 deg (inside its 10/18/26 test range) gives the approved short-to-medium shadow
    sun("KEY_Dusk", kelvin_lin(3800), 5.0, 26.0, 20.0, 3.0, C["LIGHT_DUSK"])

    for nm, lst in (("REF", []), ("LOW", [])):
        pass
    C["REF"]["note"] = "current.png and version-4.png are viewed beside the viewport, never rendered or exported"
    C["LOW"]["note"] = "the shipping mesh is built directly as LOD0 in EXPORT; no separate high bake in v001 (see notes)"
    return {"boards": boards, "ground": ground}

# ------------------------------------------------------------------ camera, light setups, render
def camera(focus, zoom):
    zn = zoom_numbers(zoom)
    cd = bpy.data.cameras.get("CAM_Game") or bpy.data.cameras.new("CAM_Game")
    cd.type = "ORTHO"; cd.ortho_scale = zn["ortho_m"]; cd.sensor_fit = "HORIZONTAL"
    cd.clip_start = 0.1; cd.clip_end = 150.0; cd.dof.use_dof = False
    cam = bpy.data.objects.get("CAM_Game") or bpy.data.objects.new("CAM_Game", cd)
    if cam.name not in bpy.context.scene.collection.objects:
        bpy.context.scene.collection.objects.link(cam)
    d = 40.0
    cam.location = focus + d * Vector((0.612372, -0.612372, 0.5))
    cam.rotation_euler = (focus - cam.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam
    bpy.context.view_layer.update()
    return cam, zn

def set_world(color, strength):
    sc = bpy.context.scene
    if sc.world is None:
        sc.world = bpy.data.worlds.new("WORLD_Review")
    w = sc.world; w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (*color, 1); bg.inputs["Strength"].default_value = strength

def setup(light, ground_mat, key_rot=0.0):
    sc = bpy.context.scene
    neutral = light == "neutral"
    for nm, on in (("LIGHT_NEUTRAL", neutral), ("LIGHT_DUSK", not neutral)):
        bpy.data.collections[nm].hide_render = not on
    if neutral:
        set_world((1, 1, 1), 0.55)
        k = bpy.data.objects["KEY_Neutral"]
        a = math.radians(20.0 + key_rot); e = math.radians(50.0)
        to_sun = Vector((-math.cos(a) * math.cos(e), -math.sin(a) * math.cos(e), math.sin(e)))
        k.rotation_euler = (-to_sun).to_track_quat("-Z", "Y").to_euler()
    else:
        set_world(kelvin_lin(7500), 0.32)
    bpy.data.objects["STAGE_Ground"].data.materials[0] = bpy.data.materials[ground_mat]

def render_settings():
    sc = bpy.context.scene
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            sc.render.engine = eng
            break
        except TypeError:
            continue
    sc.render.resolution_x = W; sc.render.resolution_y = H; sc.render.resolution_percentage = PCT
    sc.render.pixel_aspect_x = sc.render.pixel_aspect_y = 1.0
    sc.render.film_transparent = False
    sc.render.use_motion_blur = False
    sc.eevee.taa_render_samples = 64
    sc.view_settings.view_transform = "Standard"; sc.view_settings.look = "None"
    sc.view_settings.exposure = 0.0; sc.view_settings.gamma = 1.0
    sc.display_settings.display_device = "sRGB"
    sc.render.image_settings.file_format = "PNG"; sc.render.image_settings.color_mode = "RGB"

RENDERS = [
    # name, area, zoom, light, ground, key_rot, extras
    ("board_neutral_grey_z100", "board", 1.0, "neutral", "M_Ground_Neutral", 0, ()),
    ("board_neutral_soil_z100", "board", 1.0, "neutral", "M_Ground_Soil", 0, ()),
    ("board_dusk_soil_z100", "board", 1.0, "dusk", "M_Ground_Soil", 0, ()),
    ("board_dusk_soil_z070", "board", 0.7, "dusk", "M_Ground_Soil", 0, ()),
    ("board_dusk_soil_z140", "board", 1.4, "dusk", "M_Ground_Soil", 0, ()),
    ("board_neutral_soil_key90_z100", "board", 1.0, "neutral", "M_Ground_Soil", 90, ()),
    ("gauge_neutral_grey_z100", "board", 1.0, "neutral", "M_Ground_Neutral", 0, ("GAUGE",)),
    ("repeat_dusk_soil_z100", "repeat", 1.0, "dusk", "M_Ground_Soil", 0, ()),
    ("close_neutral_grey", "close", 9.0, "neutral", "M_Ground_Neutral", 0, ()),
    ("close_dusk_soil", "close", 9.0, "dusk", "M_Ground_Soil", 0, ()),
    ("close_wire_neutral_grey", "close", 9.0, "neutral", "M_Ground_Neutral", 0, ("WIRE",)),
    ("repeat_close_dusk_soil", "repeat_close", 3.5, "dusk", "M_Ground_Soil", 0, ()),
]

def focus_for(area):
    if area == "board":
        return cell(0, 0)
    if area in ("repeat", "repeat_close"):
        ri, rj = REPEAT_CELL
        return Vector(((ri + 2) * T, -(rj + 2) * T, 0))
    return CLOSE_O.copy()

def project(cam, p):
    co = world_to_camera_view(bpy.context.scene, cam, p)
    return (co.x * W, (1 - co.y) * H)

def validate_projection():
    cam, zn = camera(cell(0, 0), 1.0)
    f = project(cam, cell(0, 0))
    rows = []
    worst = 0.0
    for (gx, gz, hgt) in ((0, 0, 0), (1, 0, 0), (0, 1, 0), (1, 1, 0), (-3, 2, 0), (0.5, 0.5, 5 * PXV), (0.5, 0.5, WALL_H * 1.15)):
        P = Vector(((gx) * T, -(gz) * T, hgt * T))
        sx, sy = project(cam, P)
        # expected, relative to the focus at cell (0,0) centre
        ex = (gx - 0.5 - (gz - 0.5)) * zn["TW2"]
        ey = (gx - 0.5 + gz - 0.5) * zn["TH2"] - hgt * zn["TW2"] * SQ2 * COS30
        err = math.hypot(sx - f[0] - ex, sy - f[1] - ey)
        worst = max(worst, err)
        rows.append({"game_xzh": [gx, gz, round(hgt, 5)], "px": [round(sx - f[0], 3), round(sy - f[1], 3)],
                     "expected": [round(ex, 3), round(ey, 3)], "err_px": round(err, 4)})
    return {"zoom": zn, "points": rows, "max_err_px": round(worst, 4)}

def footprint(src, zoom):
    cam, zn = camera(cell(0, 0), zoom)
    pts = [project(cam, cell(0, 0) + Vector(c)) for c in src.bound_box]
    xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
    return {"zoom": zoom, "w_px": round(max(xs) - min(xs), 1), "h_px": round(max(ys) - min(ys), 1)}

def do_renders():
    render_settings()
    log = []
    for (name, area, zoom, light, gmat, krot, extras) in RENDERS:
        if ONLY and name not in ONLY:
            continue
        setup(light, gmat, krot)
        for nm in ("GAUGE", "WIRE"):
            bpy.data.collections[nm].hide_render = nm not in extras
        bpy.data.collections["TEST"].hide_render = False
        foc = focus_for(area)
        cam, zn = camera(foc, zoom if area in ("board", "repeat") else 1.0)
        if area in ("close", "repeat_close"):
            cam.data.ortho_scale = zoom          # metres across for close studies
        t0 = time.time()
        bpy.context.scene.render.filepath = os.path.join(RUNS, name + ".png")
        bpy.ops.render.render(write_still=True)
        log.append({"name": name, "area": area, "zoom": zoom if area in ("board", "repeat") else None,
                    "ortho_m": round(cam.data.ortho_scale, 4), "light": light, "ground": gmat, "key_rot_deg": krot,
                    "seconds": round(time.time() - t0, 2)})
        print("RENDERED", name, log[-1]["seconds"])
    return log

def tri_count(ob):
    me = ob.data
    me.calc_loop_triangles()
    return len(me.loop_triangles)

def do_export():
    out = {}
    for name, fn in (("YD_Timber_A_LOD0", "yard_timber_A.glb"), ("YD_Timber_A_Remnant_LOD0", "yard_timber_A_remnant.glb")):
        ob = bpy.data.objects[name]
        keep = ob.location.copy(); ob.location = (0, 0, 0)
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True); bpy.context.view_layer.objects.active = ob
        path = os.path.join(P_STG, fn)
        props = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
        kw = dict(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_apply=True,
                  export_texcoords=True, export_normals=True, export_tangents=True, export_materials="EXPORT",
                  export_cameras=False, export_lights=False, export_extras=False, export_animations=False)
        kw = {k: v for k, v in kw.items() if k in props or k == "filepath"}
        bpy.ops.export_scene.gltf(**kw)
        ob.location = keep
        h = hashlib.sha256(open(path, "rb").read()).hexdigest()
        out[fn] = {"object": name, "sha256": h, "bytes": os.path.getsize(path), "triangles": tri_count(ob),
                   "bounds_blender_m": [[round(min(v[i] for v in ob.bound_box), 5) for i in range(3)],
                                        [round(max(v[i] for v in ob.bound_box), 5) for i in range(3)]],
                   "export_kwargs": {k: v for k, v in kw.items() if k != "filepath"}}
    # axis test copy: candidate + three unequal markers (never shipped)
    mk = []
    for nm, size, col in (("AXIS_PlusX_long", (0.9, 0.04, 0.04), (1, 0, 0)), ("AXIS_MinusY_mid_gameZ", (0.04, 0.6, 0.04), (0, 0, 1)),
                          ("AXIS_PlusZ_short_up", (0.04, 0.04, 0.35), (0, 1, 0))):
        bmm = bmesh.new()
        if "PlusX" in nm:
            add_box(bmm, 0.7, 0.7 + size[0], -0.02, 0.02, 0, 0.04)
        elif "MinusY" in nm:
            add_box(bmm, -0.02, 0.02, -0.6 - size[1], -0.6, 0, 0.04)
        else:
            add_box(bmm, -0.02, 0.02, -0.02, 0.02, 0.3, 0.3 + size[2])
        o = obj_from_bm(nm, bmm, [principled("M_" + nm, col, 0.8)], bpy.data.collections["TEST"])
        mk.append(o)
    ob = bpy.data.objects["YD_Timber_A_LOD0"]; keep = ob.location.copy(); ob.location = (0, 0, 0)
    bpy.ops.object.select_all(action="DESELECT")
    for o in mk + [ob]:
        o.select_set(True)
    path = os.path.join(P_VER, "axis_test_yard_timber_A.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True)
    ob.location = keep
    for o in mk:
        bpy.data.objects.remove(o)
    out["axis_test"] = {"path": path, "sha256": hashlib.sha256(open(path, "rb").read()).hexdigest()}
    return out

# ------------------------------------------------------------------ main
report = {"blender": bpy.app.version_string, "argv": argv, "T_m": T, "layer_h_m": LAYER_H, "remnant_h_m": REM_H,
          "board_w_m": BOARD_W, "bevel_m": BEVEL, "stagger_m": STAGGER, "atlas": {"res": RES, "px_per_m": D}}
if "build" in STAGES:
    info = build_scene()
    report["boards"] = info["boards"]
    report["triangles"] = {n: tri_count(bpy.data.objects[n]) for n in
                           ("YD_Timber_A_LOD0", "YD_Timber_A_Remnant_LOD0", "PX_Timber_Layer", "PX_Timber_Remnant")}
    report["projection_check"] = validate_projection()
    report["footprint_px"] = {n: [footprint(bpy.data.objects[n], z) for z in (0.7, 1.0, 1.4)]
                              for n in ("YD_Timber_A_LOD0", "PX_Timber_Layer", "YD_Timber_A_Remnant_LOD0")}
    camera(cell(0, 0), 1.0)
    setup("neutral", "M_Ground_Neutral")
    render_settings()
    for nm in ("GAUGE", "WIRE"):
        bpy.data.collections[nm].hide_render = True
    bpy.ops.wm.save_as_mainfile(filepath=P_SRC, relative_remap=True, compress=False)
    report["source_blend"] = P_SRC
else:
    bpy.ops.wm.open_mainfile(filepath=P_SRC)
if "export" in STAGES:
    report["export"] = do_export()
if "render" in STAGES:
    report["renders"] = do_renders()
    report["render_dir"] = RUNS
with open(os.path.join(RUNS, "run_%s.json" % "_".join(STAGES)), "w") as f:
    json.dump(report, f, indent=1, default=str)
print("ASTRA_B01_DONE", json.dumps({k: report[k] for k in report if k in ("triangles", "projection_check", "footprint_px")}, default=str))

