"""Bake Mikhail's authored pose and contact tracks with Blender 4.2+."""

import argparse
import json
import math
import sys
from dataclasses import dataclass
from pathlib import Path

import bpy
from mathutils import Euler, Matrix, Quaternion, Vector


FPS = 30
Z = Vector((0, 0, 1))
FORWARD = Vector((0, -1, 0))
SOCKET = "Socket_Weapon_R"
SIDES = ("L", "R")

# Wrist positions relative to the actor, and blade directions in his facing space.
GUARD = ((-.32, -.30, 1.00), (.31, -.20, 1.04), (-.67, -.30, .68))
DRAW = ((-.42, .11, 1.04), (.25, -.33, 1.08), (-.87, .39, .21))
HIGH_R = ((-.34, -.12, 1.51), (.30, -.34, 1.15), (-.43, .43, .79))
CROSS = ((.12, -.45, 1.13), (.39, -.25, 1.10), (.77, -.45, -.33))
LOW_L = ((.10, -.30, .89), (.35, -.13, 1.02), (.66, -.33, -.59))
RISE = ((-.34, -.23, 1.42), (.36, -.23, 1.00), (-.52, -.25, .80))
WIDE = ((-.47, -.26, 1.20), (.43, .09, 1.13), (-.88, -.47, .08))
OVERHEAD = ((-.12, -.27, 1.63), (.10, -.31, 1.55), (-.02, .51, .86))
CLEAVE = ((-.11, -.49, 1.06), (.12, -.38, 1.06), (.05, -.70, -.71))
AIR = ((-.46, .04, 1.31), (.38, -.29, 1.32), (-.57, .22, .79))
SWEEP = ((-.40, .30, 1.03), (.33, .19, 1.13), (-.40, .91, -.10))
ORB_LOAD = ((-.40, .12, 1.02), (.40, .06, 1.18), (-.62, .75, -.21))
ORB_DRIVE = ((-.37, .14, 1.08), (.46, -.24, 1.23), (-.60, .78, -.20))
ORB_HIT = ((-.33, .18, 1.03), (.23, -.54, 1.27), (-.59, .78, -.20))
BEAM_LOAD = ((-.35, -.18, 1.02), (-.12, -.25, 1.02), (-.75, .58, .18))
BEAM_HIT = ((-.20, -.50, 1.24), (.07, -.51, 1.24), (-.65, -.24, .72))
FOLD = ((-.15, -.25, 1.16), (.05, -.26, 1.38), (-.64, .21, .74))
AWAKEN = ((-.48, -.15, 1.27), (.48, -.15, 1.36), (-.77, -.18, .61))


@dataclass(frozen=True)
class Clip:
    name: str
    last: int
    loop: bool = False
    # Time marks are fractions of the clip, snapped to the nearest output frame.
    # Root samples: forward travel, height, hip twist, lean, shoulder twist.
    body: tuple = ()
    arms: tuple = ()
    # Foot samples: time, forward travel, height above the ground, toe-off pitch.
    left: tuple = ()
    right: tuple = ()
    events: tuple = ()
    gait: tuple = ()
    grip: tuple = ()
    spin: tuple = ()


def events(anticipate, spawn, hit, end, recover, anchor=SOCKET, charge=None):
    result = [
        (anticipate, "anticipation", anchor),
        (spawn, "vfx_spawn", anchor),
        (hit, "impact", anchor),
        (hit, "hit_window_start", anchor),
        (end, "hit_window_end", anchor),
        (recover, "recovery", "Root"),
    ]
    if charge is not None:
        result.append((charge, "charge_start", anchor))
    return tuple(sorted(result, key=lambda item: item[0]))


CLIPS = (
    Clip("Idle", 60, True),
    Clip("Walk", 36, True, gait=(.48, .59, .11, .03, 7)),
    Clip("Run", 24, True, gait=(.96, .37, .25, .095, 19)),
    Clip("Jump_Start", 21,
         body=((0, 0, -.06, 0, 3, 0), (.52, -.03, -.27, 6, 24, -10), (1, .17, .17, -9, 9, 8)),
         arms=((0, GUARD), (.48, SWEEP), (1, AIR)),
         left=((.76, 0, 0, 0), (1, .20, .21, 12)),
         right=((.66, -.13, 0, 0), (1, -.05, .14, 22))),
    Clip("Jump_Air", 24, True),
    Clip("Jump_Land", 25,
         body=((0, 0, .18, 5, 12, -8), (.20, .10, -.02, -8, 22, 12),
               (.36, .17, -.25, -15, 29, 19), (.65, .21, -.13, -4, 14, 5), (1, .21, -.06, 0, 3, 0)),
         arms=((0, AIR), (.36, WIDE), (.72, GUARD), (1, GUARD)),
         left=((0, .16, .20, -5), (.20, .27, 0, 0)),
         right=((0, -.11, .14, 15), (.34, .08, 0, 0))),
    Clip("Dash_Wind", 34,
         body=((0, 0, -.09, 0, 6, 0), (.20, -.09, -.24, -14, 32, 10),
               (.37, .33, -.14, 14, 37, -22), (.68, 1.18, -.18, -16, 35, 24),
               (.85, 1.60, -.20, 8, 26, -10), (1, 1.66, -.09, 0, 7, 0)),
         arms=((0, GUARD), (.20, DRAW), (.43, SWEEP), (.73, SWEEP), (1, GUARD)),
         left=((.23, 0, 0, 0), (.38, .61, .22, 0), (.50, .92, 0, 0),
               (.70, .92, 0, 0), (.83, 1.55, .13, 0), (.96, 1.78, 0, 0)),
         right=((.32, -.13, 0, 0), (.54, .65, .20, 15), (.64, 1.30, 0, 0),
                (.83, 1.30, 0, 0), (.91, 1.42, .072, 6), (1, 1.54, 0, 0))),
    Clip("Attack_Light_1", 30,
         body=((0, 0, -.07, 0, 3, 0), (.27, -.06, -.14, -28, 1, -24),
               (.47, .17, -.13, 20, 13, 31), (.64, .27, -.16, 35, 20, 23),
               (1, .25, -.07, 8, 5, 2)),
         arms=((0, GUARD), (.27, HIGH_R), (.47, CROSS), (.64, LOW_L), (1, GUARD)),
         left=((.13, 0, 0, 0), (.30, .17, .09, 0), (.43, .43, 0, 0)),
         right=((.68, -.13, 0, 0), (.83, -.04, .07, 0), (1, .15, 0, 0)),
         events=events(.13, .43, .47, .57, .73)),
    Clip("Attack_Light_2", 32,
         body=((0, 0, -.08, 16, 10, 8), (.31, -.04, -.19, 29, 13, 22),
               (.50, .21, -.04, -23, 5, -35), (.65, .32, -.01, -32, -3, -19), (1, .31, -.08, -5, 3, 4)),
         arms=((0, GUARD), (.31, LOW_L), (.50, RISE), (.65, HIGH_R), (1, GUARD)),
         left=((.64, 0, 0, 0), (.84, .16, .08, 0), (1, .26, 0, 0)),
         right=((.19, -.13, 0, 0), (.33, .12, .14, 0), (.47, .51, 0, 0)),
         events=events(.12, .44, .50, .59, .72)),
    Clip("Attack_Light_3", 42,
         body=((0, 0, -.08, 0, 3, 0), (.24, .02, -.20, -22, 17, -27),
               (.54, .25, .10, 17, 11, 26), (.75, .47, -.19, 17, 17, 12), (1, .49, -.08, 0, 4, 0)),
         arms=((0, GUARD), (.24, DRAW), (.46, WIDE), (.64, CROSS), (.78, LOW_L), (1, GUARD)),
         left=((.30, 0, 0, 0), (.56, .27, .30, 8), (.73, .62, 0, 0)),
         right=((.35, -.13, 0, 0), (.55, .34, .21, 12), (.79, .31, 0, 0)),
         spin=((0, 0), (.29, 0), (.75, 360), (1, 360)),
         events=events(.12, .40, .54, .67, .81)),
    Clip("Attack_Light_4", 47,
         body=((0, 0, -.08, 0, 5, 0), (.25, -.04, -.25, -12, 17, -11),
               (.48, .33, .43, -9, -12, -12), (.62, .56, .25, 14, 22, 17),
               (.75, .72, -.23, 11, 27, 7), (1, .75, -.08, 0, 5, 0)),
         arms=((0, GUARD), (.25, HIGH_R), (.48, OVERHEAD), (.62, CLEAVE), (.76, LOW_L), (1, GUARD)),
         left=((.29, 0, 0, 0), (.49, .42, .48, 12), (.70, .88, 0, 0)),
         right=((.32, -.13, 0, 0), (.49, .17, .33, 20), (.77, .56, 0, 0)),
         events=events(.13, .56, .62, .72, .82)),
    Clip("Attack_Heavy", 68,
         body=((0, 0, -.09, 0, 6, 0), (.34, -.10, -.23, -27, 16, -26),
               (.51, -.08, -.15, -32, 0, -25), (.61, .26, -.22, 24, 20, 28),
               (.76, .38, -.23, 34, 23, 23), (1, .37, -.08, 2, 4, 0)),
         arms=((0, GUARD), (.34, DRAW), (.51, OVERHEAD), (.61, CLEAVE), (.75, LOW_L), (1, GUARD)),
         left=((.46, 0, 0, 0), (.52, .15, .11, 0), (.59, .58, 0, 0)),
         right=((.77, -.13, 0, 0), (.89, .08, .09, 0), (1, .25, 0, 0)),
         grip=(.24, .36, .70, .84),
         events=events(.12, .57, .61, .71, .83, charge=.26)),
    Clip("Attack_Air", 36,
         body=((0, 0, .30, -5, -4, -8), (.30, .18, .46, -26, -6, -20),
               (.51, .37, .38, 24, 19, 28), (.70, .50, .24, 28, 23, 14), (1, .60, .16, 5, 12, -8)),
         arms=((0, AIR), (.27, HIGH_R), (.51, CLEAVE), (.70, LOW_L), (.86, GUARD), (1, AIR)),
         left=((0, .17, .40, 0), (.37, .36, .54, 15), (1, .75, .19, 0)),
         right=((0, -.12, .28, 12), (.37, .06, .29, 20), (1, .48, .12, 12)),
         events=events(.11, .44, .51, .63, .76)),
    Clip("Skill_PassoCaoDeCaca", 51,
         body=((0, 0, -.09, 0, 5, 0), (.24, -.08, -.25, -17, 30, -22),
               (.44, .67, -.16, 16, 30, 17), (.62, 1.35, .18, 13, 9, 24),
               (.81, 1.78, -.21, 23, 25, 20), (1, 1.86, -.08, 2, 3, 0)),
         arms=((0, GUARD), (.24, DRAW), (.43, SWEEP), (.61, WIDE), (.75, CROSS), (1, GUARD)),
         left=((.23, 0, 0, 0), (.34, .48, .16, 5), (.43, .91, 0, 0), (.51, .91, 0, 0),
               (.63, 1.38, .36, 12), (.79, 1.97, 0, 0)),
         right=((.31, -.13, 0, 0), (.43, .57, .21, 15), (.61, 1.26, .27, 16), (.84, 1.59, 0, 0)),
         spin=((0, 0), (.48, 0), (.82, 360), (1, 360)),
         events=events(.12, .41, .65, .76, .87)),
    Clip("Skill_LaminaDeVento", 58,
         body=((0, 0, -.08, 0, 5, 0), (.40, -.07, -.21, -32, 11, -28),
               (.55, .26, -.15, 23, 14, 37), (.71, .42, -.21, 36, 17, 29), (1, .40, -.07, 0, 4, 0)),
         arms=((0, GUARD), (.23, DRAW), (.40, HIGH_R), (.55, WIDE), (.66, CROSS), (.75, LOW_L), (1, GUARD)),
         left=((.32, 0, 0, 0), (.43, .25, .10, 0), (.52, .62, 0, 0)),
         right=((.76, -.13, 0, 0), (.89, .05, .09, 0), (1, .21, 0, 0)),
         events=events(.12, .55, .59, .68, .80, charge=.24)),
    Clip("Skill_Wakaze", 64,
         body=((0, 0, -.07, 0, 4, 0), (.33, -.11, -.20, -25, 13, -23),
               (.48, .01, -.23, -22, 19, -24), (.61, .53, -.24, 23, 21, 29),
               (.73, .64, -.19, 28, 25, 22), (1, .66, -.08, 2, 6, 0)),
         arms=((0, GUARD), (.28, ORB_LOAD), (.46, ORB_LOAD), (.535, ORB_DRIVE),
               (.61, ORB_HIT), (.72, ORB_HIT), (1, GUARD)),
         left=((.40, 0, 0, 0), (.49, .35, .15, 0), (.58, .91, 0, 0)),
         right=((.72, -.13, 0, 0), (.84, .19, .11, 0), (1, .51, 0, 0)),
         events=events(.12, .29, .61, .71, .81, "Hand_L", .26)),
    Clip("Skill_CanhaoDeAura", 86,
         body=((0, 0, -.07, 0, 4, 0), (.29, -.08, -.23, -31, 12, -24),
               (.53, -.13, -.27, -36, 17, -26), (.60, .15, -.22, 6, 21, 13),
               (.69, .09, -.18, -4, 8, -5), (.80, .21, -.17, 7, 15, 8), (1, .22, -.07, 0, 4, 0)),
         arms=((0, GUARD), (.29, BEAM_LOAD), (.53, BEAM_LOAD), (.60, BEAM_HIT),
               (.68, ((-.22, -.42, 1.27), (.08, -.43, 1.27), (-.65, -.24, .72))),
               (.80, BEAM_HIT), (1, GUARD)),
         left=((.42, 0, 0, 0), (.50, .18, .12, 0), (.58, .50, 0, 0)),
         right=((.83, -.13, 0, 0), (.91, -.06, .07, 0), (1, .09, 0, 0)),
         events=events(.12, .59, .60, .79, .85, "Hand_L", .29)),
    Clip("Skill_TornadoCinetico", 70,
         body=((0, 0, -.08, 0, 5, 0), (.26, -.03, -.26, -24, 22, -32),
               (.53, .19, .54, 8, -8, 28), (.70, .40, .42, -13, 8, -16),
               (.83, .60, -.19, 16, 20, 15), (1, .64, -.08, 0, 4, 0)),
         arms=((0, GUARD), (.26, DRAW), (.42, WIDE), (.56, OVERHEAD), (.70, RISE), (.83, WIDE), (1, GUARD)),
         left=((.30, 0, 0, 0), (.55, .26, .59, 10), (.81, .76, 0, 0)),
         right=((.34, -.13, 0, 0), (.56, .13, .42, 15), (.86, .47, 0, 0)),
         spin=((0, 0), (.29, 0), (.79, 720), (1, 720)),
         events=events(.12, .41, .53, .75, .87, "Root", .24)),
    Clip("Skill_FormaPrateada", 96,
         body=((0, 0, -.07, 0, 4, 0), (.28, -.03, -.21, -13, 20, -13),
               (.48, -.06, -.26, -9, 27, -10), (.60, .04, -.02, 3, -15, 7),
               (.72, .06, -.06, 0, -3, 0), (.85, .07, -.04, 2, -6, -3), (1, .07, -.08, 0, 3, 0)),
         arms=((0, GUARD), (.28, FOLD), (.48, FOLD), (.60, AWAKEN), (.70, WIDE), (.85, AWAKEN), (1, GUARD)),
         left=((.18, 0, 0, 0), (.27, .06, .065, 0), (.34, .15, 0, 0)),
         right=((.22, -.13, 0, 0), (.31, -.11, .057, 0), (.39, -.08, 0, 0)),
         events=events(.11, .58, .60, .75, .86, "Root", .27)),
)


def ease(x):
    x = max(0., min(1., x))
    return x * x * (3 - 2 * x)


def sample(track, frame, last):
    if frame <= round(track[0][0] * last):
        return track[0][1:]
    for a, b in zip(track, track[1:]):
        fa, fb = round(a[0] * last), round(b[0] * last)
        if frame <= fb:
            t = ease((frame - fa) / (fb - fa))
            return tuple(x + t * (y - x) for x, y in zip(a[1:], b[1:]))
    return track[-1][1:]


def radians(deg):
    return math.radians(deg)


def gait_foot(t, stride, support, lift, phase):
    step = math.floor(t + phase)
    p = t + phase - step
    base = 2 * stride * (step - phase + support * .5)
    if p < support:
        return base, 0., -14 * (1 - ease(p / .16)) + 22 * ease((p - support + .17) / .17)
    p = (p - support) / (1 - support)
    return (base + 2 * stride * ease(p), lift * math.sin(math.pi * p),
            22 * (1 - ease(p / .4)) - 14 * ease((p - .58) / .42))


def evaluate(clip, frame):
    t = frame / clip.last
    wave = math.sin(math.tau * t)
    f2 = math.cos(2 * math.tau * t)
    if clip.gait:
        stride, support, lift, bounce, lean = clip.gait
        body = (2 * stride * t, -.115 + bounce * (1 - f2), 10 * wave, lean + 3 * f2, -21 * wave)
        l = gait_foot(t, stride, support, lift, 0.)
        r = gait_foot(t, stride, support, lift, .5)
        if clip.name == "Run":
            arms = ((-.42, .23 - .10 * wave, 1.02 + .05 * wave),
                    (.25, -.24 + .34 * wave, 1.09 - .17 * wave), (-.30, .94, -.13))
        else:
            arms = ((-.33, -.17 - .17 * wave, 1.00 + .055 * wave),
                    (.31, -.14 + .23 * wave, 1.01 - .07 * wave), (-.68, -.35, .64))
    elif clip.name == "Jump_Air":
        body = (0, .22 + .045 * wave, -7 + 8 * wave, 7 + 5 * wave, -12 * wave)
        l, r = (.23, .26 + .035 * wave, 7), (-.14, .16 - .045 * wave, 14)
        arms = (AIR[0], (.36, -.26, 1.25 + .07 * wave), AIR[2])
    else:
        body = sample(clip.body, frame, clip.last) if clip.body else (0, -.08 + .012 * wave, 4 * wave, 4, -6 * wave)
        l = sample(clip.left, frame, clip.last) if clip.left else (0., 0., 0.)
        r = sample(clip.right, frame, clip.last) if clip.right else (-.13, 0., 0.)
        if clip.arms:
            tracks = tuple((p, *(v for xyz in pose for v in xyz)) for p, pose in clip.arms)
            values = sample(tracks, frame, clip.last)
            arms = (values[:3], values[3:6], values[6:])
        else:
            arms = ((-.32, -.30, 1.00 + .018 * wave), (.31, -.20, 1.04 - .025 * wave), GUARD[2])
    spin = sample(clip.spin, frame, clip.last)[0] if clip.spin else 0
    return body, arms, (l, r), spin


class Performer:
    def __init__(self, rig, meshes):
        self.rig = rig
        self.bones = rig.pose.bones
        self.origin = self.bones["Root"].bone.head_local.copy()
        self.legs = [tuple(self.bones[f"{part}_{side}"] for part in ("UpperLeg", "LowerLeg", "Foot", "Toes"))
                     for side in SIDES]
        self.arms = [tuple(self.bones[f"{part}_{side}"] for part in ("UpperArm", "LowerArm", "Hand"))
                     for side in SIDES]
        self.foot_patches = []
        self.elbows = {}
        self.wrist = None
        for (_, _, foot, _) in self.legs:
            patch = []
            ankle = foot.bone.head_local
            for mesh in meshes:
                to_rig = rig.matrix_world.inverted() @ mesh.matrix_world
                groups = {i: self.bones.get(group.name) for i, group in enumerate(mesh.vertex_groups)}
                for v in mesh.data.vertices:
                    p = to_rig @ v.co
                    if abs(p.x - ankle.x) > .13 or p.z > self.origin.z + .06:
                        continue
                    weights = tuple((groups[g.group], g.weight) for g in v.groups if g.weight and groups[g.group])
                    if weights:
                        patch.append((p, weights))
            if not patch:
                raise ValueError(f"No sole geometry found for {foot.name}")
            self.foot_patches.append(patch)

    @staticmethod
    def rest_in_pose(bone):
        if bone.parent:
            return bone.parent.matrix @ bone.parent.bone.matrix_local.inverted() @ bone.bone.matrix_local
        return bone.bone.matrix_local.copy()

    @staticmethod
    def set_rotation(bone, target):
        basis = Performer.rest_in_pose(bone).to_quaternion()
        bone.rotation_quaternion = basis.inverted() @ target
        bpy.context.view_layer.update()

    @staticmethod
    def aim(bone, direction):
        q = Performer.rest_in_pose(bone).to_quaternion()
        Performer.set_rotation(bone, (q @ Vector((0, 1, 0))).rotation_difference(direction) @ q)

    @staticmethod
    def axes(direction, cross):
        y = direction.normalized()
        x = cross.cross(y).normalized()
        return Matrix((x, y, x.cross(y))).transposed()

    def solve(self, a, b, target, pole, minimum=10, maximum=148, facing=None, smooth=False):
        pivot = a.head.copy()
        d = target - pivot
        axis = d.normalized()
        l1, l2 = a.length, b.length
        def reach(angle):
            return math.sqrt(l1*l1 + l2*l2 + 2*l1*l2*math.cos(radians(angle)))
        distance = max(reach(maximum), min(reach(minimum), d.length))
        offset = pole - axis * pole.dot(axis)
        if offset.length < 1e-5:
            offset = axis.cross(Z)
        offset.normalize()
        if facing is not None and smooth:
            old = self.elbows.get(a.name)
            if old is not None:
                old = facing @ old
                old = (old - axis * old.dot(axis)).normalized()
                if old.length > .5:
                    turn = math.atan2(axis.dot(old.cross(offset)), old.dot(offset))
                    offset = Quaternion(axis, min(.26, max(-.26, turn))) @ old
            self.elbows[a.name] = facing.inverted() @ offset
        along = (l1*l1 - l2*l2 + distance*distance) / (2 * distance)
        hinge = pivot + axis * along + offset.normalized() * math.sqrt(max(0, l1*l1 - along*along))
        if facing is None:
            self.aim(a, hinge - pivot)
            self.aim(b, pivot + axis * distance - b.head)
        else:
            normal = axis.cross(offset)
            rest_span = (b.bone.tail_local - a.bone.head_local).normalized()
            rest_normal = rest_span.cross(Vector((0., .85, -.3)))
            for bone, d in ((a, hinge - pivot), (b, pivot + axis * distance - hinge)):
                initial = self.axes(bone.bone.tail_local - bone.bone.head_local, rest_normal)
                current = self.axes(d, normal)
                self.set_rotation(bone, (current @ initial.transposed()).to_quaternion()
                                  @ bone.bone.matrix_local.to_quaternion())

    def foot_target(self, foot, patch, x, travel, height, pitch, root, spin):
        rest = foot.bone.head_local
        turn = radians(spin)
        blend = ease(height / .18)
        flat = Vector((x, -travel - root.y + self.origin.y, 0))
        ground = root + flat.lerp(Quaternion(Z, turn) @ flat, blend)
        foot_turn = math.atan2(math.sin(turn), math.cos(turn)) if blend < .99 else turn
        heading = Quaternion(Z, foot_turn * blend)
        pitch_q = Quaternion((1, 0, 0), radians(pitch))
        rotation = heading @ pitch_q
        ankle_height = -(min((pitch_q @ (p - rest)).z for p, _ in patch)) + max(0., height)
        target = Vector((ground.x, ground.y, self.origin.z + ankle_height + .002))
        return target, rotation, heading @ FORWARD, height

    def foot(self, chain, patch, target, rotation, pole, height):
        thigh, shin, foot, toes = chain
        self.solve(thigh, shin, target, pole, 2, 139)
        for bone in (foot, toes):
            self.set_rotation(bone, rotation @ bone.bone.matrix_local.to_quaternion())
        # Correct for weighted cloth/sole vertices that are not rigidly bound to Foot.
        transforms = {bone.name: bone.matrix @ bone.bone.matrix_local.inverted() for bone in self.bones}
        floor = min(sum((transforms[b.name] @ p).z * w for b, w in weights) for p, weights in patch)
        if floor < self.origin.z + .001 + height:
            self.solve(thigh, shin, target + Z * (self.origin.z + .002 + height - floor), pole, 2, 139)
            for bone in (foot, toes):
                self.set_rotation(bone, rotation @ bone.bone.matrix_local.to_quaternion())

    def pose(self, clip, frame):
        (travel, rise, hips, lean, twist), (wrist_r, wrist_l, blade), feet, spin = evaluate(clip, frame)
        root = self.bones["Root"]
        pelvis = self.bones["Hips"]
        center = self.origin + Vector((0, -travel, 0))
        heading = Quaternion(Z, radians(spin))
        root.location = root.bone.matrix_local.to_quaternion().inverted() @ (center - self.origin)
        root.rotation_quaternion = root.bone.matrix_local.to_quaternion().inverted() @ heading @ root.bone.matrix_local.to_quaternion()
        sway = .032 * math.sin(math.tau * frame / clip.last) if clip.loop else -.0009 * hips
        pelvis.location = pelvis.bone.matrix_local.to_quaternion().inverted() @ Vector((sway, 0, rise))
        bpy.context.view_layer.update()
        for name, pitch, roll, yaw in (
            ("Hips", lean * .30, .10 * hips, hips),
            ("Spine", lean * .40, -.11 * hips, twist * .22),
            ("Chest", lean * .22, -.12 * hips, twist * .43),
            ("UpperChest", lean * .08, -.09 * hips, twist * .30),
            ("Neck", -lean * .45, .04 * hips, -twist * .31),
            ("Head", -lean * .26, .08 * hips, -hips * .26 - twist * .20),
            ("Shoulder_L", lean * -.10, -twist * .13, twist * .12),
            ("Shoulder_R", lean * -.10, twist * .16, twist * .15),
        ):
            bone = self.bones[name]
            parent = (bone.parent.matrix @ bone.parent.bone.matrix_local.inverted()).to_quaternion()
            q = Euler(tuple(map(radians, (-pitch, roll, yaw))), "XYZ").to_quaternion()
            self.set_rotation(bone, parent @ q @ bone.bone.matrix_local.to_quaternion())
        placements = [self.foot_target(chain[2], patch, x, *track, center, spin)
                      for chain, patch, x, track in zip(self.legs, self.foot_patches, (.183, -.183), feet)]
        # Keep a planted foot reachable by shifting the pelvis, not extending or sliding the leg.
        correction = Vector((0, 0, 0))
        for _ in range(5):
            for (thigh, shin, _, _), (target, _, _, lift) in zip(self.legs, placements):
                delta = target - thigh.head - correction
                excess = delta.length - (thigh.length + shin.length - .009)
                if excess > 0:
                    correction += delta.normalized() * excess * (1 - ease(lift / .08))
        pelvis.location += (heading @ pelvis.bone.matrix_local.to_quaternion()).inverted() @ correction
        bpy.context.view_layer.update()
        for chain, patch, placement in zip(self.legs, self.foot_patches, placements):
            self.foot(chain, patch, *placement)
        targets = [Vector(wrist_l), Vector(wrist_r)]
        grip = 0.
        if clip.grip:
            a, b, c, d = clip.grip
            t = frame / clip.last
            grip = ease((t-a)/(b-a)) * (1 - ease((t-c)/(d-c)))
        for i in (1, 0):
            a, b, hand = self.arms[i]
            target = center + heading @ (targets[i] + Z * rise * .56) + correction
            handle = None
            if i == 1 and grip:
                left_shoulder = self.arms[0][0].head
                from_left = target - left_shoulder
                if from_left.length > .25:
                    target = target.lerp(left_shoulder + from_left.normalized() * .25, grip)
            elif i == 0 and grip:
                socket = self.bones[SOCKET]
                handle = socket.head - (socket.tail - socket.head).normalized() * .078
                target = target.lerp(handle - (handle - a.head).normalized() * hand.length * .5, grip)
            outward = (1., -1.)[i]
            pole = heading @ Vector((outward, .10 if clip.loop else .32, -.29 if clip.loop else -.53))
            self.solve(a, b, target, pole, 11, 147, heading, not clip.loop)
            neutral = self.rest_in_pose(hand).to_quaternion()
            if i == 1:
                axis = (hand.bone.matrix_local.inverted() @ self.bones[SOCKET].bone.matrix_local).to_quaternion() @ Vector((0, 1, 0))
                aim = heading @ Vector(blade).normalized()
                hand_y = neutral @ Vector((0, 1, 0))
                desired_y = (hand_y - aim * hand_y.dot(aim)).normalized()
                if desired_y.length < .01:
                    desired_y = aim.cross(heading @ Vector((outward, 0, 0))).normalized()
                rest_y = Vector((0, 1, 0))
                wanted = (self.axes(aim, desired_y) @ self.axes(axis, rest_y).transposed()).to_quaternion()
                swing = neutral.rotation_difference(wanted)
                if swing.w < 0:
                    swing.negate()
                q = neutral @ Quaternion(swing.axis, min(swing.angle, radians(75)))
                local = neutral.inverted() @ q
                if self.wrist is not None and not clip.loop:
                    if self.wrist.dot(local) < 0:
                        local.negate()
                    turn = self.wrist.rotation_difference(local).angle
                    local = self.wrist.slerp(local, min(1., .36 / max(turn, .001)))
                self.wrist = local
                self.set_rotation(hand, neutral @ local)
            else:
                direction = (target - b.head).normalized()
                if handle is not None:
                    direction = direction.lerp((handle - hand.head).normalized(), grip).normalized()
                self.aim(hand, direction)

    def bake(self, clip):
        self.elbows.clear()
        self.wrist = None
        self.rig.animation_data.use_nla = False
        action = bpy.data.actions.new(clip.name)
        action.use_fake_user = True
        self.rig.animation_data.action = action
        previous = {}
        for frame in range(clip.last + 1):
            bpy.context.scene.frame_set(frame)
            for bone in self.bones:
                bone.matrix_basis = Matrix.Identity(4)
            bpy.context.view_layer.update()
            self.pose(clip, frame)
            for bone in self.bones:
                if bone.name == SOCKET:
                    continue
                q = bone.rotation_quaternion
                if bone.name in previous and q.dot(previous[bone.name]) < 0:
                    q.negate()
                previous[bone.name] = q.copy()
                bone.keyframe_insert(data_path="rotation_quaternion", frame=frame, group=bone.name)
                if bone.name in {"Root", "Hips"}:
                    bone.keyframe_insert(data_path="location", frame=frame, group=bone.name)
        for curve in action.fcurves:
            for key in curve.keyframe_points:
                key.interpolation = "LINEAR"
        self.rig.animation_data.action = None
        print(f"{clip.name}: {clip.last + 1} samples, {clip.last/FPS:.3f} seconds", flush=True)
        return action


def attach_katana(rig, path, mesh_name):
    existing = set(bpy.context.scene.objects)
    bpy.ops.import_scene.fbx(filepath=str(path), use_anim=False)
    imported = set(bpy.context.scene.objects) - existing
    weapon = next((o for o in imported if o.type == "MESH" and o.name == mesh_name), None)
    if weapon is None:
        raise ValueError(f"No mesh {mesh_name!r} in {path}")
    source_transform = weapon.matrix_world.copy()
    for obj in imported - {weapon}:
        bpy.data.objects.remove(obj, do_unlink=True)
    to_grip = Matrix.Rotation(-math.pi / 2, 4, "X") @ Matrix.Translation((0, 0, .11))
    weapon.data.transform(to_grip @ source_transform)
    weapon.parent = rig
    weapon.parent_type = "BONE"
    weapon.parent_bone = SOCKET
    weapon.matrix_parent_inverse = Matrix.Identity(4)
    weapon.matrix_basis = Matrix.Translation((0, -rig.data.bones[SOCKET].length, 0))
    bpy.context.view_layer.update()


def clip_metadata(clip):
    entries = []
    for at, event_type, anchor in clip.events:
        frame = round(at * clip.last)
        entries.append(dict(frame=frame, time_sec=frame / FPS, event_type=event_type, vfx_anchor=anchor))
    return dict(name=clip.name, fps=FPS, frame_count=clip.last + 1, duration_sec=clip.last/FPS,
                loop=clip.loop, SkillEvents=entries)


def export(args):
    bpy.ops.wm.open_mainfile(filepath=str(args.input))
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 0, max(clip.last for clip in CLIPS)
    rig = next((obj for obj in scene.objects if obj.type == "ARMATURE" and SOCKET in obj.data.bones), None)
    if rig is None or rig.data.bones[SOCKET].parent is None or rig.data.bones[SOCKET].parent.name != "Hand_R":
        raise ValueError("Expected a Humanoid Master rig with Socket_Weapon_R parented to Hand_R")
    meshes = [obj for obj in scene.objects if obj.type == "MESH"
              and any(mod.type == "ARMATURE" and mod.object == rig for mod in obj.modifiers)]
    if not meshes:
        raise ValueError("No skinned mesh found for the Humanoid Master rig")
    attach_katana(rig, args.katana, args.katana_mesh)
    scene.render.fps, scene.render.fps_base = FPS, 1.
    rig.animation_data_clear()
    rig.animation_data_create()
    for bone in rig.pose.bones:
        bone.rotation_mode = "QUATERNION"
    performer = Performer(rig, meshes)
    for clip in CLIPS:
        action = performer.bake(clip)
        track = rig.animation_data.nla_tracks.new()
        track.name = clip.name
        track.strips.new(clip.name, 0, action).extrapolation = "NOTHING"
        anim_meta = clip_metadata(clip)
        for event in anim_meta["SkillEvents"]:
            action.pose_markers.new(event["event_type"]).frame = event["frame"]
    rig.animation_data.use_nla = True
    for track in rig.animation_data.nla_tracks:
        track.mute = True
    for bone in rig.pose.bones:
        bone.matrix_basis = Matrix.Identity(4)
    scene.frame_set(0)
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(args.output_blend))

    for track in rig.animation_data.nla_tracks:
        track.mute = False
    bpy.ops.export_scene.gltf(filepath=str(args.output_glb), export_format="GLB",
                              export_animation_mode="NLA_TRACKS", export_optimize_animation_size=False,
                              export_image_format="AUTO")
    scene.frame_set(0)
    for bone in rig.pose.bones:
        bone.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    bpy.ops.export_scene.fbx(filepath=str(args.output_fbx), object_types={"ARMATURE", "MESH"},
                             axis_forward="-Z", axis_up="Y", add_leaf_bones=False,
                             path_mode="COPY", embed_textures=True, bake_anim=True,
                             bake_anim_use_all_actions=False, bake_anim_use_nla_strips=True,
                             bake_anim_step=1., bake_anim_simplify_factor=0.)
    args.output_events.write_text(json.dumps(dict(fps=FPS, clips=list(map(clip_metadata, CLIPS))),
                                             indent=2) + "\n", encoding="utf-8")


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__)
    for option in ("input", "katana", "output-blend", "output-glb", "output-fbx", "output-events"):
        parser.add_argument(f"--{option}", type=Path, required=True)
    parser.add_argument("--katana-mesh", default="Mikhail_Katana")
    args = parser.parse_args(argv)
    for option in ("input", "katana"):
        path = getattr(args, option).expanduser().resolve()
        if not path.is_file():
            parser.error(f"--{option} does not name an existing file: {path}")
        setattr(args, option, path)
    for ext in ("blend", "glb", "fbx", "events"):
        option = f"output_{ext}"
        path = getattr(args, option).expanduser().resolve()
        suffix = "json" if ext == "events" else ext
        if path.suffix.lower() != f".{suffix}" or path in {args.input, args.katana}:
            parser.error(f"--output-{ext} requires a distinct .{suffix} path")
        path.parent.mkdir(parents=True, exist_ok=True)
        setattr(args, option, path)
    export(args)


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
