"""Builds the SHADOWLINE model kit in Blender and exports one .glb per asset.

Usage: Blender --background --python make_models.py -- [output_dir] [name ...]
Units are metres. Kit pieces face Blender -Y, which becomes +Z in Godot. UVs are in metres;
the surface shader scales them, so texel density is the same on every asset.
"""
import bpy, bmesh, math, os, random, sys
from mathutils import Matrix, Vector, Euler, noise

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = args[0] if args else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/models")
ONLY = set(args[1:])
R90 = math.pi / 2


class Kit:
    """Accumulates primitive parts into named meshes with materials, UVs and smooth shading."""

    def __init__(self):
        self.objs = {}
        self.cur = None
        self.node("main")

    def node(self, name, origin=(0, 0, 0), parent=None):
        self.cur = name
        self.objs.setdefault(name, dict(v=[], f=[], uv=[], m=[], s=[], mats=[], o=Vector(origin), p=parent))
        return self

    def _add(self, bm, mat, M, uvf, smooth):
        o = self.objs[self.cur]
        if mat not in o["mats"]:
            o["mats"].append(mat)
        mi, base = o["mats"].index(mat), len(o["v"])
        bm.verts.index_update()
        flip = M.determinant() < 0
        for v in bm.verts:
            o["v"].append(tuple(M @ v.co))
        for f in bm.faces:
            ls = list(f.verts)[::-1] if flip else list(f.verts)
            o["f"].append([base + v.index for v in ls])
            o["uv"].append(uvf(f, ls))
            o["m"].append(mi)
            o["s"].append(smooth)
        bm.free()

    @staticmethod
    def box_uv(f, ls):
        n = f.normal
        a = max(range(3), key=lambda i: abs(n[i]))
        if a == 0: return [(v.co.y, v.co.z) for v in ls]
        if a == 1: return [(v.co.x, v.co.z) for v in ls]
        return [(v.co.x, v.co.y) for v in ls]

    def box(self, size, loc=(0, 0, 0), mat="metal_painted", rot=(0, 0, 0), bevel=0.012, seg=1, world_uv=False):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        bmesh.ops.scale(bm, vec=size, verts=bm.verts)
        b = min(bevel, min(size) * 0.45)
        if b > 0.0005:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=b, segments=seg, affect="EDGES", profile=0.6)
        bm.normal_update()
        off = Vector(loc)
        uvf = self.box_uv
        if world_uv:
            def uvf(f, ls):
                a = max(range(3), key=lambda i: abs(f.normal[i]))
                g = [v.co + off for v in ls]
                return [(p.y, p.z) if a == 0 else (p.x, p.z) if a == 1 else (p.x, p.y) for p in g]
        self._add(bm, mat, Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4(), uvf, True)
        return self

    def cyl(self, r, h, loc=(0, 0, 0), mat="metal_painted", rot=(0, 0, 0), seg=20, r2=None, bevel=0.0, cap=True):
        r2 = r if r2 is None else r2
        bm = bmesh.new()
        prof = [(r, -h / 2), (r2, h / 2)]
        if bevel:
            b = min(bevel, h * 0.4)
            prof = [(r - b, -h / 2), (r, -h / 2 + b), (r2, h / 2 - b), (r2 - b, h / 2)]
        self._lathe(bm, prof, seg, cap)
        self._add(bm, mat, Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4(), self._cyl_uv(max(r, r2)), True)
        return self

    def lathe(self, prof, loc=(0, 0, 0), mat="metal_painted", rot=(0, 0, 0), seg=24, cap=True, scale=(1, 1, 1)):
        bm = bmesh.new()
        self._lathe(bm, prof, seg, cap)
        M = Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Diagonal((*scale, 1))
        self._add(bm, mat, M, self._cyl_uv(max(p[0] for p in prof)), True)
        return self

    @staticmethod
    def _lathe(bm, prof, seg, cap):
        rings = []
        for r, z in prof:
            rings.append([bm.verts.new((max(r, 1e-4) * math.cos(i / seg * 2 * math.pi), max(r, 1e-4) * math.sin(i / seg * 2 * math.pi), z)) for i in range(seg)])
        for a, b in zip(rings, rings[1:]):
            for i in range(seg):
                j = (i + 1) % seg
                bm.faces.new((a[i], a[j], b[j], b[i]))
        if cap:
            bm.faces.new(rings[0][::-1])
            bm.faces.new(rings[-1])
        bm.normal_update()

    @staticmethod
    def _cyl_uv(r):
        def f(face, ls):
            if abs(face.normal.z) > 0.9:
                return [(v.co.x, v.co.y) for v in ls]
            an = [math.atan2(v.co.y, v.co.x) for v in ls]
            if max(an) - min(an) > math.pi:
                an = [a + 2 * math.pi if a < 0 else a for a in an]
            return [(a * r, v.co.z) for a, v in zip(an, ls)]
        return f

    def tube(self, pts, r, mat="metal_painted", seg=10, closed=False):
        """Round pipe or cable along a polyline."""
        pts = [Vector(p) for p in pts]
        bm = bmesh.new()
        lay, rings, dist, up = {}, [], 0.0, Vector((0, 0, 1))
        n = len(pts)
        for i, p in enumerate(pts):
            if closed:
                d = pts[(i + 1) % n] - pts[i - 1]
            else:
                d = pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]
            d.normalize()
            ref = up if abs(d.dot(up)) < 0.95 else Vector((1, 0, 0))
            s = d.cross(ref).normalized()
            t = s.cross(d)
            if i:
                dist += (p - pts[i - 1]).length
            ring = []
            for k in range(seg):
                a = k / seg * 2 * math.pi
                v = bm.verts.new(p + (s * math.cos(a) + t * math.sin(a)) * r)
                lay[v] = (a * r, dist)
                ring.append(v)
            rings.append(ring)
        pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
        for a, b in pairs:
            for i in range(seg):
                j = (i + 1) % seg
                bm.faces.new((a[i], b[i], b[j], a[j]))
        if not closed:
            bm.faces.new(rings[0]); bm.faces.new(rings[-1][::-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self._add(bm, mat, Matrix.Identity(4), lambda f, ls: [lay[v] for v in ls], True)
        return self

    def prism(self, poly, depth, loc=(0, 0, 0), mat="metal_painted", rot=(0, 0, 0), bevel=0.01):
        """Extrudes an XZ outline along Y, centred on loc."""
        bm = bmesh.new()
        a = [bm.verts.new((x, -depth / 2, z)) for x, z in poly]
        b = [bm.verts.new((x, depth / 2, z)) for x, z in poly]
        bm.faces.new(a); bm.faces.new(b[::-1])
        for i in range(len(poly)):
            j = (i + 1) % len(poly)
            bm.faces.new((a[j], a[i], b[i], b[j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bevel:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", profile=0.6)
        bm.normal_update()
        self._add(bm, mat, Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4(), self.box_uv, True)
        return self

    def quad(self, pts, mat, uv=((0, 0), (1, 0), (1, 1), (0, 1))):
        bm = bmesh.new()
        bm.faces.new([bm.verts.new(p) for p in pts])
        bm.normal_update()
        self._add(bm, mat, Matrix.Identity(4), lambda f, ls: list(uv), True)
        return self

    def rock(self, size, seed, mat="rock", loc=(0, 0, 0), sub=4, rough=0.42):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1)
        off = Vector((seed * 13.7, seed * 5.1, seed * 9.3))
        rng = random.Random(seed)
        cuts = [(Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, .7))).normalized(), rng.uniform(.62, .88)) for _ in range(11)]
        for v in bm.verts:
            p = v.co.normalized()
            for n, d in cuts:
                k = p.dot(n)
                if k > d:
                    p -= n * (k - d) * 0.92
            q = p * 1.5 + off
            p *= 1 + rough * (noise.noise(q) * .5 + noise.noise(q * 2.7) * .22 + noise.noise(q * 6) * .09)
            v.co = Vector((p.x * size[0], p.y * size[1], p.z * size[2]))
        bm.normal_update()
        self._add(bm, mat, Matrix.Translation(loc), self.box_uv, True)
        return self

    def bolts(self, pts, r=0.018, mat="metal_bare", rot=(0, 0, 0)):
        for p in pts:
            self.cyl(r, r * 1.1, p, mat, rot, seg=6)
        return self

    def export(self, name):
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o)
        made = {}
        for k, d in self.objs.items():
            if not d["v"]:
                ob = bpy.data.objects.new(k, None)
            else:
                me = bpy.data.meshes.new(k)
                me.from_pydata([Vector(v) - d["o"] for v in d["v"]], [], d["f"])
                uv = me.uv_layers.new(name="UVMap")
                for p, fu in zip(me.polygons, d["uv"]):
                    for li, c in zip(p.loop_indices, fu):
                        uv.data[li].uv = c
                for m in d["mats"]:
                    me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
                me.polygons.foreach_set("material_index", d["m"])
                me.polygons.foreach_set("use_smooth", d["s"])
                me.set_sharp_from_angle(angle=math.radians(38))
                ob = bpy.data.objects.new(k, me)
                if len(d["f"]) < 60000:
                    w = ob.modifiers.new("wn", "WEIGHTED_NORMAL")
                    w.keep_sharp = True
            bpy.context.scene.collection.objects.link(ob)
            made[k] = ob
        for k, d in self.objs.items():
            po = self.objs[d["p"]]["o"] if d["p"] else Vector()
            if d["p"]:
                made[k].parent = made[d["p"]]
            made[k].location = d["o"] - po
        bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", export_format="GLB", export_apply=True, export_yup=True,
                                  export_materials="EXPORT", export_animations=False, export_tangents=True)
        tris = sum(len(f) - 2 for d in self.objs.values() for f in d["f"])
        print(f"KIT {name}: {tris} tris", flush=True)


ASSETS = {}
def asset(f):
    ASSETS[f.__name__] = f
    return f


# ---------------------------------------------------------------- architecture (4 m grid)
@asset
def wall(k):
    k.box((4, .3, 4), (0, .15, 2), "concrete", bevel=.02, world_uv=True)
    k.box((.36, .16, 4), (-1.82, -.06, 2), "concrete", bevel=.03)
    k.box((3.64, .08, .32), (.18, -.03, .16), "concrete", bevel=.02)
    k.box((3.64, .05, .05), (.18, -.02, 2.72), "metal_dark", bevel=.01)


@asset
def wall_plain(k):
    k.box((4, .3, 4), (0, .15, 2), "concrete", bevel=.02, world_uv=True)


@asset
def wall_panel(k):
    k.box((4, .3, 4), (0, .15, 2), "concrete", bevel=.02, world_uv=True)
    for i in range(3):
        x = -1.3 + i * 1.3
        k.box((1.22, .07, 2.3), (x, -.035, 1.5), "paint_teal", bevel=.02)
        k.box((1.02, .03, .9), (x, -.08, 2.0), "paint_teal", bevel=.012)
        k.bolts([(x + sx * .55, -.08, z) for sx in (-1, 1) for z in (.45, 1.5, 2.55)], rot=(R90, 0, 0))
    k.box((4, .12, .2), (0, -.05, .1), "metal_dark")
    k.box((4, .1, .12), (0, -.05, 2.74), "metal_dark")
    for z in (3.05, 3.28, 3.5):
        k.cyl(.055 if z != 3.28 else .08, 4, (0, -.12, z), "metal_bare", (0, R90, 0), 10)
    for x in (-1.5, 1.5):
        k.box((.06, .24, .75), (x, -.1, 3.28), "metal_dark")


@asset
def wall_door(k):
    for x in (-1.5, 1.5):
        k.box((1, .3, 4), (x, .15, 2), "concrete", bevel=.02, world_uv=True)
    k.box((2, .3, 1.2), (0, .15, 3.4), "concrete", bevel=.02, world_uv=True)
    for x in (-1.06, 1.06):
        k.box((.16, .46, 2.9), (x, .15, 1.45), "paint_yellow", bevel=.02)
    k.box((2.28, .46, .2), (0, .15, 2.86), "paint_yellow", bevel=.02)
    k.box((.5, .1, .12), (0, -.1, 3.12), "metal_dark")


@asset
def wall_window(k):
    k.box((4, .3, 1.1), (0, .15, .55), "concrete", bevel=.02, world_uv=True)
    k.box((4, .3, .9), (0, .15, 3.55), "concrete", bevel=.02, world_uv=True)
    for x in (-1.85, 1.85):
        k.box((.3, .3, 2), (x, .15, 2.1), "concrete", bevel=.02, world_uv=True)
    for z in (1.13, 2.1, 3.07):
        k.box((3.4, .1, .07), (0, .15, z), "metal_dark")
    for i in range(5):
        k.box((.07, .1, 2), (-1.68 + i * .84, .15, 2.1), "metal_dark")
    k.box((3.5, .4, .06), (0, .1, 1.1), "metal_bare")
    k.node("glass").box((3.36, .015, 1.9), (0, .15, 2.1), "glass", bevel=0)


@asset
def floor_tile(k):
    k.box((4, 4, .3), (0, 0, -.15), "floor", bevel=.008, world_uv=True)


@asset
def floor_concrete(k):
    k.box((4, 4, .3), (0, 0, -.15), "concrete", bevel=.008, world_uv=True)


@asset
def ceiling(k):
    k.box((4, 4, .25), (0, 0, .125), "concrete", bevel=.01, world_uv=True)
    k.box((.36, 4, .3), (-1.82, 0, -.15), "concrete", bevel=.03)
    k.box((.5, 4, .06), (.9, 0, -.42), "metal_dark")
    for x in (.67, 1.13):
        k.box((.03, 4, .12), (x, 0, -.37), "metal_dark", bevel=.005)
    for i, x in enumerate((.76, .84, .92, 1.0, 1.06)):
        k.cyl(.03 + .008 * (i % 2), 4, (x, 0, -.35), "rubber", (R90, 0, 0), 8)
    for y in (-1.4, 1.4):
        k.cyl(.012, .42, (.67, y, -.2), "metal_bare", seg=6)
        k.cyl(.012, .42, (1.13, y, -.2), "metal_bare", seg=6)


@asset
def column(k):
    k.box((.7, .7, 4), (0, 0, 2), "concrete", bevel=.05, seg=2, world_uv=True)
    k.box((.86, .86, .3), (0, 0, .15), "concrete", bevel=.04)
    k.box((.76, .76, .5), (0, 0, 1.0), "paint_yellow", bevel=.04)


@asset
def girder(k):
    for z in (0, .46):
        k.box((8, .3, .035), (0, 0, z), "paint_teal", bevel=.006)
    k.box((8, .03, .44), (0, 0, .23), "paint_teal", bevel=.004)
    for i in range(9):
        k.box((.025, .28, .42), (-3.9 + i * .975, 0, .23), "paint_teal", bevel=.004)


@asset
def tunnel(k):
    """8 m wide, 8 m long arched rail tunnel bay with ribs, cable trays and drain."""
    def arc(r, z0, n=20):
        return [(math.cos(math.pi * i / n) * r, z0 + math.sin(math.pi * i / n) * r * .86) for i in range(n + 1)]
    for r0, r1, y0, y1, mat in ((4.0, 4.35, -4, 4, "concrete"), (3.78, 4.02, -3.95, -3.5, "concrete"), (3.78, 4.02, .05, .5, "concrete")):
        a, b = arc(r0, 1.6), arc(r1, 1.6)
        a = [(r0, 0)] + a + [(-r0, 0)]
        b = [(r1, 0)] + b + [(-r1, 0)]
        dist = 0
        for i in range(len(a) - 1):
            l = math.dist(a[i], a[i + 1])
            uv = ((y0, dist), (y1, dist), (y1, dist + l), (y0, dist + l))
            k.quad([(a[i][0], y0, a[i][1]), (a[i][0], y1, a[i][1]), (a[i + 1][0], y1, a[i + 1][1]), (a[i + 1][0], y0, a[i + 1][1])][::-1], mat, uv[::-1])
            if r1 - r0 < .3:
                w = r1 - r0
                for y, fl in ((y0, 1), (y1, -1)):
                    q = [(a[i][0], y, a[i][1]), (a[i + 1][0], y, a[i + 1][1]), (b[i + 1][0], y, b[i + 1][1]), (b[i][0], y, b[i][1])]
                    u = [(0, dist), (0, dist + l), (w, dist + l), (w, dist)]
                    k.quad(q[::-fl], mat, u[::-fl])
            dist += l
    k.box((8, 8, .3), (0, 0, -.15), "floor", bevel=.008, world_uv=True)
    for x in (-3.55, 3.55):
        k.box((.9, 8, .28), (x, 0, .14), "concrete", bevel=.03, world_uv=True)
    for x in (-.72, .72):
        k.box((.07, 8, .1), (x, 0, .05), "metal_bare", bevel=.012)
        k.box((.15, 8, .02), (x, 0, .01), "rust", bevel=.004)
    for s in (-1, 1):
        for j, z in enumerate((2.0, 2.3)):
            k.box((.34, 8, .035), (s * 3.78, 0, z), "metal_dark", bevel=.005)
            for i in range(4):
                k.cyl(.028 + .006 * (i % 3), 8, (s * (3.66 + i * .075), 0, z + .05), "rubber", (R90, 0, 0), 8)
        for y in (-3, -1, 1, 3):
            k.box((.36, .05, .5), (s * 3.8, y, 2.15), "metal_dark", bevel=.008)
    k.cyl(.17, 8, (-3.35, 0, 3.35), "paint_teal", (R90, 0, 0), 14)
    k.cyl(.11, 8, (-2.98, 0, 3.75), "metal_bare", (R90, 0, 0), 12)
    for y in (-2, 2):
        k.cyl(.21, .12, (-3.35, y, 3.35), "metal_dark", (R90, 0, 0), 14, bevel=.02)


@asset
def tunnel_portal(k):
    n = 20
    pts = [(4.05, 0)] + [(math.cos(math.pi * i / n) * 4.05, 1.6 + math.sin(math.pi * i / n) * 3.48) for i in range(n + 1)] + [(-4.05, 0)]
    outer = lambda p: (max(-7.5, min(7.5, p[0] * 1.9)), 0 if p[1] == 0 else 8.2 if abs(p[0]) < 3.6 else max(1.6, p[1] * 1.35))
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        oa, ob = outer(a), outer(b)
        q = [(a[0], -.6, a[1]), (b[0], -.6, b[1]), (ob[0], -.6, ob[1]), (oa[0], -.6, oa[1])]
        k.quad(q[::-1], "concrete", [(p[0], p[2]) for p in q[::-1]])
        q = [(a[0], -.6, a[1]), (a[0], .6, a[1]), (b[0], .6, b[1]), (b[0], -.6, b[1])]
        k.quad(q[::-1], "concrete", [(p[1], p[2]) for p in q[::-1]])
    k.box((17, 1.6, .7), (0, .2, 8.4), "concrete", bevel=.08)
    for s in (-1, 1):
        k.box((1.6, 2.4, 8.2), (s * 8.1, .6, 4.1), "concrete", bevel=.1, world_uv=True)
        k.box((2.0, 2.8, .4), (s * 8.1, .6, 8.9), "concrete", bevel=.06)
    for i in range(1, n):
        if i % 2 == 0:
            a = math.pi * i / n
            k.box((.42, .3, .9), (math.cos(a) * 4.5, -.7, 1.6 + math.sin(a) * 3.9), "concrete", (0, R90 - a, 0), .04)


@asset
def stairs(k):
    """4 m wide run climbing 2 m over 4 m."""
    for i in range(10):
        k.box((3.9, .44, .2), (0, 1.8 - .4 * (9 - i) - .0, .1 + .2 * i), "concrete", bevel=.02)
        k.box((3.9, .05, .03), (0, 1.8 - .4 * (9 - i) - .2, .19 + .2 * i), "paint_yellow", bevel=.006)
    for s in (-1, 1):
        k.prism([(-2.1, 0), (-2.1, .32), (1.95, 2.35), (2.1, 2.35), (2.1, 0)], .12, (s * 2.0, 0, 0), "concrete", (0, 0, R90), .02)
        k.tube([(s * 1.98, -2.0, 0.1), (s * 1.98, -2.0, 1.15), (s * 1.98, 2.0, 3.15), (s * 1.98, 2.0, 2.0)], .025, "paint_yellow")


@asset
def railing(k):
    for i in range(3):
        k.box((.05, .05, 1.08), (-1.9 + 1.9 * i, 0, .54), "paint_yellow", bevel=.008)
        k.box((.12, .1, .012), (-1.9 + 1.9 * i, 0, .006), "metal_dark", bevel=.003)
    for z, r in ((1.08, .026), (.62, .018)):
        k.cyl(r, 4, (0, 0, z), "paint_yellow", (0, R90, 0), 10)
    k.box((4, .015, .14), (0, 0, .09), "paint_yellow", bevel=.003)


@asset
def catwalk(k):
    k.quad([(-2, -1, 0), (2, -1, 0), (2, 1, 0), (-2, 1, 0)], "grating", ((0, 0), (4, 0), (4, 2), (0, 2)))
    for s in (-1, 1):
        k.box((4, .07, .2), (0, s * 1.0, -.08), "metal_dark", bevel=.008)
    for x in (-1.95, 0, 1.95):
        k.box((.08, 2, .14), (x, 0, -.09), "metal_dark", bevel=.008)


@asset
def door_leaf(k):
    k.box((1.98, .14, 2.76), (0, 0, 1.38), "paint_orange", bevel=.02)
    for y in (-.085, .085):
        for z in (.55, 1.38, 2.2):
            k.box((1.7, .035, .62), (0, y, z), "paint_orange", bevel=.02)
        k.box((1.98, .03, .16), (0, y, .1), "metal_dark")
        k.box((.09, .05, .5), (.8, y * 1.35, 1.35), "metal_bare", bevel=.015)
        k.box((.3, .02, .1), (0, y * 1.4, 1.98), "glow_state", bevel=.004)
        k.bolts([(sx * .92, y, z) for sx in (-1, 1) for z in (.35, 1.0, 1.75, 2.5)], rot=(R90, 0, 0))


@asset
def gate(k):
    for s in (-1, 1):
        k.box((.5, .5, 4.6), (s * 3.4, 0, 2.3), "concrete", bevel=.04)
        k.cyl(.09, .1, (s * 3.4, 0, 4.66), "glow_state", seg=14, bevel=.02)
    k.box((7.2, .4, .4), (0, 0, 4.3), "paint_teal", bevel=.03)
    k.node("leaf")
    for x in range(-14, 15):
        k.box((.05, .05, 3.7), (x * .215, 0, 1.95), "metal_dark", bevel=.006)
    for z in (.18, 1.95, 3.75):
        k.box((6.25, .09, .12), (0, 0, z), "paint_yellow", bevel=.012)
    k.box((1.1, .12, .6), (0, 0, 1.95), "paint_yellow", bevel=.02)


@asset
def fence(k):
    for x in (-2, 2):
        k.cyl(.04, 2.9, (x, 0, 1.45), "metal_bare", seg=8)
        k.cyl(.022, .5, (x, -.15, 3.05), "metal_bare", (.75, 0, 0), 6)
    k.quad([(-2, 0, .05), (2, 0, .05), (2, 0, 2.75), (-2, 0, 2.75)], "chainlink", ((0, 0), (4, 0), (4, 2.7), (0, 2.7)))
    for z in (.08, 2.75):
        k.cyl(.02, 4, (0, 0, z), "metal_bare", (0, R90, 0), 6)
    for i in range(3):
        k.cyl(.006, 4, (0, -.1 - i * .09, 2.95 + i * .1), "metal_bare", (0, R90, 0), 4)


# ---------------------------------------------------------------- outside of buildings
# These sit on the back of a wall piece: its outer face is at y = .3 and the outdoors is +Y.
def _sheet(k, x0, x1, z0, z1, mat="paint_grey", y=.33, pitch=.2):
    """Trapezoidal steel cladding."""
    prof, x = [], x0
    while x < x1 - 1e-4:
        for dx, dy in ((0, 0), (.07, 0), (.095, .035), (.165, .035), (.19, 0)):
            if x + dx < x1 - 1e-4:
                prof.append((x + dx, y + dy))
        x += pitch
    prof.append((x1, y))
    d = 0
    for a, b in zip(prof, prof[1:]):
        l = math.dist(a, b)
        k.quad([(a[0], a[1], z0), (a[0], a[1], z1), (b[0], b[1], z1), (b[0], b[1], z0)], mat, ((d, z0), (d, z1), (d + l, z1), (d + l, z0)))
        d += l


def _flash(k, x, z, w, h, y=.36, d=.05, mat="metal_dark"):
    k.box((w, d, h), (x, y, z), mat, bevel=.006)


def _plinth(k, x0, x1):
    k.box((x1 - x0, .14, .85), ((x0 + x1) / 2, .36, .125), "concrete", bevel=.025, world_uv=True)
    _flash(k, (x0 + x1) / 2, .57, x1 - x0, .05, .39, .13)


@asset
def facade(k):
    _plinth(k, -2, 2)
    _sheet(k, -2, 2, .58, 3.95)
    k.bolts([(x, .37, z) for x in (-1.868, -1.068, -.268, .532, 1.332) for z in (.8, 2.25, 3.7)], .014, rot=(R90, 0, 0))


@asset
def facade_window(k):
    _plinth(k, -2, 2)
    _sheet(k, -2, 2, .58, 1.02)
    _sheet(k, -2, 2, 3.18, 3.95)
    for a, b in ((-2, -1.74), (1.74, 2)):
        _sheet(k, a, b, 1.02, 3.18)
    for x in (-1.72, 1.72):
        _flash(k, x, 2.1, .09, 2.2, .37, .12)
    _flash(k, 0, 3.17, 3.6, .1, .39, .2)
    k.box((3.7, .26, .045), (0, .42, 1.05), "metal_bare", (-.12, 0, 0), .006)
    for x in (-.84, .84):
        k.box((.02, .02, 1.95), (x, .3, 2.1), "metal_bare", bevel=0)


@asset
def facade_door(k):
    for a, b in ((-2, -1.14), (1.14, 2)):
        _plinth(k, a, b)
        _sheet(k, a, b, .58, 3.95)
    _sheet(k, -1.14, 1.14, 3.0, 3.95)
    k.box((2.5, 1.0, .06), (0, .82, 3.22), "metal_dark", (-.08, 0, 0), .01)
    k.box((2.5, .04, .12), (0, 1.31, 3.17), "paint_yellow", bevel=.01)
    for x in (-1.1, 1.1):
        k.tube([(x, .36, 3.75), (x, 1.2, 3.25)], .018, "metal_bare", 6)
        k.box((.05, .8, .05), (x, .76, 3.2), "metal_dark", bevel=.006)
    k.box((2.2, .9, .05), (0, .8, .0), "metal_dark", bevel=.01)


@asset
def facade_open(k):
    """Vehicle opening: rolled-up shutter in its box, guide rails and yellow corner guards."""
    k.box((4, .5, .62), (0, .3, 3.66), "paint_grey", bevel=.02)
    for i in range(3):
        k.box((3.9, .02, .012), (0, .555, 3.5 + i * .14), "metal_dark", bevel=0)
    k.box((3.7, .05, .16), (0, .25, 3.28), "metal_bare", bevel=.01)
    k.box((3.7, .07, .03), (0, .25, 3.19), "rubber", bevel=0)
    for s in (-1, 1):
        k.box((.09, .16, 3.4), (s * 1.93, .25, 1.7), "metal_dark", bevel=.01)
        k.box((.16, .3, 1.1), (s * 1.95, .25, .55), "paint_yellow", bevel=.02)


@asset
def roof_edge(k):
    """Parapet with a folded metal cap and a gutter below it."""
    k.box((4, .24, .5), (0, .2, 4.2), "concrete", bevel=.02, world_uv=True)
    k.box((4, .36, .05), (0, .2, 4.47), "metal_dark", bevel=.01)
    k.box((4, .02, .1), (0, .375, 4.42), "metal_dark", bevel=0)
    k.quad([(-2, .34, 3.9), (-2, .5, 3.9), (2, .5, 3.9), (2, .34, 3.9)], "metal_bare", ((0, 0), (0, .16), (4, .16), (4, 0)))
    k.box((4, .012, .13), (0, .5, 3.955), "metal_bare", bevel=0)
    for x in (-1.5, -.5, .5, 1.5):
        k.box((.03, .17, .015), (x, .42, 4.015), "metal_bare", bevel=0)


@asset
def facade_corner(k):
    """Covers the joint where two clad walls meet; centred on the building's corner."""
    k.box((.5, .5, .87), (0, 0, .125), "concrete", bevel=.03, world_uv=True)
    k.box((.42, .42, 3.4), (0, 0, 2.28), "metal_dark", bevel=.02)
    k.box((.5, .5, .52), (0, 0, 4.21), "concrete", bevel=.02, world_uv=True)
    k.box((.58, .58, .05), (0, 0, 4.48), "metal_dark", bevel=.01)


@asset
def roof_vent(k):
    k.box((.7, .7, .3), (0, 0, .15), "metal_dark", bevel=.02)
    k.lathe([(.26, .28), (.26, .62), (.3, .64), (.3, .66)], mat="metal_bare", seg=18)
    k.lathe([(.4, .72), (.42, .74), (.3, .86), (.05, .92)], mat="metal_bare", seg=18)
    for i in range(6):
        a = i / 6 * 2 * math.pi
        k.box((.02, .02, .14), (math.cos(a) * .28, math.sin(a) * .28, .7), "metal_dark", bevel=0)


@asset
def roof_mast(k):
    k.box((.5, .5, .12), (0, 0, .06), "concrete", bevel=.02)
    k.cyl(.035, 3.4, (0, 0, 1.8), "metal_bare", seg=8)
    for z, l in ((2.2, .9), (2.7, .7), (3.1, .5)):
        k.cyl(.012, l, (0, 0, z), "metal_bare", (0, R90, 0), 6)
    k.lathe([(.02, 0), (.2, .05), (.32, .14), (.33, .15)], (0, -.08, 1.6), "paint_white", (R90, 0, 0), 20)
    for a in (.5, 2.6, 4.7):
        k.tube([(0, 0, 2.4), (math.cos(a) * 1.3, math.sin(a) * 1.3, .02)], .006, "metal_bare", 4)


# ---------------------------------------------------------------- lights
@asset
def lamp_wall(k):
    k.box((.34, .1, .5), (0, -.05, 0), "metal_dark", bevel=.02)
    k.node("glow").box((.22, .09, .36), (0, -.13, 0), "glow_lamp", bevel=.03, seg=2)
    k.node("main")
    for z in (-.12, 0, .12):
        k.box((.3, .02, .015), (0, -.19, z), "metal_dark", bevel=.003)
    for x in (-.14, .14):
        k.box((.015, .13, .3), (x, -.13, 0), "metal_dark", bevel=.003)


@asset
def lamp_tube(k):
    k.box((.32, 1.7, .08), (0, 0, .05), "metal_dark", bevel=.015)
    k.cyl(.01, .5, (0, -.6, .33), "metal_bare", seg=6)
    k.cyl(.01, .5, (0, .6, .33), "metal_bare", seg=6)
    k.node("glow")
    for x in (-.07, .07):
        k.cyl(.024, 1.5, (x, 0, -.012), "glow_lamp", (R90, 0, 0), 8)


@asset
def floodlight(k):
    k.box((.9, .9, .5), (0, 0, .1), "concrete", bevel=.05)
    k.cyl(.11, 7.4, (0, 0, 3.9), "metal_bare", seg=12, r2=.07)
    k.box((1.9, .1, .1), (0, 0, 7.5), "metal_dark")
    for x in (-.62, .62):
        k.box((.72, .28, .5), (x, -.18, 7.42), "metal_dark", (-.5, 0, 0), .03)
        for i in range(5):
            k.box((.012, .16, .42), (x - .28 + i * .14, .02, 7.5), "metal_dark", (-.5, 0, 0), .002)
    k.node("glow")
    for x in (-.62, .62):
        k.box((.62, .02, .4), (x, -.31, 7.35), "glow_lamp", (-.5, 0, 0), .004)
    k.node("main").box((.35, .2, .6), (0, -.18, 1.6), "paint_teal", bevel=.02)


@asset
def work_light(k):
    for a in (0, 2.09, 4.19):
        k.tube([(0, 0, 1.0), (math.cos(a) * .5, math.sin(a) * .5, 0)], .018, "paint_yellow", 8)
    k.cyl(.02, .9, (0, 0, 1.3), "metal_bare", seg=8)
    k.box((.5, .16, .34), (0, 0, 1.8), "paint_yellow", bevel=.03)
    k.tube([(0, .08, 1.7), (.1, .3, 1.0), (.3, .5, .02), (.9, .7, .02), (1.3, .5, .02)], .012, "rubber", 6)
    k.node("glow").box((.42, .02, .26), (0, -.085, 1.8), "glow_lamp", bevel=.004)


# ---------------------------------------------------------------- machinery and hero props
@asset
def turbine(k):
    """Vertical-shaft generator set, about 6 m across and 5.5 m tall."""
    k.lathe([(3.2, 0), (3.2, .5), (3.05, .62), (2.7, .62), (2.7, 1.0)], mat="concrete", seg=48)
    k.lathe([(2.45, .6), (2.45, 1.0), (2.55, 1.05), (2.55, 1.2), (2.4, 1.25), (2.4, 2.9), (2.55, 2.95), (2.55, 3.12), (2.42, 3.16), (2.0, 3.5), (1.2, 3.72), (1.2, 3.9)], mat="paint_teal", seg=48)
    k.lathe([(1.05, 3.85), (1.05, 4.5), (.95, 4.6), (.7, 4.66), (.7, 5.0), (.6, 5.08), (.2, 5.1)], mat="paint_yellow", seg=32)
    for i in range(16):
        a = i / 16 * 2 * math.pi
        c, s = math.cos(a), math.sin(a)
        k.box((.16, .1, 1.6), (c * 2.45, s * 2.45, 2.08), "metal_dark", (0, 0, a), .015)
        k.cyl(.045, .1, (c * 2.52, s * 2.52, 3.16), "metal_bare", seg=6)
        k.cyl(.045, .1, (c * 2.88, s * 2.88, .66), "metal_bare", seg=6)
        a2 = a + math.pi / 16
        if i % 2:
            for z in range(7):
                k.box((.05, .62, .09), (math.cos(a2) * 2.42, math.sin(a2) * 2.42, 1.5 + z * .19), "metal_dark", (0, .5, a2), .006)
    for a in (.6, 2.7, 4.8):
        c, s = math.cos(a), math.sin(a)
        k.tube([(c * 1.0, s * 1.0, 4.2), (c * 1.7, s * 1.7, 4.25), (c * 2.2, s * 2.2, 4.0), (c * 2.85, s * 2.85, 3.2), (c * 2.9, s * 2.9, .6)], .09, "metal_bare", 12)
    k.node("rotor", (0, 0, 5.1))
    k.cyl(.17, .5, (0, 0, 5.3), "metal_bare", seg=20, bevel=.03)
    for i in range(6):
        a = i / 6 * 2 * math.pi
        k.box((.34, .07, .06), (math.cos(a) * .3, math.sin(a) * .3, 5.4), "paint_orange", (0, 0, a), .01)
    k.node("glow")
    for i in range(8):
        a = i / 8 * 2 * math.pi
        k.box((.03, .3, .05), (math.cos(a) * 1.07, math.sin(a) * 1.07, 4.3), "glow_state", (0, 0, a), .006)


@asset
def transformer(k):
    """Oil-filled power transformer in its spill pit."""
    for x, y, w, d in ((0, -1.02, 3.4, .16), (0, 1.02, 3.4, .16), (-1.62, 0, .16, 1.9), (1.62, 0, .16, 1.9)):
        k.box((w, d, .42), (x, y, .19), "concrete", bevel=.03, world_uv=True)
    k.box((3.1, 1.9, .3), (0, 0, .13), "rock", bevel=0)
    for y in (-.4, .4):
        k.box((3.0, .16, .2), (0, y, .36), "metal_dark", bevel=.01)
    k.box((2.3, 1.12, 1.9), (0, 0, 1.4), "paint_grey", bevel=.05, seg=2)
    k.box((2.5, 1.32, .06), (0, 0, 2.36), "paint_grey", bevel=.01)
    k.box((2.5, 1.32, .06), (0, 0, 2.43), "paint_grey", bevel=.01)
    k.bolts([(x * .2, s * .62, 2.47) for x in range(-6, 7) for s in (-1, 1)], .02)
    for x in (-1.0, -.5, 0, .5, 1.0):
        for s in (-1, 1):
            k.box((.05, .06, 1.8), (x, s * .58, 1.4), "paint_grey", bevel=.006)
    for z in (.62, 2.1):
        for s in (-1, 1):
            k.box((.06, 1.1, .06), (s * 1.17, 0, z), "paint_grey", bevel=.006)
    # Radiator banks: thin fins between two header pipes, with shut-off valves and fans below.
    for s in (-1, 1):
        for bank in (-.62, .62):
            for i in range(11):
                k.box((.02, .32, 1.42), (bank - .5 + i * .1, s * .84, 1.4), "paint_grey", bevel=0)
                k.box((.034, .05, 1.42), (bank - .5 + i * .1, s * .99, 1.4), "paint_grey", bevel=0)
            for z in (.76, 2.04):
                k.cyl(.05, 1.12, (bank, s * .84, z), "paint_grey", (0, R90, 0), 12, bevel=.01)
                k.cyl(.04, .3, (bank, s * .68, z), "paint_grey", (R90, 0, 0), 10)
                k.cyl(.075, .03, (bank, s * .64, z), "metal_bare", (R90, 0, 0), 12)
            k.box((1.1, .3, .03), (bank, s * .84, .62), "metal_dark", bevel=.004)
            for x in (-.27, .27):
                k.lathe([(.14, -.05), (.17, -.05), (.17, .05), (.14, .05)], (bank + x, s * .84, .56), "metal_dark", seg=14, cap=False)
                k.cyl(.04, .05, (bank + x, s * .84, .56), "metal_bare", seg=8)
    for x in (-.8, 0, .8):
        k.cyl(.17, .1, (x, .14, 2.5), "paint_grey", seg=18, bevel=.015)
        k.bolts([(x + math.cos(a * math.pi / 4) * .145, .14 + math.sin(a * math.pi / 4) * .145, 2.56) for a in range(8)], .012)
        prof = [(.10, 0)]
        for i in range(9):
            w = .185 - i * .006 if i % 2 else .15 - i * .005
            prof += [(.085, .05 + i * .1), (w, .085 + i * .1), (w - .01, .1 + i * .1), (.085, .12 + i * .1)]
        k.lathe(prof + [(.06, .97), (.06, 1.06), (.04, 1.08)], (x, .14, 2.55), "ceramic", seg=12)
        k.cyl(.028, .3, (x, .14, 3.72), "copper", seg=8)
        k.box((.13, .05, .02), (x, .14, 3.8), "copper", bevel=.004)
    for x in (-.55, -.25, .05):
        prof = [(.05, 0)] + [q for i in range(4) for q in ((.04, .03 + i * .06), (.075, .05 + i * .06), (.04, .07 + i * .06))]
        k.lathe(prof + [(.02, .28)], (x, -.12, 2.46), "ceramic", seg=12)
    # Conservator tank with dished ends, level gauge and the pipe down to the main tank.
    k.lathe([(.05, -.92), (.17, -.89), (.24, -.82), (.25, -.78), (.25, .78), (.24, .82), (.17, .89), (.05, .92)], (.2, -.42, 3.05), "paint_grey", (0, R90, 0), 20)
    for x in (-.4, .8):
        k.box((.05, .36, .5), (x, -.42, 2.68), "paint_grey", bevel=.008)
        k.lathe([(.255, -.03), (.265, -.03), (.265, .03), (.255, .03)], (x, -.42, 3.05), "metal_dark", (0, R90, 0), 20, cap=False)
    k.cyl(.07, .03, (1.13, -.42, 3.05), "metal_bare", (0, R90, 0), 14, bevel=.006)
    k.tube([(-.55, -.42, 2.86), (-.55, -.42, 2.62), (-.72, -.3, 2.55), (-.72, -.3, 2.44)], .035, "paint_grey", 8)
    # Control cabinet with its conduits.
    k.box((.32, .72, 1.0), (1.36, 0, 1.25), "paint_teal", bevel=.02)
    k.box((.02, .64, .9), (1.525, 0, 1.25), "paint_teal", bevel=.008)
    k.box((.03, .03, .14), (1.545, .24, 1.25), "metal_bare", bevel=.006)
    k.box((.01, .2, .2), (1.538, -.1, 1.5), "paint_yellow", bevel=0)
    for y in (-.24, -.12, .12, .24):
        k.tube([(1.36, y, 1.75), (1.36, y, 2.2), (1.2, y, 2.3), (1.05, y, 2.46)], .018, "rubber", 6)
        k.cyl(.02, .5, (1.36, y, .55), "metal_bare", seg=6)
    for x in (-1.12, 1.12):
        for s in (-1, 1):
            k.box((.05, .16, .16), (x, s * .5, 2.52), "metal_dark", bevel=.02)
    k.box((.04, .01, 1.5), (-1.17, .3, 1.0), "copper", bevel=0)


@asset
def insulator(k):
    k.box((.5, .5, 2.2), (0, 0, 1.1), "metal_bare", bevel=.02)
    prof = [(.12, 0)]
    for i in range(9):
        prof += [(.10, .05 + i * .14), (.21, .09 + i * .14), (.10, .15 + i * .14)]
    k.lathe(prof + [(.12, 1.4)], (0, 0, 2.2), "ceramic", seg=14)
    k.cyl(.05, 2.2, (0, 0, 3.7), "metal_bare", (0, R90, 0), 10)


@asset
def pylon(k):
    """24 m lattice transmission tower."""
    H = 24
    w = lambda z: 2.4 * (1 - z / H) ** 1.15 + .42
    lv = [0, 4, 7.6, 10.8, 13.6, 16, 18.2, 20.2, 22, 24]
    C = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    P = lambda i, z: Vector((C[i % 4][0] * w(z), C[i % 4][1] * w(z), z))
    for i in range(4):
        for a, b in zip(lv, lv[1:]):
            k.tube([P(i, a), P(i, b)], .085, "metal_bare", 5)
            k.tube([P(i, a), P(i + 1, b)], .042, "metal_bare", 4)
            k.tube([P(i + 1, a), P(i, b)], .042, "metal_bare", 4)
            k.tube([P(i, b), P(i + 1, b)], .042, "metal_bare", 4)
        k.box((.9, .9, .7), (C[i][0] * w(0), C[i][1] * w(0), .05), "concrete", bevel=.05)
    for z, l in ((15.2, 5.4), (18.6, 4.4), (22, 3.5)):
        for s in (-1, 1):
            tip = Vector((s * l, 0, z + .1))
            for y in (-1, 1):
                k.tube([(s * w(z), y * w(z), z), tip], .05, "metal_bare", 5)
                k.tube([(s * w(z + 1.4), y * w(z + 1.4), z + 1.4), tip], .042, "metal_bare", 4)
            prof = [(.03, -1.5)]
            for i in range(8):
                prof += [(.05, -1.44 + i * .17), (.13, -1.38 + i * .17), (.05, -1.33 + i * .17)]
            k.lathe(prof + [(.03, 0)], tip, "ceramic", seg=8)


@asset
def dish(k):
    """Summit relay dish, 7 m across."""
    k.cyl(1.5, .8, (0, 0, .4), "concrete", seg=24, bevel=.08)
    k.cyl(.75, 2.6, (0, 0, 2.0), "paint_grey", seg=24, r2=.6)
    k.cyl(.9, .25, (0, 0, 3.3), "metal_dark", seg=24, bevel=.04)
    k.node("head", (0, 0, 4.1))
    k.box((1.1, .9, 1.2), (0, 0, 4.0), "paint_grey", bevel=.06)
    tilt = -.85
    bowl = [(3.5 * i / 14, .19 * (3.5 * i / 14) ** 2 * .55) for i in range(15)]
    M = (tilt + R90, 0, 0)
    base = Vector((0, -.75, 4.5))
    k.lathe(bowl + [(3.56, bowl[-1][1])] + [(r, z - .06) for r, z in bowl[::-1]], base, "paint_white", M, 40, False)
    R = Euler(M).to_matrix()
    for i in range(12):
        a = i / 12 * 2 * math.pi
        pts = [base + R @ Vector((math.cos(a) * r, math.sin(a) * r, z - .12)) for r, z in bowl[2::3]]
        k.tube(pts, .05, "metal_bare", 5)
    foc = base + R @ Vector((0, 0, 2.3))
    for i in range(3):
        a = i / 3 * 2 * math.pi + .5
        k.tube([base + R @ Vector((math.cos(a) * 3.2, math.sin(a) * 3.2, 1.05)), foc], .035, "metal_bare", 6)
    k.cyl(.2, .45, foc, "metal_dark", M, 16, bevel=.03)
    k.node("glow", (0, 0, 4.1), "head").cyl(.13, .06, base + R @ Vector((0, 0, 2.05)), "glow_state", M, 14)


@asset
def console(k):
    k.prism([(-.45, 0), (-.45, .75), (-.35, .95), (.28, 1.12), (.45, 1.12), (.45, 0)], 1.9, (0, 0, 0), "paint_grey", (0, 0, R90), .02)
    k.box((1.9, .16, .85), (0, .38, 1.5), "metal_dark", (-.14, 0, 0), .025)
    k.node("glow")
    for x in (-.6, 0, .6):
        k.box((.52, .01, .5), (x, .285, 1.53), "glow_screen", (-.14, 0, 0), .003)
    k.node("main")
    rng = random.Random(3)
    for x in range(15):
        for y in range(4):
            if rng.random() < .75:
                k.box((.05, .05, .025), (-.8 + x * .115, -.26 + y * .12, .99 + y * .032), rng.choice(["metal_dark", "paint_orange", "paint_white", "metal_dark"]), (.26, 0, 0), .006)


@asset
def terminal(k):
    k.box((.6, .34, .12), (0, 0, .06), "metal_dark")
    k.box((.44, .24, 1.0), (0, .03, .6), "paint_orange", bevel=.03, seg=2)
    k.box((.62, .3, .5), (0, -.02, 1.28), "metal_dark", (-.35, 0, 0), .03)
    k.tube([(.18, .14, .3), (.3, .25, .2), (.35, .5, .02)], .02, "rubber", 8)
    k.node("glow").box((.5, .012, .36), (0, -.17, 1.35), "glow_screen", (-.35, 0, 0), .003)


@asset
def breaker(k):
    k.box((1.0, .36, 1.7), (0, -.18, 1.25), "paint_grey", bevel=.025)
    k.box((.88, .04, 1.55), (0, -.37, 1.25), "paint_grey", bevel=.015)
    k.box((.5, .03, .3), (0, -.4, 1.75), "paint_yellow", bevel=.01)
    for i in range(3):
        k.cyl(.05, .6, (-.3 + i * .3, -.18, 2.35), "metal_bare", seg=12)
    k.box((.2, .06, .5), (.22, -.41, 1.15), "metal_dark", bevel=.01)
    k.node("handle", (.22, -.44, 1.15))
    k.box((.05, .22, .05), (.22, -.54, 1.15), "metal_bare", bevel=.012)
    k.box((.09, .06, .24), (.22, -.66, 1.15), "paint_red", bevel=.02)
    k.node("glow").cyl(.045, .04, (-.25, -.41, 1.25), "glow_state", (R90, 0, 0), 14, bevel=.01)


@asset
def valve(k):
    k.cyl(.32, 2.4, (0, .25, 1.2), "paint_teal", seg=20)
    for z in (.5, 1.9):
        k.cyl(.44, .12, (0, .25, z), "metal_dark", seg=20, bevel=.02)
        k.bolts([(math.cos(i * .785) * .39, .25 + math.sin(i * .785) * .39, z + .08) for i in range(8)], .025)
    k.cyl(.16, .5, (0, -.12, 1.2), "metal_dark", (R90, 0, 0), 16)
    k.node("wheel", (0, -.42, 1.2))
    k.tube([(math.cos(i / 20 * 6.2832) * .34, -.42, 1.2 + math.sin(i / 20 * 6.2832) * .34) for i in range(20)], .032, "paint_red", 8, True)
    for i in range(3):
        a = i / 3 * math.pi
        k.tube([(math.cos(a) * .34, -.42, 1.2 + math.sin(a) * .34), (-math.cos(a) * .34, -.42, 1.2 - math.sin(a) * .34)], .02, "paint_red", 6)
    k.cyl(.07, .12, (0, -.42, 1.2), "metal_bare", (R90, 0, 0), 12, bevel=.015)


@asset
def relay_node(k):
    k.cyl(.55, .2, (0, 0, .1), "metal_dark", seg=8, bevel=.03)
    for i in range(4):
        a = i / 4 * 2 * math.pi + math.pi / 4
        k.prism([(.3, .2), (.5, .2), (.34, 1.9), (.22, 1.9)], .1, (0, 0, 0), "paint_white", (0, 0, a), .02)
    for z in (.5, .9, 1.3, 1.7):
        k.cyl(.27, .05, (0, 0, z), "metal_bare", seg=20, bevel=.01)
    k.cyl(.36, .12, (0, 0, 1.95), "metal_dark", seg=16, bevel=.03)
    k.tube([(.3, .2, .1), (.8, .4, .03), (1.4, .3, .03), (2.0, .6, .03)], .035, "rubber", 8)
    k.node("glow").cyl(.17, 1.5, (0, 0, 1.1), "glow_state", seg=16)


@asset
def warden_core(k):
    """The Warden's central column, 9 m tall, with counter-rotating rings."""
    k.lathe([(2.6, 0), (2.6, .35), (2.2, .5), (2.2, .8), (1.7, 1.0), (1.3, 1.1)], mat="metal_dark", seg=32)
    k.lathe([(1.3, 7.7), (1.8, 7.8), (2.4, 8.2), (2.4, 9.0)], mat="metal_dark", seg=32)
    for i in range(8):
        a = i / 8 * 2 * math.pi
        k.tube([(math.cos(a) * 2.0, math.sin(a) * 2.0, .7), (math.cos(a) * 1.35, math.sin(a) * 1.35, 2.2), (math.cos(a) * 1.2, math.sin(a) * 1.2, 4.4), (math.cos(a) * 1.35, math.sin(a) * 1.35, 6.6), (math.cos(a) * 1.9, math.sin(a) * 1.9, 8.1)], .08, "metal_bare", 8)
    k.node("glow").lathe([(.35, 1.0), (.62, 2.2), (.5, 4.4), (.62, 6.6), (.35, 7.8)], mat="glow_state", seg=24)
    for j, z in enumerate((2.9, 4.4, 5.9)):
        k.node(f"ring_{j}", (0, 0, z))
        for i in range(12):
            if i % 4 == 3: continue
            a = i / 12 * 2 * math.pi
            k.box((.22, .9, .4), (math.cos(a) * 1.72, math.sin(a) * 1.72, z), "paint_white", (0, 0, a), .03)
            k.box((.05, .5, .06), (math.cos(a) * 1.85, math.sin(a) * 1.85, z), "glow_state", (0, 0, a), .008)


@asset
def server_rack(k):
    k.box((.9, 1.0, 2.3), (0, 0, 1.15), "metal_dark", bevel=.02)
    rng = random.Random(9)
    for i in range(13):
        z = .2 + i * .158
        k.box((.78, .03, .135), (0, -.51, z), "paint_grey" if i % 3 else "metal_bare", bevel=.008)
        for j in range(4):
            if rng.random() < .6:
                k.node("glow").box((.022, .01, .022), (.1 + j * .06, -.53, z), "glow_state", bevel=0).node("main")


@asset
def crate(k):
    """Hard transit case on skids: ribbed sides, a lid, latches, corner caps and folding handles."""
    k.box((1.14, 1.14, .74), (0, 0, .50), "paint_teal", bevel=.035, seg=2)
    k.box((1.14, 1.14, .24), (0, 0, 1.035), "paint_teal", bevel=.045, seg=2)
    k.box((1.17, 1.17, .035), (0, 0, .895), "metal_bare", bevel=.008)
    for y in (-.42, 0, .42):
        k.box((1.1, .12, .1), (0, y, .065), "rubber", bevel=0)
    for x in (-.545, .545):
        for y in (-.545, .545):
            for z, h in ((.17, .16), (.83, .08), (.96, .08), (1.11, .1)):
                k.box((.13, .13, h), (x, y, z), "metal_dark", bevel=.025)
    for a in range(4):
        M = Euler((0, 0, a * R90)).to_matrix()
        at = lambda x, y, z: M @ Vector((x, y, z))
        turn = (0, 0, a * R90)
        for x in (-.36, -.12, .12, .36):
            k.box((.075, .035, .56), at(x, -.578, .5), "paint_teal", turn, 0)
        for x in (-.33, .33):
            if a % 2 == 0:
                k.box((.1, .03, .2), at(x, -.592, .9), "metal_dark", turn, 0)
                k.box((.05, .035, .12), at(x, -.612, .91), "metal_bare", turn, 0)
        if a % 2:
            k.box((.36, .03, .2), at(0, -.594, .62), "metal_dark", turn, .012)
            k.tube([at(-.12, -.6, .66), at(-.12, -.63, .6), at(.12, -.63, .6), at(.12, -.6, .66)], .013, "metal_bare", 6)
        else:
            k.box((.3, .012, .17), at(0, -.6, .55), "paper", turn, 0)
            for i in range(4):
                k.box((.22 - .05 * (i % 2), .004, .012), at(-.01, -.608, .6 - i * .032), "rubber", turn, 0)
    for x in (-.3, .3):
        k.box((.09, .9, .02), (x, 0, 1.16), "paint_teal", bevel=.008)


def _cargo(k, tarp):
    """Wooden shipping crate the size of the transit case: boards behind a braced frame, iron corners, rope handles."""
    r = random.Random(7)
    k.box((1.10, 1.10, .98), (0, 0, .59), "rubber", bevel=0)
    for y in (-.42, 0, .42):
        k.box((1.16, .12, .1), (0, y, .05), "planks_raw", bevel=0, world_uv=True)
    for a in range(4):
        M = Euler((0, 0, a * R90)).to_matrix()
        at = lambda x, y, z: M @ Vector((x, y, z))
        for i in range(6):
            k.box((1.12, .03, .155), at(0, -.558 - r.random() * .008, .19 + i * .162), "planks_raw", (0, r.uniform(-.004, .004), a * R90), 0, world_uv=True)
        w = 1.24 if a % 2 else 1.18
        for z in (.17, 1.03):
            k.box((w, .04, .13), at(0, -.60, z), "planks_raw", (0, 0, a * R90), .006, world_uv=True)
        for x in (-.52, .52):
            k.box((.13, .04, .74), at(x, -.60, .60), "planks_raw", (0, 0, a * R90), .006, world_uv=True)
        if a % 2:
            k.box((1.16, .034, .12), at(0, -.598, .60), "planks_raw", (0, .61, a * R90), .005, world_uv=True)
        else:
            if not tarp:
                k.tube([at(-.16, -.585, .72), at(-.15, -.64, .62), at(0, -.66, .575), at(.15, -.64, .62), at(.16, -.585, .72)], .015, "fabric", 6)
            k.box((.26, .008, .15), at(.24, -.578, .42), "paper", (0, 0, a * R90), 0)
        for z in (.17, 1.03):
            k.box((.16, .012, .07), at(-.53, -.625, z), "rust", (0, 0, a * R90), 0)
            k.box((.16, .012, .07), at(.53, -.625, z), "rust", (0, 0, a * R90), 0)
    for i in range(7):
        k.box((1.22, .165, .035), (0, -.52 + i * .1735, 1.105 + r.random() * .006), "planks_raw", (r.uniform(-.006, .006), 0, 0), .004, world_uv=True)
    for x in (-.45, .45):
        k.box((.12, 1.22, .03), (x, 0, 1.14), "planks_raw", bevel=.004, world_uv=True)
    if not tarp:
        return
    # A canvas cover thrown over the top, hanging lower at the corners, tied down with one rope.
    n = 24
    ring = lambda out, z, fold: [Vector((math.copysign(min(abs(math.cos(t) * 1.6), 1), math.cos(t)) * (.62 + out) * (1 + fold * math.sin(i * 2.6)), math.copysign(min(abs(math.sin(t) * 1.6), 1), math.sin(t)) * (.62 + out) * (1 + fold * math.cos(i * 1.9)), z(t, i))) for i in range(n) for t in [(i + .5) / n * 2 * math.pi]]
    low = lambda t, i: .56 - .16 * abs(math.sin(2 * t)) + .03 * math.sin(i * 1.7)
    rings = [ring(-.34, lambda t, i: 1.185, 0), ring(-.02, lambda t, i: 1.175, 0), ring(.015, lambda t, i: 1.13, .002), ring(.035, lambda t, i: .85, .014), ring(.05, low, .024)]
    bm = bmesh.new()
    vs = [[bm.verts.new(p) for p in q] for q in rings]
    for p, q in zip(vs, vs[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((q[i], q[j], p[j], p[i]))
    bm.faces.new(vs[0])
    bm.normal_update()
    k._add(bm, "cloth_field", Matrix.Identity(4), Kit.box_uv, True)
    k.tube([(p.x * 1.012, p.y * 1.012, .80 + .012 * math.sin(i * 2.1)) for i, p in enumerate(ring(.045, lambda t, i: 0, .014))], .011, "fabric", 5, closed=True)


@asset
def cargo(k):
    _cargo(k, False)


@asset
def cargo_tarp(k):
    _cargo(k, True)


@asset
def locker(k):
    for i in range(3):
        x = -.45 + i * .45
        k.box((.43, .48, 2.0), (x, 0, 1.05), "paint_teal", bevel=.012)
        k.box((.38, .02, 1.88), (x, -.245, 1.05), "paint_teal", bevel=.008)
        for z in (1.6, 1.66, 1.72):
            k.box((.2, .02, .02), (x, -.258, z), "metal_dark", bevel=.003)
        k.box((.03, .04, .14), (x + .14, -.27, 1.1), "metal_bare", bevel=.006)
    k.box((1.35, .44, .08), (0, 0, .04), "metal_dark")


@asset
def desk(k):
    k.box((1.8, .8, .05), (0, 0, .76), "metal_bare", bevel=.01)
    for x in (-.8, .8):
        k.box((.06, .7, .74), (x, 0, .37), "metal_dark", bevel=.01)
    k.box((.45, .6, .5), (.52, 0, .48), "paint_grey", bevel=.012)
    k.box((.34, .22, .02), (-.35, -.1, .795), "paper", (0, 0, .2), .002)
    k.box((.3, .21, .012), (-.05, .05, .792), "paper", (0, 0, -.3), .002)
    k.lathe([(.035, 0), (.04, .09), (.034, .09), (.03, .01)], (.2, .2, .785), "paint_white", seg=14)


@asset
def pipe_run(k):
    for i, (r, m) in enumerate(((.2, "paint_teal"), (.13, "metal_bare"), (.13, "rust"))):
        k.cyl(r, 4, (0, -.25 - i * .42, .5), m, (0, R90, 0), 16)
        k.cyl(r + .05, .1, (-1.2, -.25 - i * .42, .5), "metal_dark", (0, R90, 0), 16, bevel=.015)
    for x in (-1, 1):
        k.box((.1, 1.3, .1), (x, -.65, .22), "metal_dark")
        for y in (-.1, -1.2):
            k.box((.1, .1, .25), (x, y, .12), "metal_dark")


@asset
def fan(k):
    k.lathe([(.95, -.2), (1.05, -.2), (1.05, .2), (.95, .2), (.95, -.2)], mat="metal_dark", rot=(R90, 0, 0), seg=32, cap=False)
    for a in range(4):
        r = Euler((0, a * R90 + .785, 0)).to_matrix()
        k.box((.06, .05, .9), r @ Vector((0, .15, .5)), "metal_dark", (0, a * R90 + .785, 0))
    k.node("rotor")
    k.cyl(.16, .2, (0, 0, 0), "metal_bare", (R90, 0, 0), 16, bevel=.03)
    for i in range(5):
        a = i / 5 * 2 * math.pi
        r = Euler((0, a, 0)).to_matrix()
        k.box((.32, .025, .74), r @ Vector((0, 0, .53)), "paint_grey", (0, a, 0), .008)


@asset
def snowcat(k):
    """Line-crew tracked carrier: glazed cab, rubber belts with steel cleats, blade and cargo bed."""
    # Belt path in side view, as (y, z), going round five road wheels, an idler and a sprocket.
    def arc(cy, cz, r, a0, a1, n):
        return [(cy + math.cos(a0 + (a1 - a0) * i / n) * r, cz + math.sin(a0 + (a1 - a0) * i / n) * r) for i in range(n + 1)]
    loop = arc(1.72, .56, .27, -.95, math.pi / 2, 7) + [(.6, .80), (-.6, .80)] + arc(-1.86, .53, .24, math.pi / 2, math.pi + .95, 7) + [(-1.42, .055), (1.42, .055)]
    seg = [(a, b, math.dist(a, b)) for a, b in zip(loop, loop[1:] + loop[:1])]
    total = sum(l for _, _, l in seg)
    def along(d):
        for a, b, l in seg:
            if d <= l:
                t = d / l
                return a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, math.atan2(b[1] - a[1], b[0] - a[0])
            d -= l
        return *loop[0], 0
    for s in (-1, 1):
        cx = s * 1.03
        for a, b, l in seg:
            k.box((.62, l + .02, .035), (cx, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2), "rubber", (math.atan2(b[1] - a[1], b[0] - a[0]), 0, 0), 0)
        n = 52
        for i in range(n):
            y, z, t = along(total * i / n)
            # Cleats stand on the outside of the belt.
            k.box((.66, .045, .05), (cx, y + math.sin(t) * .035, z - math.cos(t) * .035), "metal_bare", (t, 0, 0), 0)
            if i % 2:
                k.box((.05, .05, .07), (cx, y - math.sin(t) * .04, z + math.cos(t) * .04), "metal_dark", (t, 0, 0), 0)
        for i in range(5):
            y = -1.3 + i * .65
            for side in (-1, 1):
                k.lathe([(.05, -.05), (.17, -.045), (.18, -.03), (.225, -.05), (.265, -.05), (.275, -.03), (.275, .03), (.265, .05), (.225, .05), (.18, .02), (.09, .0), (.09, .05), (.03, .06)][::1], (cx + side * .13, y, .35), "rubber", (0, R90 * side, 0), 16)
                if side != s:
                    continue
                k.lathe([(.03, .064), (.085, .056), (.092, .02), (.175, .038), (.215, .055), (.215, .045)], (cx + side * .13, y, .35), "metal_bare", (0, R90 * side, 0), 16, cap=False)
            k.cyl(.04, .4, (cx, y, .35), "metal_dark", (0, R90, 0), 8)
            k.box((.07, .3, .07), (cx - s * .3, y + .12, .47), "metal_dark", (.5, 0, 0), .01)
        for y, z, r in ((1.72, .56, .235), (-1.86, .53, .205)):
            for side in (-1, 1):
                k.lathe([(.05, -.03), (r * .7, -.03), (r, -.02), (r, .02), (r * .7, .03), (.07, .035), (.07, .07), (.02, .07)], (cx + side * .1, y, z), "metal_dark", (0, R90 * side, 0), 18)
            for i in range(10):
                a = i / 10 * 2 * math.pi
                k.box((.26, .04, .05), (cx, y + math.cos(a) * r, z + math.sin(a) * r), "metal_bare", (a, 0, 0), 0)
        # Mudguard with a turned-down lip, and the step beside the door.
        k.prism([(-2.16, .74), (-2.02, .92), (-1.7, .98), (1.75, .98), (2.08, .86), (2.1, .80), (1.74, .935), (-1.68, .935), (-1.98, .88), (-2.12, .72)], .66, (cx, 0, 0), "paint_orange", (0, 0, R90), .004)
        k.box((.02, 3.5, .07), (s * 1.36, .02, .93), "paint_orange", bevel=.006)
        k.box((.2, .46, .03), (s * 1.27, -.5, .70), "metal_bare", bevel=.006)
        for y in (-.71, -.29):
            k.box((.03, .03, .26), (s * 1.34, y, .82), "metal_dark", bevel=.004)
        k.box((.55, .015, .32), (cx, 2.13, .68), "rubber", (-.12, 0, 0), 0)
    k.box((1.36, 3.9, .34), (0, 0, .72), "metal_dark", bevel=.04)
    k.box((1.9, 4.05, .12), (0, .05, 1.03), "metal_dark", bevel=.015)
    # Bonnet and lower cab. Doors are separate panels with a dark gap round them.
    k.prism([(-2.06, 1.06), (-2.10, 1.42), (-1.98, 1.54), (-1.34, 1.64), (-1.34, 1.06)], 1.74, (0, 0, 0), "paint_orange", (0, 0, R90), .035)
    k.prism([(-1.38, 1.06), (-1.38, 1.66), (-1.28, 1.72), (.52, 1.72), (.55, 1.66), (.55, 1.06)], 1.92, (0, 0, 0), "paint_orange", (0, 0, R90), .03)
    k.box((1.1, .02, .26), (0, -2.095, 1.27), "metal_dark", (.1, 0, 0), .006)
    for i in range(6):
        k.box((1.06, .03, .014), (0, -2.106 + i * .004, 1.17 + i * .04), "metal_bare", (.1, 0, 0), 0)
    k.box((.7, .4, .02), (0, -1.66, 1.605), "metal_dark", (.155, 0, 0), .004)
    for i in range(5):
        k.box((.64, .03, .02), (0, -1.8 + i * .07, 1.598 + i * .011), "paint_orange", (.5, 0, 0), 0)
    # Glazing sits inside the pillars.
    k.prism([(-1.24, 1.70), (-.90, 2.46), (.46, 2.46), (.50, 1.70)], 1.72, (0, 0, 0), "glass_dark", (0, 0, R90), 0)
    for s in (-1, 1):
        def bar(a, b, w=.075, d=.07, mat="paint_orange"):
            a, b = Vector(a), Vector(b)
            v = b - a
            k.box((d, w, v.length + .03), (a + b) / 2, mat, (-math.atan2(v.y, v.z), 0, 0), .012)
        x = s * .865
        bar((x, -1.29, 1.70), (x, -.93, 2.50), .09, .1)
        bar((x, -.12, 1.70), (x, -.12, 2.50), .10)
        bar((x, .48, 1.70), (x, .46, 2.50), .10)
        k.box((.07, 1.86, .07), (x, -.40, 1.735), "paint_orange", bevel=.012)
        k.box((.012, .92, .60), (s * .958, -.66, 1.40), "rubber", bevel=0)
        k.box((.02, .885, .565), (s * .962, -.66, 1.40), "paint_orange", bevel=.012)
        k.box((.03, .16, .035), (s * .985, -.32, 1.56), "metal_dark", bevel=.01)
        for z in (1.2, 1.6):
            k.cyl(.018, .09, (s * .975, -1.11, z), "metal_dark", seg=8)
        k.box((.012, .5, .36), (s * .962, .22, 1.36), "metal_dark", bevel=0)
        for i in range(6):
            k.box((.03, .46, .02), (s * .966, .22, 1.22 + i * .055), "paint_orange", (0, s * .6, 0), 0)
        k.tube([(s * .97, -.04, 1.3), (s * 1.02, -.04, 1.36), (s * 1.0, -.06, 2.2), (s * .93, -.06, 2.3)], .014, "metal_bare", 7)
        k.tube([(s * .9, -1.26, 1.82), (s * 1.12, -1.42, 1.95), (s * 1.2, -1.45, 2.3)], .016, "metal_dark", 7)
        k.box((.2, .05, .34), (s * 1.2, -1.46, 2.12), "metal_dark", (0, 0, s * .15), .025, 2)
        k.box((.165, .01, .29), (s * 1.197, -1.433, 2.12), "glass_dark", (0, 0, s * .15), 0)
        # Headlamps in deep round housings.
        k.lathe([(.075, .03), (.105, .02), (.115, -.05), (.115, -.09), (.10, -.10), (.095, -.06)], (s * .7, -2.09, 1.33), "metal_dark", (-R90, 0, 0), 18, cap=False)
        k.box((.13, .04, .06), (s * .7, -2.11, 1.16), "paint_yellow", bevel=.012)
    k.box((.05, .05, .84), (0, -1.085, 2.08), "metal_dark", (-.42, 0, 0), .01)
    k.box((1.66, .07, .07), (0, -1.27, 1.735), "paint_orange", bevel=.012)
    k.box((1.66, .07, .07), (0, .5, 1.735), "paint_orange", bevel=.012)
    for s in (-1, 1):
        k.tube([(s * .2, -1.27, 1.78), (s * .42, -1.17, 1.98), (s * .44, -1.05, 2.24)], .009, "rubber", 5)
    k.prism([(-1.12, 2.46), (-1.08, 2.55), (-.9, 2.60), (.5, 2.60), (.58, 2.54), (.58, 2.46)], 1.88, (0, 0, 0), "paint_orange", (0, 0, R90), .03)
    # Roof kit: light bar, hatch, beacon, aerial.
    k.box((1.5, .05, .05), (0, -.86, 2.69), "metal_dark", bevel=.01)
    for x in (-.7, .7):
        k.box((.04, .05, .12), (x, -.86, 2.63), "metal_dark", bevel=.006)
    for x in (-.55, -.19, .19, .55):
        k.box((.22, .1, .15), (x, -.90, 2.74), "metal_dark", bevel=.025, seg=2)
    k.box((.7, .62, .05), (.1, .05, 2.62), "paint_orange", bevel=.02)
    k.box((.2, .03, .03), (.1, -.24, 2.66), "metal_bare", bevel=.008)
    k.cyl(.07, .03, (-.6, .3, 2.61), "metal_dark", seg=14)
    k.cyl(.008, 1.0, (.74, .42, 3.08), "rubber", (.12, 0, 0), 6)
    k.cyl(.02, .1, (.74, .42, 2.63), "metal_dark", seg=8)
    # Exhaust with a heat shield.
    k.tube([(.78, .66, 1.1), (.78, .66, 2.55), (.78, .74, 2.68)], .045, "metal_bare", 12)
    k.cyl(.075, .8, (.78, .66, 1.85), "metal_dark", seg=14)
    # Cargo bed with stake sides, a strapped-down tarpaulin load and a spare road wheel.
    k.box((1.92, 1.5, .06), (0, 1.36, 1.14), "metal_bare", bevel=.008)
    for s in (-1, 1):
        k.box((.05, 1.48, .13), (s * .94, 1.36, 1.24), "paint_orange", bevel=.01)
        k.box((.04, 1.48, .1), (s * .94, 1.36, 1.55), "paint_orange", bevel=.01)
        for y in (.68, 1.13, 1.58, 2.04):
            k.box((.055, .05, .5), (s * .955, y, 1.39), "metal_dark", bevel=.008)
        k.box((.1, .05, .16), (s * .78, 2.125, 1.02), "paint_red", bevel=.015)
        k.box((.1, .05, .06), (s * .66, 2.125, 1.02), "paint_yellow", bevel=.01)
    k.box((1.9, .05, .13), (0, 2.08, 1.24), "paint_orange", bevel=.01)
    k.box((1.9, .04, .1), (0, 2.08, 1.55), "paint_orange", bevel=.01)
    k.box((1.3, .86, .5), (-.12, 1.42, 1.42), "cloth_field", bevel=.12, seg=3)
    k.box((.9, .7, .2), (-.18, 1.40, 1.70), "cloth_field", (0, .04, 0), .09, 3)
    for y in (1.18, 1.62):
        k.box((1.34, .045, .52), (-.12, y, 1.425), "rubber", bevel=.1)
    k.lathe([(.03, -.05), (.17, -.045), (.225, -.05), (.275, -.03), (.275, .03), (.225, .05), (.17, .03), (.03, .05)], (.72, 1.0, 1.45), "rubber", (0, R90, 0), 20)
    # Snow blade: curved face, ribs, cutting edge, push arms and two rams.
    blade = [(-2.42 - .16 * (1 - (2 * t - 1) ** 2) * -1 - .10, .16 + .74 * t) for t in [i / 8 for i in range(9)]]
    k.prism(blade + [(y + .035, z) for y, z in blade[::-1]], 2.66, (0, 0, 0), "paint_orange", (0, 0, R90), 0)
    k.box((2.68, .03, .12), (0, -2.50, .14), "metal_bare", (.35, 0, 0), .004)
    for x in (-1.2, -.6, 0, .6, 1.2):
        k.box((.035, .09, .6), (x, -2.31, .52), "metal_dark", bevel=.006)
    k.box((2.6, .07, .07), (0, -2.29, .84), "metal_dark", bevel=.01)
    for s in (-1, 1):
        k.box((.1, .55, .1), (s * .5, -2.05, .52), "metal_dark", (.12, 0, 0), .015)
        k.cyl(.05, .3, (s * .3, -2.02, .84), "metal_dark", (R90 - .5, 0, 0), 12, bevel=.008)
        k.cyl(.026, .3, (s * .3, -2.18, .755), "metal_bare", (R90 - .5, 0, 0), 10)
    k.node("glow")
    for s in (-1, 1):
        k.cyl(.095, .03, (s * .7, -2.145, 1.33), "glow_lamp", (R90, 0, 0), 18, bevel=.01)
    for x in (-.55, -.19, .19, .55):
        k.box((.185, .012, .115), (x, -.952, 2.74), "glow_lamp", bevel=.004)
    k.lathe([(.055, 0), (.055, .08), (.04, .11), (.01, .12)], (-.6, .3, 2.625), "glow_state", seg=14)


@asset
def battery(k):
    k.cyl(.075, .26, (0, 0, .13), "metal_dark", seg=16, bevel=.012)
    k.cyl(.08, .03, (0, 0, .235), "paint_yellow", seg=16, bevel=.008)
    k.node("glow").cyl(.079, .1, (0, 0, .13), "glow_state", seg=16)


@asset
def medkit(k):
    k.box((.36, .14, .26), (0, 0, .14), "paint_white", bevel=.03, seg=2)
    k.box((.12, .15, .035), (0, 0, .14), "paint_red", bevel=.004)
    k.box((.035, .15, .12), (0, 0, .14), "paint_red", bevel=.004)
    k.box((.14, .04, .03), (0, 0, .285), "metal_dark", bevel=.008)


@asset
def schematic(k):
    k.box((.3, .22, .035), (0, 0, .15), "metal_dark", (.5, 0, 0), .012)
    k.node("glow").box((.25, .17, .006), (0, -.009, .167), "glow_screen", (.5, 0, 0), .002)


@asset
def fuse(k):
    k.cyl(.11, .46, (0, 0, .28), "ceramic", seg=18, bevel=.01)
    for z in (.06, .5):
        k.cyl(.125, .1, (0, 0, z), "metal_bare", seg=18, bevel=.015)
    k.node("glow").cyl(.113, .06, (0, 0, .28), "glow_state", seg=18)


# ---------------------------------------------------------------- characters and first-person rig
@asset
def sentinel(k):
    """Three-legged Warden patrol machine, 2.1 m tall."""
    k.node("main", (0, 0, 0))
    k.node("body", (0, 0, 1.45))
    k.lathe([(.12, 1.0), (.3, 1.08), (.42, 1.28), (.44, 1.5), (.38, 1.62), (.2, 1.68)], mat="paint_white", seg=28)
    k.lathe([(.445, 1.33), (.465, 1.35), (.465, 1.43), (.445, 1.45)], mat="metal_dark", seg=28, cap=False)
    for i in range(6):
        a = i / 6 * 2 * math.pi + .52
        k.box((.05, .22, .2), (math.cos(a) * .42, math.sin(a) * .42, 1.24), "metal_dark", (0, .25, a), .015)
    for s in (-1, 1):
        k.box((.1, .34, .26), (s * .47, .05, 1.5), "paint_orange", bevel=.03)
        k.tube([(s * .3, .3, 1.6), (s * .35, .45, 1.4), (s * .2, .4, 1.15)], .025, "rubber", 8)
    k.node("head", (0, 0, 1.72), "body")
    k.cyl(.12, .1, (0, 0, 1.71), "metal_dark", seg=18)
    k.prism([(-.33, 1.76), (-.4, 1.88), (-.32, 2.04), (.22, 2.06), (.34, 1.92), (.28, 1.76)], .46, (0, 0, 0), "paint_white", (0, 0, R90), .04)
    k.cyl(.13, .1, (0, -.38, 1.9), "metal_dark", (R90, 0, 0), 22, bevel=.015)
    for s in (-1, 1):
        k.box((.03, .4, .16), (s * .245, .02, 1.91), "metal_dark", bevel=.01)
        k.tube([(s * .2, .2, 2.0), (s * .24, .32, 2.35)], .008, "metal_dark", 5)
    k.node("glow", (0, 0, 1.72), "head").cyl(.095, .05, (0, -.42, 1.9), "glow_eye", (R90, 0, 0), 22, bevel=.012)
    k.box((.3, .012, .02), (0, -.35, 2.02), "glow_eye", bevel=.003)
    for i in range(3):
        a = i / 3 * 2 * math.pi - R90 + math.pi / 3
        c, s = math.cos(a), math.sin(a)
        hip = Vector((c * .34, s * .34, 1.18))
        knee = Vector((c * .82, s * .82, 1.12))
        foot = Vector((c * .86, s * .86, .05))
        k.node(f"leg_{i}", hip, "body")
        k.cyl(.1, .2, hip, "metal_dark", (R90, 0, a), 16, bevel=.02)
        k.tube([hip, knee], .055, "metal_bare", 10)
        k.box((.36, .13, .11), (hip + knee) / 2 + Vector((0, 0, .04)), "paint_white", (0, 0, a), .03)
        k.node(f"shin_{i}", knee, f"leg_{i}")
        k.cyl(.08, .19, knee, "metal_dark", (R90, 0, a), 16, bevel=.02)
        k.tube([knee, foot + Vector((0, 0, .1))], .035, "metal_bare", 10)
        k.prism([(-.07, -.95), (.07, -.95), (.1, -.1), (-.08, -.1)], .1, knee, "paint_white", (0, 0, a), .025)
        k.cyl(.12, .06, foot - Vector((0, 0, .02)), "rubber", seg=14, bevel=.015)


@asset
def watcher(k):
    """Ceiling-mounted scanning eye."""
    k.cyl(.24, .08, (0, 0, -.04), "metal_dark", seg=20, bevel=.015)
    k.cyl(.05, .4, (0, 0, -.25), "metal_bare", seg=12)
    k.node("head", (0, 0, -.5))
    k.lathe([(.05, -.27), (.17, -.24), (.24, -.1), (.24, .08), (.16, .2), (.05, .22)], (0, 0, -.5), "paint_white", seg=26)
    k.cyl(.15, .16, (0, -.22, -.52), "metal_dark", (R90, 0, 0), 20, bevel=.02)
    for s in (-1, 1):
        k.box((.05, .24, .24), (s * .25, 0, -.5), "metal_dark", bevel=.015)
    k.node("glow", (0, 0, -.5), "head").cyl(.11, .04, (0, -.3, -.52), "glow_eye", (R90, 0, 0), 20, bevel=.01)


@asset
def pulse_tool(k):
    """Hand-held line discharger, seen in first person. Points along -Y."""
    k.box((.075, .3, .085), (0, -.05, 0), "paint_orange", bevel=.018, seg=2)
    k.box((.06, .2, .04), (0, -.02, .055), "metal_dark", bevel=.01)
    k.box((.05, .075, .15), (0, .07, -.1), "rubber", (.25, 0, 0), .016, 2)
    k.box((.02, .07, .012), (0, .0, -.075), "metal_dark", bevel=.004)
    k.cyl(.034, .2, (0, -.27, .0), "metal_dark", (R90, 0, 0), 18, bevel=.006)
    for i in range(4):
        k.cyl(.047, .014, (0, -.225 - i * .035, 0), "copper", (R90, 0, 0), 20, bevel=.004)
    for a in (R90, R90 + 2.09, R90 + 4.19):
        c, s = math.cos(a), math.sin(a)
        k.tube([(c * .034, -.34, s * .034), (c * .052, -.39, s * .052), (c * .034, -.45, s * .034)], .007, "metal_bare", 8)
    k.tube([(.035, .08, .02), (.075, .02, .03), (.07, -.1, .01), (.034, -.17, 0)], .009, "rubber", 8)
    k.box((.05, .02, .05), (0, .11, .03), "metal_dark", (-.3, 0, 0), .006)
    k.node("glow")
    k.cyl(.02, .1, (0, -.38, 0), "glow_state", (R90, 0, 0), 14, bevel=.006)
    k.box((.036, .1, .006), (0, -.02, .077), "glow_state", bevel=.002)
    k.box((.036, .004, .034), (0, .122, .034), "glow_screen", (-.3, 0, 0), .001)
    # Gloved right hand and sleeve.
    k.node("hand")
    k.box((.075, .1, .1), (.012, .085, -.105), "fabric", (.25, 0, .05), .035, 3)
    for i in range(4):
        z = -.055 - i * .028
        k.tube([(.045, .075 + i * .006, z), (.05, .03 + i * .006, z), (.02, .008 + i * .006, z), (-.025, .018 + i * .006, z)], .0145, "fabric", 10)
    k.tube([(-.025, .11, -.05), (-.045, .07, -.035), (-.045, .02, -.03)], .016, "fabric", 10)
    k.tube([(.015, .13, -.13), (.035, .22, -.2), (.08, .42, -.33)], .046, "fabric", 16)
    k.tube([(.036, .225, -.203), (.044, .25, -.222)], .054, "paint_orange", 16)
    k.tube([(.045, .255, -.225), (.12, .55, -.42)], .06, "fabric_orange", 16)


# ---------------------------------------------------------------- nature
def _rock(seed, size):
    return lambda k: k.rock(size, seed, loc=(0, 0, size[2] * .35))
for i, sz in enumerate(((1.2, .95, .8), (2.4, 1.8, 1.9), (.55, .5, .35))):
    ASSETS[f"rock_{i}"] = _rock(i + 1, sz)


@asset
def cliff(k):
    k.rock((7, 4.2, 9), 7, loc=(0, 0, 3), sub=5, rough=.6)


def _tree(seed, H):
    def f(k):
        r = random.Random(seed)
        k.lathe([(.19 * H / 8, -.3), (.13 * H / 8, H * .3), (.07 * H / 8, H * .7), (.01, H)], mat="bark", seg=9)
        n = 15
        for i in range(n):
            t = i / (n - 1)
            z = H * (.16 + .80 * t)
            l = (H * .27) * (1 - t) ** .8 + .32
            c = 7 if t < .6 else 5
            for j in range(c):
                a = j / c * 2 * math.pi + i * 1.1 + r.random() * .5
                ll = l * r.uniform(.82, 1.12)
                dx, dy = math.cos(a), math.sin(a)
                sx, sy = -dy, dx
                droop = -.30 * ll - r.random() * .12
                w = ll * .56
                tw = r.uniform(-.2, .2)
                p0, p1 = Vector((0, 0, z)), Vector((dx * ll, dy * ll, z + droop))
                mid = (p0 + p1) / 2 + Vector((0, 0, ll * .11))
                side = Vector((sx, sy, tw)) * w
                k.quad([p0 - side * .6, p0 + side * .6, mid + side, mid - side], "needles", ((0, 1), (1, 1), (1, .5), (0, .5)))
                k.quad([mid - side, mid + side, p1 + side * .8, p1 - side * .8], "needles", ((0, .5), (1, .5), (1, 0), (0, 0)))
    return f
ASSETS["pine_0"], ASSETS["pine_1"] = _tree(1, 9), _tree(2, 6)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name, fn in ASSETS.items():
        if ONLY and name not in ONLY:
            continue
        k = Kit()
        fn(k)
        if not k.objs["main"]["v"] and len(k.objs) == 1:
            raise SystemExit(f"{name}: empty")
        k.export(name)
