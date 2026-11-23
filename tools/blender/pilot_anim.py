# The pilot's rig, clips, preview sheet and export, shared by the build scripts that make a pilot body
# (pilot.py models one; pilot_scan.py takes a scanned one): bones named as the game expects, keyed at
# 30 fps, exported to godot/art/pilot.glb with the body as "Pilot".
import math

import bpy
from mathutils import Matrix, Vector

SIDES = ((1, "L"), (-1, "R"))
FPS = 30


def link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def select_only(obj):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def make_rig(J):
    """The armature from joint positions `J` (name -> point; see BONES for the names)."""
    arm_data = bpy.data.armatures.new("Rig")
    rig = link(bpy.data.objects.new("Rig", arm_data))
    select_only(rig)
    bpy.ops.object.mode_set(mode="EDIT")
    BONES = {"Hips": ("hips", "spine", None), "Spine": ("spine", "chest", "Hips"), "Chest": ("chest", "neck", "Spine"),
             "Neck": ("neck", "head", "Chest"), "Head": ("head", "head_top", "Neck")}
    for _x, s in SIDES:
        BONES.update({
            "UpperArm." + s: ("shoulder." + s, "elbow." + s, "Chest"),
            "LowerArm." + s: ("elbow." + s, "wrist." + s, "UpperArm." + s),
            "Hand." + s: ("wrist." + s, "hand." + s, "LowerArm." + s),
            "UpperLeg." + s: ("thigh." + s, "knee." + s, "Hips"),
            "LowerLeg." + s: ("knee." + s, "ankle." + s, "UpperLeg." + s),
            "Foot." + s: ("ankle." + s, "toe." + s, "LowerLeg." + s),
        })
    for name, (a, b, parent) in BONES.items():
        e = arm_data.edit_bones.new(name)
        e.head = J[a]
        e.tail = J[b]
        if parent:
            e.parent = arm_data.edit_bones[parent]
            e.use_connect = name.startswith(("Lower", "Hand", "Foot", "Spine", "Chest", "Neck", "Head"))
    bpy.ops.armature.select_all(action="SELECT")
    bpy.ops.armature.calculate_roll(type="GLOBAL_POS_Y")
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


# How fast godot/game/player/player.gd moves the pilot (m/s): the gaits are timed so that at these
# speeds a planted foot keeps pace with the ground instead of skating.
WALK_SPEED = 5.0
RUN_SPEED = 8.5


def smooth(k):
    k = min(1.0, max(0.0, k))
    return k * k * (3 - 2 * k)


def hermite(a, b, da, db, k):
    """From `a` to `b` as `k` runs 0 to 1, leaving at rate `da` and arriving at rate `db`."""
    return (2 * k ** 3 - 3 * k ** 2 + 1) * a + (k ** 3 - 2 * k ** 2 + k) * da + (-2 * k ** 3 + 3 * k ** 2) * b + (k ** 3 - k ** 2) * db


def beats(keys, f):
    """The value at frame `f` of [(frame, value)] keys, eased between them."""
    f = min(keys[-1][0], max(keys[0][0], f))
    for (fa, a), (fb, b) in zip(keys, keys[1:]):
        if fa <= f <= fb:
            return a + (b - a) * smooth((f - fa) / (fb - fa))
    raise ValueError("frame %s is off the keys" % f)


def add_actions(rig, rest):
    """The game's clips — Idle, Walk, Run, Swing, Jump, Block, Dash, the four hits, Stumble, Collapse, GetUp
    and Patch — on `rig`. `rest` (bone -> degrees) is
    the pose every clip starts from: it brings the modelled arms in to hang at the sides, and the clips'
    arm angles are added to it. Each clip is posed frame by frame — the body and arms directly, each
    leg by IK reaching for where its foot should be, so planted feet stay put — then baked to plain
    bone keys at 30 fps. Bones turn about their own axes: X tips them (negative swings a limb forward,
    leans the spine forward), Y twists, Z tilts sideways."""
    bpy.context.scene.render.fps = FPS
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"
    bones = rig.data.bones
    feet, legs, helpers = {}, {}, []
    for _x, s in SIDES:
        hip, knee = bones["UpperLeg." + s].head_local, bones["LowerLeg." + s].head_local
        ankle, toe = bones["Foot." + s].head_local, bones["Foot." + s].tail_local
        legs[s] = {"hip": hip.copy(), "ankle": ankle.copy(), "toe": toe.copy(),
                   "reach": 0.985 * ((knee - hip).length + (ankle - knee).length)}
        # The foot's target: where the ankle goes (IK on the shin, the knee kept pointing forward) and
        # how the foot turns (copied).
        target = link(bpy.data.objects.new("FootTarget." + s, None))
        target.rotation_mode = "QUATERNION"
        pole = link(bpy.data.objects.new("KneePole." + s, None))
        pole.location = knee + Vector((0, -1.0, 0))
        ik = rig.pose.bones["LowerLeg." + s].constraints.new("IK")
        ik.target, ik.pole_target, ik.pole_angle, ik.chain_count = target, pole, math.radians(-90), 2
        rig.pose.bones["Foot." + s].constraints.new("COPY_ROTATION").target = target
        feet[s] = target
        helpers += [target, pole]

    def foot(s, at, heel=0.0):
        """The ankle at `at`, the heel raised `heel` degrees (negative raises the toe)."""
        return at, Matrix.Rotation(math.radians(heel), 3, "X") @ bones["Foot." + s].matrix_local.to_3x3()

    def rolled(s, heel):
        """The ankle from the toe tip with the foot rolled up `heel` degrees about it."""
        return Matrix.Rotation(math.radians(heel), 3, "X") @ (legs[s]["ankle"] - legs[s]["toe"])

    def stand(s, forward=0.0, lift=0.0):
        """A foot flat where it stands at rest, moved `forward` and raised `lift`."""
        return foot(s, legs[s]["ankle"] + Vector((0, -forward, lift)))

    def key(frame, pose):
        """Pose the rig and the foot targets as `pose` says and key them at `frame`: local rotations
        (degrees) by bone, the arms' on top of `rest`; "lift" moves the hips (metres, armature axes);
        "feet" places each foot (ankle point and turn)."""
        hips = rig.pose.bones["Hips"]
        hips.location = hips.bone.matrix_local.to_3x3().inverted() @ Vector(pose.get("lift", (0, 0, 0)))
        hips.keyframe_insert("location", frame=frame)
        for pb in rig.pose.bones:
            x, y, z = (a + b for a, b in zip(rest.get(pb.name, (0, 0, 0)), pose.get(pb.name, (0, 0, 0))))
            pb.rotation_euler = (math.radians(x), math.radians(y), math.radians(z))
            pb.keyframe_insert("rotation_euler", frame=frame)
        for _x, s in SIDES:
            at, turn = pose["feet"][s]
            feet[s].location = at
            feet[s].rotation_quaternion = turn.to_quaternion()
            feet[s].keyframe_insert("location", frame=frame)
            feet[s].keyframe_insert("rotation_quaternion", frame=frame)

    def clip(name, frames, at):
        """Bake `at(t)` (t runs 0 to 1 over `frames` frames; a loop's t=1 is its t=0) as action `name`."""
        keys = bpy.data.actions.new(name + "Keys")
        rig.animation_data_create()
        rig.animation_data.action = keys
        for t in feet.values():
            t.animation_data_create()
            t.animation_data.action = bpy.data.actions.new(name + t.name)
        for f in range(frames + 1):
            key(1 + f, at(f / frames))
        select_only(rig)
        bpy.ops.object.mode_set(mode="POSE")
        bpy.ops.nla.bake(frame_start=1, frame_end=frames + 1, only_selected=False, visual_keying=True,
                         clear_constraints=False, use_current_action=False, bake_types={"POSE"})
        bpy.ops.object.mode_set(mode="OBJECT")
        act = rig.animation_data.action
        act.name = name
        act.use_fake_user = True
        rig.animation_data.action = None
        bpy.data.actions.remove(keys)
        for t in feet.values():
            bpy.data.actions.remove(t.animation_data.action)

    def gait(speed, frames, drop, bob, kick, lean, arms, elbows, twist):
        """A running gait at `speed`, a stride (two steps) every `frames`: the hips run `drop` lower than
        standing and bob `bob`, lowest as a foot passes under them; a planted foot rides back at the
        ground's speed and rolls off its toe, a free one kicks up `kick` behind and reaches forward to
        land. The body leans `lean` degrees, the arms swing `arms` degrees with the elbows bent
        `elbows`, the hips twist `twist` degrees and the shoulders counter them."""
        period = frames / FPS
        roll = 40.0
        lo = legs["L"]
        hips = lo["hip"].z - drop
        # The ankle's reach from the lowered hips: in front, landing flat; behind, rolled onto the toe.
        land = 0.96 * math.sqrt(lo["reach"] ** 2 - (hips - lo["ankle"].z) ** 2)
        lifted = rolled("L", roll)
        push = 0.96 * math.sqrt(lo["reach"] ** 2 - (hips - lo["toe"].z - lifted.z) ** 2)
        # The toe tip's track while planted, forward of the hips (it leads the ankle by the foot's length).
        toe_land = land + (lo["ankle"].y - lo["toe"].y)
        toe_off = -push + lifted.y
        stance = (toe_land - toe_off) / (speed * period)
        assert 0.1 < stance < 0.5, "%.1f m/s over %d frames keeps a foot down %.2f of the stride" % (speed, frames, stance)

        def at(t):
            pose = {"feet": {}}
            for x, s, phase in ((1, "L", 0.0), (-1, "R", 0.5)):
                u = (t - phase) % 1.0
                track = legs[s]["toe"].x * 0.7
                if u < stance:
                    k = u / stance
                    toe = Vector((track, -(toe_land - (toe_land - toe_off) * k), legs[s]["toe"].z))
                    heel = roll * smooth((k - 0.45) / 0.55)
                    pose["feet"][s] = foot(s, toe + rolled(s, heel), heel)
                else:
                    # Off the toe it carries on back a little, kicks up, swings through, and pulls back
                    # to meet the ground at near its speed, so it lands without skidding.
                    k = (u - stance) / (1 - stance)
                    start = Vector((track, -toe_off, legs[s]["toe"].z)) + rolled(s, roll)
                    end = Vector((track + legs[s]["ankle"].x - legs[s]["toe"].x, -land, legs[s]["ankle"].z))
                    ground = speed * period * (1 - stance)
                    ankle = start.lerp(end, smooth(k))
                    ankle.y = -hermite(-start.y, -end.y, -0.5 * ground, -0.6 * ground, k)
                    ankle.z += kick * math.sin(math.pi * k ** 0.7) ** 1.3
                    heel = roll * (1 - smooth(k / 0.35)) - 12 * math.sin(math.pi * smooth((k - 0.2) / 0.8))
                    pose["feet"][s] = foot(s, ankle, heel)
            # The hips are lowest as a foot passes under them and highest in flight, swayed over the
            # planted foot; they turn the free leg's side forward, and the arms swing against the legs.
            low = math.cos(4 * math.pi * (t - stance / 2))
            over = math.cos(2 * math.pi * (t - stance / 2))
            swing = math.cos(2 * math.pi * t)
            pose["lift"] = (0.012 * over, 0, -drop - bob * low)
            pose["Hips"] = (-lean * 0.3, -twist * swing, -2.5 * over)
            pose["Spine"] = (-lean * 0.4, 0.9 * twist * swing, 1.5 * over)
            pose["Chest"] = (-lean * 0.3, 0.9 * twist * swing, 1.0 * over)
            # The head holds steady, taking back the lean and the shoulders' turn.
            pose["Neck"] = (lean * 0.5, -0.5 * twist * swing, 0)
            pose["Head"] = (lean * 0.5, -0.3 * twist * swing, 0)
            for x, s in SIDES:
                ahead = -x * swing
                pose["UpperArm." + s] = (-arms * ahead - 6, 0, 0)
                pose["LowerArm." + s] = (-elbows - 10 * ahead, 0, 0)
            return pose
        return at

    clip("Walk", 20, gait(WALK_SPEED, 20, drop=0.06, bob=0.022, kick=0.3, lean=7, arms=30, elbows=80, twist=8))
    clip("Run", 16, gait(RUN_SPEED, 16, drop=0.08, bob=0.025, kick=0.42, lean=14, arms=50, elbows=92, twist=11))

    def slip(name, speed):
        """The fastest a toe tip down on the ground slides (m/s) in clip `name`, the body moving at `speed`,
        and how many frames a toe stays down."""
        act = bpy.data.actions[name]
        rig.animation_data.action = act
        first, last = (int(f) for f in act.frame_range)
        worst, held, before = 0.0, 0, {}
        for f in range(first, last + 1):
            bpy.context.scene.frame_set(f)
            for _x, s in SIDES:
                toe = rig.pose.bones["Foot." + s].tail + Vector((0, -speed * (f - first) / FPS, 0))
                down = toe.z < legs[s]["toe"].z + 0.005
                if down and before.get(s):
                    worst = max(worst, (toe - before[s]).xy.length * FPS)
                    held += 1
                before[s] = toe if down else None
        rig.animation_data.action = None
        return worst, held


    def idle(t):
        """Breathing twice a loop, the weight easing from foot to foot, a slow look about."""
        breath = math.sin(4 * math.pi * t)
        sway = math.sin(2 * math.pi * t)
        look = math.sin(2 * math.pi * t + 1.2)
        return {"lift": (0.018 * sway, 0, -0.012 + 0.003 * breath), "feet": {s: stand(s) for _x, s in SIDES},
                "Hips": (0, 0, -1.5 * sway), "Spine": (1.0 * breath, 0, 1.0 * sway), "Chest": (1.2 * breath, 0, 0.5 * sway),
                "Neck": (-0.5 * breath, 5 * look, 0), "Head": (0, 2 * look, 0),
                "UpperArm.L": (-1.5 * breath, 0, -1.5 * breath), "UpperArm.R": (-1.5 * breath, 0, 1.5 * breath)}

    clip("Idle", 80, idle)

    # The swing, beat by beat (frame, value): ready at 1, coiled at 6, the tool lands at 10, follows
    # through to 13 and is back at 17. The hips lead, the chest follows and the arm comes last, like a
    # whip. Turning about Y: positive brings the right shoulder forward.
    SWING = {
        "hips": [(1, 0), (6, -16), (8, -4), (10, 14), (13, 16), (17, 0)],
        "chest": [(1, 0), (6, -11), (8, -8), (10, 6), (13, 11), (17, 0)],
        "lean": [(1, 0), (6, 5), (9, -8), (10, -14), (13, -12), (17, 0)],
        "shoulder": [(1, 0), (6, -155), (8, -125), (10, -70), (13, -30), (17, 0)],
        "out": [(1, 0), (6, -35), (9, -15), (13, 8), (17, 0)],
        "elbow": [(1, 0), (6, -120), (8, -112), (10, -15), (13, -30), (17, 0)],
        "guide": [(1, 0), (5, -45), (8, -40), (11, 15), (17, 0)],
        "step": [(1, 0), (6, 0.04), (10, 0.22), (13, 0.2), (17, 0)],
        "dip": [(1, 0), (6, 0.01), (10, -0.06), (13, -0.05), (17, 0)],
    }

    def swing(t):
        """The body coils and cocks the tool back behind the head, then the hips lead the cut down onto
        what's in front, the front foot stepping in, and it eases back to stand."""
        f = 1 + 16 * t
        b = {k: beats(v, f) for k, v in SWING.items()}
        return {"lift": (0, -0.3 * b["step"], b["dip"]), "feet": {"L": stand("L", b["step"]), "R": stand("R")},
                "Hips": (0.3 * b["lean"], b["hips"], 0), "Spine": (0.4 * b["lean"], b["chest"], 0),
                "Chest": (0.3 * b["lean"], b["chest"], -0.2 * b["hips"]),
                # The head keeps its eyes on the target.
                "Neck": (-0.5 * b["lean"], -0.6 * (b["hips"] + 2 * b["chest"]), 0), "Head": (-0.3 * b["lean"], 0, 0),
                "UpperArm.R": (b["shoulder"], 0, b["out"]), "LowerArm.R": (b["elbow"], 0, 0),
                "UpperArm.L": (b["guide"], 0, 0.6 * b["guide"]), "LowerArm.L": (0.8 * b["guide"], 0, 0)}

    clip("Swing", 16, swing)

    def block(t):
        """Guard up: forearms raised before the face, crouched on a staggered stance, breathing."""
        breath = math.sin(2 * math.pi * t)
        return {"lift": (0, 0.02, -0.07 + 0.004 * breath), "feet": {"L": stand("L", 0.14), "R": stand("R", -0.1)},
                "Hips": (0, -8, 0), "Spine": (-8 + breath, 6, 0), "Chest": (-4, 4, 0), "Neck": (10, -8, 0),
                "UpperArm.R": (-78, 0, -14), "LowerArm.R": (-100 - 3 * breath, 0, 0),
                "UpperArm.L": (-72, 0, 14), "LowerArm.L": (-105 - 3 * breath, 0, 0)}

    clip("Block", 30, block)

    def jump(t):
        """In the air: knees drawn up, one leg ahead, arms out for balance, drifting a little."""
        drift = math.sin(2 * math.pi * t)
        return {"lift": (0, 0, 0.02 * drift),
                "feet": {"L": stand("L", 0.2 + 0.03 * drift, 0.32 + 0.02 * drift), "R": stand("R", -0.12 - 0.03 * drift, 0.22)},
                "Spine": (-6, 0, 0), "Chest": (-4, 0, 0), "Neck": (8, 0, 0),
                "UpperArm.L": (-25 + 5 * drift, 0, -35), "UpperArm.R": (-15 - 5 * drift, 0, 35),
                "LowerArm.L": (-40, 0, 0), "LowerArm.R": (-30, 0, 0)}

    clip("Jump", 30, jump)

    def dash(t):
        """The suit's boost dodge: the pack fires and the pilot skids low across the ground, front foot
        reaching, back leg trailing, leaning into it with the arms swept back, then rises to stand."""
        k = math.sin(math.pi * min(1.0, t * 1.15)) ** 0.6
        return {"lift": (0, 0.04 * k, -0.2 * k),
                "feet": {"L": stand("L", 0.3 * k), "R": stand("R", -0.34 * k, 0.04 * k)},
                "Hips": (-22 * k, 0, 0), "Spine": (-14 * k, 0, 0), "Chest": (-8 * k, 0, 0),
                "Neck": (26 * k, 0, 0), "Head": (12 * k, 0, 0),
                "UpperArm.L": (38 * k, 0, -18 * k), "UpperArm.R": (38 * k, 0, 18 * k),
                "LowerArm.L": (-35 * k, 0, 0), "LowerArm.R": (-35 * k, 0, 0)}

    clip("Dash", 12, dash)

    # Reactions. A blow lands at frame 3 and the body rides it out by frame 13. From the front it's
    # knocked back, from behind pitched forward, from a side shoved the other way; a foot steps to catch it.
    JOLT = [(1, 0), (3, 1), (6, 0.55), (13, 0)]

    def hit(back, left):
        """A blow pushing the body `back` (+1 back, -1 forward) and `left` (+1 to its left, -1 right)."""
        def at(t):
            k = beats(JOLT, 1 + 12 * t)
            catch = {"L": stand("L"), "R": stand("R")}
            if back:
                s = "R" if back > 0 else "L"
                catch[s] = stand(s, -0.16 * back * k)
            else:
                s = "L" if left > 0 else "R"
                catch[s] = foot(s, legs[s]["ankle"] + Vector((0.12 * left * k, 0, 0)))
            return {"lift": (0.05 * left * k, 0.05 * back * k, -0.04 * k), "feet": catch,
                    "Hips": (6 * back * k, 0, 4 * left * k), "Spine": (12 * back * k, 0, 9 * left * k),
                    "Chest": (8 * back * k, 0, 6 * left * k), "Neck": (12 * back * k, 0, -6 * left * k),
                    "Head": (6 * back * k, 0, 0),
                    "UpperArm.L": (-22 * back * k, 0, 18 * k), "UpperArm.R": (-22 * back * k, 0, -18 * k),
                    "LowerArm.L": (-25 * k, 0, 0), "LowerArm.R": (-25 * k, 0, 0)}
        return at

    clip("HitFront", 12, hit(1, 0))
    clip("HitBack", 12, hit(-1, 0))
    clip("HitLeft", 12, hit(0, -1))
    clip("HitRight", 12, hit(0, 1))

    # The guard smashed open: the arms fly up and out of the block, the body reels back two steps and
    # finds its feet again.
    STUMBLE = {"k": [(1, 0), (3, 1), (10, 0.8), (18, 0.3), (25, 0)],
               "l": [(1, 0), (5, -0.22), (12, -0.22), (25, 0)],
               "r": [(1, 0), (8, 0.0), (12, -0.3), (16, -0.26), (25, 0)]}

    def stumble(t):
        f = 1 + 24 * t
        k, l_step, r_step = beats(STUMBLE["k"], f), beats(STUMBLE["l"], f), beats(STUMBLE["r"], f)
        return {"lift": (0, 0.1 * k, -0.06 * k), "feet": {"L": stand("L", l_step, 0.06 * k), "R": stand("R", r_step)},
                "Hips": (10 * k, 0, 0), "Spine": (18 * k, 0, 0), "Chest": (10 * k, 0, 0), "Neck": (16 * k, 0, 0),
                "UpperArm.L": (-110 * k, 0, 40 * k), "UpperArm.R": (-110 * k, 0, -40 * k),
                "LowerArm.L": (-30 * k, 0, 0), "LowerArm.R": (-30 * k, 0, 0)}

    clip("Stumble", 24, stumble)

    # Falling: the knees go, the body folds over them and the arms drop; the game tips the whole body
    # down onto the ground. It ends kneeling, folded, and holds there.
    def kneel(k):
        return {"lift": (0, 0.05 * k, -0.5 * k), "feet": {"L": stand("L", 0.16 * k), "R": stand("R", -0.12 * k, 0.0)},
                "Hips": (-20 * k, 0, 0), "Spine": (-22 * k, 0, 0), "Chest": (-10 * k, 0, 0), "Neck": (-10 * k, 0, 0),
                "Head": (-8 * k, 0, 0), "UpperArm.L": (-25 * k, 0, -10 * k), "UpperArm.R": (-25 * k, 0, 10 * k),
                "LowerArm.L": (-20 * k, 0, 0), "LowerArm.R": (-20 * k, 0, 0)}

    clip("Collapse", 20, lambda t: kneel(smooth(t)))

    # Getting up: from the kneel, one hand on the knee, then pushing up to stand.
    def get_up(t):
        k = 1.0 - smooth(max(0.0, (t - 0.35) / 0.65))
        p = kneel(k)
        p["UpperArm.R"] = (-45 * k, 0, 10 * k)
        p["LowerArm.R"] = (-60 * k, 0, 0)
        return p

    clip("GetUp", 36, get_up)

    # Sealing a crack: the head turns down to it, the right forearm held up, the left hand brings the
    # patch across and presses it on, smoothing it twice.
    def patch(t):
        reach = smooth(min(1.0, t * 3.0)) * (1.0 - smooth(max(0.0, (t - 0.8) / 0.2)))
        rub = math.sin(4 * math.pi * t) * reach
        return {"lift": (0, 0, -0.02 * reach), "feet": {s: stand(s) for _x, s in SIDES},
                "Spine": (-6 * reach, -8 * reach, 0), "Chest": (-4 * reach, -6 * reach, 0),
                "Neck": (-22 * reach, 18 * reach, 0), "Head": (-10 * reach, 8 * reach, 0),
                "UpperArm.R": (-45 * reach, 0, -10 * reach), "LowerArm.R": (-95 * reach, 0, 0),
                "UpperArm.L": ((-55 + 6 * rub) * reach, 0, -30 * reach), "LowerArm.L": ((-100 + 8 * rub) * reach, 0, 0)}

    clip("Patch", 45, patch)

    # The baked keys stand on their own: the IK and its targets go.
    for _x, s in SIDES:
        for name in ("LowerLeg." + s, "Foot." + s):
            pb = rig.pose.bones[name]
            for c in list(pb.constraints):
                pb.constraints.remove(c)
    for o in helpers:
        bpy.data.objects.remove(o)
    for name, speed in (("Walk", WALK_SPEED), ("Run", RUN_SPEED)):
        worst, held = slip(name, speed)
        assert held >= 4 and worst < 0.1, "%s at %.1f m/s: toes down %d frames, sliding up to %.2f m/s" % (name, speed, held, worst)
        print("%s: toes planted %d frames, sliding at most %.3f m/s at %.1f m/s" % (name, held, worst, speed))


def show_action(rig, spec):
    """Pose `rig` at "Action:frame"."""
    rig.animation_data.action = bpy.data.actions[spec.split(":")[0]]
    bpy.context.scene.frame_set(int(spec.split(":")[1]))


def preview(out_dir, floor_material):
    """A turntable sheet: front, three-quarter, side, back, chest and face views, key and rim lit."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 40
    scene.render.resolution_x = 540
    scene.render.resolution_y = 760
    scene.view_settings.view_transform = "AgX"
    world = bpy.data.worlds.new("Sky")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.42, 0.36, 0.32, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.5
    scene.world = world
    bpy.ops.mesh.primitive_plane_add(size=8)
    floor = bpy.context.active_object
    floor.data.materials.append(floor_material)
    sun = link(bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN")))
    sun.data.energy = 3.5
    sun.data.angle = math.radians(8)
    sun.rotation_euler = (math.radians(45), 0, math.radians(-35))
    rim = link(bpy.data.objects.new("Rim", bpy.data.lights.new("Rim", "AREA")))
    rim.data.energy = 120
    rim.data.size = 2.0
    rim.location = (-1.5, 2.5, 2.4)
    rim.rotation_euler = (Vector((0, 0, 1.0)) - rim.location).to_track_quat("-Z", "Y").to_euler()
    cam = link(bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")))
    cam.data.lens = 60
    scene.camera = cam
    for view, at in (("front", (0.0, -3.6, 1.15)), ("three_quarter", (2.4, -2.7, 1.25)), ("side", (3.6, 0.0, 1.15)),
                     ("back", (-0.6, 3.6, 1.2)), ("closeup", (0.7, -1.35, 1.6)), ("face", (0.22, -0.62, 1.69))):
        cam.location = at
        target = Vector((0, 0, {"closeup": 1.55, "face": 1.66}.get(view, 0.92)))
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = "%s/%s.png" % (out_dir, view)
        bpy.ops.render.render(write_still=True)


def export(rig, meshes, path, image_format="JPEG"):
    select_only(rig)
    for m in meshes:
        m.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_apply=True, export_animations=True,
                              export_animation_mode="ACTIONS", export_image_format=image_format)
    print("wrote", path)
