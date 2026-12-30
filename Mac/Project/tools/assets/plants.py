"""Prepares scanned Poly Haven plants, stones and ground (CC0) for the Stillwater map.

Usage: python3 plants.py DOWNLOADS        needs `pip install bpy pillow numpy`
DOWNLOADS/MODEL holds the 1k glTF files of each model plus its alpha picture, and DOWNLOADS/../tex holds
ground textures. A film-quality scanned tree has hundreds of thousands of triangles, so the trees are grown here
instead, light enough for a phone, and carry the scanned leaf fronds and bark.
Writes assets/models/NAME.glb and assets/textures/*.webp.
"""
import glob, math, os, random, sys
import bpy, bmesh
import numpy as np
from mathutils import Matrix, Vector
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.join(HERE, "../..")
SRC = sys.argv[1]
ONLY = set(sys.argv[2:])


def picture(p, mode="RGB"):
    im = Image.open(p)
    if im.mode.startswith("I"):
        im = Image.fromarray((np.asarray(im).astype(np.float32) / 257).astype(np.uint8))
    elif mode == "L" and im.mode in ("RGBA", "LA"):
        im = im.convert("RGB")
    return im.convert(mode)


def save(name, kind, im):
    p = f"{PROJECT}/assets/textures/{name}_{kind}.webp"
    im.save(p, quality=90, method=4)
    like = f"{PROJECT}/assets/textures/{'needles' if im.mode == 'RGBA' else 'metal_painted'}_{kind}.webp.import"
    if not os.path.exists(p + ".import"):
        open(p + ".import", "w").write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]' + open(like).read().split("[params]")[1])


def grade(im, sat=1.0, gain=(1, 1, 1)):
    a = np.asarray(im).astype(np.float32)
    l = a[..., :3] @ np.array([.3, .6, .1], np.float32)
    a[..., :3] = np.clip((l[..., None] + (a[..., :3] - l[..., None]) * sat) * np.array(gain, np.float32), 0, 255)
    return Image.fromarray(a.astype(np.uint8), im.mode)


def filled(rgb, alpha):
    """Leaf colour bled outwards, so small copies of the picture get no dark rims."""
    a = np.asarray(alpha).astype(np.float32)[..., None] / 255
    c = np.asarray(rgb).astype(np.float32) * a
    out, w = c.copy(), a.copy()
    for s in (2, 4, 8, 16, 32, 64, 128, 256):
        n = rgb.size[0] // s
        small = np.asarray(Image.fromarray(np.uint8(np.clip(c, 0, 255))).resize((n, n), Image.BOX).resize(rgb.size, Image.BILINEAR)).astype(np.float32)
        sw = np.asarray(alpha.resize((n, n), Image.BOX).resize(rgb.size, Image.BILINEAR)).astype(np.float32)[..., None] / 255
        out += np.where(w < 0.05, small, 0) * (sw > 0.01)
        w += np.where(w < 0.05, sw, 0)
    im = Image.fromarray(np.uint8(np.clip(out / np.maximum(w, 1e-3), 0, 255)))
    im.putalpha(alpha)
    return im


def leaves(name, model, alpha, stem, box=None, size=1024, sat=1.0, gain=(1, 1, 1)):
    t = lambda k: glob.glob(f"{SRC}/{model}/textures/{stem}{k}*")[0]
    rgba = filled(picture(t("diff")), picture(f"{SRC}/{model}/{alpha}.png", "L"))
    ims = {"albedo": grade(rgba, sat, gain), "normal": picture(t("nor_gl")), "orm": picture(t("arm"))}
    for k, im in ims.items():
        w = im.size[0]
        if box:
            im = im.crop([int(b * w) for b in box])
        save(name, k, im.resize((size, size if not box else round(size * (box[3] - box[1]) / (box[2] - box[0]))), Image.LANCZOS))


def begin(model):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f"{SRC}/{model}/{model}.gltf")
    obs = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in obs:
        o.data = o.data.copy()
        o.data.transform(o.matrix_world)
        o.parent = None
        o.matrix_world = Matrix.Identity(4)
    return obs


def split(ob):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.separate(type="MATERIAL")
    bpy.ops.object.mode_set(mode="OBJECT")
    return list(bpy.context.selected_objects)


def islands(bm):
    seen, out = set(), []
    for f in bm.faces:
        if f.index in seen:
            continue
        stack, one = [f], []
        seen.add(f.index)
        while stack:
            g = stack.pop()
            one.append(g)
            for v in g.verts:
                for h in v.link_faces:
                    if h.index not in seen:
                        seen.add(h.index)
                        stack.append(h)
        out.append(one)
    return out


def weld(ob, most=0):
    """Joins the split vertices of an imported mesh. With `most`, keeps only that many of the largest pieces."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bm.faces.ensure_lookup_table()
    if most:
        def span(p):
            xs = [v.co for f in p for v in f.verts]
            return sum((max(c[i] for c in xs) - min(c[i] for c in xs)) ** 2 for i in range(3))
        ps = sorted(islands(bm), key=span, reverse=True)
        bmesh.ops.delete(bm, geom=[f for p in ps[most:] for f in p], context="FACES")
    bm.to_mesh(ob.data)
    bm.free()


def simplify(ob, tris):
    ob.data.calc_loop_triangles()
    have = len(ob.data.loop_triangles)
    if have > tris:
        bpy.context.view_layer.objects.active = ob
        m = ob.modifiers.new("d", "DECIMATE")
        m.ratio = tris / have
        m.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier="d")


def join(parts, name):
    """parts: [(object, kit material)]"""
    for o, m in parts:
        o.data.materials.clear()
        o.data.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
        o.data.polygons.foreach_set("material_index", [0] * len(o.data.polygons))
        while len(o.data.uv_layers) > 1:
            o.data.uv_layers.remove(o.data.uv_layers[-1])
        o.data.uv_layers[0].name = "UVMap"
    bpy.ops.object.select_all(action="DESELECT")
    for o, _ in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0][0]
    if len(parts) > 1:
        bpy.ops.object.join()
    ob = parts[0][0]
    for o in list(bpy.data.objects):
        if o != ob:
            bpy.data.objects.remove(o)
    return ob


def finish(ob, name, height=None, floor=True):
    ps = [v.co for v in ob.data.vertices]
    lo = Vector([min(p[i] for p in ps) for i in range(3)])
    hi = Vector([max(p[i] for p in ps) for i in range(3)])
    s = height / (hi.z - lo.z) if height else 1.0
    c = Vector((0, 0, 0)) if floor == "as is" else Vector((0, 0, lo.z)) if floor == "keep" else Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    ob.data.transform(Matrix.Scale(s, 4) @ Matrix.Translation(-c))
    ob.name = ob.data.name = "main"
    bpy.ops.export_scene.gltf(filepath=f"{PROJECT}/assets/models/{name}.glb", export_format="GLB", export_yup=True, export_animations=False, export_tangents=True, export_image_format="NONE")
    ob.data.calc_loop_triangles()
    print(f"PLANT {name}: {len(ob.data.loop_triangles)} triangles, {[round(v * s, 2) for v in hi - lo]} m", flush=True)


# Fronds in the leaf picture: (stem u, v), (tip u, v), half width as a share of the length.
FRONDS = [((.165, .775), (.975, .755), .29), ((.985, .21), (.25, .19), .27), ((.0, .505), (.42, .47), .43)]


def grow(name, seed, height, spread, boughs, fronds, sides):
    """A broadleaf tree: a tapering, bending trunk, two generations of branches, and scanned fronds at the ends."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    r = random.Random(seed)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    normals = {}
    crown = Vector((0, 0, height * .62))

    def tube(path, radii, n):
        rings = []
        long = 0
        for i, p in enumerate(path):
            ahead = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            x = ahead.orthogonal().normalized() if i == 0 else (x - ahead * x.dot(ahead)).normalized()
            y = ahead.cross(x)
            if i:
                long += (p - path[i - 1]).length
            rings.append(([bm.verts.new(p + (x * math.cos(q) + y * math.sin(q)) * radii[i]) for q in (k * math.tau / n for k in range(n))], long))
        for (a, la), (b, lb) in zip(rings, rings[1:]):
            for k in range(n):
                f = bm.faces.new([a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]])
                f.smooth = True
                w = max(1, round(radii[0] * 6.3))
                for l, t in zip(f.loops, [(k / n * w, la), ((k + 1) / n * w, la), ((k + 1) / n * w, lb), (k / n * w, lb)]):
                    l[uv].uv = t

    def bend(start, way, length, steps, wander, lift):
        path, p, d = [start], start.copy(), way.normalized()
        for _ in range(steps):
            d = (d + Vector((r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-1, 1))) * wander + Vector((0, 0, lift))).normalized()
            p = p + d * (length / steps)
            path.append(p.copy())
        return path, d

    def frond(at, way, size):
        (u0, v0), (u1, v1), half = FRONDS[r.randrange(3)]
        way = (way + Vector((r.uniform(-.5, .5), r.uniform(-.5, .5), r.uniform(-.45, .25)))).normalized()
        side = way.cross(Vector((r.uniform(-.4, .4), r.uniform(-.4, .4), 1))).normalized()
        droop = Vector((0, 0, -size * .16))
        du, dv = u1 - u0, v1 - v0
        # Two quads along the frond, so it arches.
        rows = []
        for k, sag in ((0, 0), (.5, .15), (1, 1)):
            mid = at + way * size * k + droop * sag
            rows.append([(bm.verts.new(mid + side * s * size * half), (min(max(u0 + du * k - dv * s * half, 0), 1), min(max(v0 + dv * k + du * s * half, 0), 1))) for s in (-1, 1)])
        for a, b in zip(rows, rows[1:]):
            f = bm.faces.new([a[0][0], a[1][0], b[1][0], b[0][0]])
            f.material_index = 1
            for l, (v, t) in zip(f.loops, [a[0], a[1], b[1], b[0]]):
                l[uv].uv = t

    trunk, up = bend(Vector((0, 0, -.25)), Vector((r.uniform(-.1, .1), r.uniform(-.1, .1), 1)), height * .55, 5, .10, .04)
    tr = height * .020
    tube(trunk, [tr * 1.5, tr * 1.05, tr * .95, tr * .85, tr * .75, tr * .62], sides)
    tips = []
    for i in range(boughs):
        k = 2 + (i * 3 // boughs) if i < boughs - 1 else 5
        a = i * 2.4 + r.uniform(-.4, .4)
        out = Vector((math.cos(a), math.sin(a), r.uniform(.45, 1.0) if k < 5 else 2.0))
        path, d = bend(trunk[k], out, spread * r.uniform(.75, 1.1), 4, .20, .07)
        tube(path, [tr * .55, tr * .42, tr * .32, tr * .22, tr * .12], max(sides - 2, 3))
        for j in range(4):
            q = path[2 + j % 3]
            a2 = r.random() * math.tau
            sub, d2 = bend(q, d + Vector((math.cos(a2), math.sin(a2), r.uniform(-.1, .8))) * .9, spread * r.uniform(.32, .55), 2, .25, .03)
            tube(sub, [tr * .2, tr * .13, tr * .06], 3)
            tips += [(sub[1], d2), (sub[2], d2)]
        tips.append((path[4], d))
    for i in range(fronds):
        at, d = tips[i % len(tips)]
        frond(at + Vector((r.uniform(-.25, .25), r.uniform(-.25, .25), r.uniform(-.2, .2))), d + Vector((r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-.5, .8))), r.uniform(.95, 1.55) * height / 9)
    me = bpy.data.meshes.new("main")
    bm.normal_update()
    bm.to_mesh(me)
    ob = bpy.data.objects.new("main", me)
    bpy.context.scene.collection.objects.link(ob)
    for m in ("bark", "leaf"):
        me.materials.append(bpy.data.materials.new(m))
    # Leaf normals point away from the middle of the crown, so it shades as one soft volume.
    ns = []
    for p in me.polygons:
        for i in p.loop_indices:
            v = me.vertices[me.loops[i].vertex_index]
            ns.append(((v.co - crown).normalized() * .8 + Vector((0, 0, .35))).normalized() if p.material_index else v.normal)
    me.normals_split_custom_set(ns)
    finish(ob, name, None, "as is")


def cards(name, material, spots, rects, low=0.0):
    """Upright crossed cards. rects: picture areas (u0, v0, u1, v1) with v up, and the width and height in metres."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    for x, y, turn, lean, s, i in spots:
        u0, v0, u1, v1, w, h = rects[i]
        c, q = math.cos(turn), math.sin(turn)
        ps = [(-w / 2, low), (w / 2, low), (w / 2, h), (-w / 2, h)]
        vs = [bm.verts.new((x + c * a * s - q * lean * b, y + q * a * s + c * lean * b, b * s)) for a, b in ps]
        f = bm.faces.new(vs)
        for l, t in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
            l[uv].uv = t
    me = bpy.data.meshes.new("main")
    bm.to_mesh(me)
    ob = bpy.data.objects.new("main", me)
    bpy.context.scene.collection.objects.link(ob)
    me.materials.append(bpy.data.materials.new(material))
    me.normals_split_custom_set([Vector((0, 0, 1))] * len(me.loops))
    finish(ob, name, None, "keep")


def want(n):
    return not ONLY or n in ONLY


if want("textures"):
    leaves("leaf", "jacaranda_tree", "leaves_alpha", "jacaranda_tree_leaves_", sat=.85, gain=(.95, 1.02, .9))
    leaves("fern", "fern_02", "Alpha", "fern_02_", size=512, sat=.8)
    leaves("tuft", "grass_medium_01", "Alpha", "grass_medium_01_", box=(0, .73, 1, 1), sat=.85, gain=(1.35, 1.45, 1.1))
    for new, old, sat, gain in [("grass", "forrest_ground_01", .72, (.80, .88, .76)), ("trail", "grass_path_2", .8, (.85, .83, .78)), ("shore", "ganges_river_pebbles", .85, (.8, .8, .8)), ("planks", "weathered_planks", .7, (.85, .85, .85))]:
        for k, f in [("albedo", "diff"), ("normal", "nor"), ("orm", "arm")]:
            im = picture(f"{SRC}/../tex/{old}_{f}.jpg").resize((1024, 1024), Image.LANCZOS)
            save(new, k, grade(im, sat, gain) if k == "albedo" else im)
    for k, f in [("albedo", "diff"), ("normal", "nor_gl"), ("orm", "rough")]:
        im = picture(glob.glob(f"{SRC}/rock_moss_set_01/textures/*{f}*")[0]).resize((1024, 1024), Image.LANCZOS)
        if k == "orm":
            g = im.convert("L")
            im = Image.merge("RGB", (Image.new("L", g.size, 255), g, Image.new("L", g.size, 0)))
        save("ph_moss_rock", k, grade(im, .45, (.85, .88, .92)) if k == "albedo" else im)
if want("trees"):
    grow("tree_0", 3, 10.5, 3.6, 9, 520, 8)
    grow("tree_1", 8, 7.5, 2.7, 7, 330, 6)
    grow("tree_far", 5, 9.5, 3.4, 5, 150, 4)
if want("small"):
    r = random.Random(4)
    obs = begin("fern_02")
    ob = max(obs, key=lambda o: len(o.data.polygons))
    simplify(ob, 420)
    finish(join([(ob, "fern")], "fern"), "fern", .62)
    for i, n in enumerate(["01", "03", "05"]):
        ob = next(o for o in begin("rock_moss_set_01") if o.name.endswith("rock" + n))
        simplify(ob, 500)
        finish(join([(ob, "ph_moss_rock")], "x"), f"moss_rock_{i}")
    # Tufts in the picture strip: (u0, v0, u1, v1, width, height).
    T = [(.20, .45, .48, .93, .62, .26), (.60, .52, .80, .93, .46, .24), (.04, .03, .185, .50, .34, .28), (.24, .03, .49, .42, .58, .24), (.58, .03, .76, .41, .42, .24)]
    spots = [(r.uniform(-.42, .42), r.uniform(-.42, .42), r.random() * math.pi, r.uniform(-.3, .3), r.uniform(.8, 1.35), r.randrange(5)) for _ in range(9)]
    cards("grass_patch", "tuft", spots, T)


def boxes(name, material, list_):
    """Sawn timber and poles: each box is (middle, size), textured along its own length."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    r = random.Random(2)
    for mid, size in list_:
        long = max(range(3), key=lambda i: size[i])
        off = r.random() * 3
        made = bmesh.ops.create_cube(bm, size=1)["verts"]
        for v in made:
            v.co = Vector(mid) + Vector([v.co[i] * size[i] for i in range(3)])
        bm.normal_update()
        for f in {f for v in made for f in v.link_faces}:
            axis = max(range(3), key=lambda i: abs(f.normal[i]))
            rest = [i for i in range(3) if i != axis]
            a, b = (rest if rest[0] == long else rest[::-1])
            for l in f.loops:
                l[uv].uv = (l.vert.co[b] + off, l.vert.co[a] + off * .7)
    me = bpy.data.meshes.new("main")
    bm.to_mesh(me)
    ob = bpy.data.objects.new("main", me)
    bpy.context.scene.collection.objects.link(ob)
    me.materials.append(bpy.data.materials.new(material))
    m = ob.modifiers.new("b", "BEVEL")
    m.width = .008
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier="b")
    finish(ob, name, None, "as is")


if want("wood"):
    r = random.Random(9)
    deck = [((-1.9 + i * .2, r.uniform(-.03, .03), r.uniform(-.006, .006) - .03), (.185, 2.4, .05)) for i in range(20)]
    beams = [((0, y, -.13), (4.0, .12, .15)) for y in (-.9, .9)]
    posts = [((x, y, z), (.2, .2, h)) for x in (-1.7,) for y in (-1.12, 1.12) for z, h in ((-.9, 2.7),)]
    boxes("dock", "planks", deck + beams + posts)
    boxes("bridge", "planks", deck + beams + [((0, y, z), (4.0, .08, .10)) for y in (-1.15, 1.15) for z in (.55, .95)] + [((x, y, .4), (.11, .11, 1.2)) for x in (-1.9, 0, 1.9) for y in (-1.15, 1.15)])


def portrait(model):
    """A picture of one of the trees above, softly lit from the sky, for the far side of the valley."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f"{PROJECT}/assets/models/{model}.glb")
    obs = [o for o in bpy.data.objects if o.type == "MESH"]
    for ob in obs:
        for m in ob.data.materials:
            m.use_nodes = True
            t, l = m.node_tree.nodes, m.node_tree.links
            t.clear()
            im = t.new("ShaderNodeTexImage")
            im.image = bpy.data.images.load(f"{PROJECT}/assets/textures/{m.name.split('.')[0]}_albedo.webp")
            d, tr, mix, cut, out = [t.new("ShaderNode" + n) for n in ("BsdfDiffuse", "BsdfTransparent", "MixShader", "Math", "OutputMaterial")]
            cut.operation = "GREATER_THAN"
            cut.inputs[1].default_value = .38
            l.new(im.outputs["Color"], d.inputs["Color"])
            if m.name.startswith("leaf"):
                l.new(im.outputs["Alpha"], cut.inputs[0])
            else:
                cut.inputs[0].default_value = 1
            l.new(cut.outputs[0], mix.inputs[0])
            l.new(tr.outputs[0], mix.inputs[1])
            l.new(d.outputs[0], mix.inputs[2])
            l.new(mix.outputs[0], out.inputs["Surface"])
    pts = [o.matrix_world @ v.co for o in obs for v in o.data.vertices]
    wide = max(max(abs(p.x) for p in pts) * 2, max(p.z for p in pts)) * 1.03
    sc = bpy.context.scene
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = wide
    cam.location = (0, -40, wide / 2)
    cam.rotation_euler = (math.pi / 2, 0, 0)
    sc.collection.objects.link(cam)
    sc.camera = cam
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
    sun.data.energy = 1.6
    sun.rotation_euler = (.5, .3, 0)
    sc.collection.objects.link(sun)
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (.8, .85, 1, 1)
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = .75
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 48
    sc.cycles.transparent_max_bounces = 24
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x = sc.render.resolution_y = 512
    sc.render.filepath = f"/tmp/portrait_{model}.png"
    bpy.ops.render.render(write_still=True)
    im = Image.open(sc.render.filepath).convert("RGBA")
    return filled(im.convert("RGB"), im.getchannel("A")), wide


if want("far"):
    strip = Image.new("RGBA", (1024, 512))
    sizes = []
    for i, n in enumerate(["tree_0", "tree_1"]):
        im, wide = portrait(n)
        strip.paste(im, (i * 512, 0))
        sizes.append(wide)
    save("tree_card", "albedo", strip)
    save("tree_card", "normal", Image.new("RGB", (64, 32), (128, 128, 255)))
    save("tree_card", "orm", Image.new("RGB", (64, 32), (255, 235, 0)))
    for i, wide in enumerate(sizes):
        cards(f"tree_card_{i}", "tree_card", [(0, 0, a, 0, 1, 0) for a in (0, math.pi / 2)], [(i * .5, 0, i * .5 + .5, 1, wide, wide)])
