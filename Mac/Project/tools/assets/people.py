"""Prepares the human fighters from Microsoft Rocketbox avatars (MIT licence).

Usage: python3 people.py ROCKETBOX_DIR [models|arms|textures|motion]   (then run tools/run.tscn -- build_people and delete the .json files; needs the `bpy` and `pillow` packages)
Each soldier becomes one mesh with one material: body, head, helmet and equipment share an atlas. Face bones
fold into the head. Unit badges, flags and name tapes are painted out, and the B channel of *_orm marks cloth,
which the game dyes in team colours. Walking, running and standing are sampled from the motion capture.
"""
import base64, json, os, sys
import numpy as np
from PIL import Image

SRC = sys.argv[1]
WHAT = sys.argv[2:] or ["models", "arms", "textures", "motion"]
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
OUT = f"{ROOT}/assets/people"
HD = f"{ROOT}/assets/textures_hd"
STD = f"{ROOT}/assets/textures"
PEOPLE = {"soldier_a": ("Military_Male_01", "sm002"), "soldier_b": ("Military_Male_03", "sm004"), "soldier_c": ("Military_Male_04", "sm005"),
          "soldier_d": ("Military_Female_01", "sf003"), "soldier_e": ("Military_Female_02", "sf004")}
TILES = {"body": (0, 1), "head": (1, 1), "helmet": (0, 0), "equipment": (1, 0)}  # column, row from the bottom
CLIPS = {"idle": ("static/m_idle_neutral_01", 96), "walk": ("xy/m_walk_neutral", 32), "run": ("xy/m_run_neutral", 24)}
BONES = ["Pelvis", "Spine", "Spine1", "Spine2", "Neck", "Head", "L Thigh", "L Calf", "L Foot", "L Toe0", "R Thigh", "R Calf", "R Foot", "R Toe0"]
FACE = ("Eye", "Jaw", "Lip", "lip", "Tongue", "Mouth", "Masseter", "Caninus", "Cheek", "Eyebrow", "Nose")


def smooth(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def textures():
    for name, (folder, code) in PEOPLE.items():
        if os.environ.get("ONLY", name) != name:
            continue
        at = f"{SRC}/Assets/Avatars/Professions/{folder}/Textures/{code}_"
        size = 2048
        rgb, nor, orm = np.zeros((size * 2, size * 2, 3), np.float32), np.zeros((size * 2, size * 2, 3), np.float32), np.zeros((size * 2, size * 2, 3), np.float32)
        for tile, (cx, cy) in TILES.items():
            def get(kind):
                f = next(p for p in (f"{at}{tile}_{kind}_acu.tga", f"{at}{tile}_{kind}.tga") if os.path.exists(p))
                return np.asarray(Image.open(f).convert("RGB").resize((size, size), Image.LANCZOS), np.float32) / 255
            c, n, s = get("color"), get("normal"), get("specular")
            if tile == "body":
                # Flags, badges, rank and name tapes: covered with cloth from the same sleeve or vest.
                k = size / 1932
                sleeves = [(255, 940, 440, 1180, -170, 130), (1515, 940, 1710, 1180, 170, 130)] if code == "sm004" else []
                for x0, y0, x1, y1, dx, dy in sleeves + [(255, 1010, 410, 1235, -165, 60), (1525, 1005, 1700, 1235, 165, 65), (905, 685, 1000, 730, 0, 215), (1065, 1780, 1135, 1850, -160, 0), (900, 1100, 928, 1250, -60, 0)]:
                    a, b, e, d, u, v = [int(q * k) for q in (x0, y0, x1, y1, dx, dy)]
                    yy, xx = np.mgrid[b:d, a:e]
                    edge = np.minimum(np.minimum(xx - a, e - 1 - xx), np.minimum(yy - b, d - 1 - yy))
                    m = smooth(edge.astype(np.float32), 0, 14 * k)[..., None]
                    for t in (c, n, s):
                        t[b:d, a:e] = t[b:d, a:e] * (1 - m) + t[b + v:d + v, a + u:e + u].copy() * m
            warm = c[..., 0] - c[..., 2]
            cloth = 1 - smooth(warm, 0.055, 0.095) if tile != "head" else np.zeros((size, size), np.float32)
            if tile == "body":
                # Desert boots become dark leather. Bare arms are far warmer in hue, so they are left alone.
                boots = (1 - cloth) * (1 - smooth(warm, 0.24, 0.32))
                c = c * (1 - boots[..., None] * np.array([0.58, 0.62, 0.66], np.float32))
            gloss = s.mean(-1)
            rough = np.clip(0.92 - gloss * (0.75 if tile != "head" else 0.62), 0.32, 0.95)
            y, x = (1 - cy) * size, cx * size
            rgb[y:y + size, x:x + size] = c
            nor[y:y + size, x:x + size] = n
            orm[y:y + size, x:x + size] = np.stack([np.ones_like(rough), rough, cloth], -1)
        os.makedirs(HD, exist_ok=True)
        for kind, a, q in [("albedo", rgb, 90), ("normal", nor, 92), ("orm", orm, 88)]:
            im = Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))
            (im if kind != "orm" else im.resize((2048, 2048), Image.LANCZOS)).save(f"{HD}/{name}_{kind}.webp", quality=q)
            im.resize((2048, 2048) if kind != "orm" else (1024, 1024), Image.LANCZOS).save(f"{STD}/{name}_{kind}.webp", quality=q)
        print(name, "textures", flush=True)


def up(q):
    """A Blender world rotation (Z up) as wxyz, turned to Godot's axes (Y up), returned as xyzw."""
    from mathutils import Matrix
    c = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
    r = (c @ q.to_matrix()).to_quaternion()
    return [r.x, r.y, r.z, r.w]


def fbx(path):
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=path)
    return next(o for o in bpy.data.objects if o.type == "ARMATURE")


def models():
    import bpy
    os.makedirs(OUT, exist_ok=True)
    for name, (folder, code) in PEOPLE.items():
        if os.environ.get("ONLY", name) != name:
            continue
        arm = fbx(f"{SRC}/Assets/Avatars/Professions/{folder}/Export/{folder}.fbx")
        mesh = next(o for o in bpy.data.objects if o.type == "MESH")
        # The file animates its own rig object, which would undo the transforms applied below.
        world = mesh.matrix_world.copy()
        mesh.parent = None
        mesh.matrix_world = world
        world = arm.matrix_world.copy()
        for o in list(bpy.data.objects):
            o.animation_data_clear()
            if o not in (arm, mesh):
                bpy.data.objects.remove(o)
        arm.matrix_world = world
        for o in (arm, mesh):
            o.select_set(True)
        bpy.context.view_layer.objects.active = arm
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        mesh.parent = arm
        me = mesh.data
        print(name, "size", [round(q, 2) for q in mesh.dimensions])
        slot = [m.name.split("_", 1)[1].split(".")[0] for m in me.materials]
        # Fold the face bones into the head.
        head = mesh.vertex_groups.get("Bip01 Head")
        faces = {g.index for g in mesh.vertex_groups if any(f in g.name for f in FACE)}
        for v in me.vertices:
            w = sum(g.weight for g in v.groups if g.group in faces)
            if w > 0:
                was = sum(g.weight for g in v.groups if g.group == head.index)
                head.add([v.index], min(was + w, 1.0), "REPLACE")
        for g in [g for g in mesh.vertex_groups if g.index in faces]:
            mesh.vertex_groups.remove(g)
        uv = me.uv_layers[0].data
        for p in me.polygons:
            t = TILES.get(slot[p.material_index])
            if t:
                for i in p.loop_indices:
                    u = uv[i].uv
                    uv[i].uv = ((u[0] + t[0]) * 0.5, (u[1] + t[1]) * 0.5)
        import bmesh
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if slot[f.material_index] not in TILES], context="FACES")
        for f in bm.faces:
            f.material_index = 0
        bm.to_mesh(me)
        # Second UV set: how far along the upper arm a point lies, and how far up the helmet's team band.
        b2 = me.uv_layers.new(name="Bands").data
        gi = {g.index: g.name for g in mesh.vertex_groups}
        along = {}
        for s in "LR":
            a, b = (arm.matrix_world @ arm.data.bones[f"Bip01 {s} {q}"].head_local for q in ("UpperArm", "Forearm"))
            along[s] = (a, (b - a) / (b - a).length_squared)
        hz = [v.co.z for v in me.vertices if any("Head" in gi[g.group] and g.weight > 0.9 for g in v.groups)]
        top = max(hz)
        val = []
        for v in me.vertices:
            t = -1.0
            for s in "LR":
                if sum(g.weight for g in v.groups if any(k in gi[g.group] for k in (f" {s} UpperArm", f" {s} Forearm", f" {s} Hand", f" {s} Finger"))) > 0.5:
                    t = (v.co - along[s][0]).dot(along[s][1])
            on_head = any("Head" in gi[g.group] and g.weight > 0.5 for g in v.groups)
            val.append((t, (v.co.z - (top - 0.135)) / 0.035 if on_head else -1.0))
        for l in me.loops:
            b2[l.index].uv = (val[l.vertex_index][0], 1.0 - val[l.vertex_index][1])  # glTF flips V
        me.materials.clear()
        me.materials.append(bpy.data.materials.new("soldier"))
        bpy.ops.object.mode_set(mode="EDIT")
        for b in list(arm.data.edit_bones):
            if any(f in b.name for f in FACE):
                arm.data.edit_bones.remove(b)
        bpy.ops.object.mode_set(mode="OBJECT")
        for b in arm.data.bones:
            b.name = b.name.replace("Bip01 ", "")
        arm.name = "Rig"
        mesh.name = "Body"
        for a in list(bpy.data.actions):
            bpy.data.actions.remove(a)
        bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", export_format="GLB", export_animations=False, export_materials="PLACEHOLDER", export_tangents=True, export_skins=True, export_def_bones=False)
        rest = {b.name: up((arm.matrix_world @ b.matrix_local).to_quaternion()) for b in arm.data.bones}
        json.dump(rest, open(f"{OUT}/{name}.rest.json", "w"))
        print(name, len(me.polygons), "faces", len(arm.data.bones), "bones", flush=True)


def arms():
    """The player's own view: only the arms of the first soldier, on the same skeleton and textures."""
    import bpy, bmesh
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f"{OUT}/soldier_a.glb")
    mesh = next(o for o in bpy.data.objects if o.type == "MESH" and o.vertex_groups)
    keep = {g.index for g in mesh.vertex_groups if any(k in g.name for k in ("UpperArm", "Forearm", "Hand", "Finger"))}
    good = {v.index for v in mesh.data.vertices if sum(g.weight for g in v.groups if g.group in keep) > 0.5}
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    # The left half of the atlas's top row is the body, which leaves out pouches and radios.
    uv = bm.loops.layers.uv.active
    bad = [f for f in bm.faces if not all(v.index in good for v in f.verts) or any(l[uv].uv.x > 0.5 or l[uv].uv.y < 0.5 for l in f.loops)]
    bmesh.ops.delete(bm, geom=bad, context="FACES")
    bm.to_mesh(mesh.data)
    # Nothing may stay tied to the missing body.
    for v in mesh.data.vertices:
        arm = [(g.group, g.weight) for g in v.groups if g.group in keep]
        for k, w in arm:
            mesh.vertex_groups[k].add([v.index], w / max(sum(q for _, q in arm), 1e-6), "REPLACE")
    for g in [g for g in mesh.vertex_groups if g.index not in keep]:
        mesh.vertex_groups.remove(g)
    for o in list(bpy.data.objects):
        if o.type == "MESH" and o != mesh:
            bpy.data.objects.remove(o)
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/arms.glb", export_format="GLB", export_animations=False, export_materials="PLACEHOLDER", export_tangents=True, export_skins=True, export_def_bones=False)
    print("arms", len(mesh.data.polygons), "faces")


def motion():
    import bpy
    out = {"bones": BONES, "clips": {}}
    for clip, (path, count) in CLIPS.items():
        arm = fbx(f"{SRC}/Assets/Animations/all_animations_max_motextr_{path}.max.fbx")
        sc = bpy.context.scene
        act = next(a for a in bpy.data.actions if a.name.startswith("Bip01|"))
        f0, f1 = act.frame_range
        helper = bpy.data.objects.get("MotionExtractionHelper")
        rows = []
        feet = []
        for i in range(count + 1):
            f = f0 + (f1 - f0) * i / count
            sc.frame_set(int(f), subframe=f - int(f))
            pb = arm.pose.bones
            W = arm.matrix_world
            hip = (W @ pb["Bip01 Pelvis"].matrix).translation
            rows.append([[hip.x, hip.z, -hip.y], [up((W @ pb["Bip01 " + b].matrix).to_quaternion()) for b in BONES]])
            feet.append([list((W @ pb[f"Bip01 {s} Foot"].matrix).translation - hip) for s in "LR"])
            if i in (0, count):
                print(clip, i, "hip", [round(q, 3) for q in hip], "helper", [round(q, 3) for q in helper.matrix_world.translation] if helper else None)
        ft = np.array(feet)
        print(clip, "frames", f1 - f0, "L foot y", ft[:, 0, 1].round(2).tolist()[::4], "x", ft[:, 0, 0].round(2).tolist()[::8])
        out["clips"][clip] = {"seconds": (f1 - f0) / 30.0, "rows": rows, "feet": feet}
    json.dump(out, open(f"{OUT}/motion_raw.json", "w"))


for w in WHAT:
    globals()[w]()
