"""Esqueleto Humanoid Mestre do VAT em Python puro (sem bpy).

Coordenadas do Unity: +X direita, +Y cima, +Z frente; bind em T-pose, palmas para baixo.
Espelha Assets/_Project/Core/Rigging/*.cs; o xUnit compara os dois pelo master_skeleton.json.
"""
from math import acos, atan2, cos, pi, sin, sqrt

PRESETS = {
    # altura (m), meia largura de ombros e de quadril (fração da altura), volume muscular
    "Shinkai": (1.76, .104, .049, .92),
    "Thomas": (1.80, .112, .050, 1.02),
    "Mikhail": (1.83, .120, .052, 1.14),
    "NPC_Standard": (1.75, .108, .051, 1.00),
    "Boss_Tall": (2.05, .117, .052, 1.10),
}
DEFAULT_PRESET = "NPC_Standard"
SIDES = (("L", -1), ("R", 1))
FINGERS = ("Thumb", "Index", "Middle", "Ring", "Little")
PHALANGES = ("Proximal", "Intermediate", "Distal")


def bone_table():
    """Lista (nome, pai) na ordem pai antes do filho."""
    bones = [("Root", None), ("Hips", "Root"), ("Spine", "Hips"), ("Chest", "Spine"),
             ("UpperChest", "Chest"), ("Neck", "UpperChest"), ("Head", "Neck"), ("Jaw", "Head"),
             ("Eye_L", "Head"), ("Eye_R", "Head")]
    for s, _ in SIDES:
        bones += [(f"Shoulder_{s}", "UpperChest"), (f"UpperArm_{s}", f"Shoulder_{s}"),
                  (f"UpperArmTwist_{s}", f"UpperArm_{s}"), (f"LowerArm_{s}", f"UpperArm_{s}"),
                  (f"LowerArmTwist_{s}", f"LowerArm_{s}"), (f"Hand_{s}", f"LowerArm_{s}")]
        for finger in FINGERS:
            parent = f"Hand_{s}"
            for phalanx in PHALANGES:
                bones.append((f"{finger}{phalanx}_{s}", parent))
                parent = f"{finger}{phalanx}_{s}"
        bones += [(f"UpperLeg_{s}", "Hips"), (f"LowerLeg_{s}", f"UpperLeg_{s}"),
                  (f"Foot_{s}", f"LowerLeg_{s}"), (f"Toes_{s}", f"Foot_{s}")]
    return bones


BONES = bone_table()
PARENT = dict(BONES)

THUMB_DIRECTION = (-.70, -.20, .69)
# comprimentos das falanges e posição da articulação MCF na palma (fração da altura)
FINGER_LAYOUT = {
    "Index": (.046, .012, (.024, .015, .012)),
    "Middle": (.046, .004, (.026, .017, .013)),
    "Ring": (.044, -.004, (.024, .016, .013)),
    "Little": (.041, -.012, (.019, .012, .012)),
}
THUMB_BASE = (.012, -.006, .012)
THUMB_LENGTHS = (.024, .019, .016)


def add(a, b):
    return (a[0]+b[0], a[1]+b[1], a[2]+b[2])


def sub(a, b):
    return (a[0]-b[0], a[1]-b[1], a[2]-b[2])


def mul(a, s):
    return (a[0]*s, a[1]*s, a[2]*s)


def dot(a, b):
    return a[0]*b[0] + a[1]*b[1] + a[2]*b[2]


def cross(a, b):
    return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])


def length(a):
    return sqrt(dot(a, a))


def normalize(a):
    return mul(a, 1/length(a))


def orthogonal(v, *axes):
    for axis in axes:
        v = sub(v, mul(axis, dot(v, axis)))
    return normalize(v)


def mirror(v, side):
    """Vetores são escritos para o lado esquerdo (-X); a direita espelha X."""
    return v if side == "L" else (-v[0], v[1], v[2])


def joints(preset):
    """Posição de cabeça (head) de cada osso e pontas (tail) dos ossos terminais."""
    height, shoulder, hip, _ = PRESETS[preset]
    h = lambda x, y, z: (x*height, y*height, z*height)
    heads = {"Root": (0, 0, 0), "Hips": h(0, .545, 0), "Spine": h(0, .590, 0), "Chest": h(0, .655, -.004),
             "UpperChest": h(0, .725, -.006), "Neck": h(0, .825, -.004), "Head": h(0, .875, .002),
             "Jaw": h(0, .895, .012)}
    tails = {"Head": h(0, 1.0, .002), "Jaw": h(0, .868, .054)}
    for s, sign in SIDES:
        heads[f"Eye_{s}"] = h(sign*.019, .936, .044)
        tails[f"Eye_{s}"] = h(sign*.019, .936, .060)
        heads[f"Shoulder_{s}"] = h(sign*.012, .815, .006)
        upper = h(sign*shoulder, .818, -.004)
        elbow = add(upper, h(sign*.170, 0, -.004))
        wrist = add(elbow, h(sign*.145, 0, .004))
        heads[f"UpperArm_{s}"], heads[f"LowerArm_{s}"], heads[f"Hand_{s}"] = upper, elbow, wrist
        heads[f"UpperArmTwist_{s}"] = mul(add(upper, elbow), .5)
        tails[f"UpperArmTwist_{s}"] = elbow
        heads[f"LowerArmTwist_{s}"] = mul(add(elbow, wrist), .5)
        tails[f"LowerArmTwist_{s}"] = wrist
        for finger, (palm, front, lengths) in FINGER_LAYOUT.items():
            point = add(wrist, h(sign*palm, 0, front))
            for phalanx, size in zip(PHALANGES, lengths):
                heads[f"{finger}{phalanx}_{s}"] = point
                point = add(point, h(sign*size, 0, 0))
            tails[f"{finger}Distal_{s}"] = point
        direction = mirror(normalize(THUMB_DIRECTION), s)
        point = add(wrist, h(sign*THUMB_BASE[0], THUMB_BASE[1], THUMB_BASE[2]))
        for phalanx, size in zip(PHALANGES, THUMB_LENGTHS):
            heads[f"Thumb{phalanx}_{s}"] = point
            point = add(point, mul(direction, size*height))
        tails[f"ThumbDistal_{s}"] = point
        heads[f"UpperLeg_{s}"] = h(sign*hip, .527, 0)
        heads[f"LowerLeg_{s}"] = h(sign*hip, .285, .005)
        heads[f"Foot_{s}"] = h(sign*hip, .045, -.004)
        heads[f"Toes_{s}"] = h(sign*hip, .014, .082)
        tails[f"Toes_{s}"] = h(sign*hip, .012, .122)
    return heads, tails


# Osso cujo head define a direção anatômica de cada osso.
def primary_child(name):
    base, _, side = name.partition("_")
    central = {"Root": "Hips", "Hips": "Spine", "Spine": "Chest", "Chest": "UpperChest",
               "UpperChest": "Neck", "Neck": "Head"}
    if name in central:
        return central[name]
    limbs = {"Shoulder": "UpperArm", "UpperArm": "LowerArm", "LowerArm": "Hand", "Hand": "MiddleProximal",
             "UpperLeg": "LowerLeg", "LowerLeg": "Foot", "Foot": "Toes"}
    if base in limbs:
        return f"{limbs[base]}_{side}"
    for finger in FINGERS:
        for a, b in zip(PHALANGES, PHALANGES[1:]):
            if base == finger+a:
                return f"{finger}{b}_{side}"
    return None


# Sockets: (nome, osso pai, deslocamento em frações da altura, eixo +Y, eixo +Z)
def socket_table():
    up, forward = (0, 1, 0), (0, 0, 1)
    hip_up = normalize((-.12, -.45, -.88))
    back_up = normalize((-.50, -.866, 0))
    return [
        ("Socket_Weapon_R", "Hand_R", (.027, -.012, .000), forward, (1, 0, 0)),
        ("Socket_Weapon_L", "Hand_L", (-.027, -.012, .000), forward, (-1, 0, 0)),
        ("Socket_Sheath_Hip_L", "Hips", (-.086, .040, .040), hip_up, orthogonal(up, hip_up)),
        ("Socket_Sheath_Back", "UpperChest", (.070, .060, -.085), back_up, orthogonal((-1, 1, 0), back_up)),
        ("Socket_Head_Accessory", "Head", (0, .125, 0), up, forward),
        ("Socket_Cape_Collar", "UpperChest", (0, .095, -.052), up, forward),
        ("Socket_Belt_Left", "Hips", (-.094, .050, 0), up, forward),
        ("Socket_Belt_Right", "Hips", (.094, .050, 0), up, forward),
        ("Socket_VFX_Chest", "UpperChest", (0, .015, .085), up, forward),
        ("Socket_VFX_Feet", "Root", (0, 0, 0), up, forward),
    ]


SOCKETS = socket_table()


def socket_position(preset, socket):
    _, parent, offset, _, _ = socket
    return add(joints(preset)[0][parent], mul(offset, PRESETS[preset][0]))


# Limites (graus) relativos à T-pose: pitch, yaw, roll.
#   pitch: flexão(+)/extensão(-); yaw: abdução/elevação(+)/adução(-); roll: rotação interna/pronação(+).
LIMITS = {
    "Spine": ((-10, 35), (-20, 20), (-15, 15)),
    "Chest": ((-10, 20), (-15, 15), (-20, 20)),
    "UpperChest": ((-10, 15), (-10, 10), (-15, 15)),
    "Neck": ((-35, 35), (-25, 25), (-40, 40)),
    "Head": ((-25, 25), (-20, 20), (-35, 35)),
    "Jaw": ((0, 30), (-8, 8), (0, 0)),
    "Eye": ((-30, 30), (-35, 35), (0, 0)),
    "Shoulder": ((-20, 25), (-10, 35), (-10, 10)),
    "UpperArm": ((-50, 135), (-100, 95), (-90, 90)),
    "UpperArmTwist": ((0, 0), (0, 0), (-90, 90)),
    "LowerArm": ((0, 145), (0, 0), (-85, 85)),
    "LowerArmTwist": ((0, 0), (0, 0), (-85, 85)),
    "Hand": ((-70, 80), (-35, 20), (0, 0)),
    "ThumbProximal": ((-15, 50), (-20, 50), (-15, 15)),
    "ThumbIntermediate": ((-5, 60), (0, 0), (0, 0)),
    "ThumbDistal": ((-10, 80), (0, 0), (0, 0)),
    "UpperLeg": ((-20, 125), (-30, 45), (-45, 45)),
    "LowerLeg": ((0, 150), (0, 0), (0, 0)),
    "Foot": ((-50, 25), (-20, 20), (-20, 35)),
    "Toes": ((-30, 65), (0, 0), (0, 0)),
}
for _finger in FINGERS[1:]:
    LIMITS[_finger+"Proximal"] = ((-20, 90), (-15, 15), (0, 0))
    LIMITS[_finger+"Intermediate"] = ((0, 105), (0, 0), (0, 0))
    LIMITS[_finger+"Distal"] = ((-5, 80), (0, 0), (0, 0))


def limits_for(name):
    return LIMITS.get(name.partition("_")[0])


def frame(name):
    """Eixos anatômicos (direção, alvo de flexão, alvo de abdução, torção de, torção para)."""
    base, _, side = name.partition("_")
    x, y, z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
    neg = lambda v: mul(v, -1)
    if base in ("Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"):
        result = (y, z, neg(x), z, neg(x))
    elif base in ("Shoulder", "UpperArm", "UpperArmTwist", "LowerArm", "LowerArmTwist"):
        result = (neg(x), z, y, z, neg(y))
    elif base.startswith("Thumb"):
        d = normalize(THUMB_DIRECTION)
        t = orthogonal((.6, -.6, -.4), d)
        a = orthogonal(z, d, t)
        result = (d, t, a, t, a)
    elif base == "Hand" or base.startswith(FINGERS[1:]):
        result = (neg(x), neg(y), z, z, neg(y))
    elif base in ("UpperLeg", "LowerLeg"):
        result = (neg(y), z if base == "UpperLeg" else neg(z), neg(x), z, x)
    elif base == "Foot":
        d = normalize((0, -.35, .94))
        result = (d, orthogonal(y, d), neg(x), orthogonal(neg(y), d), x)
    elif base == "Toes":
        result = (z, y, neg(x), neg(y), x)
    elif base == "Jaw":
        d = normalize((0, -.54, .84))
        result = (d, orthogonal(neg(y), d), neg(x), orthogonal(neg(y), d), neg(x))
    elif base == "Eye":
        result = (z, y, neg(x), y, neg(x))
    else:
        return None
    return tuple(mirror(v, side) for v in result) if side else result


def axes(name):
    """Eixos de rotação (pitch, yaw, roll) no espaço do personagem."""
    d, t, a, f, m = frame(name)
    return cross(d, t), cross(d, a), cross(f, m)


# --- quaternions (x, y, z, w) ---
IDENTITY = (0, 0, 0, 1)


def qmul(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return (aw*bx+ax*bw+ay*bz-az*by, aw*by-ax*bz+ay*bw+az*bx,
            aw*bz+ax*by-ay*bx+az*bw, aw*bw-ax*bx-ay*by-az*bz)


def qinv(q):
    return (-q[0], -q[1], -q[2], q[3])


def qaxis(axis, degrees):
    half = degrees*pi/360
    s = sin(half)
    return (axis[0]*s, axis[1]*s, axis[2]*s, cos(half))


def qrot(q, v):
    return qmul(qmul(q, (v[0], v[1], v[2], 0)), qinv(q))[:3]


def compose(name, angles):
    """Rotação delta a partir de (pitch, yaw, roll): swing * torção."""
    f, a, r = axes(name)
    swing = add(mul(f, angles[0]), mul(a, angles[1]))
    size = length(swing)
    q = qaxis(mul(swing, 1/size), size) if size > 1e-9 else IDENTITY
    d = frame(name)[0]
    return qmul(q, qaxis(d, angles[2]*(1 if dot(r, d) > 0 else -1)))


def decompose(name, q):
    f, a, r = axes(name)
    d = frame(name)[0]
    projection = dot(q[:3], d)
    norm = sqrt(projection**2 + q[3]**2)
    twist = IDENTITY if norm < 1e-9 else (*mul(d, projection/norm), q[3]/norm)
    swing = qmul(q, qinv(twist))
    if swing[3] < 0:
        swing = tuple(-v for v in swing)
    size = length(swing[:3])
    vector = mul(swing[:3], 2*atan2(size, swing[3])*180/pi/size) if size > 1e-9 else (0, 0, 0)
    roll = 2*atan2(dot(twist[:3], d), twist[3])*180/pi
    roll = (roll+180) % 360-180
    return dot(vector, f), dot(vector, a), roll*(1 if dot(r, d) > 0 else -1)


def clamp_angle(value, limit):
    low, high = limit
    if low <= value <= high:
        return value
    gap = lambda bound: abs((value-bound+180) % 360-180)
    return low if gap(low) <= gap(high) else high


def clamp(name, angles):
    limit = limits_for(name)
    return tuple(clamp_angle(v, l) for v, l in zip(angles, limit)) if limit else tuple(angles)


def aim(name, direction, roll=0):
    """(pitch, yaw, roll) que leva o osso da T-pose até a direção pedida."""
    d = frame(name)[0]
    target = normalize(direction)
    axis = cross(d, target)
    size = length(axis)
    angle = acos(max(-1, min(1, dot(d, target))))*180/pi
    f, a, _ = axes(name)
    vector = mul(axis, angle/size) if size > 1e-9 else (0, 0, 0)
    return dot(vector, f), dot(vector, a), roll


def forward_kinematics(preset, pose):
    """Posições e rotações delta acumuladas de cada osso na pose {"angles", "hips"}."""
    heads = joints(preset)[0]
    rotation, position = {}, {}
    for name, parent in BONES:
        local = compose(name, pose["angles"][name]) if name in pose["angles"] else IDENTITY
        if parent is None:
            rotation[name], position[name] = local, heads[name]
            continue
        rotation[name] = qmul(rotation[parent], local)
        position[name] = add(position[parent], qrot(rotation[parent], sub(heads[name], heads[parent])))
        if name == "Hips":
            position[name] = add(position[name], pose.get("hips", (0, 0, 0)))
    return position, rotation


def socket_transform(preset, socket, position, rotation):
    name, parent, offset, up, forward = socket
    height = PRESETS[preset][0]
    q = rotation[parent]
    return add(position[parent], qrot(q, mul(offset, height))), qrot(q, up), qrot(q, forward)


def ground(preset, pose):
    """Ajusta a altura do quadril para o pé mais baixo tocar o chão."""
    height = PRESETS[preset][0]
    pose = dict(pose, hips=pose.get("hips", (0, 0, 0)))
    position, rotation = forward_kinematics(preset, pose)
    tails = joints(preset)[1]
    heads = joints(preset)[0]
    lows = []
    for s, _ in SIDES:
        ankle = position[f"Foot_{s}"]
        heel = add(ankle, qrot(rotation[f"Foot_{s}"], (0, -.042*height, -.030*height)))
        ball = add(position[f"Toes_{s}"], qrot(rotation[f"Foot_{s}"], (0, -.012*height, 0)))
        tip = add(position[f"Toes_{s}"],
                  qrot(rotation[f"Toes_{s}"], sub(sub(tails[f"Toes_{s}"], heads[f"Toes_{s}"]), (0, .008*height, 0))))
        lows += [heel[1], ball[1], tip[1]]
    pose["hips"] = add(pose["hips"], (0, -min(lows), 0))
    return pose


ARM_CHAIN = ("Shoulder", "UpperArm", "LowerArm", "Hand")
# variáveis da cinemática inversa: (osso, eixo)
ARM_DOF = (("Shoulder", 0), ("Shoulder", 1), ("UpperArm", 0), ("UpperArm", 1), ("UpperArm", 2),
           ("LowerArm", 0), ("LowerArm", 2), ("Hand", 0), ("Hand", 1))


def solve_arm(preset, pose, side, target, up, edge):
    """Cinemática inversa amortecida que respeita os limites: leva Socket_Weapon ao cabo."""
    socket = next(s for s in SOCKETS if s[0] == f"Socket_Weapon_{side}")
    names = [f"{bone}_{side}" for bone, _ in ARM_DOF]

    def apply(values):
        angles = {f"{bone}_{side}": [0, 0, 0] for bone in ARM_CHAIN}
        for (bone, axis), value in zip(ARM_DOF, values):
            angles[f"{bone}_{side}"][axis] = value
        return dict(pose, angles=dict(pose["angles"], **{k: tuple(v) for k, v in angles.items()}))

    def residual(values):
        position, rotation = forward_kinematics(preset, apply(values))
        point, y, z = socket_transform(preset, socket, position, rotation)
        elbow = position[f"LowerArm_{side}"]
        flare = max(0, .17 - (elbow[0] - position["Chest"][0])*(1 if side == "R" else -1))
        return (list(mul(sub(point, target), 6)) + list(mul(sub(y, up), .5)) + list(mul(sub(z, edge), .12))
                + [flare] + [v*.0009 for v in values])

    best = None
    for seed in ((0, 0, 40, -60, 0, 80, 0, 0, 0), (0, 0, 70, -70, 40, 60, 40, 0, 0),
                 (10, 5, 100, -20, -30, 100, -40, 0, 0), (0, 0, 20, -70, -30, 110, 60, 20, -10)):
        values = [clamp_angle(v, limits_for(n)[a]) for v, n, (_, a) in zip(seed, names, ARM_DOF)]
        damping = .01
        current = residual(values)
        for _ in range(60):
            columns = []
            for i in range(len(values)):
                nudged = list(values)
                nudged[i] += .5
                columns.append([(a-b)/.5 for a, b in zip(residual(nudged), current)])
            matrix = [[dot_n(columns[i], columns[j]) + (damping if i == j else 0) for j in range(len(values))]
                      for i in range(len(values))]
            step = solve_linear(matrix, [-dot_n(c, current) for c in columns])
            trial = [clamp_angle(v+max(-25, min(25, s)), limits_for(n)[a])
                     for v, s, n, (_, a) in zip(values, step, names, ARM_DOF)]
            candidate = residual(trial)
            if dot_n(candidate, candidate) < dot_n(current, current):
                values, current, damping = trial, candidate, max(damping*.5, 1e-5)
            else:
                damping *= 4
        cost = dot_n(current, current)
        if best is None or cost < best[0]:
            best = (cost, values)
    return apply(best[1])


def dot_n(a, b):
    return sum(x*y for x, y in zip(a, b))


def solve_linear(matrix, vector):
    n = len(vector)
    rows = [matrix[i] + [vector[i]] for i in range(n)]
    for col in range(n):
        pivot = max(range(col, n), key=lambda r: abs(rows[r][col]))
        rows[col], rows[pivot] = rows[pivot], rows[col]
        for r in range(col+1, n):
            factor = rows[r][col]/rows[col][col]
            rows[r] = [a-factor*b for a, b in zip(rows[r], rows[col])]
    result = [0]*n
    for r in range(n-1, -1, -1):
        result[r] = (rows[r][n]-sum(rows[r][c]*result[c] for c in range(r+1, n)))/rows[r][r]
    return result


def curl(side, amount, thumb=None):
    angles = {}
    for finger in FINGERS[1:]:
        for phalanx, degrees in zip(PHALANGES, (70, 85, 60)):
            angles[f"{finger}{phalanx}_{side}"] = (degrees*amount, 0, 0)
    t = amount if thumb is None else thumb
    angles[f"ThumbProximal_{side}"] = (30*t, -10*t, 0)
    angles[f"ThumbIntermediate_{side}"] = (40*t, 0, 0)
    angles[f"ThumbDistal_{side}"] = (45*t, 0, 0)
    return angles


def leg(side, thigh, knee, foot=(0, 0, 0), toes=0):
    return {f"UpperLeg_{side}": thigh, f"LowerLeg_{side}": (knee, 0, 0),
            f"Foot_{side}": foot, f"Toes_{side}": (toes, 0, 0)}


def arm(side, direction, elbow, roll=0, forearm=0, hand=(0, 0, 0), fist=.55):
    name = f"UpperArm_{side}"
    return {name: aim(name, mirror(direction, side), roll), f"LowerArm_{side}": (elbow, 0, forearm),
            f"Hand_{side}": hand, **curl(side, fist)}


def merge(*parts):
    result = {}
    for part in parts:
        result.update(part)
    return result


def grip_pose(preset, angles, hand, blade, edge_hint):
    """Empunhadura de katana a duas mãos; hand é fração da altura relativa ao quadril."""
    height = PRESETS[preset][0]
    blade = normalize(blade)
    edge = orthogonal(edge_hint, blade)
    pose = ground(preset, {"angles": merge(angles, curl("R", 1, .8), curl("L", 1, .8))})
    hips = forward_kinematics(preset, pose)[0]["Hips"]
    right = add(hips, mul(hand, height))
    pose = solve_arm(preset, pose, "R", right, blade, edge)
    pose = solve_arm(preset, pose, "L", sub(right, mul(blade, .062*height)), blade, edge)
    pose["grip"] = {"right": right, "blade": blade, "edge": edge}
    return pose


def build_poses(preset=DEFAULT_PRESET):
    stance = merge(leg("L", (28, 8, -5), 35, (8, 0, 0)), leg("R", (-12, 10, 8), 22, (-8, 8, 0), 10),
                   {"Spine": (6, 0, 0), "Chest": (3, 0, 0), "Head": (-6, 0, 0)})
    run = merge(leg("L", (68, 3, 0), 95, (8, 0, 0)), leg("R", (-18, 2, 0), 22, (-28, 0, 0), 35),
                arm("L", (-.25, -.90, -.35), 75), arm("R", (-.25, -.65, .72), 100),
                {"Spine": (14, 0, -6), "Chest": (6, 0, -8), "Neck": (-8, 0, 6), "Head": (-6, 0, 6)})
    combat = merge(leg("L", (62, 14, -8), 70, (8, 0, 0)), leg("R", (-18, 18, 20), 14, (-14, 10, 0), 18),
                   arm("L", (-.75, -.45, -.45), 45, 10), arm("R", (.20, .28, .94), 18, -10, 0, (-10, -12, 0), 1),
                   {"Spine": (14, 0, 12), "Chest": (8, 0, 14), "UpperChest": (4, 0, 8),
                    "Neck": (-6, 0, -16), "Head": (-8, 0, -14), "Jaw": (14, 0, 0), "Shoulder_R": (15, 8, 0)})
    squat = merge(leg("L", (112, 22, -10), 135, (20, 0, 0)), leg("R", (112, 22, -10), 135, (20, 0, 0)),
                  arm("L", (-.20, -.10, .97), 15, fist=0), arm("R", (-.20, -.10, .97), 15, fist=0),
                  {"Spine": (30, 0, 0), "Chest": (8, 0, 0), "Neck": (-20, 0, 0), "Head": (-14, 0, 0)})
    reach = merge(leg("L", (0, 0, 0), 0), leg("R", (90, 0, 0), 95, (-20, 0, 0)),
                  arm("L", (-.34, .93, .14), 8, fist=0), arm("R", (-.34, .93, .14), 8, fist=0),
                  {"Shoulder_L": (0, 30, 0), "Shoulder_R": (0, 30, 0), "Spine": (-8, 0, 0)})
    stress = {}
    for end, label in ((0, "Limite mínimo"), (1, "Limite máximo")):
        stress[label] = {name: tuple(limits_for(name)[axis][end] for axis in range(3))
                         for name, _ in BONES
                         if name.startswith(("Index", "Middle", "Ring", "Little", "Thumb", "Jaw", "Eye", "Toes"))}
    poses = {
        "T-pose": {"angles": {}},
        "Guarda": grip_pose(preset, stance, (.030, .135, .185), (-.25, .92, .30), (-.20, -.30, .93)),
        "Katana (chūdan)": grip_pose(preset, stance, (.012, .050, .190), (0, .48, .88), (0, -.88, .48)),
        "Jōdan": grip_pose(preset, stance, (.020, .440, .100), (0, .80, -.60), (0, .60, .80)),
        "Combate": ground(preset, {"angles": combat}),
        "Corrida": ground(preset, {"angles": run}),
        "Agachamento": ground(preset, {"angles": squat}),
        "Alcance alto": ground(preset, {"angles": reach}),
        "Limite mínimo": ground(preset, {"angles": stress["Limite mínimo"]}),
        "Limite máximo": ground(preset, {"angles": stress["Limite máximo"]}),
    }
    return poses


def manifest():
    """Documento consumido pelos testes C#, pela prévia HTML e pela documentação."""
    presets = {}
    for name, (height, shoulder, hip, girth) in PRESETS.items():
        heads, _ = joints(name)
        presets[name] = {
            "height": height, "shoulder": shoulder, "hip": hip, "girth": girth,
            "joints": {bone: [round(v, 6) for v in heads[bone]] for bone, _ in BONES},
            "sockets": {s[0]: [round(v, 6) for v in socket_position(name, s)] for s in SOCKETS},
        }
    bones = []
    for name, parent in BONES:
        entry = {"name": name, "parent": parent, "primaryChild": primary_child(name)}
        if limits_for(name):
            entry["limits"] = [list(l) for l in limits_for(name)]
            entry["axes"] = [[round(v, 6) for v in axis] for axis in axes(name)]
            entry["direction"] = [round(v, 6) for v in frame(name)[0]]
        bones.append(entry)
    return {
        "version": 1, "bones": bones, "presets": presets,
        "sockets": [{"name": n, "parent": p, "offset": [round(v, 6) for v in o],
                     "up": [round(v, 6) for v in u], "forward": [round(v, 6) for v in f]}
                    for n, p, o, u, f in SOCKETS],
        "poses": {label: {"angles": {k: [round(v, 4) for v in a] for k, a in pose["angles"].items()},
                          "hips": [round(v, 6) for v in pose.get("hips", (0, 0, 0))]}
                  for label, pose in build_poses().items()},
    }
