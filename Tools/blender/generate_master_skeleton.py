"""Gera o Esqueleto Humanoid Mestre do VAT (FBX, manifesto e renders).

blender --background --factory-startup --python-exit-code 1 \
  --python Tools/blender/generate_master_skeleton.py -- [--renders PASTA]
"""
import argparse
import json
import sys
import unicodedata
from math import cos, pi, sin
from pathlib import Path

import bpy
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import vat_skeleton_spec as spec

REPO = Path(__file__).resolve().parents[2]
RIGGING = REPO/"Assets/_Project/Art/Rigging"
MANIFEST = REPO/"Assets/_Project/Data/Seed/master_skeleton.json"
MATERIALS = {
    "clay": (.50, .46, .42, 1), "joint": (.10, .16, .24, 1), "face": (.07, .07, .08, 1),
    "floor": (.16, .17, .19, 1), "bone": (.85, .72, .35, 1), "x": (.9, .08, .06, 1),
    "y": (.08, .75, .12, 1), "z": (.06, .25, 1, 1), "socket": (1, .75, .05, 1), "text": (.92, .93, .95, 1),
}


def bl(v):
    """Ponto do espaço Unity (x direita, y cima, z frente) para o Blender (Z cima, frente -Y)."""
    return Vector((-v[0], -v[2], v[1]))


def bl_quat(q):
    return Quaternion((q[3], q[0], q[2], -q[1]))


def material(name):
    mat = bpy.data.materials.get("VAT_"+name)
    if mat:
        return mat
    mat = bpy.data.materials.new("VAT_"+name)
    mat.use_nodes = True
    mat.diffuse_color = MATERIALS[name]
    nodes = mat.node_tree.nodes
    shader = nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = MATERIALS[name]
    shader.inputs["Roughness"].default_value = .62
    if name in ("x", "y", "z", "socket", "text"):
        shader.inputs["Emission"].default_value = MATERIALS[name]
        shader.inputs["Base Color"].default_value = (0, 0, 0, 1)
    return mat


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def build_rig(preset, name="VAT_HumanoidMasterRig"):
    height = spec.PRESETS[preset][0]
    heads, tails = spec.joints(preset)
    data = bpy.data.armatures.new(name)
    rig = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")

    def bone(bone_name, head, tail, parent, roll_to, deform=True):
        edit = data.edit_bones.new(bone_name)
        edit.head, edit.tail, edit.use_deform = head, tail, deform
        edit.align_roll(roll_to)
        if parent:
            edit.parent = data.edit_bones[parent]

    for bone_name, parent in spec.BONES:
        head = bl(heads[bone_name])
        child = spec.primary_child(bone_name)
        if bone_name == "Root":
            tail = head+Vector((0, 0, .08*height))
        else:
            tail = bl(tails.get(bone_name) or heads[child])
        direction = (tail-head).normalized()
        roll_to = Vector((0, -1, 0)) if abs(direction.y) < .6 else Vector((0, 0, 1))
        bone(bone_name, head, tail, parent, roll_to)
    for socket in spec.SOCKETS:
        socket_name, parent, _, up, forward = socket
        head = bl(spec.socket_position(preset, socket))
        bone(socket_name, head, head+bl(up)*.04*height, parent, bl(forward), False)
    bpy.ops.object.mode_set(mode="OBJECT")
    for pose_bone in rig.pose.bones:
        pose_bone.rotation_mode = "QUATERNION"
    return rig


def add_mesh(name, vertices, faces, color, rig=None, bone=None):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    for face in data.polygons:
        face.use_smooth = True
    data.materials.append(material(color))
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    if rig:
        obj.vertex_groups.new(name=bone).add(range(len(vertices)), 1, "REPLACE")
        obj.parent = rig
        obj.modifiers.new("Skin", "ARMATURE").object = rig
    return obj


def loft(rows, color, rig=None, bone=None, segments=28, name="seg"):
    """rows: (centro, eixo_a, eixo_b, raio_a, raio_b); fecha as pontas."""
    vertices, faces = [], []
    for center, a, b, ra, rb in rows:
        for i in range(segments):
            angle = 2*pi*i/segments
            vertices.append(center + a*(ra*cos(angle)) + b*(rb*sin(angle)))
    for row in range(len(rows)-1):
        for i in range(segments):
            j = (i+1) % segments
            faces.append((row*segments+i, row*segments+j, (row+1)*segments+j, (row+1)*segments+i))
    faces.append(tuple(reversed(range(segments))))
    faces.append(tuple(range((len(rows)-1)*segments, len(rows)*segments)))
    return add_mesh(name, vertices, faces, color, rig, bone)


def limb(start, end, radii, color, rig, bone, t0=0, t1=1, segments=24):
    """Segmento entre duas articulações com perfil muscular [(t, raio_a, raio_b)]."""
    axis = (end-start).normalized()
    reference = Vector((1, 0, 0)) if abs(axis.x) < .7 else Vector((0, 0, 1))
    a = (reference-axis*reference.dot(axis)).normalized()
    b = axis.cross(a)
    rows = [(start.lerp(end, t0+(t1-t0)*t), a, b, ra, rb) for t, ra, rb in radii]
    return loft(rows, color, rig, bone, segments, bone)


def ball(center, radii, color, rig=None, bone=None, segments=20):
    rows = []
    for i in range(11):
        angle = -pi/2 + .08 + (pi-.16)*i/10
        c, s = cos(angle), sin(angle)
        rows.append((center+Vector((0, 0, radii[2]*s)), Vector((1, 0, 0)), Vector((0, 1, 0)),
                     radii[0]*c, radii[1]*c))
    return loft(rows, color, rig, bone, segments, bone or "ball")


def mannequin(rig, preset):
    height, shoulder, hip, girth = spec.PRESETS[preset]
    heads, tails = spec.joints(preset)
    P = {name: bl(v) for name, v in heads.items()}
    T = {name: bl(v) for name, v in tails.items()}
    before = set(bpy.context.scene.objects)
    X, Y = Vector((1, 0, 0)), Vector((0, 1, 0))
    g = height*girth
    mass = 1+(girth-1)*.8

    def trunk(bone, rows):
        loft([(Vector((0, cy*height, z*height)), X, Y, w*height, d*height*mass) for z, w, d, cy in rows],
             "clay", rig, bone, 40, bone)

    chest = shoulder*.90*mass**.5
    waist = .074*mass
    pelvis = (hip+.043)*mass**.5
    trunk("Hips", [(.492, pelvis*.55, .038, .000), (.515, pelvis*.95, .056, .002),
                   (.548, pelvis, .059, .002), (.588, waist*1.08, .049, -.002)])
    trunk("Spine", [(.592, waist*1.02, .046, -.003), (.625, waist*.98, .046, -.004),
                    (.655, waist*1.04, .050, -.004)])
    trunk("Chest", [(.659, waist*1.07, .052, -.003), (.690, chest*.90, .061, -.002),
                    (.724, chest*.97, .066, -.002)])
    trunk("UpperChest", [(.728, chest*.98, .066, -.002), (.765, chest*1.04, .066, .000),
                         (.800, chest*1.05, .055, .003), (.822, chest*.78, .040, .004),
                         (.838, .040*girth, .031, .002)])
    loft([(Vector((0, .002*height, z*height)), X, Y, r*g, r*g) for z, r in
          ((.828, .031), (.850, .027), (.885, .028))], "clay", rig, "Neck", 24, "Neck")
    loft([(Vector((0, cy*height, z*height)), X, Y, w*height, d*height) for z, w, d, cy in
          ((.868, .016, .017, -.028), (.878, .030, .032, -.022), (.897, .038, .046, -.012),
           (.920, .043, .053, -.006), (.945, .045, .056, -.003), (.970, .042, .053, .000),
           (.990, .030, .039, .002), (1.000, .008, .010, .002))], "clay", rig, "Head", 36, "Head")
    ball(Vector((0, -.058*height, .920*height)), (.006*height, .009*height, .017*height), "clay", rig, "Head")
    ball(Vector((0, -.037*height, .880*height)), (.020*height, .017*height, .009*height), "clay", rig, "Jaw")
    for s, _ in spec.SIDES:
        ball(P[f"Eye_{s}"]+Vector((0, -.004*height, 0)), (.0075*height,)*3, "face", rig, f"Eye_{s}", 14)
        sh, el, wr = P[f"UpperArm_{s}"], P[f"LowerArm_{s}"], P[f"Hand_{s}"]
        clav = P[f"Shoulder_{s}"]
        limb(clav, sh, [(0, .012*g, .016*g), (.6, .020*g, .022*g), (1, .022*g, .026*g)],
             "clay", rig, f"Shoulder_{s}")
        ball(sh, (.033*g, .033*g, .033*g), "joint", rig, f"UpperArm_{s}")
        limb(sh, el, [(0, .030*g, .032*g), (.45, .033*g, .032*g), (1, .029*g, .029*g)],
             "clay", rig, f"UpperArm_{s}", .05, .50)
        limb(sh, el, [(0, .029*g, .029*g), (.55, .026*g, .027*g), (1, .019*g, .020*g)],
             "clay", rig, f"UpperArmTwist_{s}", .50, .93)
        ball(el, (.020*g,)*3, "joint", rig, f"LowerArm_{s}")
        limb(el, wr, [(0, .023*g, .022*g), (.4, .027*g, .024*g), (1, .022*g, .019*g)],
             "clay", rig, f"LowerArm_{s}", .06, .55)
        limb(el, wr, [(0, .022*g, .019*g), (.6, .017*g, .014*g), (1, .016*g, .011*g)],
             "clay", rig, f"LowerArmTwist_{s}", .55, .94)
        ball(wr, (.0125*g, .0125*g, .0125*g), "joint", rig, f"Hand_{s}")
        knuckle = P[f"MiddleProximal_{s}"]
        limb(wr, knuckle, [(0, .016*height, .009*height), (.5, .025*height, .010*height),
                           (1, .024*height, .008*height)], "clay", rig, f"Hand_{s}", .10, .96)
        limb(wr, P[f"ThumbProximal_{s}"], [(0, .008*height, .008*height), (1, .0095*height, .009*height)],
             "clay", rig, f"Hand_{s}", .2, 1)
        for finger in spec.FINGERS:
            radius = {"Thumb": .0090, "Little": .0062}.get(finger, .0072)*height
            for index, phalanx in enumerate(spec.PHALANGES):
                name = f"{finger}{phalanx}_{s}"
                child = spec.primary_child(name)
                end = P[child] if child else T[name]
                r = radius*(1-.13*index)
                ball(P[name], (r*.98,)*3, "joint", rig, name, 12)
                limb(P[name], end, [(0, r*.9, r*.9), (.5, r, r), (1, r*.82, r*.82)],
                     "clay", rig, name, .08, .94 if child else 1, 12)
                if not child:
                    ball(end, (r*.82,)*3, "clay", rig, name, 12)
        hp, kn, an = P[f"UpperLeg_{s}"], P[f"LowerLeg_{s}"], P[f"Foot_{s}"]
        ball(hp, (.042*g,)*3, "joint", rig, f"UpperLeg_{s}")
        limb(hp, kn, [(0, .047*g, .049*g), (.25, .048*g, .049*g), (.65, .037*g, .039*g),
                      (1, .027*g, .028*g)], "clay", rig, f"UpperLeg_{s}", .03, .94)
        ball(kn, (.028*g,)*3, "joint", rig, f"LowerLeg_{s}")
        limb(kn, an, [(0, .027*g, .028*g), (.25, .030*g, .034*g), (.65, .021*g, .023*g),
                      (1, .0155*g, .018*g)], "clay", rig, f"LowerLeg_{s}", .07, .95)
        ball(an, (.018*g,)*3, "joint", rig, f"Foot_{s}")
        x = an.x
        loft([(Vector((x, y*height, z*height)), X, Vector((0, 0, 1)), w*height*mass, h*height)
              for y, z, w, h in ((.034, .022, .017, .020), (.020, .026, .026, .026), (-.010, .028, .027, .027),
                                 (-.045, .020, .029, .019), (-.080, .014, .030, .014))],
             "clay", rig, f"Foot_{s}", 24, "Foot")
        loft([(Vector((x, y*height, z*height)), X, Vector((0, 0, 1)), w*height*mass, h*height)
              for y, z, w, h in ((-.084, .0135, .029, .0132), (-.108, .011, .026, .0108),
                                 (-.124, .009, .016, .007))], "clay", rig, f"Toes_{s}", 24, "Toes")
    parts = [o for o in bpy.context.scene.objects if o not in before]
    for obj in bpy.context.selected_objects:
        obj.select_set(False)
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    body = parts[0]
    body.name = body.data.name = "VAT_Mannequin"
    body.select_set(False)
    return body


def apply_pose(rig, preset, pose):
    """Aplica ângulos anatômicos (relativos à T-pose) ao rig mestre."""
    position, rotation = spec.forward_kinematics(preset, pose)
    world = rig.matrix_world
    world_rotation = world.to_quaternion()
    solved = {}
    for name, parent in spec.BONES:
        bone = rig.data.bones[name]
        target_rotation = world_rotation.inverted() @ bl_quat(rotation[name]) @ world_rotation \
            @ bone.matrix_local.to_quaternion()
        target = Matrix.Translation(world.inverted() @ bl(position[name])) @ target_rotation.to_matrix().to_4x4()
        rest = bone.matrix_local
        if parent:
            rest = rig.data.bones[parent].matrix_local.inverted() @ rest
            rig.pose.bones[name].matrix_basis = rest.inverted() @ solved[parent].inverted() @ target
        else:
            rig.pose.bones[name].matrix_basis = rest.inverted() @ target
        solved[name] = target
    bpy.context.view_layer.update()


def select_only(objects):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]


def export(path, objects):
    select_only(objects)
    path.parent.mkdir(parents=True, exist_ok=True)
    result = bpy.ops.export_scene.fbx(
        filepath=str(path), use_selection=True, object_types={"ARMATURE", "MESH"}, axis_forward="-Z",
        axis_up="Y", apply_unit_scale=True, apply_scale_options="FBX_SCALE_UNITS", armature_nodetype="NULL",
        use_armature_deform_only=False, add_leaf_bones=False, bake_anim=False)
    if "FINISHED" not in result or not path.is_file() or not path.stat().st_size:
        raise RuntimeError(f"Falha ao exportar {path}")
    print(f"Exportado: {path.relative_to(REPO)}", flush=True)


def load_katana(character="Shinkai", part="Katana"):
    """Importa a arma existente com a malha no espaço canônico: lâmina +Z, fio -X, origem na tsuba."""
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.fbx(filepath=str(REPO/f"Assets/_Project/Art/Models/Weapon_{character}Katana.fbx"))
    new = [o for o in bpy.context.scene.objects if o not in before]
    item = next(o for o in new if o.type == "MESH" and o.name.startswith(f"{character}_{part}"))
    bpy.context.view_layer.update()
    matrix = item.matrix_world.copy()
    matrix.translation = (0, 0, 0)
    item.parent = None
    item.data.transform(matrix)
    item.matrix_world = Matrix.Identity(4)
    for obj in new:
        if obj != item:
            bpy.data.objects.remove(obj, do_unlink=True)
    return item


def socket_matrix(rig, socket):
    return rig.matrix_world @ rig.pose.bones[socket].matrix


def attach(item, rig, socket, grip=.06):
    """Coloca o item no socket; grip é a distância da tsuba até a mão ao longo do cabo."""
    rotation = Matrix(((0, -1, 0), (0, 0, 1), (-1, 0, 0))).to_4x4()
    item.matrix_world = socket_matrix(rig, socket) @ Matrix.Translation((0, grip, 0)) @ rotation


def gizmo(matrix, size):
    """Eixos do socket: X vermelho, Y verde (cima), Z azul (frente)."""
    origin = matrix.translation
    objects = [ball(origin, (size*.13,)*3, "socket", segments=10)]
    for axis, color in ((0, "x"), (1, "y"), (2, "z")):
        direction = matrix.to_3x3().col[axis].normalized()
        end = origin+direction*size
        a = direction.orthogonal().normalized()
        b = direction.cross(a)
        objects.append(loft([(origin, a, b, size*.04, size*.04), (end-direction*size*.25, a, b, size*.04, size*.04),
                             (end-direction*size*.25, a, b, size*.10, size*.10), (end, a, b, size*.004, size*.004)],
                            color, segments=8))
    return objects


def text(body, location, size, align="CENTER"):
    curve = bpy.data.curves.new("label", "FONT")
    # A fonte embutida não tem mácrons (ū, ō).
    plain = "".join(c for c in unicodedata.normalize("NFD", body) if not unicodedata.combining(c))
    curve.body, curve.size, curve.align_x = plain, size, align
    obj = bpy.data.objects.new("label", curve)
    bpy.context.collection.objects.link(obj)
    obj.location = location
    obj.rotation_euler = (pi/2, 0, 0)
    curve.materials.append(material("text"))
    return obj


def studio():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = False
    scene.world = bpy.data.worlds.new("VAT")
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes["Background"]
    background.inputs["Color"].default_value = (.035, .042, .055, 1)
    background.inputs["Strength"].default_value = 1
    scene.view_settings.view_transform = "Standard"
    for name, rotation, energy, color in (("key", (50, 0, -35), 2.6, (1, .93, .84)),
                                          ("fill", (65, 0, 50), 1.1, (.75, .84, 1)),
                                          ("rim", (60, 0, 165), 1.8, (.8, .88, 1))):
        light = bpy.data.lights.new(name, "SUN")
        light.energy, light.color, light.angle = energy, color, .25
        obj = bpy.data.objects.new(name, light)
        scene.collection.objects.link(obj)
        obj.rotation_euler = [v*pi/180 for v in rotation]


def floor(z=0):
    add_mesh("floor", [(-30, -30, z-.002), (30, -30, z-.002), (30, 30, z-.002), (-30, 30, z-.002)],
             [(0, 1, 2, 3)], "floor")


def shoot(path, focus, direction, scale, width, height):
    scene = bpy.context.scene
    camera = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = scale
    camera.location = Vector(focus)+Vector(direction).normalized()*12
    camera.rotation_euler = (-Vector(direction)).to_track_quat("-Z", "Y").to_euler()
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(camera, do_unlink=True)
    print(f"Render: {path}", flush=True)


def figure(preset, pose=None, offset=(0, 0, 0), katana=False):
    rig = build_rig(preset, f"rig_{len(bpy.data.objects)}")
    body = mannequin(rig, preset)
    if pose:
        apply_pose(rig, preset, pose)
    rig.location = offset
    bpy.context.view_layer.update()
    if katana:
        attach(load_katana(), rig, "Socket_Weapon_R")
    return rig, body


def renders(out):
    out.mkdir(parents=True, exist_ok=True)
    preset = spec.DEFAULT_PRESET
    height = spec.PRESETS[preset][0]
    views = {"01_frente": (0, -1, 0), "02_perfil": (-1, 0, 0), "03_tres_quartos": (-.65, -1, .18)}
    for label, direction in views.items():
        reset()
        studio()
        floor()
        rig, _ = figure(preset)
        for socket in spec.SOCKETS:
            gizmo(socket_matrix(rig, socket[0]), .085)
        shoot(out/f"{label}.png", (0, 0, height*.50), direction, height*1.16, 1800, 1800)

    reset()
    studio()
    floor()
    pose = spec.build_poses(preset)["Katana (chūdan)"]
    rig, _ = figure(preset, pose, katana=True)
    hand = socket_matrix(rig, "Socket_Weapon_R")
    gizmo(hand, .17)
    shoot(out/"04_mao_socket_katana.png", hand.translation+Vector((0, 0, .03)), (-.9, -.75, .45), .52, 1800, 1400)

    reset()
    studio()
    poses = spec.build_poses(preset)
    columns, spacing, rows = 5, 1.85, 2.45
    for index, (label, pose) in enumerate(poses.items()):
        x, z = (index % columns-(columns-1)/2)*spacing, -(index//columns)*rows
        figure(preset, pose, (x, 0, z), katana="grip" in pose)
        text(label, (x, -.4, z-.20), .14)
    for row in range(2):
        add_mesh("line", [(-4.7, .7, -row*rows-.012), (4.7, .7, -row*rows-.012),
                          (4.7, .7, -row*rows), (-4.7, .7, -row*rows)], [(0, 1, 2, 3)], "joint")
    shoot(out/"05_folha_de_poses.png", (0, 0, -.20), (-.20, -1, .04), 9.6, 2880, 1600)

    reset()
    studio()
    floor()
    for index, (name, values) in enumerate(spec.PRESETS.items()):
        x = (index-2)*2.05
        figure(name, offset=(x, 0, 0))
        text(f"{name}\n{values[0]:.2f} m", (x, -.35, 2.36), .12)
    shoot(out/"06_presets_proporcao.png", (0, 0, 1.18), (0, -1, 0), 10.6, 2880, 940)

    reset()
    studio()
    floor()
    for x, angle in ((-.75, 0), (1.05, 40)):
        rig = build_rig(preset, f"rig_{angle}")
        rig.location = (x, 0, 0)
        rig.rotation_euler.z = -angle*pi/180
        bpy.context.view_layer.update()
        for bone_name, parent in spec.BONES:
            if parent is None:
                continue
            bone = rig.pose.bones[bone_name]
            a, b = rig.matrix_world @ bone.head, rig.matrix_world @ bone.tail
            if "Twist" in bone_name:
                ball(a, (.011,)*3, "socket", segments=8)
                continue
            d = (b-a)
            u = d.orthogonal().normalized()
            v = d.normalized().cross(u)
            r = min(.022, d.length*.14)
            loft([(a, u, v, r*.3, r*.3), (a+d*.15, u, v, r, r), (b, u, v, r*.12, r*.12)], "bone", segments=6)
        for socket in spec.SOCKETS:
            gizmo(socket_matrix(rig, socket[0]), .08)
    shoot(out/"07_esqueleto_e_sockets.png", (.1, 0, .92), (0, -1, 0), 3.85, 2400, 1500)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--renders", type=Path)
    parser.add_argument("--renders-only", action="store_true")
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    if not args.renders_only:
        MANIFEST.write_text(json.dumps(spec.manifest(), indent=1, ensure_ascii=False)+"\n", encoding="utf-8")
        print(f"Manifesto: {MANIFEST.relative_to(REPO)}")
        reset()
        rig = build_rig(spec.DEFAULT_PRESET)
        export(RIGGING/"VAT_HumanoidMasterRig.fbx", [rig])
        body = mannequin(rig, spec.DEFAULT_PRESET)
        export(RIGGING/"VAT_HumanoidMasterRig_Preview.fbx", [rig, body])
        for preset in spec.PRESETS:
            reset()
            export(RIGGING/f"Presets/VAT_Rig_{preset}.fbx", [build_rig(preset)])
    if args.renders:
        renders(args.renders.resolve())


if __name__ == "__main__":
    main()
