"""
HALLS OF POWER - procedural Blender asset builder (Blender 5.x, run headless).

  blender -b --python tools/blender_build_assets.py -- [chars|props|weapons|all]

Builds low-poly, vertex-coloured GLB assets from code:
  assets/models/chars/<model>.glb     articulated character part kits
  assets/models/weapons/<weapon>.glb  weapon heads, pivoted at the grip
  assets/models/props/<prop>.glb      classroom / school modular furniture

Conventions (Blender): +X right, +Y forward, +Z up.  glTF export (+Y up) turns
+Y forward into Godot -Z forward and +Z up into Godot +Y up.  Each character part is
modelled around its own joint pivot; Godot assembles and animates the kit procedurally.
"""
import bpy, bmesh, math, os, sys
from mathutils import Vector, Matrix

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODELS = os.path.join(ROOT, "assets", "models")
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
WHAT = ARGS[0] if ARGS else "all"


# --------------------------------------------------------------------------- colour
def s2l(v):
    v = max(0.0, min(1.0, v / 255.0))
    return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4


def L(rgb):
    return (s2l(rgb[0]), s2l(rgb[1]), s2l(rgb[2]), 1.0)


def shade(col, f):
    return (max(0, min(255, col[0] * f)), max(0, min(255, col[1] * f)), max(0, min(255, col[2] * f)))


def make_material():
    m = bpy.data.materials.get("PSXVertex")
    if m:
        return m
    m = bpy.data.materials.new("PSXVertex")
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Col"
    nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.95
    bsdf.inputs["Metallic"].default_value = 0.0
    return m


MAT = None


# --------------------------------------------------------------------------- builder
class B:
    """Accumulates vertex-coloured solid pieces around a pivot."""
    def __init__(self):
        self.v = []
        self.f = []
        self.c = []

    def add(self, verts, faces, col):
        o = len(self.v)
        self.v.extend([tuple(p) for p in verts])
        for i, fc in enumerate(faces):
            self.f.append(tuple(o + k for k in fc))
            self.c.append(col if not isinstance(col, list) else col[min(i, len(col) - 1)])
        return self

    def add_multi(self, verts, faces, cols):
        o = len(self.v)
        self.v.extend([tuple(p) for p in verts])
        for fc, col in zip(faces, cols):
            self.f.append(tuple(o + k for k in fc))
            self.c.append(col)
        return self

    # ---- primitives ------------------------------------------------------
    def box(self, cx, cy, cz, sx, sy, sz, col, top_col=None, rot=(0, 0, 0), taper=1.0, shade_side=1.0):
        hx, hy, hz = sx / 2, sy / 2, sz / 2
        pts = []
        for iz in (-1, 1):
            tp = taper if iz > 0 else 1.0
            for ix, iy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                pts.append((ix * hx * tp, iy * hy * tp, iz * hz))
        R = Matrix.Rotation(rot[2], 3, 'Z') @ Matrix.Rotation(rot[1], 3, 'Y') @ Matrix.Rotation(rot[0], 3, 'X')
        pts = [tuple(R @ Vector(p) + Vector((cx, cy, cz))) for p in pts]
        faces = [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
        cols = [shade(col, 0.78), top_col or col, shade(col, shade_side), shade(col, shade_side * 0.95),
                shade(col, shade_side * 0.92), shade(col, shade_side * 0.9)]
        return self.add_multi(pts, faces, cols)

    def oct_rings(self, rings, col, cols=None, cap=True):
        """rings: [(z, half_x, half_y, cut_fraction)], octagonal cross-sections stacked along Z."""
        segs = 8
        allv = []
        for (z, hw, hd, cut) in rings:
            cx, cy = hw * cut, hd * cut
            pts = [(hw, hd - cy), (hw, -hd + cy), (hw - cx, -hd), (-hw + cx, -hd),
                   (-hw, -hd + cy), (-hw, hd - cy), (-hw + cx, hd), (hw - cx, hd)]
            allv.extend([(x, y, z) for x, y in pts])
        faces = []
        for r in range(len(rings) - 1):
            for i in range(segs):
                j = (i + 1) % segs
                faces.append((r * segs + i, r * segs + j, (r + 1) * segs + j, (r + 1) * segs + i))
        if cap:
            faces.append(tuple(range(segs - 1, -1, -1)))
            faces.append(tuple((len(rings) - 1) * segs + i for i in range(segs)))
        if cols is None:
            cols = [col] * len(faces)
            # subtle side-to-side baked value shifts (PS1-ish hand-painted feel)
            for k in range(len(faces) - 2):
                s = 0.92 + 0.07 * ((k // segs) % 2) + 0.05 * math.sin(k * 1.7)
                cols[k] = shade(col, s)
        return self.add_multi(allv, faces, cols)

    def cyl(self, cx, cy, cz, r0, r1, h, col, n=8, cols_alt=False, rot=(0, 0, 0)):
        """Cylinder/cone along local Z from -h/2 to +h/2."""
        verts = []
        for z, r in ((-h / 2, r0), (h / 2, r1)):
            for i in range(n):
                a = 2 * math.pi * i / n
                verts.append((math.cos(a) * r, math.sin(a) * r, z))
        faces = []
        for i in range(n):
            j = (i + 1) % n
            faces.append((i, j, n + j, n + i))
        faces.append(tuple(range(n - 1, -1, -1)))
        faces.append(tuple(n + i for i in range(n)))
        R = Matrix.Rotation(rot[2], 3, 'Z') @ Matrix.Rotation(rot[1], 3, 'Y') @ Matrix.Rotation(rot[0], 3, 'X')
        verts = [tuple(R @ Vector(p) + Vector((cx, cy, cz))) for p in verts]
        cols = [shade(col, 0.9 + 0.12 * ((i % 3) / 2.0)) for i in range(n)] + [shade(col, 0.85), shade(col, 1.02)]
        return self.add_multi(verts, faces, cols)

    def sphere(self, cx, cy, cz, rx, ry, rz, col, seg=8, rings=5, zmin=-1.0, zmax=1.0, shade_amp=0.1):
        verts = []
        lat_rows = []
        # rows from top (zmax) to bottom (zmin)
        for r in range(rings + 1):
            t = r / rings
            ang = math.acos(zmax) * (1 - t) + math.acos(zmin) * t
            z = math.cos(ang)
            rr = math.sin(ang)
            row = []
            if rr < 1e-4:
                row.append(len(verts))
                verts.append((cx, cy, cz + z * rz))
            else:
                for s in range(seg):
                    a = 2 * math.pi * s / seg + (math.pi / seg if r in (0, rings) else 0)
                    row.append(len(verts))
                    verts.append((cx + math.cos(a) * rr * rx, cy + math.sin(a) * rr * ry, cz + z * rz))
            lat_rows.append(row)
        faces = []
        for r in range(rings):
            a, b = lat_rows[r], lat_rows[r + 1]
            for s in range(seg):
                s2 = (s + 1) % seg
                if len(a) == 1:
                    faces.append((a[0], b[(s + 1) % seg] if len(b) > 1 else b[0], b[s] if len(b) > 1 else b[0]))
                elif len(b) == 1:
                    faces.append((a[s], a[s2], b[0]))
                else:
                    faces.append((a[s], a[s2], b[s2], b[s]))
        cols = [shade(col, (0.92 + shade_amp * math.sin(i * 2.3))) for i in range(len(faces))]
        return self.add_multi(verts, faces, cols)

    def pyramid(self, cx, cy, cz, sx, sy, h, col, top_shift=(0, 0)):
        hx, hy = sx / 2, sy / 2
        pts = [(cx - hx, cy - hy, cz), (cx + hx, cy - hy, cz), (cx + hx, cy + hy, cz), (cx - hx, cy + hy, cz),
               (cx + top_shift[0], cy + top_shift[1], cz + h)]
        faces = [(0, 1, 2, 3), (0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)]
        cols = [shade(col, 0.7), shade(col, 0.95), shade(col, 0.85), shade(col, 0.8), shade(col, 0.72)]
        return self.add_multi(pts, faces, cols)

    def ring_band(self, cx, cy, cz, rx, ry, h, col, n=10, thick=0.012):
        """Low-poly open ring (headband, armband)."""
        verts = []
        for z in (cz - h / 2, cz + h / 2):
            for rr in (1.0, 1.0 - thick / max(rx, ry, 0.01)):
                for i in range(n):
                    a = 2 * math.pi * i / n
                    verts.append((cx + math.cos(a) * rx * rr, cy + math.sin(a) * ry * rr, z))
        faces = []
        def idx(layer, rr, i): return layer * 2 * n + rr * n + (i % n)
        for i in range(n):
            j = i + 1
            faces.append((idx(0, 0, i), idx(0, 0, j), idx(1, 0, j), idx(1, 0, i)))  # outer
            faces.append((idx(0, 1, j), idx(0, 1, i), idx(1, 1, i), idx(1, 1, j)))  # inner
            faces.append((idx(1, 0, i), idx(1, 0, j), idx(1, 1, j), idx(1, 1, i)))  # top
            faces.append((idx(0, 0, j), idx(0, 0, i), idx(0, 1, i), idx(0, 1, j)))  # bottom
        return self.add(verts, faces, col)

    def empty(self):
        return len(self.f) == 0


# --------------------------------------------------------------------------- export
def clear_scene():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    for m in list(bpy.data.meshes):
        if m.users == 0:
            bpy.data.meshes.remove(m)


def make_object(name, b, uvscale=2.0):
    global MAT
    if MAT is None:
        MAT = make_material()
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(b.v, [], b.f)
    mesh.update()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    # face -> colour (bmesh keeps polygon order for normal recalculation)
    attr = mesh.color_attributes.new("Col", 'FLOAT_COLOR', 'CORNER')
    flat = []
    for pi, poly in enumerate(mesh.polygons):
        col = b.c[min(pi, len(b.c) - 1)]
        lc = L(col)
        for _ in poly.loop_indices:
            flat.extend(lc)
    attr.data.foreach_set("color", flat)
    uvl = mesh.uv_layers.new(name="UVMap")
    uvs = []
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            vi = mesh.loops[li].vertex_index
            x, y, z = b.v[vi]
            uvs.extend((x * uvscale + z * 0.37, z * uvscale + y * 0.23 + x * 0.11))
    uvl.data.foreach_set("uv", uvs)
    mesh.materials.append(MAT)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def export_glb(path, objs):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(
        filepath=path, export_format='GLB', use_selection=True, export_yup=True,
        export_apply=True, export_animations=False, export_skins=False,
        export_vertex_color='ACTIVE', export_all_vertex_colors=True,
        export_active_vertex_color_when_no_material=True, export_normals=True,
        export_texcoords=True, export_materials='EXPORT', export_extras=False,
    )
    print("EXPORTED", path, sum(len(o.data.polygons) for o in objs), "faces")


# =========================================================================== CHARACTERS
BASE = {
    "skin": (235, 176, 130), "skin2": (204, 142, 96),
    "hair": (74, 46, 28), "shirt": (60, 170, 190), "shirt2": (36, 122, 146),
    "pants": (46, 58, 100), "shoes": (210, 48, 40), "sole": (240, 238, 228),
    "accent": (246, 192, 50), "eye": (34, 28, 30), "sock": (240, 240, 232),
}


def build_character(name, p):
    """Returns dict part_name -> B, and model height scale."""
    col = dict(BASE)
    col.update(p.get("colors", {}))
    bulk = p.get("bulk", 1.0)
    wide = p.get("wide", 1.0) * bulk
    dep = p.get("depth", 1.0) * bulk
    hw = p.get("head_w", 1.0)
    parts = {}

    # ---- HIPS
    h = B()
    h.oct_rings([(-0.12, 0.165 * wide, 0.115 * dep, 0.32), (-0.02, 0.172 * wide, 0.118 * dep, 0.32),
                 (0.085, 0.16 * wide, 0.108 * dep, 0.32)], col["pants"])
    # belt
    h.oct_rings([(0.045, 0.17 * wide, 0.114 * dep, 0.32), (0.085, 0.165 * wide, 0.11 * dep, 0.32)], p.get("belt", (50, 42, 48)))
    h.box(0, 0.112 * dep, 0.065, 0.055, 0.022, 0.045, (220, 196, 96))  # buckle
    parts["hips"] = h

    # ---- TORSO
    t = B()
    t.oct_rings([(0.0, 0.158 * wide, 0.104 * dep, 0.33), (0.17, 0.178 * wide, 0.112 * dep, 0.33),
                 (0.35, 0.205 * wide, 0.118 * dep, 0.30), (0.49, 0.228 * wide, 0.12 * dep, 0.28),
                 (0.565, 0.168 * wide, 0.10 * dep, 0.35)], col["shirt"])
    # hem stripe
    t.oct_rings([(0.005, 0.164 * wide, 0.108 * dep, 0.33), (0.055, 0.166 * wide, 0.11 * dep, 0.33)], col.get("hem", col["shirt2"]))
    fd = 0.104 * dep  # front depth around waist; scaled below
    if p.get("style") in ("hoodie", "track"):
        # kangaroo pocket + hood roll + zipper
        t.box(0, 0.118 * dep + 0.006, 0.15, 0.20 * wide, 0.022, 0.11, col["shirt2"])
        t.box(0, 0.126 * dep + 0.008, 0.30, 0.022, 0.014, 0.36, col["accent"])
        t.sphere(0, -0.085 * dep, 0.55, 0.135 * wide, 0.085 * dep, 0.085, col["shirt2"], seg=8, rings=4)
        # hoodie strings
        for sx in (-0.055, 0.055):
            t.box(sx, 0.128 * dep, 0.44, 0.016, 0.014, 0.13, (240, 238, 224))
    elif p.get("style") in ("jacket", "suit", "blazer"):
        # lapel / open front with contrasting inner shirt
        inner = p.get("inner", (240, 238, 230))
        t.box(0, 0.123 * dep, 0.40, 0.115, 0.02, 0.26, inner, taper=0.9)
        for sx in (-1, 1):
            t.box(sx * 0.085 * wide, 0.132 * dep, 0.39, 0.085, 0.025, 0.30, col.get("lapel", col["shirt2"]),
                  rot=(0, 0, sx * -0.28))
        # buttons
        for z in (0.22, 0.13):
            t.box(0.04, 0.126 * dep + 0.008, z, 0.03, 0.016, 0.03, col["accent"])
        t.oct_rings([(0.01, 0.165 * wide, 0.108 * dep, 0.33), (0.065, 0.168 * wide, 0.11 * dep, 0.33)],
                    col.get("hem", col["shirt"]))
    elif p.get("style") == "tee":
        # simple crew neck collar
        t.oct_rings([(0.545, 0.135 * wide, 0.085 * dep, 0.36), (0.578, 0.115 * wide, 0.072 * dep, 0.36)],
                    col.get("collar", col["shirt2"]))
    # generic collar roll for non-suit
    if p.get("style") not in ("suit", "blazer", "jacket"):
        t.oct_rings([(0.52, 0.155 * wide, 0.095 * dep, 0.35), (0.568, 0.125 * wide, 0.08 * dep, 0.35)], col.get("collar", col["shirt2"]))

    if p.get("sash"):
        sc = p["sash"]
        # band across chest (front and back), slight diagonal
        t.box(0.0, 0.134 * dep, 0.295, 0.075, 0.022, 0.66, sc, rot=(0, 0.62, 0), top_col=shade(sc, 1.08))
        t.box(0.0, -0.13 * dep, 0.295, 0.075, 0.022, 0.66, sc, rot=(0, -0.62, 0), top_col=shade(sc, 0.9))
        t.sphere(0.155 * wide, 0.065, 0.50, 0.05, 0.04, 0.05, p.get("sash_badge", (250, 224, 120)), seg=8, rings=4)
    if p.get("backpack"):
        bc = p["backpack"]
        t.box(0, -0.175 * dep, 0.30, 0.30 * wide, 0.16 * dep, 0.38, bc)
        t.box(0, -0.185 * dep, 0.43, 0.25 * wide, 0.15 * dep, 0.12, shade(bc, 0.82))
        t.box(0, -0.265 * dep, 0.24, 0.19 * wide, 0.03, 0.15, shade(bc, 0.7))  # front pocket
        for sx in (-0.105 * wide, 0.105 * wide):
            t.box(sx, 0.128 * dep, 0.32, 0.036, 0.016, 0.44, shade(bc, 0.8), rot=(0.08, 0, 0))
    if p.get("lanyard"):
        lc = p["lanyard"]
        for sx in (-1, 1):
            t.box(sx * 0.065, 0.132 * dep, 0.405, 0.028, 0.014, 0.27, lc, rot=(0, sx * -0.3, 0))
        t.box(0, 0.138 * dep, 0.27, 0.09, 0.02, 0.11, (246, 244, 232))
        t.box(0, 0.15 * dep, 0.275, 0.055, 0.01, 0.045, lc)
    if p.get("tie"):
        tc = p["tie"]
        t.box(0, 0.136 * dep, 0.40, 0.05, 0.018, 0.10, shade(tc, 0.85))  # knot
        t.box(0, 0.138 * dep, 0.27, 0.058, 0.018, 0.30, tc, taper=0.55)
    if p.get("whistle"):
        t.box(0, 0.132 * dep, 0.44, 0.03, 0.016, 0.22, p["whistle"])
        t.box(0, 0.142 * dep, 0.32, 0.07, 0.03, 0.045, (226, 226, 232))
    if p.get("varsity_letter"):
        t.box(0.105 * wide, 0.128 * dep, 0.385, 0.085, 0.016, 0.095, p["varsity_letter"])
        t.box(0.105 * wide, 0.13 * dep, 0.43, 0.04, 0.016, 0.04, p["varsity_letter"])
    parts["torso"] = t

    # ---- HEAD (includes hair + head accessories)
    hd = B()
    hd.cyl(0, 0, 0.055, 0.058, 0.062, 0.10, col["skin"], n=8)
    hc = (0, 0, 0.215)
    hd.sphere(hc[0], hc[1], hc[2], 0.122 * hw, 0.118, 0.148, col["skin"], seg=10, rings=6)
    # ears
    for sx in (-1, 1):
        hd.box(sx * 0.124 * hw, -0.005, 0.215, 0.028, 0.05, 0.07, col["skin2"])
    # nose
    hd.pyramid(0, 0.112, 0.19, 0.042, 0.05, 0.055, col["skin2"], top_shift=(0, 0.02))
    # eyes (white + pupils + brows)
    ec_y = 0.112
    for sx in (-1, 1):
        hd.box(sx * 0.05 * hw, ec_y, 0.238, 0.05, 0.018, 0.036, (248, 246, 238))
        hd.box(sx * 0.046 * hw, ec_y + 0.012, 0.236, 0.024, 0.014, 0.03, col["eye"])
        hd.box(sx * 0.05 * hw, ec_y + 0.004, 0.272, 0.058, 0.018, 0.015, shade(col["hair"], 0.75))
    # mouth
    hd.box(0, ec_y - 0.004, 0.148, 0.065, 0.014, 0.013, (120, 62, 54))
    if p.get("mustache"):
        hd.box(0, ec_y + 0.014, 0.168, 0.095, 0.022, 0.028, p["mustache"])

    hair_style = p.get("hair_style", "short")
    hair_col = col["hair"]
    if hair_style != "bald":
        cap_top = {"short": 0.34, "buzz": 0.322, "messy": 0.35, "spiky": 0.36, "ponytail": 0.345}.get(hair_style, 0.34)
        hd.sphere(0, -0.012, 0.225, 0.131 * hw, 0.132, 0.155, hair_col, seg=10, rings=4, zmin=0.32, zmax=1.0)
        # back of the hair
        hd.box(0, -0.095, 0.25, 0.20 * hw, 0.075, 0.16, hair_col)
    if hair_style in ("messy", "spiky"):
        for i, (x, y) in enumerate(((-0.07, 0.02), (0.0, 0.06), (0.07, 0.01), (0.035, -0.05), (-0.04, -0.045))):
            hd.pyramid(x, y, 0.335, 0.065, 0.07, 0.085 if hair_style == "spiky" else 0.055, hair_col,
                       top_shift=(x * 0.4, y * 0.5))
    if hair_style == "ponytail":
        hd.sphere(0, -0.145, 0.255, 0.065, 0.085, 0.13, hair_col, seg=8, rings=4)
        hd.sphere(0, -0.105, 0.30, 0.05, 0.05, 0.05, col.get("accent", (240, 80, 80)), seg=8, rings=4)
    if hair_style == "bald":
        for sx in (-1, 1):
            hd.box(sx * 0.115 * hw, -0.025, 0.245, 0.035, 0.10, 0.075, hair_col)

    if p.get("glasses"):
        gc = p["glasses"]
        gy = ec_y + 0.022
        for sx in (-1, 1):
            hd.box(sx * 0.05 * hw, gy, 0.238, 0.07, 0.012, 0.058, gc)
            hd.box(sx * 0.05 * hw, gy + 0.008, 0.238, 0.052, 0.01, 0.04, (176, 216, 226))  # lens
            hd.box(sx * 0.117 * hw, gy - 0.03, 0.245, 0.014, 0.10, 0.014, gc)
        hd.box(0, gy + 0.004, 0.243, 0.035, 0.014, 0.014, gc)
    if p.get("headband"):
        hb = p["headband"]
        hd.ring_band(0, 0, 0.285, 0.134 * hw, 0.13, 0.045, hb, n=12, thick=0.02)
        hd.box(-0.125 * hw, -0.04, 0.275, 0.03, 0.06, 0.07, shade(hb, 0.8))  # knot tail
        hd.box(-0.14 * hw, -0.07, 0.24, 0.025, 0.04, 0.10, shade(hb, 0.9))
    if p.get("cap"):
        cc = p["cap"]
        brim = p.get("cap_brim", shade(cc, 0.82))
        hd.sphere(0, -0.005, 0.305, 0.142 * hw, 0.14, 0.10, cc, seg=10, rings=3, zmin=0.0, zmax=1.0)
        hd.ring_band(0, -0.005, 0.305, 0.143 * hw, 0.142, 0.035, shade(cc, 0.8), n=10, thick=0.014)
        hd.box(0, 0.165, 0.30, 0.215 * hw, 0.17, 0.025, brim, rot=(-0.12, 0, 0))
        hd.sphere(0, 0, 0.408, 0.025, 0.025, 0.018, shade(cc, 1.15), seg=6, rings=3)
        hd.box(0, 0.118 * hw, 0.345, 0.065, 0.02, 0.05, p.get("cap_logo", col["accent"]))
    if p.get("crown"):
        cc = p["crown"]
        hd.ring_band(0, -0.005, 0.375, 0.115 * hw, 0.11, 0.06, cc, n=10, thick=0.02)
        for i in range(5):
            a = math.pi * (0.15 + i * 0.175)
            x, y = math.cos(a) * 0.095 * hw, math.sin(a) * 0.095 * 0.9
            hd.pyramid(x, y, 0.39, 0.055, 0.045, 0.085, cc)
            hd.sphere(x, y, 0.485, 0.018, 0.018, 0.018, (230, 50, 50), seg=6, rings=3)
    if p.get("freckles"):
        for sx in (-0.06, 0.06):
            for k in (-0.015, 0.015):
                hd.box(sx + k, ec_y + 0.002, 0.205, 0.013, 0.012, 0.012, (176, 106, 70))
    parts["head"] = hd

    # ---- ARMS
    ua = B()
    sleeveless = p.get("sleeveless", False)
    short = p.get("short_sleeve", False)
    sc = col["shirt"] if not sleeveless else col["skin"]
    ua.oct_rings([(-0.28, 0.052 * bulk, 0.054 * bulk, 0.36), (-0.14, 0.058 * bulk, 0.06 * bulk, 0.36),
                  (0.01, 0.067 * bulk, 0.069 * bulk, 0.36)], sc)
    if p.get("sleeve_stripe"):
        ua.ring_band(0, 0, -0.22, 0.061 * bulk, 0.063 * bulk, 0.035, p["sleeve_stripe"], n=8, thick=0.012)
    if p.get("armband"):
        ua.ring_band(0, 0, -0.10, 0.071 * bulk, 0.073 * bulk, 0.06, p["armband"], n=8, thick=0.016)
    parts["upper_arm"] = ua

    fa = B()
    fc = col["shirt"] if not (short or sleeveless) else col["skin"]
    fa.oct_rings([(-0.265, 0.04 * bulk, 0.042 * bulk, 0.36), (-0.13, 0.047 * bulk, 0.049 * bulk, 0.36),
                  (0.01, 0.052 * bulk, 0.054 * bulk, 0.36)], fc)
    if p.get("cuff"):
        fa.ring_band(0, 0, -0.235, 0.049 * bulk, 0.05 * bulk, 0.04, p["cuff"], n=8, thick=0.012)
    if p.get("wristband"):
        fa.ring_band(0, 0, -0.20, 0.058 * bulk, 0.06 * bulk, 0.055, p["wristband"], n=8, thick=0.014)
    if short:
        # rolled sleeve
        fa.ring_band(0, 0, -0.02, 0.062 * bulk, 0.064 * bulk, 0.055, col["shirt2"], n=8, thick=0.016)
    parts["lower_arm"] = fa

    hand = B()
    hand.sphere(0, 0.006, -0.045, 0.05 * bulk, 0.04 * bulk, 0.068, col["skin"], seg=8, rings=4)
    hand.box(0.032 * bulk, 0.022, -0.07, 0.025, 0.035, 0.045, col["skin2"])  # thumb
    parts["hand"] = hand

    # ---- LEGS
    ul = B()
    ul.oct_rings([(-0.42, 0.058 * wide, 0.065 * dep, 0.36), (-0.2, 0.07 * wide, 0.077 * dep, 0.36),
                  (0.02, 0.083 * wide, 0.088 * dep, 0.36)], col["pants"])
    parts["upper_leg"] = ul

    ll = B()
    shorts = p.get("shorts", False)
    lc = col["skin"] if shorts else col["pants"]
    ll.oct_rings([(-0.40, 0.044 * wide, 0.048 * dep, 0.36), (-0.2, 0.053 * wide, 0.058 * dep, 0.36),
                  (0.01, 0.059 * wide, 0.064 * dep, 0.36)], lc)
    if shorts:
        # sock
        ll.oct_rings([(-0.395, 0.049 * wide, 0.053 * dep, 0.36), (-0.27, 0.054 * wide, 0.058 * dep, 0.36)], col["sock"])
        ll.ring_band(0, 0, -0.27, 0.057 * wide, 0.061 * dep, 0.03, col.get("sock_stripe", col["accent"]), n=8, thick=0.012)
        # shorts hem
        ll.oct_rings([(-0.03, 0.065 * wide, 0.07 * dep, 0.36), (0.02, 0.062 * wide, 0.068 * dep, 0.36)], col["pants"])
    parts["lower_leg"] = ll

    foot = B()
    sc2 = col["shoes"]
    # sole, upper, toe cap, side stripe, laces
    foot.box(0, 0.065, -0.048, 0.135 * bulk, 0.30, 0.038, col["sole"])
    foot.box(0, 0.055, -0.005, 0.125 * bulk, 0.27, 0.065, sc2, taper=0.92)
    foot.box(0, 0.135, 0.01, 0.132 * bulk, 0.13, 0.07, shade(sc2, 1.08), taper=0.82)
    foot.box(0, 0.075, 0.03, 0.07 * bulk, 0.17, 0.02, col["sole"])
    foot.box(0, 0.045, -0.008, 0.139 * bulk, 0.035, 0.04, col.get("shoe_stripe", (244, 244, 244)))
    foot.box(0, 0.045, 0.045, 0.09 * bulk, 0.06, 0.025, shade(sc2, 0.82))  # ankle collar
    parts["foot"] = foot
    return parts


CHARS = {
    "player": dict(style="hoodie", hair_style="messy", backpack=(246, 190, 44), headband=(220, 48, 42),
                   colors=dict(skin=(238, 182, 136), hair=(86, 50, 28), shirt=(34, 154, 172), shirt2=(24, 108, 130),
                               pants=(38, 46, 86), shoes=(208, 44, 40), accent=(246, 196, 48), hem=(246, 196, 48))),
    "ally": dict(style="track", hair_style="short", cap=(232, 116, 40), cap_logo=(250, 236, 200),
                 colors=dict(skin=(204, 146, 100), hair=(30, 26, 28), shirt=(116, 186, 62), shirt2=(74, 138, 42),
                             pants=(52, 86, 144), shoes=(240, 238, 230), accent=(250, 226, 120))),
    "hall_monitor": dict(style="tee", hair_style="short", cap=(36, 68, 148), cap_logo=(250, 200, 60), sash=(246, 136, 30),
                         short_sleeve=True, colors=dict(skin=(232, 176, 128), hair=(66, 42, 26), shirt=(42, 74, 150),
                                                        shirt2=(28, 52, 112), pants=(196, 168, 110), shoes=(40, 40, 48),
                                                        accent=(250, 200, 60))),
    "bully": dict(style="tee", hair_style="buzz", bulk=1.25, wide=1.08, head_w=1.08, short_sleeve=True, wide_stance=True,
                  wristband=(230, 230, 236), headband=(30, 30, 36),
                  colors=dict(skin=(224, 160, 112), hair=(198, 164, 76), shirt=(196, 44, 36), shirt2=(140, 28, 28),
                              pants=(44, 46, 58), shoes=(32, 32, 38), accent=(250, 204, 66))),
    "dodgeballer": dict(style="tee", hair_style="spiky", bulk=0.9, wide=0.95, head_w=1.04, short_sleeve=True, shorts=True,
                        headband=(220, 44, 44), glasses=(32, 30, 36), freckles=True, armband=None,
                        colors=dict(skin=(244, 194, 150), hair=(150, 88, 40), shirt=(244, 196, 44), shirt2=(190, 136, 24),
                                    pants=(36, 112, 66), shoes=(244, 240, 232), accent=(226, 54, 44),
                                    sock=(240, 240, 232), sock_stripe=(226, 54, 44))),
    "prefect": dict(style="jacket", hair_style="short", cap=(52, 34, 96), cap_logo=(250, 206, 70), sash=(250, 206, 70),
                    bulk=1.06, armband=(250, 206, 70), glasses=None, inner=(246, 244, 234), cuff=(250, 206, 70),
                    colors=dict(skin=(220, 164, 116), hair=(34, 28, 34), shirt=(74, 50, 128), shirt2=(48, 32, 90),
                                lapel=(250, 206, 70), pants=(48, 46, 62), shoes=(30, 28, 36), accent=(250, 206, 70))),
    "leader_hall": dict(style="jacket", hair_style="short", cap=(24, 46, 112), cap_logo=(252, 204, 64), sash=(250, 204, 64),
                        bulk=1.16, wide=1.05, head_w=1.04, inner=(246, 244, 234), short_sleeve=False, cuff=(250, 204, 64),
                        mustache=(58, 38, 28), whistle=(250, 204, 64), sleeve_stripe=None,
                        colors=dict(skin=(224, 168, 120), hair=(54, 36, 26), shirt=(42, 72, 156), shirt2=(26, 46, 104),
                                    lapel=(250, 204, 64), pants=(58, 52, 68), shoes=(28, 26, 34), accent=(250, 204, 64))),
    "leader_playground": dict(style="jacket", hair_style="ponytail", bulk=1.1, wide=1.02, head_w=1.0, short_sleeve=False,
                              headband=(246, 190, 40), whistle=(250, 204, 64), armband=(250, 204, 64),
                              varsity_letter=(250, 236, 200), cuff=(250, 236, 200), sleeve_stripe=(250, 236, 200),
                              colors=dict(skin=(238, 186, 140), hair=(156, 84, 38), shirt=(226, 112, 36), shirt2=(160, 68, 22),
                                          lapel=(160, 68, 22), pants=(56, 96, 72), shoes=(244, 238, 226), accent=(250, 204, 64),
                                          inner=(246, 240, 224))),
    "leader_council": dict(style="blazer", hair_style="short", bulk=1.08, head_w=1.02, glasses=(36, 32, 44), lanyard=(250, 204, 64),
                           inner=(246, 244, 234), cuff=None,
                           colors=dict(skin=(230, 180, 140), hair=(56, 36, 30), shirt=(86, 50, 142), shirt2=(54, 32, 96),
                                       lapel=(54, 32, 96), pants=(76, 78, 96), shoes=(36, 32, 44), accent=(250, 204, 64))),
    "leader_principal": dict(style="suit", hair_style="short", bulk=1.12, wide=1.04, head_w=1.03, glasses=(34, 30, 34),
                             tie=(236, 190, 52), crown=None, inner=(246, 244, 234),
                             colors=dict(skin=(228, 176, 132), hair=(188, 190, 198), shirt=(104, 34, 48), shirt2=(70, 22, 34),
                                         lapel=(70, 22, 34), pants=(74, 74, 88), shoes=(30, 26, 30), accent=(238, 190, 52))),
    # ---- named crew companions (six distinct silhouettes)
    "ally_milo": dict(style="track", hair_style="spiky", headband=(250, 204, 64),
                      colors=dict(skin=(226, 170, 122), hair=(42, 30, 26), shirt=(242, 178, 52), shirt2=(178, 118, 26),
                                  pants=(44, 62, 104), shoes=(244, 238, 226), accent=(34, 158, 176))),
    "ally_priscilla": dict(style="blazer", hair_style="ponytail", glasses=(40, 80, 90), lanyard=(84, 214, 196),
                           inner=(246, 244, 234), cuff=None,
                           colors=dict(skin=(150, 96, 66), hair=(34, 26, 26), shirt=(38, 108, 118), shirt2=(22, 70, 84),
                                       lapel=(22, 70, 84), pants=(48, 50, 66), shoes=(34, 32, 40), accent=(96, 224, 208))),
    "ally_dex": dict(style="jacket", hair_style="short", headband=(240, 140, 60), varsity_letter=(250, 236, 200),
                     cuff=(250, 236, 200), sleeve_stripe=(250, 236, 200), bulk=1.1, wide=1.04, short_sleeve=False,
                     colors=dict(skin=(198, 132, 88), hair=(48, 32, 24), shirt=(230, 120, 44), shirt2=(160, 76, 24),
                                 lapel=(160, 76, 24), pants=(58, 94, 70), shoes=(242, 236, 222), accent=(250, 204, 64),
                                 inner=(246, 240, 224))),
    "ally_tank": dict(style="tee", hair_style="buzz", bulk=1.32, wide=1.12, head_w=1.05, short_sleeve=True,
                      wide_stance=True, headband=(196, 52, 48), wristband=(244, 244, 236),
                      colors=dict(skin=(234, 186, 146), hair=(120, 94, 60), shirt=(196, 54, 48), shirt2=(140, 34, 34),
                                  pants=(42, 46, 58), shoes=(240, 240, 232), accent=(250, 204, 66))),
    "ally_sunny": dict(style="track", hair_style="ponytail", glasses=(120, 82, 186),
                       colors=dict(skin=(242, 198, 158), hair=(42, 30, 44), shirt=(150, 106, 206), shirt2=(100, 68, 154),
                                   pants=(60, 54, 92), shoes=(246, 238, 226), accent=(250, 214, 110))),
    "ally_wren": dict(style="hoodie", hair_style="messy", glasses=(58, 92, 170), lanyard=(110, 170, 255), backpack=None,
                      colors=dict(skin=(228, 182, 142), hair=(36, 32, 40), shirt=(62, 106, 176), shirt2=(40, 70, 124),
                                  pants=(42, 46, 64), shoes=(236, 238, 244), accent=(122, 184, 250), hem=(122, 184, 250))),
}
# principal gets a small gold "authority crown"
CHARS["leader_principal"]["crown"] = (244, 200, 64)
# school colors on a few extras
CHARS["player"]["armband"] = None
CHARS["player"]["sleeve_stripe"] = (246, 190, 44)
CHARS["player"]["cuff"] = (246, 190, 44)
CHARS["ally"]["sleeve_stripe"] = (250, 236, 200)
CHARS["ally"]["cuff"] = (250, 236, 200)


CROWD_PIVOTS = {
    "hips": (0.0, 0.95, 0.0), "torso": (0.0, 1.01, 0.0), "head": (0.0, 1.56, 0.0),
    "upper_arm": None, "lower_arm": None, "hand": None,
    "upper_leg": None, "lower_leg": None, "foot": None,
}
CROWD_NAMES = ["hall_monitor", "bully", "dodgeballer", "prefect", "ally"]


def build_crowd_kit(name, params):
    """Single-mesh, rest-pose crowd variant used for mass horde soldiers (1 draw call)."""
    clear_scene()
    parts = build_character(name, params)
    objs = []
    for n, b in parts.items():
        if b.empty():
            continue
        o = make_object(n, b, uvscale=2.5)
        base = n.split("_")[0]
        if n in ("hips", "torso", "head"):
            o.location = CROWD_PIVOTS[n]
        elif base == "shoulder":
            side = 1.0 if n.endswith("_r") else -1.0
            o.location = (0.232 * side, 1.465, 0.0)
        elif base == "elbow":
            side = 1.0 if n.endswith("_r") else -1.0
            o.location = (0.232 * side, 1.19, 0.0)
        elif base == "wrist":
            side = 1.0 if n.endswith("_r") else -1.0
            o.location = (0.232 * side, 0.928, 0.0)
        elif base == "leg":
            side = 1.0 if n.endswith("_r") else -1.0
            o.location = (0.105 * side, 0.89, 0.0)
        elif base == "knee":
            side = 1.0 if n.endswith("_r") else -1.0
            o.location = (0.105 * side, 0.47, 0.0)
        elif base == "foot":
            side = 1.0 if n.endswith("_r") else -1.0
            o.location = (0.105 * side, 0.07, 0.0)
        objs.append(o)
    # a generic wooden hallway baton in the right hand
    wb = B()
    wb.box(0, 0, 0.28, 0.052, 0.052, 0.62, (212, 166, 94))
    wb.box(0, 0, -0.04, 0.066, 0.066, 0.14, (64, 50, 40))
    bo = make_object("baton", wb, uvscale=1.5)
    bo.location = (0.31, 0.95, 0.06)
    bo.rotation_euler = (0.4, 0.0, 0.15)
    objs.append(bo)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.name = "CrowdBody"
    export_glb(os.path.join(MODELS, "chars", "crowd_" + name + ".glb"), [joined])


def build_chars(only=None):
    os.makedirs(os.path.join(MODELS, "chars"), exist_ok=True)
    for name, params in CHARS.items():
        if only and name not in only:
            continue
        clear_scene()
        parts = build_character(name, params)
        objs = [make_object(n, b, uvscale=2.5) for n, b in parts.items() if not b.empty()]
        export_glb(os.path.join(MODELS, "chars", name + ".glb"), objs)
        if name in CROWD_NAMES:
            build_crowd_kit(name, params)


# =========================================================================== WEAPONS
def build_weapon(key):
    w = B()
    if key == "meterstick":
        wood = (226, 178, 96); dark = (64, 44, 28)
        w.box(0, 0, 0.44, 0.052, 0.032, 1.2, wood, taper=1.0)
        w.box(0, 0, -0.13, 0.06, 0.055, 0.20, (196, 74, 44))  # grip tape
        w.box(0, 0, 0.02, 0.062, 0.062, 0.04, (64, 58, 64))
        for i in range(12):
            z = 0.06 + i * 0.095
            w.box(0.018, 0.018, z, 0.018, 0.008, 0.016, dark)
            w.box(-0.018, 0.018, z, 0.014, 0.008, 0.010, dark)
        w.box(0, 0, 1.055, 0.058, 0.038, 0.025, dark)
    elif key == "ruler":
        steel = (186, 200, 216); blue = (42, 96, 190); dark = (50, 62, 84)
        w.box(0, 0, 0.42, 0.085, 0.022, 1.0, steel)
        w.box(0, 0, -0.12, 0.052, 0.05, 0.26, blue)
        w.box(0, 0, 0.02, 0.095, 0.06, 0.045, dark)
        for i in range(11):
            z = 0.0 + i * 0.09
            ln = 0.046 if i % 2 == 0 else 0.028
            w.box(0.042 - ln / 2, 0.014, z, ln, 0.008, 0.012, dark)
        w.box(0, 0, 0.935, 0.09, 0.03, 0.03, blue)
    elif key == "spork":
        steel = (198, 208, 220); red = (208, 54, 46); wood = (94, 62, 40)
        w.cyl(0, 0, 0.28, 0.026, 0.03, 0.62, red, n=6)
        for z in (0.0, 0.10, 0.20, 0.50):
            w.cyl(0, 0, z, 0.036, 0.036, 0.045, wood, n=6)
        w.box(0, 0, 0.64, 0.025, 0.03, 0.14, steel)
        w.sphere(0, 0, 0.78, 0.10, 0.028, 0.15, steel, seg=8, rings=4)
        for x in (-0.06, 0.0, 0.06):
            w.box(x, 0, 0.92, 0.03, 0.026, 0.16, steel, taper=0.4)
    elif key == "dodgeball":
        red = (218, 44, 40); white = (244, 240, 230); wood = (160, 112, 60)
        w.cyl(0, 0, 0.26, 0.032, 0.038, 0.54, wood, n=6)
        w.cyl(0, 0, 0.0, 0.045, 0.04, 0.16, (48, 46, 56), n=6)
        w.sphere(0, 0, 0.68, 0.19, 0.19, 0.2, red, seg=10, rings=6)
        w.ring_band(0, 0, 0.68, 0.192, 0.192, 0.07, white, n=10, thick=0.02)
        w.cyl(0, 0, 0.54, 0.065, 0.045, 0.06, (48, 46, 56), n=8)
    elif key == "encyclopedia":
        cover = (34, 92, 142); gold = (244, 204, 90); pages = (244, 236, 210); leather = (94, 56, 32)
        w.cyl(0, 0, 0.0, 0.032, 0.042, 0.30, leather, n=6)
        w.cyl(0, 0, 0.12, 0.052, 0.052, 0.045, gold, n=8)
        w.box(0.04, 0, 0.50, 0.10, 0.46, 0.60, cover)
        w.box(0.0, 0, 0.50, 0.09, 0.42, 0.55, pages)
        w.box(0.096, 0, 0.50, 0.016, 0.40, 0.52, cover)
        w.box(0.105, 0, 0.64, 0.018, 0.26, 0.09, gold)
        w.box(0.105, 0, 0.47, 0.018, 0.18, 0.05, gold)
        w.box(0.105, 0, 0.36, 0.018, 0.12, 0.04, gold)
    elif key == "plunger":
        wood = (198, 150, 84); red = (204, 46, 42); dark = (44, 36, 38)
        w.cyl(0, 0, 0.36, 0.032, 0.036, 1.1, wood, n=6)
        w.cyl(0, 0, -0.10, 0.045, 0.038, 0.18, dark, n=6)
        w.cyl(0, 0, 0.94, 0.065, 0.17, 0.24, red, n=10)
        w.cyl(0, 0, 1.06, 0.17, 0.185, 0.06, shade(red, 0.82), n=10)
        w.ring_band(0, 0, 0.84, 0.085, 0.085, 0.035, shade(red, 0.7), n=8, thick=0.02)
    elif key == "broom":
        wood = (196, 142, 74); bristle = (236, 190, 74); band = (150, 44, 40)
        w.cyl(0, 0, 0.55, 0.026, 0.03, 1.7, wood, n=6)
        w.cyl(0, 0, 1.48, 0.055, 0.042, 0.10, band, n=8)
        w.box(0, 0, 1.62, 0.42, 0.16, 0.30, bristle)
        w.box(0, 0, 1.80, 0.46, 0.18, 0.08, shade(bristle, 0.8))
        for x in (-0.18, -0.09, 0.0, 0.09, 0.18):
            w.box(x, 0, 1.66, 0.012, 0.185, 0.28, shade(bristle, 0.72))
    elif key == "extinguisher":
        red = (208, 42, 36); dark = (48, 46, 54); steel = (196, 202, 210); cream = (244, 232, 186)
        w.cyl(0, 0, 0.36, 0.155, 0.15, 0.66, red, n=10)
        w.cyl(0, 0, 0.04, 0.165, 0.165, 0.08, dark, n=10)
        w.cyl(0, 0, 0.72, 0.09, 0.055, 0.10, shade(red, 0.9), n=8)
        w.box(0, 0, 0.80, 0.06, 0.22, 0.06, dark)
        w.box(0, 0, 0.88, 0.05, 0.16, 0.05, dark, rot=(0.25, 0, 0))
        w.cyl(0.10, 0.10, 0.74, 0.035, 0.045, 0.08, steel, n=8)
        w.box(0, 0.155, 0.42, 0.17, 0.02, 0.24, cream)
        w.box(0, 0.166, 0.47, 0.13, 0.02, 0.035, (40, 40, 46))
        w.box(0, 0.166, 0.40, 0.10, 0.02, 0.025, (40, 40, 46))
        w.box(0, 0.166, 0.34, 0.115, 0.02, 0.025, (40, 40, 46))
    elif key == "hallpass":
        gold = (250, 204, 66); glow = (255, 240, 160); red = (208, 54, 46); blue = (42, 84, 176)
        w.cyl(0, 0, 0.32, 0.034, 0.026, 0.86, gold, n=8)
        w.cyl(0, 0, 0.0, 0.048, 0.048, 0.08, red, n=8)
        w.cyl(0, 0, 0.70, 0.065, 0.065, 0.06, glow, n=8)
        # golden star at top: two stacked pyramids + sphere core
        w.sphere(0, 0, 0.93, 0.17, 0.07, 0.20, gold, seg=8, rings=4)
        for i in range(5):
            a = math.pi / 2 + i * 2 * math.pi / 5
            x, y = math.cos(a) * 0.13, math.sin(a) * 0.13
            w.pyramid(x, y * 0.5, 0.93, 0.10, 0.10, 0.11, glow, top_shift=(x * 0.5, 0.02))
        w.sphere(0, 0.06, 0.93, 0.055, 0.045, 0.055, blue, seg=6, rings=3)
        w.box(0.0, 0.0, 0.47, 0.07, 0.07, 0.05, red)
    elif key == "lunch_tray":
        steel = (192, 202, 214); rim = (144, 156, 172); tray = (64, 128, 190); grip = (198, 72, 58); food = (240, 196, 72); peas = (96, 170, 82)
        w.cyl(0, 0, 0.10, 0.030, 0.036, 0.46, grip, n=8)
        w.cyl(0, 0, 0.30, 0.050, 0.050, 0.045, steel, n=8)
        w.box(0, 0, 0.60, 0.62, 0.07, 0.58, tray)
        w.box(0, 0, 0.90, 0.68, 0.09, 0.055, rim)
        w.box(-0.33, 0, 0.60, 0.05, 0.10, 0.60, rim)
        w.box(0.33, 0, 0.60, 0.05, 0.10, 0.60, rim)
        w.box(0, 0, 0.31, 0.68, 0.09, 0.055, rim)
        w.box(-0.15, 0.046, 0.68, 0.22, 0.018, 0.22, steel)
        w.box(0.14, 0.046, 0.68, 0.20, 0.018, 0.22, steel)
        w.box(-0.15, 0.058, 0.68, 0.15, 0.02, 0.15, food)
        w.box(0.14, 0.058, 0.68, 0.13, 0.02, 0.15, peas)
        w.box(0, 0.05, 0.46, 0.5, 0.02, 0.12, steel)
    elif key == "tennis_racket":
        frame = (216, 58, 48); white = (246, 242, 232); grip = (42, 62, 124); strings = (236, 236, 224); ink = (30, 30, 38)
        w.cyl(0, 0, 0.12, 0.030, 0.034, 0.44, grip, n=8)
        for z in (0.02, 0.10, 0.20, 0.28):
            w.cyl(0, 0, z, 0.035, 0.038, 0.035, white, n=8)
        w.box(-0.045, 0, 0.42, 0.035, 0.035, 0.26, frame, rot=(0, 0, -0.34))
        w.box(0.045, 0, 0.42, 0.035, 0.035, 0.26, frame, rot=(0, 0, 0.34))
        w.ring_band(0, 0, 0.76, 0.25, 0.19, 0.045, frame, n=16, thick=0.04)
        for i in range(-3, 4):
            w.box(i * 0.055, 0, 0.76, 0.010, 0.32 * (1.0 - abs(i) * 0.07), 0.010, strings)
            w.box(0, i * 0.06, 0.76, 0.44 * (1.0 - abs(i) * 0.08), 0.010, 0.010, strings)
        w.box(0, 0.036, 0.76, 0.12, 0.02, 0.07, ink)
    elif key == "stapler":
        body = (54, 60, 76); arm = (92, 102, 124); steel = (206, 212, 220); rubber = (204, 54, 48); lever = (238, 190, 60)
        w.cyl(0, 0, 0.06, 0.040, 0.046, 0.30, rubber, n=8)
        w.cyl(0, 0, 0.24, 0.058, 0.058, 0.06, steel, n=8)
        w.box(0, 0, 0.52, 0.30, 0.24, 0.42, body)
        w.box(0, 0.02, 0.30, 0.34, 0.28, 0.12, steel)
        w.box(0, 0.0, 0.82, 0.40, 0.20, 0.16, arm, rot=(0.16, 0, 0))
        w.box(0, 0.02, 0.92, 0.24, 0.16, 0.06, rubber, rot=(0.16, 0, 0))
        w.cyl(-0.16, 0.0, 0.62, 0.055, 0.055, 0.36, steel, n=8, rot=(0, math.pi / 2, 0))
        w.box(0, 0.13, 0.58, 0.16, 0.02, 0.26, lever)
        for i in range(4):
            w.box(-0.1 + i * 0.066, 0.15, 0.58, 0.03, 0.02, 0.18, body)
    objs = [make_object(key, w, uvscale=1.5)]
    export_glb(os.path.join(MODELS, "weapons", key + ".glb"), objs)


# =========================================================================== PROPS
def build_prop(key):
    p = B()
    if key == "desk":
        wood = (206, 164, 104); edge = (150, 108, 62); metal = (96, 104, 118); seat = (232, 126, 44)
        # desk top and book box
        p.box(0, 0.05, 0.72, 0.68, 0.48, 0.055, wood, top_col=shade(wood, 1.08))
        p.box(0, 0.05, 0.84, 0.68, 0.48, 0.18, shade(wood, 0.9))
        p.box(0, 0.30, 0.84, 0.68, 0.04, 0.20, edge)
        p.box(0, -0.18, 0.84, 0.68, 0.04, 0.20, edge)
        p.box(-0.33, 0.05, 0.84, 0.04, 0.48, 0.20, edge)
        p.box(0.33, 0.05, 0.84, 0.04, 0.48, 0.20, edge)
        for sx in (-0.28, 0.28):
            for sy in (-0.12, 0.22):
                p.box(sx, sy, 0.35, 0.045, 0.045, 0.70, metal)
        p.box(0, 0.05, 0.25, 0.56, 0.035, 0.035, metal)
        # chair behind the desk (closer to origin back)
        p.box(0, -0.62, 0.43, 0.42, 0.40, 0.045, seat)
        p.box(0, -0.80, 0.68, 0.42, 0.055, 0.46, wood, top_col=shade(wood, 1.05))
        for sx in (-0.17, 0.17):
            p.box(sx, -0.62, 0.21, 0.04, 0.36, 0.42, metal)
            p.box(sx, -0.80, 0.5, 0.04, 0.04, 0.78, metal)
        p.box(0, -0.77, 0.16, 0.36, 0.035, 0.035, metal)
    elif key == "teacher_desk":
        wood = (160, 100, 56); top = (190, 126, 72); dark = (104, 62, 34); paper = (246, 240, 222)
        p.box(0, 0, 0.76, 1.55, 0.72, 0.07, top, top_col=shade(top, 1.08))
        p.box(0, 0, 0.38, 1.42, 0.64, 0.72, wood)
        for sx in (-1, 1):
            p.box(sx * 0.45, 0.33, 0.42, 0.46, 0.035, 0.5, shade(wood, 0.86))
            p.box(sx * 0.45, 0.35, 0.63, 0.10, 0.025, 0.025, (236, 200, 114))
        p.box(0, 0.35, 0.12, 1.44, 0.05, 0.07, dark)
        p.box(-0.28, 0.02, 0.81, 0.36, 0.28, 0.028, paper, rot=(0, 0, 0.12))
        p.box(0.36, 0.12, 0.83, 0.11, 0.11, 0.075, (188, 70, 54))
        p.sphere(0.36, 0.12, 0.875, 0.052, 0.05, 0.02, (64, 36, 26), seg=8, rings=3)
        p.sphere(0.12, -0.15, 0.86, 0.085, 0.08, 0.08, (186, 42, 36), seg=8, rings=5)
        p.box(0.12, -0.15, 0.93, 0.022, 0.022, 0.06, (70, 44, 28))
        p.box(0.12, -0.08, 0.93, 0.07, 0.018, 0.045, (86, 160, 74))
    elif key == "locker_bank":
        body = (88, 126, 168); door = (112, 158, 198); dark = (46, 64, 88); handle = (218, 220, 228); vent = (32, 40, 52)
        w, d, h = 1.2, 0.46, 1.92
        p.box(0, 0, h / 2, w, d, h, body)
        p.box(0, 0, h + 0.03, w + 0.05, d + 0.05, 0.06, dark)
        for i in range(3):
            x = (i - 1) * 0.4
            p.box(x, d / 2 + 0.014, h / 2 - 0.02, 0.365, 0.03, h - 0.10, door, top_col=shade(door, 1.07))
            p.box(x, d / 2 + 0.034, h - 0.14, 0.28, 0.012, 0.03, vent)
            for k in range(4):
                p.box(x, d / 2 + 0.034, h - 0.22 - k * 0.045, 0.28, 0.012, 0.018, vent)
            p.box(x + 0.12, d / 2 + 0.045, 1.02, 0.045, 0.035, 0.16, handle)
            p.box(x, d / 2 + 0.036, 0.16, 0.25, 0.02, 0.035, dark)
            p.box(x, d / 2 + 0.038, h - 0.32, 0.14, 0.016, 0.06, (238, 232, 210))
        for sx in (-0.6, 0.6):
            p.box(sx, 0, 0.06, 0.06, 0.5, 0.12, dark)
    elif key == "bookshelf":
        wood = (136, 86, 46); back = (94, 58, 32); shelf = (160, 104, 58)
        book_cols = [(190, 54, 48), (44, 96, 160), (58, 132, 74), (226, 176, 52), (134, 72, 160), (220, 126, 48),
                     (52, 146, 156), (224, 220, 200)]
        w, d, h = 1.35, 0.36, 1.95
        p.box(0, -d / 2 + 0.03, h / 2, w, 0.06, h, back)
        for sx in (-w / 2 + 0.035, w / 2 - 0.035):
            p.box(sx, 0, h / 2, 0.07, d, h, wood)
        p.box(0, 0, h - 0.035, w, d, 0.07, wood)
        p.box(0, 0, 0.04, w, d, 0.08, wood)
        levels = [0.10, 0.55, 0.98, 1.40, 1.80]
        for z in levels:
            p.box(0, 0, z, w - 0.06, d - 0.02, 0.045, shelf)
        rng = __import__("random").Random(7)
        for li, z in enumerate(levels[:-1]):
            z0 = z + 0.025
            x = -w / 2 + 0.11
            while x < w / 2 - 0.10:
                bw = rng.uniform(0.045, 0.085)
                bh = rng.uniform(0.24, 0.36)
                lean = rng.uniform(-0.12, 0.08) if rng.random() < 0.25 else 0.0
                col = book_cols[rng.randrange(len(book_cols))]
                p.box(x + bw / 2, 0.005, z0 + bh / 2, bw, 0.24, bh, col, rot=(0, lean, 0))
                p.box(x + bw / 2, 0.128, z0 + bh * 0.7, bw * 0.7, 0.012, bh * 0.16, (244, 236, 206))
                x += bw + 0.006
    elif key == "cafeteria_table":
        top = (232, 186, 96); edge = (164, 116, 50); seat = (228, 96, 48); metal = (136, 146, 160)
        p.box(0, 0, 0.74, 2.4, 0.82, 0.065, top, top_col=shade(top, 1.08))
        p.box(0, 0, 0.70, 2.44, 0.86, 0.035, edge)
        for sx in (-0.85, 0.85):
            p.box(sx, 0, 0.35, 0.07, 0.7, 0.70, metal)
            p.box(sx, 0.62, 0.45, 0.08, 0.34, 0.05, metal)
            p.box(sx, -0.62, 0.45, 0.08, 0.34, 0.05, metal)
            p.box(sx, 0.5, 0.21, 0.06, 0.06, 0.44, metal)
            p.box(sx, -0.5, 0.21, 0.06, 0.06, 0.44, metal)
        for sy in (-0.64, 0.64):
            p.box(0, sy, 0.47, 2.3, 0.28, 0.055, seat, top_col=shade(seat, 1.06))
            p.box(0, sy - (0.15 if sy > 0 else -0.15), 0.20, 1.7, 0.035, 0.035, metal)
    elif key == "bench":
        wood = (184, 124, 66); dark = (96, 60, 34); metal = (70, 76, 88)
        p.box(0, 0, 0.45, 1.7, 0.46, 0.065, wood, top_col=shade(wood, 1.06))
        p.box(0, -0.22, 0.73, 1.7, 0.06, 0.42, wood, rot=(-0.12, 0, 0))
        p.box(0, -0.25, 0.93, 1.7, 0.06, 0.10, dark, rot=(-0.12, 0, 0))
        for sx in (-0.68, 0.68):
            p.box(sx, 0.12, 0.21, 0.06, 0.06, 0.42, metal)
            p.box(sx, -0.18, 0.21, 0.06, 0.06, 0.42, metal)
            p.box(sx, -0.03, 0.40, 0.06, 0.42, 0.06, metal)
            p.box(sx, -0.22, 0.66, 0.06, 0.06, 0.48, metal)
    elif key == "trophy_case":
        wood = (124, 74, 40); dark = (82, 48, 26); glass = (138, 206, 222); gold = (248, 206, 82)
        w, d, h = 1.55, 0.44, 1.95
        p.box(0, -0.16, h / 2, w, 0.10, h, dark)
        p.box(0, 0, 0.10, w, d, 0.20, wood)
        p.box(0, 0, h - 0.06, w, d, 0.12, wood)
        for sx in (-w / 2 + 0.05, w / 2 - 0.05):
            p.box(sx, 0, h / 2, 0.10, d, h, wood)
        for z in (0.62, 1.14, 1.66):
            p.box(0, -0.02, z, w - 0.15, 0.32, 0.04, wood)
        # glass front panels (thin, cyan)
        p.box(0, d / 2 - 0.02, h / 2 + 0.05, w - 0.16, 0.025, h - 0.36, glass)
        p.box(0, d / 2, h / 2 + 0.05, 0.035, 0.04, h - 0.2, wood)
        # trophies
        for z, xs in ((0.22, (-0.45, 0.0, 0.45)), (0.76, (-0.35, 0.2)), (1.28, (-0.4, 0.05, 0.4))):
            for x in xs:
                p.box(x, d / 2 - 0.06, z + 0.07, 0.20, 0.13, 0.08, (64, 44, 30))
                p.cyl(x, d / 2 - 0.06, z + 0.17, 0.03, 0.028, 0.12, gold, n=6)
                p.cyl(x, d / 2 - 0.06, z + 0.27, 0.045, 0.10, 0.16, gold, n=8)
                p.box(x, d / 2 - 0.06, z + 0.35, 0.22, 0.035, 0.04, gold)
    elif key == "vending_machine":
        body = (200, 46, 42); dark = (62, 44, 48); glass = (108, 176, 204); panel = (236, 228, 200)
        cols = [(244, 190, 44), (58, 142, 80), (44, 102, 190), (238, 112, 44), (142, 74, 170), (236, 232, 220)]
        p.box(0, 0, 0.98, 1.0, 0.78, 1.88, body)
        p.box(0, 0, 0.04, 1.04, 0.82, 0.08, dark)
        p.box(0, 0, 1.95, 1.04, 0.82, 0.08, shade(body, 0.8))
        p.box(-0.16, 0.395, 1.10, 0.58, 0.03, 1.24, glass)
        for r in range(4):
            for cidx in range(4):
                x = -0.38 + cidx * 0.145
                z = 0.64 + r * 0.29
                col = cols[(r * 3 + cidx * 2) % len(cols)]
                p.box(x, 0.418, z, 0.105, 0.025, 0.20, col, top_col=shade(col, 1.15))
                p.box(x, 0.434, z + 0.04, 0.07, 0.012, 0.035, (246, 240, 220))
                p.box(x, 0.422, z - 0.25 + 0.02, 0.11, 0.018, 0.06, (40, 36, 44))
        p.box(0.34, 0.40, 1.20, 0.20, 0.035, 0.56, panel)
        for r in range(4):
            p.box(0.34, 0.425, 1.38 - r * 0.075, 0.12, 0.025, 0.042, (44, 44, 52))
        p.box(0.34, 0.425, 1.0, 0.12, 0.03, 0.07, (30, 30, 36))
        p.box(0.34, 0.42, 0.82, 0.16, 0.035, 0.06, (62, 60, 68))
        p.box(0, 0.40, 0.24, 0.72, 0.035, 0.22, (44, 38, 44))
        p.box(0, 0.42, 0.25, 0.64, 0.035, 0.15, (28, 26, 32))
        p.box(0, 0.40, 1.77, 0.82, 0.04, 0.12, (244, 206, 76))
    elif key == "computer_station":
        desk = (186, 190, 184); beige = (222, 214, 186); dark = (62, 64, 72); screen = (36, 168, 112); kb = (236, 228, 204)
        p.box(0, 0, 0.72, 1.10, 0.62, 0.06, desk, top_col=shade(desk, 1.06))
        for sx in (-0.48, 0.48):
            p.box(sx, 0, 0.36, 0.05, 0.54, 0.72, dark)
        p.box(0, -0.24, 0.44, 1.0, 0.04, 0.44, shade(desk, 0.82))
        # CRT monitor
        p.box(0, -0.06, 0.98, 0.46, 0.42, 0.42, beige)
        p.box(0, -0.29, 0.98, 0.30, 0.10, 0.30, shade(beige, 0.86))
        p.box(0, 0.155, 0.995, 0.36, 0.03, 0.30, screen)
        p.box(0, 0.172, 1.08, 0.28, 0.012, 0.016, (146, 236, 180))
        p.box(0, 0.172, 1.02, 0.22, 0.012, 0.016, (146, 236, 180))
        p.box(0, 0.172, 0.96, 0.25, 0.012, 0.016, (146, 236, 180))
        p.box(0, 0.06, 0.766, 0.30, 0.16, 0.035, shade(beige, 0.92))
        p.box(0, 0.20, 0.765, 0.46, 0.16, 0.03, kb, taper=0.94)
        for r in range(2):
            for cidx in range(8):
                p.box(-0.18 + cidx * 0.052, 0.15 + r * 0.05, 0.786, 0.04, 0.04, 0.014, (212, 204, 180))
        p.box(0.42, -0.05, 0.97, 0.20, 0.46, 0.46, beige)
        p.box(0.42, 0.185, 1.06, 0.13, 0.015, 0.055, dark)
        p.box(0.42, 0.185, 0.96, 0.13, 0.015, 0.055, dark)
        p.box(0.42, 0.185, 1.14, 0.045, 0.02, 0.02, (206, 54, 46))
    elif key == "art_easel":
        wood = (172, 118, 64); dark = (108, 72, 38); canvas = (246, 240, 222)
        p.box(-0.34, 0.05, 0.80, 0.055, 0.055, 1.62, wood, rot=(0, -0.16, 0))
        p.box(0.34, 0.05, 0.80, 0.055, 0.055, 1.62, wood, rot=(0, 0.16, 0))
        p.box(0, -0.28, 0.72, 0.055, 0.055, 1.48, wood, rot=(-0.22, 0, 0))
        p.box(0, 0.10, 0.86, 0.86, 0.055, 0.05, wood)
        p.box(0, 0.12, 1.32, 0.78, 0.045, 0.055, wood)
        p.box(0, 0.105, 1.10, 0.74, 0.035, 0.78, canvas)
        # abstract painting
        for (x, z, w, h, col) in ((-0.18, 1.20, 0.22, 0.24, (220, 60, 48)), (0.08, 1.30, 0.26, 0.16, (44, 108, 196)),
                                  (0.2, 1.08, 0.20, 0.28, (246, 196, 52)), (-0.12, 0.94, 0.32, 0.14, (60, 156, 92)),
                                  (0.12, 0.9, 0.22, 0.10, (142, 74, 170))):
            p.box(x, 0.13, z, w, 0.018, h, col, rot=(0, 0, 0.15 if x > 0 else -0.1))
        p.box(0, 0.15, 0.72, 0.34, 0.11, 0.035, wood)
        for x, col in ((-0.08, (206, 54, 46)), (0.02, (44, 102, 190)), (0.10, (244, 198, 52))):
            p.cyl(x, 0.2, 0.76, 0.017, 0.012, 0.16, col, n=6, rot=(0.5, 0, 0))
    elif key == "bleachers":
        frame = (64, 72, 94); seat = (62, 112, 178); step = (84, 138, 204); wood = (160, 112, 64)
        for tier in range(3):
            y = -0.62 + tier * 0.62
            z = 0.30 + tier * 0.32
            p.box(0, y, z, 3.0, 0.56, 0.08, step if tier % 2 else seat, top_col=shade(step, 1.1))
            p.box(0, y - 0.29, z + 0.14, 3.0, 0.07, 0.32, seat)
            p.box(0, y - 0.29, z + 0.31, 3.0, 0.10, 0.07, (226, 196, 96))
            for sx in (-1.35, 0.0, 1.35):
                p.box(sx, y, z / 2, 0.07, 0.44, z, frame)
        p.box(0, 1.0, 1.42, 3.0, 0.05, 0.06, frame)
        for sx in (-1.35, 1.35):
            p.box(sx, 0.95, 0.72, 0.07, 0.07, 1.44, frame)
    elif key == "planter":
        box_c = (166, 158, 148); rim = (198, 190, 176); soil = (90, 62, 44)
        p.box(0, 0, 0.24, 0.95, 0.95, 0.48, box_c, taper=0.9)
        p.box(0, 0, 0.49, 1.02, 1.02, 0.07, rim)
        p.box(0, 0, 0.52, 0.80, 0.80, 0.04, soil)
        leaf1, leaf2 = (62, 146, 66), (96, 182, 82)
        p.sphere(0, 0, 0.86, 0.42, 0.42, 0.40, leaf1, seg=8, rings=5)
        for (x, y, z, r, col) in ((-0.25, 0.10, 0.72, 0.28, leaf2), (0.26, -0.08, 0.76, 0.30, leaf2),
                                  (0.05, 0.26, 0.74, 0.26, leaf1), (-0.06, -0.24, 0.96, 0.26, leaf2)):
            p.sphere(x, y, z, r, r, r * 0.9, col, seg=8, rings=4)
        for (x, y, z, col) in ((-0.28, 0.20, 1.02, (238, 84, 112)), (0.22, 0.2, 1.04, (250, 208, 66)),
                               (0.32, -0.16, 0.88, (238, 84, 112)), (-0.12, -0.22, 1.18, (250, 208, 66))):
            p.sphere(x, y, z, 0.075, 0.075, 0.045, col, seg=6, rings=3)
    elif key == "trash_can":
        body = (112, 122, 132); rim = (76, 84, 94); liner = (42, 46, 54)
        p.cyl(0, 0, 0.38, 0.24, 0.28, 0.76, body, n=10)
        p.cyl(0, 0, 0.76, 0.30, 0.30, 0.06, rim, n=10)
        p.cyl(0, 0, 0.77, 0.25, 0.25, 0.07, liner, n=10)
        for i in range(10):
            a = 2 * math.pi * i / 10
            p.box(math.cos(a) * 0.255, math.sin(a) * 0.255, 0.40, 0.03, 0.03, 0.62, shade(body, 0.82))
    elif key == "chalkboard":
        frame = (122, 78, 44); board = (48, 112, 82); chalk = (240, 238, 226); chalk2 = (246, 190, 96)
        p.box(0, 0.03, 0, 3.1, 0.07, 1.18, frame)
        p.box(0, 0.074, 0.02, 2.86, 0.025, 0.94, board)
        p.box(0, 0.09, -0.50, 2.86, 0.16, 0.06, shade(frame, 0.86))
        # chalk writing
        for i, (x, z, w, col) in enumerate(((-0.85, 0.30, 0.8, chalk), (-0.9, 0.18, 0.55, chalk2), (0.45, 0.32, 1.0, chalk),
                                            (0.35, 0.20, 0.7, chalk), (0.6, 0.06, 0.9, chalk2), (-0.6, 0.04, 0.9, chalk))):
            p.box(x + w / 2 - 0.4, 0.092, z, w, 0.012, 0.045, col)
        for i, (x, z, w) in enumerate(((-0.95, -0.14, 0.5), (-0.3, -0.14, 0.7), (0.55, -0.14, 0.6), (-0.7, -0.28, 0.85), (0.5, -0.3, 0.5))):
            p.box(x + w / 2 - 0.4, 0.092, z, w, 0.012, 0.04, chalk)
        p.box(0.9, 0.12, -0.45, 0.10, 0.05, 0.045, chalk)
        p.box(0.72, 0.12, -0.45, 0.10, 0.05, 0.045, (240, 130, 150))
        p.box(-0.7, 0.11, -0.44, 0.24, 0.08, 0.055, (64, 64, 72))  # eraser
    elif key == "bulletin_board":
        frame = (126, 82, 48); cork = (196, 152, 96)
        p.box(0, 0.03, 0, 2.3, 0.07, 1.16, frame)
        p.box(0, 0.072, 0, 2.10, 0.02, 0.96, cork)
        papers = [(-0.72, 0.24, 0.36, 0.44, (248, 242, 222), (200, 56, 48)), (-0.28, 0.26, 0.34, 0.30, (250, 222, 120), (50, 90, 170)),
                  (0.16, 0.22, 0.40, 0.46, (176, 224, 236), (222, 84, 48)), (0.66, 0.24, 0.30, 0.38, (246, 238, 210), (60, 140, 84)),
                  (-0.62, -0.22, 0.44, 0.30, (250, 172, 186), (80, 40, 96)), (-0.06, -0.24, 0.30, 0.36, (244, 244, 236), (40, 40, 50)),
                  (0.44, -0.22, 0.42, 0.32, (252, 232, 152), (190, 54, 44))]
        for (x, z, w, h, col, ink) in papers:
            p.box(x, 0.086, z, w, 0.012, h, col)
            for k in range(3):
                p.box(x, 0.096, z + h * 0.22 - k * h * 0.2, w * 0.68, 0.008, h * 0.055, ink)
            p.sphere(x, 0.105, z + h * 0.42, 0.022, 0.012, 0.022, (210, 46, 42), seg=6, rings=3)
    elif key == "door":
        frame = (110, 72, 42); slab = (172, 112, 62); slab2 = (196, 138, 84); glass = (120, 190, 214); knob = (238, 198, 86)
        p.box(-0.52, 0, 1.05, 0.10, 0.16, 2.18, frame)
        p.box(0.52, 0, 1.05, 0.10, 0.16, 2.18, frame)
        p.box(0, 0, 2.14, 1.14, 0.16, 0.10, frame)
        p.box(0, 0, 1.03, 0.96, 0.07, 2.04, slab)
        p.box(0, 0.045, 1.48, 0.62, 0.02, 0.62, slab2)
        p.box(0, 0.056, 1.48, 0.44, 0.02, 0.42, glass)
        p.box(0, 0.05, 0.55, 0.70, 0.02, 0.66, slab2)
        p.box(0, 0.062, 0.55, 0.54, 0.02, 0.50, shade(slab2, 0.9))
        p.sphere(0.36, 0.085, 1.02, 0.055, 0.055, 0.055, knob, seg=8, rings=4)
        p.box(0.36, 0.075, 1.02, 0.05, 0.04, 0.14, knob)
        p.box(0, 0.06, 1.72, 0.34, 0.02, 0.08, (242, 232, 206))
    elif key == "clock":
        rim = (66, 72, 84); face = (246, 242, 228); hand = (42, 42, 50); red = (204, 52, 44)
        p.cyl(0, 0.02, 0, 0.32, 0.32, 0.10, rim, n=12, rot=(math.pi / 2, 0, 0))
        p.cyl(0, 0.08, 0, 0.27, 0.27, 0.03, face, n=12, rot=(math.pi / 2, 0, 0))
        for i in range(12):
            a = 2 * math.pi * i / 12
            p.box(math.cos(a) * 0.21, 0.10, math.sin(a) * 0.21, 0.035, 0.014, 0.035 if i % 3 else 0.06, hand)
        p.box(0, 0.115, 0.09, 0.035, 0.018, 0.20, hand)
        p.box(0.11, 0.12, 0.04, 0.24, 0.018, 0.03, hand)
        p.box(0.0, 0.128, 0.06, 0.03, 0.02, 0.30, red)
        p.sphere(0, 0.13, 0, 0.03, 0.02, 0.03, rim, seg=6, rings=3)
    elif key == "water_fountain":
        body = (186, 194, 204); dark = (96, 106, 120); water = (88, 176, 226); chrome = (224, 228, 236)
        p.box(0, 0, 0.42, 0.46, 0.50, 0.84, body, taper=0.86)
        p.box(0, 0.04, 0.88, 0.72, 0.58, 0.14, body, top_col=shade(body, 1.08))
        p.cyl(0, 0.08, 0.94, 0.20, 0.24, 0.05, dark, n=10)
        p.cyl(0, 0.08, 0.96, 0.17, 0.19, 0.035, water, n=10)
        p.cyl(0.02, 0.04, 1.02, 0.035, 0.028, 0.16, chrome, n=6, rot=(-0.5, 0, 0))
        p.box(0.06, 0.20, 0.93, 0.24, 0.06, 0.035, chrome)
        p.cyl(0, 0, 0.02, 0.28, 0.3, 0.06, dark, n=10)
    elif key == "basketball_hoop":
        pole = (76, 84, 100); board = (246, 244, 234); red = (206, 48, 42); rim = (236, 118, 36); net = (240, 240, 232)
        p.cyl(0, 0, 1.75, 0.085, 0.07, 3.5, pole, n=8)
        p.box(0, 0.10, 3.30, 0.10, 0.50, 0.10, pole)
        p.box(0, 0.52, 3.62, 1.82, 0.09, 1.12, board)
        p.box(0, 0.575, 3.55, 0.66, 0.025, 0.48, red)
        p.box(0, 0.575, 3.55, 0.52, 0.03, 0.34, board)
        p.cyl(0, 0.88, 3.30, 0.25, 0.25, 0.055, rim, n=10, rot=(math.pi / 2, 0, 0))
        for i in range(8):
            a = 2 * math.pi * i / 8
            x, y = math.cos(a) * 0.23, 0.88 + math.sin(a) * 0.23
            p.box(x, y, 3.12, 0.025, 0.025, 0.36, net, rot=(math.sin(a) * 0.25, math.cos(a) * 0.25, 0))
        p.box(0, 0, 0.25, 0.7, 0.7, 0.5, (122, 130, 142))
    elif key == "podium":
        wood = (142, 88, 48); top = (180, 118, 64); dark = (94, 58, 34); brass = (238, 196, 84); mic = (54, 56, 64)
        p.box(0, 0, 0.12, 1.0, 0.72, 0.24, dark)
        p.box(0, 0, 0.64, 0.86, 0.58, 0.86, wood, taper=0.92)
        p.box(0, 0.0, 1.14, 1.1, 0.82, 0.10, top, top_col=shade(top, 1.08), rot=(-0.22, 0, 0))
        p.box(0, 0.30, 0.86, 0.58, 0.025, 0.24, brass)
        p.box(0, 0.318, 0.86, 0.42, 0.02, 0.10, dark)
        p.cyl(-0.22, 0.02, 1.25, 0.018, 0.016, 0.22, mic, n=6)
        p.sphere(-0.22, 0.05, 1.39, 0.045, 0.045, 0.06, mic, seg=6, rings=3)
        p.box(-0.22, 0.02, 1.15, 0.14, 0.08, 0.025, mic)
    elif key == "stage_curtain":
        red = (176, 38, 52); dark = (120, 24, 38); gold = (244, 200, 74)
        p.box(0, 0, 1.8, 1.0, 0.12, 3.6, red)
        for i in range(4):
            p.box(-0.36 + i * 0.24, 0.075, 1.8, 0.07, 0.04, 3.55, dark)
        p.box(0, 0.09, 3.52, 1.06, 0.12, 0.22, gold)
        p.box(0, 0.05, 0.1, 1.02, 0.14, 0.12, dark)
    elif key == "tree":
        bark = (112, 74, 44); leaf1 = (54, 138, 64); leaf2 = (88, 174, 74); leaf3 = (132, 200, 84)
        p.cyl(0, 0, 1.4, 0.24, 0.16, 2.8, bark, n=7)
        p.cyl(0.42, 0.05, 2.1, 0.09, 0.06, 1.2, bark, n=6, rot=(0, 0.6, 0))
        p.cyl(-0.38, -0.1, 2.3, 0.08, 0.05, 1.0, bark, n=6, rot=(0.1, -0.6, 0))
        for (x, y, z, r, col) in ((0, 0, 3.4, 1.35, leaf1), (-0.9, 0.3, 3.0, 0.95, leaf2), (0.9, 0.1, 3.1, 1.0, leaf2),
                                  (0.2, -0.7, 3.3, 0.95, leaf3), (-0.3, 0.6, 3.7, 0.9, leaf3), (0.4, 0.5, 4.1, 0.85, leaf1)):
            p.sphere(x, y, z, r, r, r * 0.82, col, seg=8, rings=5)
    elif key == "swing_set":
        metal = (206, 64, 52); yellow = (244, 204, 62); seat = (54, 58, 70); chain = (186, 192, 202)
        for sx in (-1.8, 1.8):
            p.cyl(sx, -0.6, 1.35, 0.08, 0.07, 2.9, metal, n=6, rot=(-0.38, 0, 0)) if False else None
            p.box(sx, 0.55, 1.3, 0.10, 0.10, 2.9, metal, rot=(0.38, 0, 0))
            p.box(sx, -0.55, 1.3, 0.10, 0.10, 2.9, metal, rot=(-0.38, 0, 0))
        p.box(0, 0, 2.56, 4.0, 0.14, 0.14, yellow)
        for sx in (-0.85, 0.85):
            for dx in (-0.22, 0.22):
                p.box(sx + dx, 0.0, 1.55, 0.03, 0.03, 1.92, chain)
            p.box(sx, 0.0, 0.58, 0.56, 0.26, 0.06, seat)
            p.box(sx, -0.15, 0.58, 0.56, 0.05, 0.10, yellow)
    elif key == "bike_rack":
        metal = (150, 158, 170); dark = (70, 76, 88); red = (208, 50, 44); tire = (32, 32, 36); chrome = (214, 220, 230)
        p.box(0, 0, 0.04, 3.2, 0.7, 0.08, dark)
        for i in range(5):
            x = -1.2 + i * 0.6
            p.box(x, 0, 0.42, 0.06, 0.06, 0.74, metal)
            p.box(x, 0.28, 0.78, 0.06, 0.60, 0.06, metal)
            p.box(x, -0.28, 0.78, 0.06, 0.60, 0.06, metal)
        # one bike
        for wx in (-0.52, 0.52):
            p.cyl(0.6 + wx, 0.0, 0.36, 0.34, 0.34, 0.07, tire, n=12, rot=(math.pi / 2, 0, 0))
            p.cyl(0.6 + wx, 0.0, 0.36, 0.20, 0.20, 0.08, chrome, n=8, rot=(math.pi / 2, 0, 0))
        p.box(0.6, 0.02, 0.52, 0.9, 0.06, 0.06, red, rot=(0, 0.35, 0))
        p.box(0.6, 0.02, 0.46, 0.8, 0.06, 0.06, red, rot=(0, -0.25, 0))
        p.box(0.45, 0.02, 0.72, 0.06, 0.06, 0.5, red, rot=(0, 0.25, 0))
        p.box(0.92, 0.02, 0.88, 0.06, 0.48, 0.06, chrome)
        p.box(0.36, 0.02, 0.88, 0.24, 0.12, 0.055, dark)
        p.box(0.18, 0.02, 0.72, 0.05, 0.05, 0.4, chrome, rot=(0, -0.3, 0))
    elif key == "filing_cabinet":
        body = (112, 132, 144); drawer = (138, 162, 176); dark = (66, 80, 92); handle = (224, 228, 232)
        p.box(0, 0, 0.66, 0.56, 0.62, 1.32, body)
        for i in range(3):
            z = 0.24 + i * 0.42
            p.box(0, 0.32, z, 0.48, 0.04, 0.36, drawer, top_col=shade(drawer, 1.08))
            p.box(0, 0.35, z + 0.02, 0.22, 0.035, 0.045, handle)
            p.box(0, 0.35, z + 0.09, 0.16, 0.02, 0.06, (238, 232, 208))
    elif key == "flag":
        pole = (206, 172, 88); cloth = (196, 44, 44); cloth2 = (246, 240, 224); base = (82, 54, 34); star = (246, 204, 66)
        p.cyl(0, 0, 0.08, 0.26, 0.20, 0.16, base, n=8)
        p.cyl(0, 0, 1.75, 0.045, 0.04, 3.3, pole, n=8)
        p.sphere(0, 0, 3.45, 0.09, 0.09, 0.09, pole, seg=8, rings=4)
        p.box(0.72, 0, 2.9, 1.30, 0.035, 0.84, cloth)
        p.box(0.72, 0.024, 2.9, 1.30, 0.02, 0.28, cloth2)
        p.sphere(0.72, 0.04, 2.95, 0.13, 0.02, 0.13, star, seg=5, rings=3)
    else:
        raise ValueError("unknown prop " + key)
    objs = [make_object(key, p, uvscale=1.2)]
    export_glb(os.path.join(MODELS, "props", key + ".glb"), objs)


PROPS = ["desk", "teacher_desk", "locker_bank", "bookshelf", "cafeteria_table", "bench", "trophy_case", "vending_machine",
         "computer_station", "art_easel", "bleachers", "planter", "trash_can", "chalkboard", "bulletin_board", "door", "clock",
         "water_fountain", "basketball_hoop", "podium", "stage_curtain", "tree", "swing_set", "bike_rack", "filing_cabinet", "flag"]
WEAPONS = ["meterstick", "ruler", "spork", "dodgeball", "encyclopedia", "plunger", "broom", "extinguisher", "hallpass", "lunch_tray", "tennis_racket", "stapler"]


def main():
    if WHAT in ("chars", "all"):
        build_chars()
    if WHAT in ("weapons", "all"):
        for k in WEAPONS:
            clear_scene()
            build_weapon(k)
    if WHAT in ("props", "all"):
        for k in PROPS:
            clear_scene()
            build_prop(k)
    print("DONE", WHAT)


main()
