"""Clipes do esqueleto mestre (Python puro), inspirados em action games de estilo anime.

Cada quadro é descrito por controles (quadril, coluna, alvos de mãos e pés) e resolvido por
cinemática inversa dentro dos limites anatômicos. Todos os clipes são no lugar (sem root motion).
"""
from math import cos, pi, sin

import vat_skeleton_spec as spec
from vat_skeleton_spec import add, clamp_angle, compose, cross, dot, length, mul, normalize, qinv, qmul, qrot, sub

FPS = 30
ARM_LENGTH = .315
ANKLE = .045


def _solve(residual, seed, limits, iterations=40):
    values = [clamp_angle(v, l) for v, l in zip(seed, limits)]
    current, damping = residual(values), .001
    for _ in range(iterations):
        columns = []
        for i in range(len(values)):
            nudged = list(values)
            nudged[i] += .5
            columns.append([(a-b)/.5 for a, b in zip(residual(nudged), current)])
        matrix = [[spec.dot_n(columns[i], columns[j]) + (damping if i == j else 0) for j in range(len(values))]
                  for i in range(len(values))]
        step = spec.solve_linear(matrix, [-spec.dot_n(c, current) for c in columns])
        trial = [clamp_angle(v+max(-20, min(20, s)), l) for v, s, l in zip(values, step, limits)]
        candidate = residual(trial)
        gain = spec.dot_n(current, current)-spec.dot_n(candidate, candidate)
        if gain > 0:
            values, current, damping = trial, candidate, max(damping*.4, 1e-6)
            if gain < 1e-9:
                break
        else:
            damping *= 5
            if damping > 10:
                break
    return values


def _foot_points(height, heads, tails, side, ankle, foot, toes):
    ball = sub(heads[f"Toes_{side}"], heads[f"Foot_{side}"])
    tip = sub(sub(tails[f"Toes_{side}"], heads[f"Toes_{side}"]), (0, .008*height, 0))
    toe = add(ankle, qrot(foot, ball))
    return (add(ankle, qrot(foot, (0, -.042*height, -.030*height))),
            add(toe, qrot(foot, (0, -.012*height, 0))), add(toe, qrot(toes, tip)))


def _leg(preset, pose, side, controls, seed):
    height = spec.PRESETS[preset][0]
    heads, tails = spec.joints(preset)
    position, rotation = spec.forward_kinematics(preset, pose)
    hip, pelvis = position[f"UpperLeg_{side}"], rotation["Hips"]
    sign = -1 if side == "L" else 1
    x, z, lift = controls[f"foot_{side}"]
    pitch, yaw = controls[f"footpitch_{side}"], controls[f"footyaw_{side}"]*sign
    heading = spec.qaxis((0, 1, 0), yaw)
    desired = qmul(heading, spec.qaxis((1, 0, 0), pitch))
    toes_angle = max(0, pitch) if lift < .012 else max(0, pitch)*.3
    toes_world = qmul(desired, compose(f"Toes_{side}", (min(65, toes_angle), 0, 0)))
    low = min(p[1] for p in _foot_points(height, heads, tails, side, (0, 0, 0), desired, toes_world))
    target = (heads[f"Foot_{side}"][0]+sign*x*height, lift*height-low, z*height)
    thigh = sub(heads[f"LowerLeg_{side}"], heads[f"UpperLeg_{side}"])
    shin = sub(heads[f"Foot_{side}"], heads[f"LowerLeg_{side}"])
    forward = qrot(heading, (0, 0, 1))
    limits = (*spec.limits_for(f"UpperLeg_{side}"), spec.limits_for(f"LowerLeg_{side}")[0])

    def chain(v):
        upper = qmul(pelvis, compose(f"UpperLeg_{side}", v[:3]))
        knee = add(hip, qrot(upper, thigh))
        lower = qmul(upper, compose(f"LowerLeg_{side}", (v[3], 0, 0)))
        return upper, lower, knee, add(knee, qrot(lower, shin))

    def residual(v):
        upper, _, _, ankle = chain(v)
        front = qrot(upper, (0, 0, 1))
        return (list(mul(sub(ankle, target), 8/height)) + [(front[0]-forward[0])*.12, (front[2]-forward[2])*.04]
                + [(a-b)*.0004 for a, b in zip(v, seed)])

    name = f"Foot_{side}"
    values = seed
    # o limite do tornozelo pode impedir a inclinação pedida; corrige a altura pelo pé obtido
    for _ in range(3):
        values = _solve(residual, values, limits)
        _, lower, _, ankle = chain(values)
        foot = spec.clamp(name, spec.decompose(name, qmul(qinv(lower), desired)))
        actual = qmul(lower, compose(name, foot))
        toes = spec.clamp(f"Toes_{side}", spec.decompose(f"Toes_{side}", qmul(qinv(actual), toes_world)))[0]
        toes_actual = qmul(actual, compose(f"Toes_{side}", (toes, 0, 0)))
        sink = lift*height-min(p[1] for p in _foot_points(height, heads, tails, side, ankle, actual, toes_actual))
        error = length(sub(ankle, target))
        if sink < .003 or (lift > 0 and sink < lift*height*.5):
            break
        target = add(target, (0, sink, 0))
    pose["angles"][f"UpperLeg_{side}"] = tuple(values[:3])
    pose["angles"][f"LowerLeg_{side}"] = (values[3], 0, 0)
    pose["angles"][name] = foot
    pose["angles"][f"Toes_{side}"] = (toes, 0, 0)
    return values, error


def _arm(preset, pose, side, controls, seed, guide=None):
    """guide: ângulos interpolados entre as poses-chave, para manter a mesma solução ao longo do trajeto."""
    height = spec.PRESETS[preset][0]
    heads, _ = spec.joints(preset)
    position, rotation = spec.forward_kinematics(preset, pose)
    torso, clavicle = rotation["UpperChest"], rotation[f"Shoulder_{side}"]
    shoulder = position[f"UpperArm_{side}"]
    sign = -1 if side == "L" else 1
    body = lambda v: qrot(torso, (sign*v[0], v[1], v[2]))
    target = add(shoulder, mul(body(controls[f"hand_{side}"]), ARM_LENGTH*height))
    pole = normalize(body(controls[f"pole_{side}"]))
    upper_bone = sub(heads[f"LowerArm_{side}"], heads[f"UpperArm_{side}"])
    lower_bone = sub(heads[f"Hand_{side}"], heads[f"LowerArm_{side}"])
    forearm = clamp_angle(controls[f"forearm_{side}"], spec.limits_for(f"LowerArm_{side}")[2])
    limits = (*spec.limits_for(f"UpperArm_{side}"), spec.limits_for(f"LowerArm_{side}")[0])

    def chain(v):
        upper = qmul(clavicle, compose(f"UpperArm_{side}", v[:3]))
        elbow = add(shoulder, qrot(upper, upper_bone))
        lower = qmul(upper, compose(f"LowerArm_{side}", (v[3], 0, forearm)))
        return elbow, add(elbow, qrot(lower, lower_bone))

    reference = guide or seed

    def residual(v):
        elbow, wrist = chain(v)
        reach = sub(wrist, shoulder)
        axis = normalize(reach)
        bend = sub(elbow, shoulder)
        bend = sub(bend, mul(axis, dot(bend, axis)))
        aim = sub(pole, mul(axis, dot(pole, axis)))
        return (list(mul(sub(wrist, target), 7/height)) + list(mul(sub(mul(bend, 1/height), mul(aim, .07)), 1.2))
                + [v[2]*.0012] + [(a-b)*.0007 for a, b in zip(v, reference)])

    def cost(v):
        steps = [(a-b)*.0015 for a, b in zip(v, seed)] if guide else []
        return spec.dot_n(residual(v), residual(v))+spec.dot_n(steps, steps)

    starts = [seed]
    if guide or seed == ARM_SEED:
        starts += [*([guide] if guide else []), (0, -70, 0, 60), (90, -20, -40, 90), (40, -50, 50, 100), (100, 20, 0, 30)]
    values = min((_solve(residual, start, limits) for start in starts), key=cost)
    pose["angles"][f"UpperArm_{side}"] = tuple(values[:3])
    pose["angles"][f"LowerArm_{side}"] = (values[3], 0, forearm)
    wrist_pitch, wrist_yaw = controls[f"wrist_{side}"]
    pose["angles"][f"Hand_{side}"] = spec.clamp(f"Hand_{side}", (wrist_pitch, wrist_yaw, 0))
    return values, length(sub(chain(values)[1], target))


ARM_SEED = (20, -60, 0, 40)
LEG_SEED = (10, 0, 0, 20)


def _spread(angles, total, weights):
    for name, weight in weights:
        angles[name] = spec.clamp(name, tuple(v*weight for v in total))


def solve_frame(preset, controls, seeds, guides=None):
    height = spec.PRESETS[preset][0]
    angles = {"Hips": (controls["pelvis"][0], controls["pelvis"][1], controls["pelvis"][2])}
    _spread(angles, controls["spine"], (("Spine", .45), ("Chest", .35), ("UpperChest", .25)))
    _spread(angles, controls["head"], (("Neck", .5), ("Head", .5)))
    for side in "LR":
        angles[f"Shoulder_{side}"] = spec.clamp(f"Shoulder_{side}", (*controls[f"shoulder_{side}"], 0))
        fingers = spec.curl(side, controls[f"fist_{side}"])
        seal = controls[f"seal_{side}"]
        for finger in ("Index", "Middle"):
            for phalanx in spec.PHALANGES:
                name = f"{finger}{phalanx}_{side}"
                fingers[name] = (fingers[name][0]*(1-seal), 0, 0)
        angles.update(fingers)
    pose = {"angles": angles, "hips": tuple(v*height for v in controls["hips"])}
    errors = {}
    for side in "LR":
        values, errors[f"foot_{side}"] = _leg(preset, pose, side, controls, seeds.get(f"leg_{side}", LEG_SEED))
        seeds[f"leg_{side}"] = tuple(values)
        values, errors[f"hand_{side}"] = _arm(preset, pose, side, controls, seeds.get(f"arm_{side}", ARM_SEED),
                                             (guides or {}).get(side))
        seeds[f"arm_{side}"] = tuple(values)
    pose["errors"] = errors
    return pose


# --- controles ---
# hips: deslocamento (x, y, z) em frações da altura; pelvis: (inclinação, queda lateral, giro + para a esquerda)
# hand: (para fora, para cima, para frente) a partir do ombro, em comprimentos de braço; pole: direção do cotovelo
# foot: (abertura, frente, altura do chão) em frações da altura
NEUTRAL = {
    "hips": (0, -.006, 0), "pelvis": (0, 0, 0), "spine": (0, 0, 0), "head": (0, 0, 0),
    "footpitch_L": 0, "footpitch_R": 0, "footyaw_L": 7, "footyaw_R": 7,
    "foot_L": (.012, 0, 0), "foot_R": (.012, 0, 0),
    **{f"{k}_{s}": v for s in "LR" for k, v in (
        ("shoulder", (0, 0)), ("hand", (.24, -.93, .06)), ("pole", (.3, 0, -1)), ("forearm", 0),
        ("wrist", (0, 0)), ("fist", .3), ("seal", 0))},
}


def controls(base=NEUTRAL, **changes):
    result = dict(base)
    for key, value in changes.items():
        if key not in NEUTRAL:
            raise KeyError(key)
        result[key] = value
    return result


def _mix(a, b, t):
    if isinstance(a, tuple):
        return tuple(x+(y-x)*t for x, y in zip(a, b))
    return a+(b-a)*t


EASE = {
    "smooth": lambda t: t*t*(3-2*t),
    "in": lambda t: t*t,
    "out": lambda t: 1-(1-t)**2,
    "linear": lambda t: t,
}


def keyed(keys):
    """keys: [(quadro, controles, suavização até este quadro)], começando no quadro 0."""
    frames = []
    for (start, a, _), (end, b, ease) in zip(keys, keys[1:]):
        for frame in range(start, end):
            t = EASE[ease]((frame-start)/(end-start))
            frames.append(dict({k: _mix(a[k], b[k], t) for k in NEUTRAL}, between=(start, end, t)))
    frames.append(dict(keys[-1][1]))
    return frames


def cycle(count, function):
    """Um ciclo com o último quadro igual ao primeiro."""
    return [function((i % count)/count) for i in range(count+1)]


def _wave(phase, offset=0):
    return sin(2*pi*(phase+offset))


# --- idle ---
def idle(p):
    breath, sway = _wave(p*2), _wave(p)
    return controls(
        hips=(.010*sway, -.008+.002*breath, 0), pelvis=(0, 1.5*sway, 2*sway),
        spine=(1-1.8*breath, -1.5*sway, -2*sway), head=(1+breath, -.5*sway, 5*_wave(p, .15)),
        shoulder_L=(0, 1.5*breath), shoulder_R=(0, 1.5*breath),
        hand_L=(.25+.015*breath, -.92, .07+.01*sway), hand_R=(.23+.015*breath, -.92, .06-.01*sway),
        foot_L=(.018, .012, 0), foot_R=(.018, -.012, 0))


BREATHING = controls(
    hips=(0, -.075, -.01), pelvis=(4, 0, -18), spine=(10, 0, 10), head=(-6, 0, 8),
    foot_L=(.055, .13, 0), foot_R=(.065, -.12, 0), footyaw_L=5, footyaw_R=35,
    hand_L=(-.10, -.62, .36), pole_L=(1, -.2, -.5), forearm_L=30, fist_L=.75,
    hand_R=(-.35, -.55, .48), pole_R=(1, -.4, -.3), forearm_R=20, fist_R=.6)


def breathing(p):
    """Postura baixa de "respiração", inspirada nos espadachins de Demon Slayer."""
    deep = .5-.5*cos(2*pi*p)
    return controls(BREATHING, hips=(0, -.078+.010*deep, -.01), spine=(12-9*deep, 0, 10), head=(-4-5*deep, 0, 8),
                    shoulder_L=(0, 5*deep), shoulder_R=(0, 5*deep))


GUARD = controls(
    hips=(0, -.045, 0), pelvis=(2, 0, -25), spine=(8, 0, 8), head=(-4, 0, 15),
    foot_L=(.040, .11, 0), foot_R=(.050, -.11, 0), footyaw_L=8, footyaw_R=40, footpitch_R=10,
    hand_L=(-.05, -.14, .68), pole_L=(.6, -1, 0), forearm_L=20, fist_L=1,
    hand_R=(-.30, -.20, .42), pole_R=(.8, -1, 0), forearm_R=10, fist_R=1,
    shoulder_L=(5, 4), shoulder_R=(5, 4))


def combat_idle(p):
    bounce, sway = _wave(p*2), _wave(p)
    return controls(GUARD, hips=(.008*sway, -.048+.010*bounce, .006*sway), spine=(8+1.5*bounce, 0, 8+2*sway),
                    hand_L=(-.05, -.14+.035*_wave(p*2, -.1), .68+.02*sway),
                    hand_R=(-.30, -.20+.035*_wave(p*2, -.2), .42))


# --- locomoção ---
def _stride(p, contact, front, back, height, pitch_land, pitch_off):
    """Pé em fase p: apoio recua a velocidade constante; balanço avança no ar."""
    if p < contact:
        t = p/contact
        pitch = pitch_land*max(0, 1-t/.2)+pitch_off*max(0, (t-.65)/.35)**1.5
        return front+(back-front)*t, 0, pitch
    t = (p-contact)/(1-contact)
    s = t*t*(3-2*t)
    lift = height*sin(pi*min(1, t*1.08))**2 if t < .92 else height*sin(pi*.9936)**2*(1-t)/.08
    pitch = pitch_off+(pitch_land-pitch_off)*s
    return back+(front-back)*s, max(0, lift), pitch


def _feet(p, contact, front, back, height, land, off, spread=.004):
    result = {}
    for side, offset in (("L", 0), ("R", .5)):
        z, lift, pitch = _stride((p+offset) % 1, contact, front, back, height, land, off)
        result[f"foot_{side}"] = (spread, z, lift)
        result[f"footpitch_{side}"] = pitch
    return result


def walk(p):
    swing = cos(2*pi*p)
    return controls(
        hips=(-.012*_wave(p), -.020-.012*cos(4*pi*p), 0), pelvis=(2, 2*_wave(p), -5*swing),
        spine=(3, -2*_wave(p), 9*swing), head=(0, 0, -4*swing),
        hand_L=(.22, -.91, -.28*swing+.04), hand_R=(.22, -.91, .28*swing+.04),
        pole_L=(.3, 0, -1), pole_R=(.3, 0, -1), **_feet(p, .6, .17, -.17, .045, -18, 35))


def run(p):
    """Corrida solta de action RPG (Genshin Impact)."""
    swing = cos(2*pi*(p+.03))
    bob = -cos(4*pi*(p-.17))
    return controls(
        hips=(-.008*_wave(p), -.040+.022*bob, 0), pelvis=(8, 2*_wave(p), -8*swing),
        spine=(12, 0, 14*swing), head=(-12, 0, -6*swing),
        hand_L=(.18, -.66-.18*max(0, swing), .12-.44*swing), hand_R=(.18, -.66-.18*max(0, -swing), .12+.44*swing),
        pole_L=(.2, 0, -1), pole_R=(.2, 0, -1), fist_L=.8, fist_R=.8,
        **_feet(p, .36, .15, -.21, .17, -8, 50))


def ninja_run(p):
    """Corrida inclinada com os braços para trás (Naruto Storm)."""
    bob = -cos(4*pi*(p-.17))
    trail = _wave(p*2)
    return controls(
        hips=(0, -.085+.020*bob, -.02), pelvis=(20, 0, -5*cos(2*pi*p)),
        spine=(38, 0, 7*cos(2*pi*p)), head=(-48, 0, 0),
        hand_L=(.30, -.84+.03*trail, -.44), hand_R=(.30, -.84-.03*trail, -.44),
        pole_L=(1, .3, 0), pole_R=(1, .3, 0), fist_L=.15, fist_R=.15,
        **_feet(p, .34, .17, -.24, .19, -5, 55))


def dash():
    low = controls(
        hips=(0, -.13, .02), pelvis=(16, 0, -20), spine=(28, 0, 14), head=(-34, 0, 6),
        foot_L=(.03, .20, 0), foot_R=(.04, -.24, .02), footpitch_R=45, footyaw_R=20,
        hand_L=(.05, -.42, .66), pole_L=(1, -.5, -.3), hand_R=(.42, -.72, -.42), pole_R=(.8, 0, -1),
        fist_L=.9, fist_R=.9)
    burst = controls(low, hips=(0, -.15, .05), spine=(34, 0, 18), hand_R=(.50, -.62, -.48),
                     foot_R=(.04, -.26, .05))
    return keyed([(0, GUARD, "linear"), (3, controls(GUARD, hips=(0, -.09, -.03), spine=(18, 0, 8)), "out"),
                  (6, low, "out"), (11, burst, "linear"), (16, low, "smooth"), (24, GUARD, "smooth")])


def jump():
    stand = controls(footyaw_L=8, footyaw_R=8, foot_L=(.02, 0, 0), foot_R=(.02, 0, 0))
    crouch = controls(stand, hips=(0, -.14, -.03), pelvis=(14, 0, 0), spine=(24, 0, 0), head=(-18, 0, 0),
                      hand_L=(.30, -.76, -.50), hand_R=(.30, -.76, -.50), fist_L=.8, fist_R=.8)
    launch = controls(stand, hips=(0, .012, .01), spine=(-6, 0, 0), head=(-4, 0, 0),
                      hand_L=(.22, .45, .72), hand_R=(.22, .45, .72), pole_L=(1, -.5, 0), pole_R=(1, -.5, 0),
                      footpitch_L=40, footpitch_R=40)
    rise = controls(launch, hips=(0, .17, 0), foot_L=(.02, .02, .14), foot_R=(.02, -.04, .12),
                    footpitch_L=38, footpitch_R=45, hand_L=(.42, .52, .46), hand_R=(.42, .52, .46))
    apex = controls(stand, hips=(0, .27, 0), pelvis=(6, 0, 0), spine=(10, 0, 0), head=(-6, 0, 0),
                    foot_L=(.03, .10, .41), foot_R=(.02, -.10, .33), footpitch_L=12, footpitch_R=35,
                    hand_L=(.66, -.12, .34), hand_R=(.66, -.12, .34), pole_L=(.3, -1, -.5),
                    pole_R=(.3, -1, -.5))
    fall = controls(apex, hips=(0, .13, 0), foot_L=(.03, .06, .14), foot_R=(.03, -.05, .12), footpitch_L=10,
                    footpitch_R=20, hand_L=(.78, .02, .14), hand_R=(.78, .02, .14))
    land = controls(crouch, hips=(0, -.17, -.02), foot_L=(.045, .06, 0), foot_R=(.045, -.07, 0),
                    hand_L=(.55, -.60, .24), hand_R=(.55, -.60, .24), pole_L=(.6, 0, -1), pole_R=(.6, 0, -1))
    return keyed([(0, stand, "linear"), (8, crouch, "smooth"), (12, launch, "in"), (16, rise, "out"),
                  (22, apex, "out"), (28, fall, "in"), (32, land, "in"), (36, controls(land, hips=(0, -.15, -.02)),
                  "out"), (48, stand, "smooth")])


# --- golpes ---
def jab():
    load = controls(GUARD, spine=(9, 0, 0), pelvis=(2, 0, -30), hand_L=(-.02, -.18, .52))
    hit = controls(GUARD, hips=(0, -.055, .035), pelvis=(4, 0, -38), spine=(12, 0, -8), head=(-6, 0, 36),
                   hand_L=(-.12, .02, .97), pole_L=(1, -.4, 0), forearm_L=70, shoulder_L=(16, 8),
                   foot_L=(.040, .16, 0))
    return keyed([(0, GUARD, "linear"), (4, load, "smooth"), (7, hit, "in"), (9, hit, "linear"),
                  (18, GUARD, "smooth")])


def cross_punch():
    load = controls(GUARD, hips=(0, -.060, -.03), pelvis=(2, 0, -40), spine=(9, 0, -10), head=(-4, 0, 34),
                    hand_R=(.05, -.30, .24), pole_R=(1, -.4, -1))
    hit = controls(GUARD, hips=(0, -.070, .06), pelvis=(6, 0, 24), spine=(16, 0, 24), head=(-10, 0, -30),
                   hand_R=(-.26, .02, .95), pole_R=(1, -.3, 0), forearm_R=75, shoulder_R=(20, 8),
                   hand_L=(-.22, -.22, .34), pole_L=(.8, -1, -.3), foot_L=(.040, .17, 0),
                   footpitch_R=38, footyaw_R=10)
    follow = controls(hit, hand_R=(-.34, -.01, .92), spine=(18, 0, 28))
    return keyed([(0, GUARD, "linear"), (6, load, "smooth"), (9, hit, "in"), (12, follow, "out"),
                  (22, GUARD, "smooth")])


def uppercut():
    """Gancho ascendente que lança o oponente (launcher)."""
    load = controls(GUARD, hips=(0, -.13, .01), pelvis=(8, 0, -38), spine=(22, -6, -12), head=(-14, 0, 40),
                    hand_R=(.10, -.82, .18), pole_R=(.6, -.2, -1), forearm_R=-40,
                    hand_L=(-.18, -.10, .46))
    hit = controls(GUARD, hips=(0, .004, .05), pelvis=(-2, 0, 12), spine=(-4, 0, 20), head=(-12, 0, -24),
                   hand_R=(-.22, .36, .62), pole_R=(.5, -1, .1), forearm_R=-70, shoulder_R=(12, 18),
                   hand_L=(-.20, -.28, .30), pole_L=(1, -.8, -.3), footpitch_R=42, footyaw_R=15)
    follow = controls(hit, hips=(0, .014, .05), hand_R=(-.20, .78, .40), pole_R=(.8, -.6, .4),
                      spine=(-8, 0, 22), shoulder_R=(8, 28), footpitch_L=18)
    return keyed([(0, GUARD, "linear"), (7, load, "smooth"), (10, hit, "in"), (14, follow, "out"),
                  (18, follow, "linear"), (28, GUARD, "smooth")])


def palm_strike():
    """Golpe de palma dupla com avanço, no estilo de finalização de Naruto Storm."""
    load = controls(GUARD, hips=(0, -.11, -.05), pelvis=(4, 0, -36), spine=(12, 0, -16), head=(-8, 0, 40),
                    hand_R=(.14, -.55, -.06), pole_R=(.6, 0, -1), hand_L=(-.34, -.55, .34),
                    pole_L=(1, -.3, 0), wrist_L=(-30, 0), wrist_R=(-30, 0), fist_L=.15, fist_R=.15)
    hit = controls(GUARD, hips=(0, -.10, .11), pelvis=(8, 0, -4), spine=(18, 0, 6), head=(-20, 0, 0),
                   foot_L=(.040, .25, 0), footpitch_R=35, footyaw_R=25,
                   hand_R=(-.26, -.08, .90), pole_R=(1, -.6, 0), hand_L=(-.26, -.26, .84),
                   pole_L=(1, -.6, 0), wrist_L=(-65, 0), wrist_R=(-65, 0), fist_L=0, fist_R=0,
                   shoulder_L=(16, 6), shoulder_R=(16, 6))
    return keyed([(0, GUARD, "linear"), (9, load, "smooth"), (12, hit, "in"), (20, controls(hit, spine=(21, 0, 6)),
                  "out"), (32, GUARD, "smooth")])


def roundhouse():
    """Chute circular de direita na altura do tronco."""
    chamber = controls(GUARD, hips=(-.035, -.030, .02), pelvis=(-4, -8, 25), spine=(4, -8, -8),
                       head=(-4, 0, -12), footyaw_L=45, foot_L=(.025, .06, 0),
                       foot_R=(.13, .02, .30), footpitch_R=45, footyaw_R=20,
                       hand_R=(.20, -.35, .40), hand_L=(-.20, -.10, .46))
    hit = controls(chamber, hips=(-.045, -.028, .03), pelvis=(-12, -18, 62), spine=(2, -14, -26),
                   head=(0, 8, -35), footyaw_L=75, foot_R=(-.02, .41, .505), footpitch_R=50, footyaw_R=-15,
                   hand_R=(.55, -.48, -.20), pole_R=(.6, 0, -1), hand_L=(-.28, -.04, .44))
    follow = controls(hit, pelvis=(-10, -12, 78), foot_R=(-.13, .31, .41), spine=(4, -10, -30))
    return keyed([(0, GUARD, "linear"), (7, chamber, "smooth"), (11, hit, "in"), (14, follow, "out"),
                  (21, controls(chamber, pelvis=(-4, -6, 30)), "smooth"), (30, GUARD, "smooth")])


def hand_seals():
    """Sequência de selos de mão (ninjutsu)."""
    stance = controls(hips=(0, -.045, 0), foot_L=(.055, .03, 0), foot_R=(.055, -.04, 0), footyaw_L=18,
                      footyaw_R=18, spine=(5, 0, 0), head=(6, 0, 0))

    def seal(height, roll, wrist, extended, fist):
        return controls(stance, hand_L=(-.29, height, .50), hand_R=(-.29, height, .50),
                        pole_L=(1, -.8, -.2), pole_R=(1, -.8, -.2), forearm_L=roll, forearm_R=roll,
                        wrist_L=wrist, wrist_R=wrist, seal_L=extended, seal_R=extended, fist_L=fist, fist_R=fist)

    tiger = seal(-.34, -40, (-10, 0), 1, 1)
    snake = seal(-.42, -5, (20, -10), 0, .75)
    ram = seal(-.26, -60, (-30, 0), .5, .9)
    release = controls(stance, hips=(0, -.08, 0), spine=(12, 0, 0), hand_L=(.55, -.62, .34),
                       hand_R=(.55, -.62, .34), pole_L=(.6, 0, -1), pole_R=(.6, 0, -1), fist_L=1, fist_R=1)
    return keyed([(0, controls(), "linear"), (9, tiger, "smooth"), (16, tiger, "linear"), (20, snake, "smooth"),
                  (26, snake, "linear"), (30, ram, "smooth"), (36, ram, "linear"), (40, tiger, "smooth"),
                  (48, tiger, "linear"), (54, release, "out"), (64, release, "linear"), (76, controls(), "smooth")])


class Clip:
    def __init__(self, name, label, loop, frames, inspiration, hit=None, speed=0):
        self.name, self.label, self.loop, self.build = name, label, loop, frames
        self.inspiration, self.hit, self.speed = inspiration, hit, speed


# speed: velocidade do chão (alturas por segundo) que evita pés deslizando
CLIPS = [
    Clip("Idle", "Idle (respiração calma)", True, lambda: cycle(96, idle), "Genshin Impact"),
    Clip("Idle_Breathing", "Postura de respiração", True, lambda: cycle(90, breathing), "Demon Slayer"),
    Clip("Combat_Idle", "Guarda de combate", True, lambda: cycle(40, combat_idle), "Naruto Storm"),
    Clip("Walk", "Andar", True, lambda: cycle(32, walk), "Genshin Impact", speed=.34/(.6*32/FPS)),
    Clip("Run", "Correr", True, lambda: cycle(20, run), "Genshin Impact", speed=.36/(.36*20/FPS)),
    Clip("Ninja_Run", "Corrida ninja", True, lambda: cycle(16, ninja_run), "Naruto Storm",
         speed=.41/(.34*16/FPS)),
    Clip("Dash", "Arrancada", False, dash, "Demon Slayer"),
    Clip("Jump", "Pular e aterrissar", False, jump, "Genshin Impact"),
    Clip("Punch_Jab", "Soco direto (jab)", False, jab, "Naruto Storm", hit=7),
    Clip("Punch_Cross", "Soco cruzado", False, cross_punch, "Naruto Storm", hit=9),
    Clip("Uppercut", "Gancho ascendente", False, uppercut, "Demon Slayer", hit=10),
    Clip("Palm_Strike", "Palma dupla", False, palm_strike, "Naruto Storm", hit=12),
    Clip("Kick_Roundhouse", "Chute giratório", False, roundhouse, "Genshin Impact", hit=11),
    Clip("Hand_Seals", "Selos de mão", False, hand_seals, "Naruto", hit=54),
]
CLIP = {clip.name: clip for clip in CLIPS}


def manifest():
    """Duração, impacto e loop de cada clipe, conferidos pelo teste xUnit do catálogo C#."""
    return [{"name": c.name, "frames": len(c.build())-1, "contact": c.hit or 0, "loop": c.loop,
             "speed": round(c.speed*1.8, 2)} for c in CLIPS]


def solve_clip(name, preset=spec.DEFAULT_PRESET):
    clip = CLIP[name]
    frames = clip.build()
    seeds = {}
    if clip.loop:
        for frame in frames[len(frames)*3//4:-1]:
            solve_frame(preset, frame, seeds)
    guides = _arm_guides(preset, frames)
    poses = [solve_frame(preset, frame, seeds, guide) for frame, guide in zip(frames, guides)]
    if clip.loop:
        poses[-1] = poses[0]
    return poses


def _arm_guides(preset, frames):
    """Nos clipes com poses-chave, resolve as chaves e interpola os braços em ângulos articulares."""
    keys = sorted({i for frame in frames if "between" in frame for i in frame["between"][:2]})
    seeds = {}
    solved = {}
    for i in keys:
        solve_frame(preset, frames[i], seeds)
        solved[i] = {side: seeds[f"arm_{side}"] for side in "LR"}
    guides = []
    for frame in frames:
        if "between" not in frame:
            guides.append(None)
            continue
        start, end, t = frame["between"]
        guides.append({side: _mix(solved[start][side], solved[end][side], t) for side in "LR"})
    if guides and keys:
        guides[-1] = solved[keys[-1]]
    return guides


def audit(name, preset, poses):
    """Problemas quadro a quadro: limites, chão, mãos atravessando o corpo, saltos e emenda do loop."""
    clip = CLIP[name]
    height = spec.PRESETS[preset][0]
    heads, tails = spec.joints(preset)
    problems, previous = [], None
    worst = {"step": 0, "foot": 0, "hand": 0, "ground": 0, "torso": 9, "apart": 9}
    for index, pose in enumerate(poses):
        position, rotation = spec.forward_kinematics(preset, pose)
        for bone, angles in pose["angles"].items():
            if any(abs(a-b) > .05 for a, b in zip(angles, spec.clamp(bone, angles))):
                problems.append(f"q{index} {bone} fora do limite")
        low = min(p[1] for s in "LR" for p in _foot_points(height, heads, tails, s, position[f"Foot_{s}"],
                                                           rotation[f"Foot_{s}"], rotation[f"Toes_{s}"]))
        worst["ground"] = min(worst["ground"], low/height)
        spine = [position[n] for n in ("Hips", "Spine", "Chest", "UpperChest", "Neck")]
        skull = add(position["Head"], qrot(rotation["Head"], (0, .055*height, 0)))
        for side in "LR":
            for bone in (f"Hand_{side}", f"IndexDistal_{side}"):
                point = position[bone]
                gap = length(sub(point, skull))
                for a, b in zip(spine, spine[1:]):
                    axis = sub(b, a)
                    t = max(0, min(1, dot(sub(point, a), axis)/dot(axis, axis)))
                    gap = min(gap, length(sub(point, add(a, mul(axis, t)))))
                worst["torso"] = min(worst["torso"], gap/height)
        worst["apart"] = min(worst["apart"], length(sub(position["Hand_L"], position["Hand_R"]))/height)
        for key, error in pose["errors"].items():
            kind = key.split("_")[0]
            worst[kind] = max(worst[kind], error/height)
        if previous:
            for bone, q in rotation.items():
                if bone.split("_")[0] in ("Hips", "Chest", "UpperArm", "LowerArm", "UpperLeg", "LowerLeg", "Foot"):
                    delta = qmul(qinv(previous[bone]), q)
                    step = 2*spec.acos(min(1, abs(delta[3])))*180/pi
                    if step > worst["step"]:
                        worst["step"], worst["where"] = step, f"q{index} {bone}"
        previous = rotation
    return problems, worst


def main():
    """Audita todos os clipes em todos os presets."""
    failed = 0
    for preset in spec.PRESETS:
        for clip in CLIPS:
            problems, worst = audit(clip.name, preset, solve_clip(clip.name, preset))
            if worst["ground"] < -.005:
                problems.append(f"pé {-worst['ground']*100:.1f}% abaixo do chão")
            if worst["torso"] < .05:
                problems.append("mão atravessa o tronco ou a cabeça")
            if worst["foot"] > .04:
                problems.append(f"alvo do pé errado em {worst['foot']*100:.1f}% da altura")
            if worst["hand"] > .03:
                problems.append(f"mão fora da trajetória em {worst['hand']*100:.1f}% da altura")
            failed += bool(problems)
            print(f"[{'FALHOU' if problems else 'OK'}] {preset} {clip.name}: chão {worst['ground']*100:+.1f}%, "
                  f"pé {worst['foot']*100:.1f}%, mão {worst['hand']*100:.1f}%, mão-tronco {worst['torso']*100:.1f}%")
            for problem in problems[:5]:
                print(f"    {problem}")
    print(f"Clipes: {len(CLIPS)} × {len(spec.PRESETS)} presets, com erro: {failed}")
    raise SystemExit(bool(failed))


if __name__ == "__main__":
    main()
