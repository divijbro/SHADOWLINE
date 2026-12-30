"""Prepares scanned Poly Haven objects (CC0) for the kit: one light mesh and one texture set each.

Usage: python3 props.py DOWNLOADS [name ...]        needs `pip install bpy pillow`
DOWNLOADS holds one folder per Poly Haven model with its 2k glTF files. Missing ones are downloaded.
Writes assets/models/NAME.glb, assets/textures/ph_ID_*.webp (standard) and assets/textures_hd/ph_ID_*.webp.
"""
import json, math, os, sys, urllib.request
import bpy
from mathutils import Matrix, Vector
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.join(HERE, "../..")
SRC = sys.argv[1]
ONLY = set(sys.argv[2:])
D = "modular_airduct_rectangular_01_"
G = "modular_metal_gutter_"

# name: (model, parts or None for all, triangles, standard texture size, turn in degrees, anchor)
# A part is a node name, or (node name, place) to assemble several. Anchor "floor" stands on the ground,
# "wall" has its back at y = 0 facing -Y, "hang" keeps the height it was given.
PROPS = {
    "barrel": ("barrel_03", None, 900, 1024, 0, "floor"),
    "barrier": ("concrete_road_barrier", None, 900, 1024, 0, "floor"),
    "barrier_tall": ("concrete_road_barrier_02", None, 900, 1024, 0, "floor"),
    "ammo_case": ("old_military_crate", ["*_a"], 1200, 1024, 0, "floor"),
    "wood_case": ("wooden_military_crate", None, 1200, 1024, 0, "floor"),
    "aircon": ("exterior_aircon_unit", ["exterior_aircon_unit_rusted"], 1400, 1024, 0, "wall"),
    "utility_box": ("utility_box_02", None, 1000, 1024, 0, "wall"),
    "utility_box_small": ("utility_box_01", None, 900, 1024, 0, "wall"),
    "wall_light": ("security_light", None, 800, 512, 0, "wall"),
    "camera": ("security_camera_01", None, 800, 512, 0, "wall"),
    "covered_car": ("covered_car", None, 4500, 1024, 0, "floor"),
    "shutter_door": ("rollershutter_door", ["rollershutter_door"], 552, 1024, 0, "wall"),
    "shutter_window": ("rollershutter_window_01", ["rollershutter_window_01"], 552, 1024, 0, "wall"),
    "duct": ("modular_airduct_rectangular_01", [(D + "tripple_01", (0, -.9, 0)), (D + "tripple_01", (0, .9, 0)), (D + "connector_01", (0, 0, 0))], 1000, 1024, 0, "hang"),
    "duct_corner": ("modular_airduct_rectangular_01", [D + "corner_02"], 600, 1024, 0, "hang"),
    "downpipe": ("modular_metal_gutter", [(G + "funnel", (0, 0, 3.5)), (G + "section", (0, 0, 3.0)), (G + "section", (0, 0, 2.0)), (G + "section", (0, 0, 1.0)), (G + "coupler", (0, 0, 2.5)), (G + "coupler", (0, 0, 1.5)), (G + "outlet", (0, -.05, .3))], 900, 512, 0, "wall"),
    "compressor": ("old_military_compressor", None, 3600, 1024, 0, "floor"),
    "generator": ("portable_generator", None, 2000, 1024, 0, "floor"),
    "cart": ("industrial_storage_cart", None, 2200, 1024, 0, "floor"),
    "hand_truck": ("hand_truck", None, 3200, 512, 0, "floor"),
    "tool_chest": ("metal_tool_chest", None, 1300, 512, 0, "floor"),
    "rack": ("worn_metal_rack", None, 1300, 1024, 0, "floor"),
    "gas_tank": ("small_lpg_tank", None, 1100, 512, 0, "floor"),
    "extinguisher": ("korean_fire_extinguisher_01", None, 1000, 512, 0, "floor"),
    "tyre": ("old_tyre", None, 700, 512, 0, "floor"),
    "cement_bag": ("cement_bag", None, 400, 512, 0, "floor"),
    # Old Town
    "street_lamp": ("street_lamp_01", None, 2600, 1024, 0, "floor"),
    "street_lantern": ("street_lamp_02", None, 2200, 512, 0, "wall"),
    "wine_barrel": ("wine_barrel_01", None, 900, 1024, 0, "floor"),
    "fruit_crate": ("wooden_crate_01", ["wooden_crate_01"], 500, 512, 0, "floor"),
    "long_crate": ("wooden_crate_02", None, 700, 1024, 0, "floor"),
    "planter_long": ("planter_box_02", None, 700, 512, 0, "floor"),
    "planter_big": ("planter_box_03", None, 900, 1024, 0, "floor"),
    "clay_pot": ("planter_pot_clay", None, 400, 512, 0, "floor"),
    "horse_statue": ("horse_statue_01", None, 5000, 1024, 0, "floor"),
    "cafe_set": ("outdoor_table_chair_set_01", None, 3600, 1024, 0, "floor"),
    "bench": ("painted_wooden_bench", None, 630, 512, 0, "floor"),
    "basket": ("wicker_basket_01", None, 700, 512, 0, "floor"),
    "cannon": ("cannon_01", None, 4200, 1024, 0, "floor"),
    "coffee_cart": ("CoffeeCart_01", ["CoffeeCart_01_cart"], 3600, 1024, 0, "floor"),
    "house_table": ("wooden_table_02", None, 196, 512, 0, "floor"),
    "castle_door": ("large_castle_door", None, 2600, 1024, 0, "wall"),
    "bucket": ("wooden_bucket_01", None, 600, 512, 0, "floor"),
    # The snow lodge
    "stove": ("barrel_stove", None, 2200, 1024, 0, "floor"),
    "bookshelf": ("wooden_bookshelf_worn", None, 2200, 1024, 0, "wall"),
    "armchair": ("ArmChair_01", None, 1800, 1024, 0, "floor"),
    "stool": ("wooden_stool_02", None, 600, 512, 0, "floor"),
    "cabinet": ("painted_wooden_cabinet", None, 1400, 1024, 0, "wall"),
}


# The ones people stand next to also get 2K textures for the high-resolution mode.
SHARP = {"barrel_03", "concrete_road_barrier", "concrete_road_barrier_02", "covered_car", "wooden_military_crate", "rollershutter_door"}


def fetch(model):
    d = os.path.join(SRC, model)
    if os.path.exists(f"{d}/{model}.gltf"):
        return
    def get(u):
        return urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "asset-fetch/1.0"}), timeout=60).read()
    g = json.loads(get("https://api.polyhaven.com/files/" + model))["gltf"]["2k"]["gltf"]
    for path, url in [(f"{model}.gltf", g["url"])] + [(p, i["url"]) for p, i in g["include"].items()]:
        q = os.path.normpath(os.path.join(d, path))
        assert q.startswith(os.path.normpath(d) + os.sep)
        os.makedirs(os.path.dirname(q), exist_ok=True)
        open(q, "wb").write(get(url))


def bounds(obs):
    ps = [o.matrix_world @ v.co for o in obs for v in o.data.vertices]
    return Vector([min(p[i] for p in ps) for i in range(3)]), Vector([max(p[i] for p in ps) for i in range(3)])


def textures(model, mat, size):
    """Writes the texture set of one glTF material and returns the kit's name for it."""
    g = json.load(open(f"{SRC}/{model}/{model}.gltf"))
    m = next(m for m in g["materials"] if m["name"] == mat)
    if m.get("alphaMode") == "BLEND":
        return "glass_dark"
    pbr = m["pbrMetallicRoughness"]
    refs = {"albedo": pbr.get("baseColorTexture"), "normal": m.get("normalTexture"), "orm": pbr.get("metallicRoughnessTexture")}
    file = lambda r: f"{SRC}/{model}/" + g["images"][g["textures"][r["index"]]["source"]]["uri"]
    key = "ph_" + os.path.basename(file(refs["albedo"])).split("_diff")[0].lower()
    if key in done:
        return key
    done.add(key)
    fine = model in SHARP
    for k, r in refs.items():
        if r is None:
            im = Image.new("RGB", (size, size), {"albedo": (128, 128, 128), "normal": (128, 128, 255), "orm": (255, 160, 0)}[k])
        else:
            im = Image.open(file(r)).convert("RGB")
        # Standard textures for everyone, 2K ones for the high-resolution mode.
        im.resize((size, size), Image.LANCZOS).save(f"{PROJECT}/assets/textures/{key}_{k}.webp", quality=90, method=4)
        if fine:
            im.save(f"{PROJECT}/assets/textures_hd/{key}_{k}.webp", quality=90, method=4)
        for folder in ["textures"] + (["textures_hd"] if fine else []):
            like, new = f"{PROJECT}/assets/{folder}/metal_painted_{k}.webp.import", f"{PROJECT}/assets/{folder}/{key}_{k}.webp.import"
            if not os.path.exists(new):
                params = open(like).read().split("[params]")[1]
                open(new, "w").write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]' + params)
    return key


def make(name):
    model, parts, tris, size, turn, anchor = PROPS[name]
    fetch(model)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f"{SRC}/{model}/{model}.gltf")
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    if parts is None:
        use = meshes
        for o in use:
            o.data = o.data.copy()
    elif parts[0] == "*_a":
        use = [o for o in meshes if o.name.endswith("_a")]
    else:
        use = []
        for p in parts:
            node, place = p if isinstance(p, tuple) else (p, None)
            o = bpy.data.objects[node].copy()
            o.data = o.data.copy()
            bpy.context.scene.collection.objects.link(o)
            bpy.context.view_layer.update()
            if place:
                lo, hi = bounds([o])
                o.matrix_world = Matrix.Translation(Vector(place) - (lo + hi) / 2) @ o.matrix_world
            use.append(o)
    bpy.context.view_layer.update()
    for o in use:
        if o.data.shape_keys:
            o.shape_key_clear()
        o.data.transform(o.matrix_world)
        o.parent = None
        o.matrix_world = Matrix.Identity(4)
    for o in list(bpy.data.objects):
        if o not in use:
            bpy.data.objects.remove(o)
    # Clear glass over a lamp or dial would need its own pass; it becomes dark glass.
    for o in use:
        for s in o.material_slots:
            s.material = bpy.data.materials.new("t_" + textures(model, s.material.name.split(".0")[0], size)) if s.material else None
    bpy.ops.object.select_all(action="DESELECT")
    for o in use:
        o.select_set(True)
    bpy.context.view_layer.objects.active = use[0]
    if len(use) > 1:
        bpy.ops.object.join()
    ob = use[0]
    # One slot per kit material.
    names, order = [], []
    for s in ob.material_slots:
        n = s.material.name[2:].split(".")[0]
        if n not in names:
            names.append(n)
        order.append(names.index(n))
    index = [order[p.material_index] for p in ob.data.polygons]
    ob.data.materials.clear()
    for n in names:
        old = bpy.data.materials.get(n)
        ob.data.materials.append(old or bpy.data.materials.new(n))
    ob.data.polygons.foreach_set("material_index", index)
    lo, hi = bounds([ob])
    if hi.z - lo.z > 8 or hi.x - lo.x > 8:
        ob.data.transform(Matrix.Scale(.1, 4))
    ob.data.transform(Matrix.Rotation(math.radians(turn), 4, "Z"))
    lo, hi = bounds([ob])
    c = (lo + hi) / 2
    ob.data.transform(Matrix.Translation({"floor": (-c.x, -c.y, -lo.z), "wall": (-c.x, -hi.y, 0 if name in ("shutter_door", "shutter_window", "utility_box", "utility_box_small", "downpipe", "bookshelf", "cabinet") else -c.z), "hang": (-c.x, -c.y, -c.z)}[anchor]))
    ob.data.calc_loop_triangles()
    have = len(ob.data.loop_triangles)
    if have > tris:
        m = ob.modifiers.new("d", "DECIMATE")
        m.ratio = tris / have
        m.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier="d")
    for l in list(ob.data.uv_layers)[1:]:
        ob.data.uv_layers.remove(l)
    ob.name = "main"
    ob.data.name = "main"
    bpy.ops.export_scene.gltf(filepath=f"{PROJECT}/assets/models/{name}.glb", export_format="GLB", export_yup=True, export_animations=False, export_tangents=True, export_image_format="NONE")
    lo, hi = bounds([ob])
    print(f"PROP {name}: {have} -> {len(ob.data.polygons)} triangles, {[round(v, 2) for v in hi - lo]} m, {names}", flush=True)


done = set()
for n in PROPS:
    if not ONLY or n in ONLY:
        make(n)
