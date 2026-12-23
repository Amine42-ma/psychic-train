#!/usr/bin/env python3
"""
Generates the detailed 3D models (3 cars, wheel, ball) as .glb files with Blender's Python API.

    pip install bpy numpy scipy
    python3 build_models.py . [striker volt titan wheel ball]

Cars: lofted superelliptic hull + cabin, real wheel arches (boolean), decals projected onto the
surface with a BVH tree (racing stripes, light bars, panel seams, fender flares, vents), wings
(airfoil profile), mirrors, exhausts, diffuser...   Front of the car = +Y in Blender (-Z in Godot).
"""
import math
import os
import sys

import bpy  # must come first: registers bmesh / mathutils
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from scipy.interpolate import PchipInterpolator

OUT = sys.argv[1] if len(sys.argv) > 1 else "models"
os.makedirs(OUT, exist_ok=True)

MAT_DEFS = {
    "paint":      dict(color=(0.92, 0.92, 0.92), metallic=0.45, rough=0.22),
    "accent":     dict(color=(0.93, 0.93, 0.95), metallic=0.2, rough=0.32),
    "trim":       dict(color=(0.02, 0.02, 0.025), metallic=0.1, rough=0.55),
    "carbon":     dict(color=(0.035, 0.037, 0.045), metallic=0.45, rough=0.34),
    "glass":      dict(color=(0.02, 0.045, 0.075), metallic=0.85, rough=0.05),
    "light_f":    dict(color=(1, 1, 0.9), metallic=0.0, rough=0.15, emit=(1, 0.95, 0.8), strength=5.0),
    "led":        dict(color=(0.8, 0.92, 1), metallic=0.0, rough=0.2, emit=(0.75, 0.9, 1.0), strength=7.0),
    "light_r":    dict(color=(1, 0.04, 0.04), metallic=0.0, rough=0.2, emit=(1, 0.03, 0.02), strength=5.0),
    "metal":      dict(color=(0.7, 0.72, 0.76), metallic=1.0, rough=0.28),
    "chrome":     dict(color=(0.92, 0.93, 0.95), metallic=1.0, rough=0.07),
    "caliper":    dict(color=(0.9, 0.05, 0.03), metallic=0.3, rough=0.35),
    "plate":      dict(color=(0.88, 0.88, 0.82), metallic=0.0, rough=0.4),
    "tire":       dict(color=(0.018, 0.018, 0.02), metallic=0.0, rough=0.8),
    "rim":        dict(color=(0.86, 0.88, 0.92), metallic=1.0, rough=0.16),
    "rim_dark":   dict(color=(0.04, 0.04, 0.05), metallic=0.5, rough=0.4),
    "brake":      dict(color=(0.16, 0.16, 0.17), metallic=0.9, rough=0.4),
    "ball_panel": dict(color=(0.07, 0.09, 0.13), metallic=0.85, rough=0.2),
    "ball_glow":  dict(color=(0.2, 0.9, 1.0), metallic=0.0, rough=0.3, emit=(0.2, 0.9, 1.0), strength=3.5),
}


# --------------------------------------------------------------------------- helpers
def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_materials(names):
    mats = []
    for n in names:
        d = MAT_DEFS[n]
        m = bpy.data.materials.new(n)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*d["color"], 1.0)
        b.inputs["Metallic"].default_value = d["metallic"]
        b.inputs["Roughness"].default_value = d["rough"]
        if "emit" in d:
            b.inputs["Emission Color"].default_value = (*d["emit"], 1.0)
            b.inputs["Emission Strength"].default_value = d["strength"]
        mats.append(m)
    return mats


class Collector:
    """Merges many bmesh parts into one final mesh with a shared material list."""

    def __init__(self, mat_names):
        self.mat_names = list(mat_names)
        self.bm = bmesh.new()

    def mi(self, name):
        return self.mat_names.index(name)

    def add_bm(self, part, recalc=True):
        if recalc:
            bmesh.ops.recalc_face_normals(part, faces=part.faces[:])
        me = bpy.data.meshes.new("tmp")
        part.to_mesh(me)
        part.free()
        self.bm.from_mesh(me)
        bpy.data.meshes.remove(me)

    def add_mesh(self, me):
        self.bm.from_mesh(me)

    def finish(self, name, sharp_angle=40.0):
        bm = self.bm
        for f in bm.faces:
            f.smooth = True
        lim = math.radians(sharp_angle)
        for e in bm.edges:
            if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > lim:
                e.smooth = False
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        for m in make_materials(self.mat_names):
            me.materials.append(m)
        ob = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(ob)
        return ob


def set_mat(bm, idx):
    for f in bm.faces:
        f.material_index = idx


def tf(bm, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    m = Matrix.Translation(loc) @ Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") \
        @ Matrix.Rotation(rot[0], 4, "X") @ Matrix.Diagonal((*scale, 1.0))
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)


def box(size, loc, mat_i, rot=(0, 0, 0), bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]
        v.co.y *= size[1]
        v.co.z *= size[2]
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, affect="EDGES", profile=0.5)
    tf(bm, loc, rot)
    set_mat(bm, mat_i)
    return bm


def ellipsoid(radii, loc, mat_i, rot=(0, 0, 0), seg=20):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=max(8, seg // 2), radius=1.0)
    tf(bm, loc, rot, radii)
    set_mat(bm, mat_i)
    return bm


def cylinder(radius, depth, loc, mat_i, rot=(0, 0, 0), seg=24, radius2=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg, radius1=radius,
                          radius2=radius if radius2 is None else radius2, depth=depth)
    tf(bm, loc, rot)
    set_mat(bm, mat_i)
    return bm


def beam(a, b, r, mat_i, seg=10):
    """Round bar from a to b."""
    a, b = Vector(a), Vector(b)
    d = b - a
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg, radius1=r, radius2=r, depth=d.length)
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation((a + b) / 2) @ rot, verts=bm.verts)
    set_mat(bm, mat_i)
    return bm


def superellipse(hw, zb, zt, n, k):
    zc = (zb + zt) / 2.0
    hh = (zt - zb) / 2.0
    pts = []
    for i in range(k):
        t = 2 * math.pi * i / k
        c, s = math.cos(t), math.sin(t)
        x = hw * math.copysign(abs(c) ** (2.0 / n), c)
        z = zc + hh * math.copysign(abs(s) ** (2.0 / n), s)
        pts.append((x, z))
    return pts


def loft(keys, n, taper, k=64, mid_step=0.06, tip_steps=10, nose=None):
    nose = nose or taper
    """keys: [(y, half_width, z_bottom, z_top)] -> closed smooth bmesh with rounded tips."""
    a = np.array(keys, dtype=float)
    ys = a[:, 0]
    fhw = PchipInterpolator(ys, a[:, 1])
    fzb = PchipInterpolator(ys, a[:, 2])
    fzt = PchipInterpolator(ys, a[:, 3])
    y0, y1 = float(ys[0]), float(ys[-1])

    stations = []
    for i in range(1, tip_steps):
        phi = (math.pi / 2) * i / tip_steps
        stations.append((y0 + taper * (1 - math.cos(phi)), math.sin(phi)))
    mid0, mid1 = y0 + taper, y1 - nose
    cnt = max(2, int((mid1 - mid0) / mid_step))
    for yy in np.linspace(mid0, mid1, cnt + 1):
        stations.append((float(yy), 1.0))
    for i in range(tip_steps - 1, 0, -1):
        phi = (math.pi / 2) * i / tip_steps
        stations.append((y1 - nose * (1 - math.cos(phi)), math.sin(phi)))

    bm = bmesh.new()
    rings = []
    for y, s in stations:
        hw, zb, zt = float(fhw(y)), float(fzb(y)), float(fzt(y))
        zc = (zb + zt) / 2.0
        hh = (zt - zb) / 2.0 * s
        pts = superellipse(hw * s, zc - hh, zc + hh, n, k)
        rings.append([bm.verts.new((x, y, z)) for x, z in pts])

    def apex(y):
        zc = (float(fzb(y)) + float(fzt(y))) / 2.0
        return bm.verts.new((0.0, y, zc))

    for r0, r1 in zip(rings[:-1], rings[1:]):
        for j in range(k):
            bm.faces.new((r0[j], r0[(j + 1) % k], r1[(j + 1) % k], r1[j]))
    a0, a1 = apex(y0), apex(y1)
    for j in range(k):
        bm.faces.new((a0, rings[0][(j + 1) % k], rings[0][j]))
        bm.faces.new((a1, rings[-1][j], rings[-1][(j + 1) % k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm, (fhw, fzb, fzt)


# --------------------------------------------------------------------------- decals (BVH projection)
class Surface:
    """Ray-casts onto the car body so that decals hug the real surface."""

    def __init__(self, col):
        self.col = col
        col.bm.faces.ensure_lookup_table()
        col.bm.faces.index_update()
        self.bvh = BVHTree.FromBMesh(col.bm, epsilon=0.0)
        self.mats = [f.material_index for f in col.bm.faces]   # snapshot: later decals change the table

    def hit(self, origin, direction, allow=None, min_abs_x=0.0):
        loc, nor, idx, _d = self.bvh.ray_cast(Vector(origin), Vector(direction).normalized())
        if loc is None or abs(loc.x) < min_abs_x:
            return None
        if allow is not None:
            mi = self.mats[idx]
            if mi not in allow:
                return None
        return loc, nor

    def path(self, origins, direction, allow=None, min_abs_x=0.0):
        """Returns list of runs; every run is a list of (loc, normal) with valid hits."""
        runs, cur = [], []
        for o in origins:
            h = self.hit(o, direction, allow, min_abs_x)
            if h is None:
                if len(cur) > 1:
                    runs.append(cur)
                cur = []
            else:
                cur.append(h)
        if len(cur) > 1:
            runs.append(cur)
        return runs


def ribbon(col, run, width, off, mat_i, lift=0.0, widths=None):
    """Flat strip (optionally with a raised lip of height `lift`) following hits."""
    if len(run) < 2:
        return
    # smooth normals a little to avoid facet jitter
    ns = []
    for i in range(len(run)):
        n = Vector((0, 0, 0))
        for j in range(max(0, i - 2), min(len(run), i + 3)):
            n += run[j][1]
        ns.append(n.normalized())
    bm = bmesh.new()
    A, B, A2, B2 = [], [], [], []
    for i, (p, _n) in enumerate(run):
        a = run[max(i - 1, 0)][0]
        b = run[min(i + 1, len(run) - 1)][0]
        t = b - a
        if t.length < 1e-6:
            t = Vector((0, 1, 0))
        t.normalize()
        n = ns[i]
        w = n.cross(t)
        if w.length < 1e-6:
            continue
        w.normalize()
        hw = (widths[i] if widths else width) * 0.5
        o = off
        A.append(bm.verts.new(p + w * hw + n * o))
        B.append(bm.verts.new(p - w * hw + n * o))
        if lift > 0:
            A2.append(bm.verts.new(p + w * hw + n * (o + lift)))
            B2.append(bm.verts.new(p - w * hw + n * (o + lift)))
    top_a, top_b = (A2, B2) if lift > 0 else (A, B)
    faces = []
    for i in range(len(A) - 1):
        faces.append(bm.faces.new((top_a[i], top_a[i + 1], top_b[i + 1], top_b[i])))
        if lift > 0:
            faces.append(bm.faces.new((A[i], A[i + 1], A2[i + 1], A2[i])))
            faces.append(bm.faces.new((B[i + 1], B[i], B2[i], B2[i + 1])))
    # orient: every face normal should agree with the surface normal
    for f in faces:
        c = f.calc_center_median()
        if f.normal.dot(ns[min(len(ns) - 1, len(ns) // 2)]) < 0 and lift == 0:
            f.normal_flip()
    if lift > 0:
        # raised lip: make all faces point away from the strip centre line
        cen = Vector((0, 0, 0))
        for v in bm.verts:
            cen += v.co
        cen /= len(bm.verts)
        for f in faces:
            pass
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    set_mat(bm, mat_i)
    col.add_bm(bm, recalc=False)


def line_origins(a, b, n):
    a, b = Vector(a), Vector(b)
    return [a.lerp(b, i / (n - 1)) for i in range(n)]


# --------------------------------------------------------------------------- sculpting
def prism(bm, pts, d):
    f = bm.faces.new([bm.verts.new(p) for p in pts])
    ext = bmesh.ops.extrude_face_region(bm, geom=[f])["geom"]
    bmesh.ops.translate(bm, vec=d, verts=[v for v in ext if isinstance(v, bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])


def sculpt(bm, fhw, W):
    """Integrated wheel fenders, bonnet channels and a concave door scallop."""
    g = lambda v, c, w: math.exp(-((v - c) / w) ** 2)
    sm = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(min(max((v - a) / (b - a), 0.0), 1.0))
    for v in bm.verts:
        x, y, z = v.co
        hw = max(float(fhw(y)), 0.3)
        u = abs(x) / hw
        wg = max(g(y, W["fy"], .46), g(y, W["ry"], .50))
        side = sm(.45, .9, u)
        x *= 1 + max((W["x"] + .17) / hw - 1, 0) * wg * side
        top = sm(0.05, 0.3, z)
        z += top * (.14 * wg * g(u, .76, .2)
                    - .06 * sm(.6, 1.0, y) * g(u, .42, .11)
                    + .035 * sm(.6, 1.0, y) * g(u, 0, .2))
        dent = .11 * g(z, .07, .13) * sm(-.8, .1, y) * (1 - wg) * side
        x -= math.copysign(dent, x)
        v.co = (x, y, z)
    bm.normal_update()


def fine_details(col, S, sp, parts):
    M, W, add = col.mi, sp["wheels"], parts.append
    ty, tz = sp["hull"][0][0], sp["hull"][0][2]
    th = sp["hull"][0][3] - tz
    Z = lambda v: tz + v * th
    AY, AX = (math.pi/2, 0, 0), (0, math.pi/2, 0)
    def chain(pts, r, m):
        for p, q in zip(pts, pts[1:]):
            add(beam(p, q, r, M(m), seg=8))
    for sx in (-1, 1):
        chain([(sx*.10, ty+.07, Z(.82)), (sx*.42, ty+.09, Z(.82)), (sx*.65, ty+.13, Z(.84)), (sx*.61, ty+.13, Z(.70))], .017, "light_r")
        for k in range(4):
            x = .18 + k*.09
            chain([(sx*x, ty+.11, Z(.69)), (sx*(x+.045), ty+.10, Z(.75))], .009, "light_r")
        for r, l, dy, m in ((.092, .2, .03, "chrome"), (.07, .205, .028, "trim"), (.042, .207, .027, "metal")):
            add(cylinder(r, l, (sx*.42, ty+dy, Z(.47)), M(m), rot=AY, seg=32))
    for k in range(-2, 3):
        add(box((.022, .24, th*.25), (k*.22, ty+.08, Z(.15)), M("carbon"), bevel=.006))
    add(box((.11, .04, .05), (0, ty-.04, Z(.2)), M("light_r"), bevel=.01))
    add(box((.36, .02, th*.2), (0, ty-.006, Z(.48)), M("plate"), bevel=.004))
    chain([(-.55, ty+.02, Z(0)), (.55, ty+.02, Z(0))], .018, "accent")
    R = W["r"] + .15
    for sx in (-1, 1):
        for wy in (W["fy"], W["ry"]):               # arch rivets
            for i in range(11):
                a = math.radians(18 + 144*i/10)
                h = S.hit((sx*3, wy + R*math.cos(a), R*math.sin(a)), (-sx, 0, 0))
                if h:
                    add(ellipsoid((.017,)*3, h[0] + h[1]*.012, M("chrome"), seg=8))
        for k in range(4):                          # rear fender louvres
            y = W["ry"] - .12 + k*.08
            for run in S.path(line_origins((sx*.52, y, 3), (sx*.84, y, 3), 14), (0, 0, -1)):
                ribbon(col, run, .03, .006, M("trim"), lift=.012)
        h = S.hit((sx*.36, sp["hood_y"][1]+.04, 3), (0, 0, -1))   # bonnet pins
        if h:
            add(cylinder(.04, .022, h[0] + h[1]*.008, M("chrome"), seg=16))
            add(cylinder(.015, .032, h[0] + h[1]*.01, M("trim"), seg=10))
        my = sp["cabin"][-1][0] - .42
        mz = sp["cabin"][0][2] + .22
        chain([(sx*.74, my+.058, mz), (sx*.90, my+.042, mz)], .01, "led")
    h = S.hit((3, W["ry"]+.62, .34), (-1, 0, 0))    # fuel cap
    if h:
        add(cylinder(.078, .03, h[0] + h[1]*.01, M("chrome"), rot=AX, seg=24))
        add(cylinder(.05, .036, h[0] + h[1]*.012, M("carbon"), rot=AX, seg=6))
    yw = sp["cabin"][-1][0]
    for x0, x1 in ((-.05, -.48), (.44, .03)):       # wipers
        hs = [S.hit((x0 + (x1-x0)*i/5, yw - .12 - .14*i/5, 3), (0, 0, -1)) for i in range(6)]
        chain([h[0] + h[1]*.022 for h in hs if h], .01, "carbon")
    a, b = S.hit((0, -.35, 3), (0, 0, -1)), S.hit((0, -.82, 3), (0, 0, -1))
    if a and b and "face" not in sp:                 # shark fin
        za, zb = a[0].z - .03, b[0].z - .03
        fin = bmesh.new()
        prism(fin, [(-.012, -.35, za), (-.012, -.82, zb), (-.012, -.96, zb+.2), (-.012, -.78, zb+.2)], (.024, 0, 0))
        set_mat(fin, M("accent"))
        add(fin)
    ny, nz = sp["hull"][-1][0], sp["hull"][-1][2] - .06
    nh = sp["hull"][-1][3] + .16 - nz
    face, extra = sp.get("face"), sp.get("extra")
    def top(x, y):
        h = S.hit((x, y, 3), (0, 0, -1))
        return h[0].z if h else Z(1)
    if face == "bar":
        chain([(-.26, ny-.02, nz+.72*nh), (.26, ny-.02, nz+.72*nh)], .014, "led")
    if face == "round":
        for sx in (-1, 1):
            add(cylinder(.105, .1, (sx*.47, ny-.14, nz+.77*nh), M("chrome"), rot=AY, seg=32))
            add(cylinder(.082, .11, (sx*.47, ny-.135, nz+.77*nh), M("light_f"), rot=AY, seg=32))
    if extra == "ducktail":
        y = ty + .22
        z = top(0, y)
        add(airfoil(1.25, .34, .05, (0, y - .04, z + .09), M("accent"), .34))
        for sx in (-1, 1):
            chain([(sx*.45, y, top(sx*.45, y) - .02), (sx*.45, y - .05, z + .09)], .028, "carbon")
    if extra == "roofspoiler":
        y = sp["cabin"][0][0] + .32
        add(airfoil(1.1, .3, .045, (0, y - .12, top(0, y) + .05), M("paint"), .2))
    if extra == "fins":
        for sx in (-1, 1):
            z0, z1 = top(sx*.6, ty + .8), top(sx*.6, ty + .25)
            fin = bmesh.new()
            prism(fin, [(sx*.6, ty+.85, z0-.03), (sx*.6, ty+.15, z1-.05), (sx*.6, ty-.02, z1+.34), (sx*.6, ty+.25, z1+.34)], (.035, 0, 0))
            set_mat(fin, M("accent"))
            add(fin)
    if extra == "rollbar":
        y = sp["cabin"][0][0] - .14
        z = top(.7, y)
        h = max(k[3] for k in sp["cabin"]) - .05
        chain([(-.74, y, z - .05), (-.64, y, h), (.64, y, h), (.74, y, z - .05)], .045, "carbon")
        for x in (-.36, -.12, .12, .36):
            add(ellipsoid((.075, .06, .06), (x, y + .02, h + .07), M("led"), seg=12))
        for sx in (-1, 1):
            chain([(sx*.64, y, h), (sx*.74, y - .5, top(sx*.74, y - .5))], .03, "chrome")
            chain([(sx*.74, v, top(sx*.74, v) + .09) for v in (y - .1, (y + ty)/2, ty + .3)], .028, "chrome")
    chain([(.32 + .055*math.cos(i*math.pi/5), ny + .11 + .055*math.sin(i*math.pi/5), nz) for i in range(11)], .016, "caliper")


# --------------------------------------------------------------------------- cars
CAR_MATS = ["paint", "accent", "trim", "glass", "light_f", "light_r", "metal", "carbon", "caliper",
            "plate", "led", "chrome", "tire"]

CAR_SPECS = {
    "striker": dict(
        hull=[(-1.98, 0.80, -0.16, 0.30), (-1.65, 0.93, -0.18, 0.57), (-1.25, 0.98, -0.19, 0.61),
              (-0.60, 0.93, -0.20, 0.50), (0.20, 0.90, -0.20, 0.47), (0.90, 0.93, -0.19, 0.53),
              (1.25, 0.98, -0.18, 0.59), (1.68, 0.90, -0.14, 0.40), (1.98, 0.72, -0.08, 0.17)],
        cabin=[(-1.05, 0.56, 0.38, 0.52), (-0.78, 0.67, 0.38, 0.76), (-0.40, 0.71, 0.38, 0.87),
               (0.10, 0.72, 0.38, 0.89), (0.45, 0.71, 0.38, 0.84), (0.82, 0.64, 0.38, 0.62),
               (1.08, 0.54, 0.38, 0.49)],
        roof=(-0.45, 0.42), wheels=dict(fy=1.25, ry=-1.22, x=0.96, r=0.41),
        wing=dict(span=1.58, y=-1.76, z=0.86, chord=0.44, post_x=0.44, post_h=0.28, style="gt"),
        hn=3.6, hood_y=(0.95, 1.38), vents=True, scoop=True, roof_bar=False, bull=False, hl=1.98),
    "volt": dict(
        hull=[(-2.07, 0.78, -0.15, 0.27), (-1.68, 0.90, -0.17, 0.50), (-1.30, 0.95, -0.18, 0.58),
              (-0.60, 0.90, -0.19, 0.46), (0.30, 0.88, -0.19, 0.42), (1.00, 0.90, -0.18, 0.46),
              (1.40, 0.94, -0.17, 0.57), (1.78, 0.84, -0.13, 0.35), (2.07, 0.62, -0.06, 0.15)],
        cabin=[(-1.0, 0.52, 0.34, 0.47), (-0.68, 0.62, 0.34, 0.70), (-0.25, 0.66, 0.34, 0.79),
               (0.25, 0.66, 0.34, 0.79), (0.62, 0.62, 0.34, 0.62), (0.98, 0.54, 0.34, 0.47)],
        roof=(-0.32, 0.30), wheels=dict(fy=1.38, ry=-1.30, x=0.93, r=0.40),
        wing=dict(span=1.9, y=-1.95, z=1.04, chord=0.55, post_x=0.55, post_h=0.52, style="swan"),
        hn=3.9, hood_y=(1.0, 1.5), vents=True, scoop=False, roof_bar=False, bull=False, hl=2.07),
    "titan": dict(
        hull=[(-1.86, 0.88, -0.12, 0.40), (-1.50, 1.01, -0.14, 0.71), (-1.12, 1.05, -0.16, 0.79),
              (-0.50, 1.00, -0.17, 0.66), (0.30, 0.98, -0.17, 0.62), (0.90, 1.00, -0.16, 0.69),
              (1.18, 1.04, -0.15, 0.77), (1.56, 0.97, -0.10, 0.63), (1.86, 0.80, -0.04, 0.40)],
        cabin=[(-0.92, 0.70, 0.50, 0.70), (-0.62, 0.76, 0.50, 0.99), (-0.10, 0.78, 0.50, 1.09),
               (0.40, 0.76, 0.50, 1.03), (0.82, 0.70, 0.50, 0.83), (1.06, 0.62, 0.50, 0.66)],
        roof=(-0.35, 0.35), wheels=dict(fy=1.18, ry=-1.12, x=1.06, r=0.46),
        wing=None, hn=3.2, hood_y=(0.8, 1.3), vents=False, scoop=False, roof_bar=True, bull=True, hl=1.86),
}


def variant(base, fy, ry, x, r, L=1.0, Wd=1.0, H=1.0, cab=0.0, cabL=1.0, cabH=1.0, wedge=0.0, **kw):
    b = CAR_SPECS[base]
    top = max(k[0] for k in b["hull"])
    hull = [(y*L, w*Wd, zb, zt*H*(1 - wedge*y/top)) for y, w, zb, zt in b["hull"]]
    z0 = b["cabin"][0][2] * H * .96
    cabin = [(y*cabL + cab, w*Wd, z0, z0 + (zt - zb)*cabH) for y, w, zb, zt in b["cabin"]]
    return dict(b, hull=hull, cabin=cabin, roof=tuple(v*cabL + cab for v in b["roof"]),
                wheels=dict(fy=fy, ry=-ry, x=x, r=r), hl=b["hl"]*L, **kw)


CAR_SPECS["titan"]["extra"] = "ducktail"
CAR_SPECS["phantom"] = variant("volt", 1.41, 1.33, 0.95, 0.4, L=1.02, H=.9, cab=.1, cabH=.86, face="bar", extra="", wing=dict(span=1.95, y=-1.98, z=.82, chord=.5, post_x=.6, post_h=.3, style="swan"))
CAR_SPECS["brute"] = variant("titan", 1.22, 1.16, 1.1, 0.5, L=1.03, H=1.08, cab=.36, cabL=.72, cabH=1.12, face="std", extra="rollbar", wing=None, bull=False)
CAR_SPECS["comet"] = variant("striker", 1.1, 1.07, 0.94, 0.4, L=.87, H=1.06, cab=-.18, cabL=1.14, cabH=1.16, face="round", extra="roofspoiler", wing=None, scoop=False, vents=False)
CAR_SPECS["blade"] = variant("volt", 1.38, 1.3, 0.95, 0.41, wedge=.12, cabH=.95, cab=-.05, face="bar", extra="fins", wing=None)
CAR_SPECS["rebel"] = variant("striker", 1.33, 1.29, 0.97, 0.43, L=1.02, H=1.1, cab=-.3, cabL=.85, face="round", extra="ducktail", wing=None, scoop=True, vents=False)


def airfoil(span, chord, thick, loc, mat_i, tilt=0.12):
    N = 16
    prof = []
    for i in range(N + 1):
        t = i / N
        prof.append(((0.5 - t) * chord, thick * (4 * t * (1 - t)) ** 0.62))
    for i in range(N - 1, 0, -1):
        t = i / N
        prof.append(((0.5 - t) * chord, -0.28 * thick * (4 * t * (1 - t)) ** 0.62))
    bm = bmesh.new()
    left = [bm.verts.new((-span / 2, y, z)) for y, z in prof]
    right = [bm.verts.new((span / 2, y, z)) for y, z in prof]
    m = len(prof)
    for i in range(m):
        j = (i + 1) % m
        bm.faces.new((left[i], left[j], right[j], right[i]))
    bm.faces.new(left[::-1])
    bm.faces.new(right)
    tf(bm, loc, (tilt, 0, 0))
    set_mat(bm, mat_i)
    return bm


def build_car(name):
    reset_scene()
    sp = CAR_SPECS[name]
    col = Collector(CAR_MATS)
    M = col.mi
    W = sp["wheels"]

    # ---- hull (paint above the sill, dark carbon underneath) ----------------------------
    hull_bm, (fhw, fzb, fzt) = loft(sp["hull"][:-1] + [(sp["hull"][-1][0], sp["hull"][-1][1] + .06, sp["hull"][-1][2] - .06, sp["hull"][-1][3] + .16)],
                                  sp["hn"], taper=0.22, k=112, mid_step=0.035, tip_steps=14, nose=0.2)
    sculpt(hull_bm, fhw, W)
    for f in hull_bm.faces:
        c = f.calc_center_median()
        f.material_index = M("carbon") if (f.normal.z < -0.55 or c.z < -0.06) else M("paint")
    me = bpy.data.meshes.new("hull")
    hull_bm.to_mesh(me)
    hull_bm.free()
    for m in make_materials(CAR_MATS):
        me.materials.append(m)
    hull = bpy.data.objects.new("hull", me)
    bpy.context.collection.objects.link(hull)

    # wheel arches (boolean cut with an inner dark cap)
    cb = bmesh.new()
    arch_r = W["r"] + 0.075
    x_in = W["x"] - 0.34
    depth = 1.0
    for sx in (-1, 1):
        for y in (W["fy"], W["ry"]):
            cx = sx * (x_in + depth / 2.0)
            bmesh.ops.create_cone(cb, cap_ends=True, cap_tris=False, segments=48, radius1=arch_r,
                                  radius2=arch_r, depth=depth,
                                  matrix=Matrix.Translation((cx, y, 0.0)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
    ny = sp["hull"][-1][0]
    zb = sp["hull"][-1][2] - .06
    h = sp["hull"][-1][3] + .16 - zb
    shapes = [[(-.30, .10), (.30, .10), (.39, .50), (-.39, .50)]]
    for sx in (-1, 1):
        shapes.append([(sx*.45, .09), (sx*.70, .18), (sx*.66, .50), (sx*.49, .47)])
        shapes.append([(sx*.22, .62), (sx*.66, .66), (sx*.74, .90), (sx*.27, .78)])
    for pts in shapes:
        prism(cb, [(x, ny - .26, zb + v*h) for x, v in pts], (0, .6, 0))
    ty, tz = sp["hull"][0][0], sp["hull"][0][2]
    th = sp["hull"][0][3] - tz
    for pts in ([(-.68, .64), (.68, .64), (.73, .91), (-.73, .91)], [(-.62, .02), (.62, .02), (.52, .31), (-.52, .31)]):
        prism(cb, [(x, ty + .17, tz + v*th) for x, v in pts], (0, -.6, 0))
    set_mat(cb, M("trim"))
    cme = bpy.data.meshes.new("cutter")
    cb.to_mesh(cme)
    cb.free()
    for m in make_materials(CAR_MATS):
        cme.materials.append(m)
    cutter = bpy.data.objects.new("cutter", cme)
    bpy.context.collection.objects.link(cutter)
    mod = hull.modifiers.new("arches", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.object = cutter
    mod.solver = "EXACT"
    dg = bpy.context.evaluated_depsgraph_get()
    ev = hull.evaluated_get(dg)
    evme = ev.to_mesh()
    col.add_mesh(evme)
    ev.to_mesh_clear()

    # ---- cabin ----------------------------------------------------------------------------
    cab_bm, _ = loft(sp["cabin"], 2.5, taper=0.3, k=48)
    r0, r1 = sp["roof"]
    for f in cab_bm.faces:
        c = f.calc_center_median()
        f.material_index = M("paint") if (f.normal.z > 0.5 and r0 <= c.y <= r1) else M("glass")
    col.add_bm(cab_bm, recalc=False)

    S = Surface(col)
    PAINT = {M("paint")}
    PAINT_GLASS = {M("paint"), M("glass")}
    hy = max(k[0] for k in sp["hull"])
    ry_ = min(k[0] for k in sp["hull"])

    # ---- decals: racing stripes over bonnet / roof / boot -------------------------------------
    if name not in ("titan", "brute", "comet"):
        for sx in (-1, 1):
            origins = line_origins((sx * 0.16, ry_ + 0.12, 3.0), (sx * 0.16, hy - 0.12, 3.0), 240)
            for run in S.path(origins, (0, 0, -1), PAINT):
                ribbon(col, run, 0.15, 0.006, M("accent"))
    else:
        # titan: single wide centre stripe + hood/roof split
        origins = line_origins((0, ry_ + 0.1, 3.0), (0, hy - 0.1, 3.0), 240)
        for run in S.path(origins, (0, 0, -1), PAINT):
            ribbon(col, run, 0.34, 0.006, M("accent"))
    # side rocker stripe
    for sx in (-1, 1):
        origins = line_origins((sx * 3.0, ry_ + 0.3, -0.02), (sx * 3.0, hy - 0.3, -0.02), 260)
        for run in S.path(origins, (-sx, 0, 0), PAINT):
            ribbon(col, run, 0.07, 0.006, M("accent"))

    # ---- panel seams ---------------------------------------------------------------------------
    seams_y = [hy - 0.78 - sp["hood_y"][0] * 0 + 0.0]
    hood0, hood1 = sp["hood_y"]
    for yy in (hood0 - 0.05, -1.28 if name != "titan" else -1.05):
        origins = line_origins((-0.9, yy, 3.0), (0.9, yy, 3.0), 90)
        for run in S.path(origins, (0, 0, -1), PAINT):
            ribbon(col, run, 0.014, 0.005, M("trim"))
    for sx in (-1, 1):
        for yy in (0.62 if name != "volt" else 0.7, -0.55):
            origins = line_origins((sx * 3.0, yy, -0.12), (sx * 3.0, yy, 0.52), 40)
            for run in S.path(origins, (-sx, 0, 0), PAINT):
                ribbon(col, run, 0.014, 0.005, M("trim"))
        # door handle
        for run in S.path(line_origins((sx * 3.0, -0.18, 0.30), (sx * 3.0, 0.02, 0.30), 6), (-sx, 0, 0), PAINT):
            ribbon(col, run, 0.035, 0.014, M("trim"))
        # pillar behind the door glass
        for run in S.path(line_origins((sx * 3.0, -0.12, 0.45), (sx * 3.0, -0.12, 0.95), 24), (-sx, 0, 0),
                          {M("glass")}):
            ribbon(col, run, 0.05, 0.004, M("carbon"))

    # ---- fender flares (raised lip around every arch) -------------------------------------------
    flare_w = 0.045 if name != "titan" else 0.08
    flare_h = 0.012 if name != "titan" else 0.022
    for sx in (-1, 1):
        for wy in (W["fy"], W["ry"]):
            rr = arch_r + flare_w * 0.5 - 0.005
            origins = []
            for i in range(0, 61):
                th = math.radians(-6 + 192 * i / 60)
                origins.append((sx * 3.0, wy + rr * math.cos(th) * 1.0, rr * math.sin(th)))
            # keep only the upper arc (z > -0.05)
            for run in S.path(origins, (-sx, 0, 0), PAINT, min_abs_x=0.66):
                ribbon(col, run, flare_w, 0.004, M("carbon"), lift=flare_h)

    # ---- light bars -------------------------------------------------------------------------------
    zb_f = float(fzb(hy - 0.3))
    zt_f = float(fzt(hy - 0.3))
    # ---- bonnet vents ----------------------------------------------------------------------------------
    if sp["vents"]:
        for sx in (-1, 1):
            for k in range(5):
                yy = hood0 + 0.12 + k * 0.065
                origins = line_origins((sx * 0.1, yy, 3.0), (sx * 0.4, yy, 3.0), 12)
                for run in S.path(origins, (0, 0, -1), PAINT | {M("accent")}):
                    ribbon(col, run, 0.028, 0.012, M("trim"))
    # side intakes behind the front wheel
    for sx in (-1, 1):
        for run in S.path(line_origins((sx * 3.0, W["fy"] - 0.75, 0.12), (sx * 3.0, W["fy"] - 0.45, 0.12), 20),
                          (-sx, 0, 0), PAINT):
            ribbon(col, run, 0.16, 0.007, M("trim"))
        for k in range(3):
            for run in S.path(line_origins((sx * 3.0, W["fy"] - 0.74, 0.07 + k * 0.05),
                                           (sx * 3.0, W["fy"] - 0.46, 0.07 + k * 0.05), 14), (-sx, 0, 0), PAINT | {M("trim")}):
                ribbon(col, run, 0.012, 0.011, M("chrome"))

    # ---- solid parts --------------------------------------------------------------------------------------
    parts = []
    zb2 = float(fzb(ry_ + 0.35))
    hw2 = float(fhw(ry_ + 0.35))
    hwv = float(fhw(hy - 0.3))
    # splitter + diffuser
    ny = hy
    nz = sp["hull"][-1][2] - .06
    nh = sp["hull"][-1][3] + .16 - nz
    pl = bmesh.new()
    prism(pl, [(x, y, nz - .035) for x, y in ((-.93, ny-.55), (-.82, ny-.12), (-.5, ny+.07), (0, ny+.11),
                                              (.5, ny+.07), (.82, ny-.12), (.93, ny-.55))], (0, 0, .045))
    set_mat(pl, M("carbon"))
    parts.append(pl)
    for sx in (-1, 1):
        lip = [(0, ny+.11), (.5, ny+.07), (.82, ny-.12), (.93, ny-.55)]
        for p, q in zip(lip, lip[1:]):
            parts.append(beam((sx*p[0], p[1], nz-.012), (sx*q[0], q[1], nz-.012), .016, M("accent")))
        for dz in (.12, .26):                       # canards
            parts.append(beam((sx*.74, ny-.14, nz+dz), (sx*.98, ny-.42, nz+dz+.07), .022, M("carbon")))
        z0, z1 = nz + .70*nh, nz + .84*nh           # headlights
        parts.append(beam((sx*.27, ny-.07, z0+.02), (sx*.68, ny-.17, z1), .013, M("led")))
        for x in (.37, .52):
            yy = ny - .11 - (x-.37)*.3
            parts.append(ellipsoid((.055, .04, .034), (sx*x, yy, z0), M("chrome")))
            parts.append(ellipsoid((.032, .02, .022), (sx*x, yy+.033, z0), M("light_f")))
        for v in (.22, .36):
            parts.append(beam((sx*.49, ny-.1, nz+v*nh), (sx*.66, ny-.15, nz+(v+.03)*nh), .012, M("metal")))
    for v, w_ in ((.20, .31), (.30, .34), (.40, .36)):
        parts.append(beam((-w_, ny-.08, nz+v*nh), (w_, ny-.08, nz+v*nh), .011, M("chrome")))
    # side skirts
    sy = (W["fy"] + W["ry"]) / 2.0
    for sx in (-1, 1):
        parts.append(box((0.07, abs(W["fy"] - W["ry"]) - 1.1, 0.1), (sx * 0.95, sy, -0.12), M("carbon"), bevel=0.02))
    mz, my = sp["cabin"][0][2] + .22, sp["cabin"][-1][0] - .42
    # mirrors
    for sx in (-1, 1):
        parts.append(box((0.19, 0.11, 0.08), (sx * 0.82, my, mz), M("paint"), rot=(0, 0, -sx * 0.15), bevel=0.025))
        parts.append(beam((sx * 0.68, my - .02, mz - .12), (sx * 0.77, my, mz - .04), 0.016, M("carbon")))
    # plate + antenna
    if "face" not in sp:
        parts.append(beam((0.32, -0.95, 0.74), (0.34, -1.28, 1.0), 0.008, M("carbon"), seg=6))
    # hood scoop
    if sp["scoop"]:
        parts.append(box((0.3, 0.48, 0.07), (0, 1.0, float(fzt(1.0)) + .03), M("carbon"), rot=(-0.1, 0, 0), bevel=0.02))
    # wing
    w = sp["wing"]
    if w:
        for sx in (-1, 1):
            if w["style"] == "swan":
                parts.append(beam((sx * w["post_x"], w["y"] + 0.18, w["z"] - w["post_h"] - 0.0),
                                  (sx * w["post_x"], w["y"] + 0.1, w["z"] - 0.04), 0.03, M("carbon")))
                parts.append(beam((sx * w["post_x"], w["y"] + 0.3, w["z"] - w["post_h"] - 0.02),
                                  (sx * w["post_x"], w["y"] + 0.18, w["z"] - w["post_h"]), 0.03, M("carbon")))
            else:
                parts.append(box((0.07, 0.14, w["post_h"]), (sx * w["post_x"], w["y"] + 0.04, w["z"] - w["post_h"] / 2 - 0.03),
                                 M("carbon"), bevel=0.015))
        parts.append(airfoil(w["span"], w["chord"], 0.045, (0, w["y"], w["z"]), M("accent"), 0.14))
        parts.append(airfoil(w["span"] * 0.96, w["chord"] * 0.4, 0.02, (0, w["y"] + 0.12, w["z"] + 0.1), M("paint"), 0.35))
        for sx in (-1, 1):
            parts.append(box((0.045, w["chord"] + 0.14, 0.24), (sx * w["span"] / 2, w["y"], w["z"] + 0.05), M("paint"), bevel=0.012))
            parts.append(box((0.05, w["chord"] * 0.6, 0.05), (sx * w["span"] / 2, w["y"] + 0.05, w["z"] - 0.09), M("accent"), bevel=0.01))
    rz = max(k[3] for k in sp["cabin"]) + .07
    if sp["roof_bar"]:
        parts.append(box((1.2, 0.17, 0.1), (0, 0.38, rz), M("carbon"), bevel=0.03))
        for sx in (-0.4, -0.2, 0.0, 0.2, 0.4):
            parts.append(box((0.14, 0.05, 0.07), (sx, 0.465, rz), M("led"), bevel=0.01))
        for sx in (-1, 1):
            parts.append(beam((sx * 0.55, 0.38, rz - .06), (sx * 0.5, 0.38, rz - .12), 0.02, M("carbon")))
    if sp["bull"]:
        # side steps + rear tow bar + spare box
        for sx in (-1, 1):
            parts.append(box((0.16, abs(W["fy"] - W["ry"]) - 0.9, 0.05), (sx * 1.03, sy, -0.18), M("carbon"), bevel=0.012))
    fine_details(col, S, sp, parts)
    for p in parts:
        col.add_bm(p)

    return col.finish("Body", sharp_angle=38.0)


# --------------------------------------------------------------------------- wheel
WHEEL_MATS = ["tire", "rim", "rim_dark", "metal", "brake", "caliper", "chrome"]


def spin_profile(bm, profile, mat_i, steps=48):
    vs = [bm.verts.new((x, 0.0, r)) for x, r in profile]
    es = [bm.edges.new((vs[i], vs[(i + 1) % len(vs)])) for i in range(len(vs))]
    res = bmesh.ops.spin(bm, geom=vs + es, cent=(0, 0, 0), axis=(1, 0, 0), dvec=(0, 0, 0),
                         angle=2 * math.pi, steps=steps, use_merge=True, use_duplicate=False)
    for g in res["geom_last"]:
        if isinstance(g, bmesh.types.BMFace):
            g.material_index = mat_i
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])


def tapered_bar(r0, r1, w0, w1, depth, x, mat_i, angle):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        tt = v.co.z + 0.5            # 0 at hub .. 1 at rim
        rad = r0 + tt * (r1 - r0)
        hw = (w0 + tt * (w1 - w0)) * 0.5
        v.co = Vector((x + v.co.x * depth, v.co.y * 2 * hw, rad))
    bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(angle, 3, "X"), verts=bm.verts)
    set_mat(bm, mat_i)
    return bm


def build_wheel():
    reset_scene()
    col = Collector(WHEEL_MATS)
    M = col.mi
    # tyre: sidewall with rim protector + shoulder grooves
    tire = [(-0.175, 0.272), (-0.2, 0.31), (-0.205, 0.36), (-0.185, 0.392), (-0.12, 0.408), (-0.07, 0.41),
            (-0.052, 0.398), (-0.035, 0.41), (0.035, 0.41), (0.052, 0.398), (0.07, 0.41), (0.12, 0.408),
            (0.185, 0.392), (0.205, 0.36), (0.2, 0.31), (0.175, 0.272)]
    bm = bmesh.new()
    spin_profile(bm, tire, M("tire"), 64)
    col.add_bm(bm, recalc=False)
    # rim barrel + polished lip
    barrel = [(-0.17, 0.262), (0.19, 0.262), (0.212, 0.282), (0.208, 0.30), (0.19, 0.296), (0.12, 0.296),
              (-0.17, 0.296)]
    bm = bmesh.new()
    spin_profile(bm, barrel, M("rim"), 56)
    col.add_bm(bm, recalc=False)
    lip = [(0.19, 0.262), (0.212, 0.282), (0.208, 0.30), (0.19, 0.285)]
    bm = bmesh.new()
    spin_profile(bm, lip, M("chrome"), 56)
    col.add_bm(bm, recalc=False)
    # dark dish behind the spokes
    dish = [(0.03, 0.0), (0.03, 0.27), (0.055, 0.27), (0.055, 0.0)]
    bm = bmesh.new()
    spin_profile(bm, dish, M("rim_dark"), 40)
    col.add_bm(bm, recalc=False)
    # brake disc + caliper (visible between the spokes)
    disc = [(-0.02, 0.0), (-0.02, 0.235), (0.0, 0.245), (0.02, 0.235), (0.02, 0.0)]
    bm = bmesh.new()
    spin_profile(bm, disc, M("brake"), 48)
    col.add_bm(bm, recalc=False)
    col.add_bm(box((0.075, 0.12, 0.085), (0.03, 0.0, 0.2), M("caliper"), bevel=0.014))
    # 5 twin spokes
    for i in range(5):
        a = i * math.tau / 5
        for off in (-0.085, 0.085):
            col.add_bm(tapered_bar(0.075, 0.268, 0.034, 0.052, 0.03, 0.135, M("rim"), a + off))
        col.add_bm(tapered_bar(0.07, 0.15, 0.09, 0.05, 0.026, 0.138, M("rim"), a))
    # hub cap + lug nuts
    hub = [(0.05, 0.0), (0.05, 0.085), (0.16, 0.085), (0.18, 0.06), (0.18, 0.0)]
    bm = bmesh.new()
    spin_profile(bm, hub, M("metal"), 36)
    col.add_bm(bm, recalc=False)
    for i in range(5):
        a = i * math.tau / 5 + math.pi / 5
        col.add_bm(cylinder(0.014, 0.03, (0.17, 0.11 * math.sin(a), 0.11 * math.cos(a)), M("chrome"),
                            rot=(0, math.pi / 2, 0), seg=6))
    X = (0, math.pi/2, 0)
    for i in range(24):
        a = i * math.tau / 24
        sn, cs = math.sin(a), math.cos(a)
        r = .17 if i % 2 else .207
        col.add_bm(cylinder(.012, .008, (.021, r*sn, r*cs), M("rim_dark"), rot=X, seg=8))
        col.add_bm(ellipsoid((.008, .009, .009), (.212, .288*sn, .288*cs), M("chrome"), seg=8))
    for i in range(40):
        a = i * math.tau / 40
        for x, off in ((-.093, 0), (.093, .5), (0, .25)):
            b = a + off * math.tau / 40
            col.add_bm(box((.05, .032, .012), (x, .41*math.sin(b), .41*math.cos(b)), M("tire"), rot=(-b, 0, 0)))
    ring = bmesh.new()
    spin_profile(ring, [(.200, .338), (.209, .340), (.209, .350), (.200, .352)], M("metal"), 56)
    col.add_bm(ring, recalc=False)
    col.add_bm(cylinder(.036, .022, (.186, 0, 0), M("caliper"), rot=X, seg=24))
    return col.finish("Wheel", sharp_angle=50.0)


# --------------------------------------------------------------------------- ball
BALL_MATS = ["ball_panel", "ball_glow"]


def build_ball(radius=2.0):
    reset_scene()
    ico = bmesh.new()
    bmesh.ops.create_icosphere(ico, subdivisions=3, radius=1.0)
    ico.verts.ensure_lookup_table()
    ico.faces.ensure_lookup_table()
    fcent = {f.index: f.calc_center_median().normalized() for f in ico.faces}
    bm = bmesh.new()
    cache = {}

    def nv(face_idx):
        if face_idx not in cache:
            cache[face_idx] = bm.verts.new(fcent[face_idx])
        return cache[face_idx]

    for v in ico.verts:
        n = v.co.normalized()
        faces = list(v.link_faces)
        ref = (fcent[faces[0].index] - n * n.dot(fcent[faces[0].index])).normalized()
        side = n.cross(ref)

        def ang(f):
            c = fcent[f.index]
            d = c - n * n.dot(c)
            return math.atan2(d.dot(side), d.dot(ref))

        faces.sort(key=ang)
        try:
            bm.faces.new([nv(f.index) for f in faces])
        except ValueError:
            pass
    ico.free()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.inset_individual(bm, faces=bm.faces[:], thickness=0.045, depth=0.022, use_even_offset=True)
    for f in bm.faces:
        f.material_index = 1 if len(f.verts) == 4 else 0
    for v in bm.verts:
        v.co *= radius
    col = Collector(BALL_MATS)
    col.add_bm(bm, recalc=False)
    return col.finish("Ball", sharp_angle=35.0)


# --------------------------------------------------------------------------- export
def export(ob, path):
    for o in bpy.data.objects:
        o.select_set(False)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_yup=True, export_apply=False, export_materials="EXPORT",
                              export_cameras=False, export_lights=False)
    print("wrote", path, os.path.getsize(path) // 1024, "KB")


if __name__ == "__main__":
    try:
        bpy.ops.preferences.addon_enable(module="io_scene_gltf2")
    except Exception as e:  # noqa
        print("gltf addon:", e)
    which = sys.argv[2:] or list(CAR_SPECS) + ["wheel"]
    for w in which:
        if w in CAR_SPECS:
            export(build_car(w), os.path.join(OUT, f"car_{w}.glb"))
        elif w == "wheel":
            export(build_wheel(), os.path.join(OUT, "wheel.glb"))
        elif w == "ball":
            export(build_ball(), os.path.join(OUT, "ball.glb"))
