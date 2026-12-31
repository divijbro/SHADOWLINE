"""Turns public-domain gun models into the game's ten guns.

Usage: python3 guns.py DOWNLOADS [id ...] [--look FOLDER]      needs `pip install bpy pillow`
DOWNLOADS holds the unpacked files named in GUNS (sources are listed in THIRD_PARTY_ASSETS.md).
Writes assets/guns/ID.glb, with the muzzle along +Z, up along +Y and the origin at the top of the grip, and
assets/textures/gun_ID_*.webp for guns that have pictures of their own.
"""
import math, os, sys
import bpy
from mathutils import Matrix, Vector
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.join(HERE, "../..")
args = sys.argv[1:]
LOOK = args.pop(args.index("--look") + 1) if "--look" in args else ""
args = [a for a in args if a != "--look"]
SRC, ONLY = args[0], set(args[1:])

# fwd, up: the model's own axes. long: length in metres. grip: where the hand goes, in metres from the muzzle
# end and from the top. mats: the kit surface for each material name; "" uses the model's own pictures.
# sets: pictures for each material, as (name, longest side). parts: which kit surface each material or object gets.
M4 = "m4a1-assault-rifle/M4A1/M4A1"
SCI = "scifi-weapon/texture 1k/"
PH = "{0}/textures/{1}_"
GUNS = {
    "k7": {"file": "service_pistol/service_pistol.gltf", "keep": ["*pistol_a", "*slide_a", "*hammer_a", "*trigger_a"], "fwd": "+X", "up": "+Z", "long": 0.225, "grip": (0.185, 0.030), "tris": 7000,
           "mats": {"service_pistol": "gun_k7"}, "sets": {"gun_k7": ("ph", "service_pistol", "service_pistol", 1024)}},
    "wasp": {"file": "smg/smg.blend", "fwd": "-Y", "up": "+Z", "long": 0.60, "grip": (0.242, 0.164), "tris": 16000, "calm": True,
             "mats": {"Material.001": "paint_wasp", "Material.005": "paint_orange", "Material.006": "glow", "Material.002": "rubber", "*": "metal_dark"}},
    "kestrel": {"file": M4 + ".fbx", "fwd": "+Y", "up": "+Z", "long": 0.86, "grip": (0.616, 0.150), "tris": 9500,
                "mats": {"*": "gun_kestrel"}, "sets": {"gun_kestrel": ("files", M4 + "_Base_Color.png", M4 + "_Normal.png", M4 + "_Roughness.png", M4 + "_Metallic.png", "", 2048)}, "dot": (0.09, 0.100)},
    "trident": {"file": "akm/akm54.blend", "fwd": "+Y", "up": "+Z", "long": 0.90, "grip": (0.620, 0.100), "tris": 5400,
                "mats": {"*": "gun_trident"}, "sets": {"gun_trident": ("packed", "Material_BaseColor.png", "Material_Normal.png", "Material_Roughness.png", "Material_Metallic.png", "Material_AmbientOcclusion.png", 2048)}},
    "breaker": {"file": "benelli-m1/Benelli%20M1.blend", "fwd": "-X", "up": "+Z", "long": 1.0, "grip": (0.750, 0.025), "tris": 6000, "fat": 1.25,
                "parts": {"Plane": "paint_breaker", "Plane.002": "paint_breaker"}, "mats": {"*": "metal_dark"}},
    "avalanche": {"file": "machine-gun/MachineGun/MachineGun.fbx", "fwd": "+Y", "up": "+Z", "long": 1.0, "grip": (0.673, 0.160), "tris": 7000,
                  "mats": {"lambert3": "paint_avalanche", "lambert1": "metal_dark", "lambert2": "metal_dark"}, "dot": (0.10, 0.128), "drum": (0.155, -0.12)},
    "ridgeline": {"file": "sniper-rifle-ksr-29/ksr-29.blend", "fwd": "+X", "up": "+Z", "long": 1.12, "grip": (0.772, 0.190), "tris": 13000,
                  "mats": {"*": "gun_ridgeline"}, "sets": {"gun_ridgeline": ("packed", "Sniper_KSR_29_Col_3.png", "", "", "", "", 2048)}},
    "longline": {"file": "bolt_action_rifle_7_62/bolt_action_rifle_7_62.gltf", "drop_names": ["*bullet*", "*_wrap", "*_scope"], "fwd": "+X", "up": "+Z", "long": 1.20, "grip": (0.895, 0.010), "tris": 12000,
                 "mats": {"*": "gun_longline"}, "sets": {"gun_longline": ("ph", "bolt_action_rifle_7_62", "bolt_action_rifle_7_62", 2048)}, "scope": (0.10, 0.045, 0.26)},
    "sluice": {"file": "low-poly-rpg7/RPG7.fbx", "fwd": "+X", "up": "+Z", "tilt": 26, "long": 1.10, "grip": (0.60, 0.085), "tris": 2000,
               "mats": {"*": "gun_sluice"}, "sets": {"gun_sluice": ("files", "low-poly-rpg7/RPG7.png", "", "", "", "", 512)}},
    "pulse": {"file": "scifi-weapon/scifi_weapon.blend", "groups": ["body front", "cannon", "handle", "stock", "viewfinder"], "drop_names": ["Cube.003"], "fwd": "+X", "up": "+Z", "long": 0.80, "grip": (0.48, 0.185), "tris": 16000,
              "mats": {"paint": "gun_pulse", "*": "gun_pulse_b"}, "sets": {
                  "gun_pulse": ("files", SCI + "paint_Base_Color.png", SCI + "paint_Normal_OpenGL.png", SCI + "paint_Roughness.png", SCI + "paint_Metallic.png", SCI + "paint_Mixed_AO.png", 1024),
                  "gun_pulse_b": ("files", SCI + "canon_matel_Base_Color.png", SCI + "canon_matel_Normal_OpenGL.png", SCI + "canon_matel_Roughness.png", SCI + "canon_matel_Metallic.png", SCI + "canon_matel_Mixed_AO.png", 512)}},
}
SCOPE = {"file": "rifle-scope/scope.blend", "sets": {"gun_scope": ("packed", "Material.001_BaseColor.png", "Material.001_Normal.png", "Material.001_Roughness.png", "Material.001_Metallic.png", "", 512)}}
AX = {"X": Vector((1, 0, 0)), "Y": Vector((0, 1, 0)), "Z": Vector((0, 0, 1))}


def axis(s):
    return AX[s[1]] * (1 if s[0] == "+" else -1)


def match(name, patterns):
    import fnmatch
    return any(fnmatch.fnmatch(name, p) for p in patterns)


def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    e = path.lower().rsplit(".", 1)[1]
    if e == "blend":
        bpy.ops.wm.open_mainfile(filepath=path)
    elif e == "fbx":
        bpy.ops.import_scene.fbx(filepath=path)
    else:
        bpy.ops.import_scene.gltf(filepath=path)


def calm(o):
    """Film-quality smoothing would make a hundred thousand triangles. One bevel segment keeps the shape."""
    for m in o.modifiers:
        if m.type == "SUBSURF":
            m.levels = m.render_levels = 0
        elif m.type == "BEVEL":
            m.segments = min(m.segments, 2)


def gather(g):
    """Every wanted part as one evaluated mesh in world space, with material names kept."""
    out = []
    if g.get("calm"):
        for o in bpy.data.objects:
            if o.type == "MESH":
                calm(o)
        bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    for o in list(bpy.data.objects):
        if o.type != "MESH" or match(o.name, g.get("drop_names", [])) or ("keep" in g and not match(o.name, g["keep"])):
            continue
        if "groups" in g and not any(c.name in g["groups"] for c in o.users_collection):
            continue
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
        if len(me.polygons) < 2 or (g.get("dressed") and not any(me.materials)):
            continue
        me.transform(o.matrix_world)
        me["part"] = o.name
        if o.name in g.get("drop", {}):
            me.transform(Matrix.Translation(g["drop"][o.name]))
        if o.matrix_world.determinant() < 0:
            me.flip_normals()
        out.append((o.name, me))
    return out


def bounds(meshes):
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    for _, me in meshes:
        for v in me.vertices:
            lo = Vector(map(min, lo, v.co)); hi = Vector(map(max, hi, v.co))
    return lo, hi


def look(meshes, name):
    """A side view with a mark every ten centimetres, to read positions from."""
    sc = bpy.data.scenes.new("look"); bpy.context.window.scene = sc if bpy.context.window else sc
    for n, me in meshes:
        sc.collection.objects.link(bpy.data.objects.new(n, me))
    lo, hi = bounds(meshes)
    ink = bpy.data.materials.new("ink"); ink.diffuse_color = (1, 0, 0, 1); ink.use_nodes = True
    ink.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (1, 0, 0, 1); ink.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 1
    def bar(a, b):
        me = bpy.data.meshes.new("b"); x = lo.x - .2; w = 0.0012
        me.from_pydata([(x, a[0] - w, a[1] - w), (x, b[0] + w, a[1] - w), (x, b[0] + w, b[1] + w), (x, a[0] - w, b[1] + w)], [], [(0, 1, 2, 3)]); me.materials.append(ink)
        sc.collection.objects.link(bpy.data.objects.new("b", me))
    for k in range(-12, 13):
        bar((-k / 10, 0.17), (-k / 10, 0.20 if k else 0.24))
        if abs(k) < 4: bar((0.62, k / 10), (0.65 if k else 0.70, k / 10))
    cd = bpy.data.cameras.new("c"); cd.type = "ORTHO"; cd.ortho_scale = 1.45; cam = bpy.data.objects.new("c", cd); sc.collection.objects.link(cam); sc.camera = cam
    cam.location = (-5, -0.05, 0); cam.rotation_euler = (math.pi / 2, 0, -math.pi / 2)
    l = bpy.data.lights.new("l", "SUN"); l.energy = 3; s = bpy.data.objects.new("l", l); s.rotation_euler = (0.9, 0, -math.pi / 2); sc.collection.objects.link(s)
    w = bpy.data.worlds.new("w"); w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.5, .5, .55, 1); sc.world = w
    sc.render.engine = "CYCLES"; sc.cycles.samples = 8; sc.render.resolution_x = 1000; sc.render.resolution_y = 460
    sc.render.filepath = f"{LOOK}/{name}.png"
    bpy.ops.render.render(write_still=True, scene=sc.name)


def picture(ref, kind):
    """An image from a file or from inside the open .blend."""
    if not ref:
        return None
    if kind == "packed":
        im = bpy.data.images[ref]
        tmp = "/tmp/gun_picture.png"
        im.file_format = "PNG"
        im.save(filepath=tmp)
        return Image.open(tmp).copy()
    return Image.open(os.path.join(SRC, ref)).copy()


def textures(name, spec):
    kind, size = spec[0], spec[-1]
    if kind == "ph":
        d = f"{SRC}/{spec[1]}/textures"
        pick = lambda *ends: next((f"{d}/{f}" for f in sorted(os.listdir(d)) if f.startswith(spec[2] + "_") and any(f[len(spec[2]) + 1:].startswith(e) for e in ends)), None)
        alb, nor, arm = Image.open(pick("diff")), Image.open(pick("nor_gl")), Image.open(pick("arm"))
    else:
        alb, nor, rough, metal, ao = [picture(r, kind) for r in spec[1:6]]
        grey = lambda im, v: (im.convert("L") if im else Image.new("L", alb.size, v)).resize(alb.size)
        arm = Image.merge("RGB", (grey(ao, 255), grey(rough, 118), grey(metal, 90)))
        nor = nor or Image.new("RGB", (64, 64), (128, 128, 255))
    for k, im in [("albedo", alb), ("normal", nor), ("orm", arm)]:
        side = min(size, max(im.size)) if im.size[0] > 64 else 64
        p = f"{PROJECT}/assets/textures/{name}_{k}.webp"
        im.convert("RGB").resize((side, side), Image.LANCZOS).save(p, quality=90, method=4)
        if not os.path.exists(p + ".import"):
            like = open(f"{PROJECT}/assets/textures/metal_painted_{k}.webp.import").read().split("[params]")[1]
            open(p + ".import", "w").write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]' + like)


class Extra:
    """Small parts made here: the lit sight and the machine gun's drum. Positions are in the game's axes."""
    def __init__(self):
        self.v, self.f, self.m = [], [], []

    def box(self, size, at, mat):
        n = len(self.v)
        for x in (-.5, .5):
            for y in (-.5, .5):
                for z in (-.5, .5):
                    self.v.append((at[0] + x * size[0], -(at[2] + z * size[2]), at[1] + y * size[1]))
        for q in [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]:
            self.f.append([n + i for i in q]); self.m.append(mat)

    def tube(self, r, at, half, mat, along="x", sides=28):
        n = len(self.v)
        for e in (-half, half):
            for i in range(sides):
                a = math.tau * i / sides; c, d = math.cos(a) * r, math.sin(a) * r
                p = (e, c, d) if along == "x" else (c, d, e)
                self.v.append((at[0] + p[0], -(at[2] + p[2]), at[1] + p[1]))
        for i in range(sides):
            j = (i + 1) % sides
            self.f.append([n + i, n + j, n + sides + j, n + sides + i]); self.m.append(mat)
        self.f.append([n + i for i in range(sides)]); self.m.append(mat)
        self.f.append([n + sides + i for i in reversed(range(sides))]); self.m.append(mat)

    def mesh(self):
        me = bpy.data.meshes.new("extra")
        me.from_pydata(self.v, [], self.f)
        names = sorted(set(self.m))
        for n in names:
            me.materials.append(kit(n))
        me.polygons.foreach_set("material_index", [names.index(m) for m in self.m])
        me.uv_layers.new(name="UVMap")
        import bmesh
        b = bmesh.new(); b.from_mesh(me); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(me); b.free()
        return me


def kit(n):
    return bpy.data.materials.get("kit_" + n) or bpy.data.materials.new("kit_" + n)


def convert(name, g):
    scope = None
    if "scope" in g:
        load(os.path.join(SRC, SCOPE["file"]))
        for n, spec in SCOPE["sets"].items():
            textures(n, spec)
        me = gather(SCOPE)[0][1]
        z, y, long = g["scope"]
        scope = ([tuple(v.co) for v in me.vertices], [list(p.vertices) for p in me.polygons], [tuple(d.uv) for d in me.uv_layers.active.data])
    load(os.path.join(SRC, g["file"]))
    for n, spec in g.get("sets", {}).items():
        textures(n, spec)
    meshes = gather(g)
    f, u = axis(g["fwd"]), axis(g["up"])
    if "tilt" in g:
        r = Matrix.Rotation(math.radians(g["tilt"]), 3, u.cross(f)); f, u = r.inverted() @ f, r.inverted() @ u
    side = u.cross(f)  # the game's +X
    turn = Matrix((side, -f, u)).to_4x4()  # game (x, y, z) is (x, -z, y) in Blender
    for _, me in meshes:
        me.transform(turn)
    lo, hi = bounds(meshes)
    k = g["long"] / (hi.y - lo.y)
    grip = g["grip"]
    at = Vector(((lo.x + hi.x) / 2, lo.y + grip[0] / k, hi.z - grip[1] / k))
    for _, me in meshes:
        me.transform(Matrix.Diagonal((g.get("fat", 1.0) * k, k, k, 1)) @ Matrix.Translation(-at))
        for o_name, m in [(me["part"], None)]:
            use = [kit(g["parts"][o_name] if o_name in g.get("parts", {}) else g["mats"].get(m.name.split(".0")[0] if m and m.name not in g["mats"] and "." in m.name else m.name if m else "*", g["mats"]["*"] if "*" in g["mats"] else "metal_dark")) for m in (list(me.materials) or [None])]
        me.materials.clear()
        for m in use:
            me.materials.append(m)
    top = bounds(meshes)[1].z
    if scope:
        me = bpy.data.meshes.new("scope")
        me.from_pydata(scope[0], [], scope[1])
        l = me.uv_layers.new(name="UVMap")
        for i, uv in enumerate(scope[2]):
            l.data[i].uv = uv
        me.materials.append(kit("gun_scope"))
        a, b = bounds([("s", me)])
        me.transform(Matrix.Translation(-(a + b) / 2))
        # The scope's long side is Y in its own file already, which is the barrel's side here.
        me.transform(Matrix.Translation((0, -g["scope"][0], g["scope"][1])) @ Matrix.Scale(g["scope"][2] / (b.y - a.y), 4) @ Matrix.Rotation(math.pi * g.get("scope_turn", 0), 4, "Z"))
        meshes.append(("scope", me))
    e = Extra()
    if "dot" in g:
        z, y = g["dot"]
        e.box((0.036, 0.016, 0.070), (0, y + 0.008, z), "metal_dark")
        for x in (-0.021, 0.021):
            e.box((0.005, 0.044, 0.036), (x, y + 0.037, z + 0.010), "metal_dark")
        e.box((0.047, 0.005, 0.036), (0, y + 0.060, z + 0.010), "metal_dark")
        e.box((0.026, 0.012, 0.018), (0, y + 0.020, z - 0.022), "metal_dark")
        e.box((0.0030, 0.0030, 0.001), (0, y + 0.037, z + 0.026), "glow")
    if "drum" in g:
        z, y = g["drum"]
        e.tube(0.092, (0, y - 0.045, z), 0.038, "paint_avalanche")
        for x in (-0.040, 0.040):
            e.tube(0.080, (x, y - 0.045, z), 0.004, "metal_dark"); e.tube(0.026, (x * 1.12, y - 0.045, z), 0.004, "metal_dark")
        e.box((0.052, 0.09, 0.075), (0, y + 0.035, z), "metal_dark")
    if e.v:
        meshes.append(("extra", e.mesh()))
    # One object, one slot for each kit surface.
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    sc = bpy.context.scene
    obs = []
    for n, me in meshes:
        while len(me.uv_layers) > 1:
            keep = next((l.name for l in me.uv_layers if l.active_render), me.uv_layers[0].name)
            me.uv_layers.remove(next(l for l in me.uv_layers if l.name != keep))
        if me.uv_layers:
            me.uv_layers[0].name = "UVMap"
        else:
            me.uv_layers.new(name="UVMap")
        o = bpy.data.objects.new(n, me); sc.collection.objects.link(o); obs.append(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    ob = obs[0]
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.join()
    names = []
    for s in ob.material_slots:
        if s.material.name not in names:
            names.append(s.material.name)
    index = [names.index(ob.material_slots[p.material_index].material.name) for p in ob.data.polygons]
    ob.data.materials.clear()
    for n in names:
        ob.data.materials.append(bpy.data.materials[n])
    ob.data.polygons.foreach_set("material_index", index)
    ob.data.calc_loop_triangles()
    have = len(ob.data.loop_triangles)
    if have > g["tris"] * 1.1:
        # Loose corners would tear the surface apart, so join them first.
        import bmesh
        b = bmesh.new(); b.from_mesh(ob.data); bmesh.ops.remove_doubles(b, verts=b.verts, dist=0.00004); b.to_mesh(ob.data); b.free()
        m = ob.modifiers.new("d", "DECIMATE"); m.ratio = g["tris"] / have; m.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier="d")
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(38))
    for n in names:
        bpy.data.materials[n].name = n[4:]
    lo, hi = bounds([("", ob.data)])
    print("GUN %s: %d -> %d triangles, x %.3f %.3f  back %.3f muzzle %.3f  low %.3f top %.3f %s" % (name, have, len(ob.data.polygons), lo.x, hi.x, -hi.y, -lo.y, lo.z, hi.z, names), flush=True)
    os.makedirs(f"{PROJECT}/assets/guns", exist_ok=True)
    ob.name = ob.data.name = name
    bpy.ops.export_scene.gltf(filepath=f"{PROJECT}/assets/guns/{name}.glb", export_format="GLB", export_yup=True, export_animations=False, export_tangents=True, export_image_format="NONE")


if __name__ == "__main__":
    for n, g in GUNS.items():
        if not ONLY or n in ONLY:
            convert(n, dict(g))
