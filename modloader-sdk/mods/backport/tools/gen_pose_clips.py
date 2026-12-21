"""Pose clips of the code-animated mobs, compiled from Java's own setupAnim (tools/java_anim_eval.py, symbolic mode).

  python3 -I mods/backport/tools/gen_pose_clips.py <client jar>

The Java model class runs with the render state's continuous inputs as Molang expressions (age, walk position / speed, head pitch / yaw) and the pose flags as
numbers; the clip of a pose is (Java's final part values in the pose) - (the same in the walking pose), the walking pose being what the always-on `limbs` /
`fly` clip already gives. Rotations leave in degrees on Bedrock axes (x, -y, -z), positions in (-x, -y, z), a hidden part as scale 0. Written into
animations/<mob>.animation.json as `animation.<mob>.pose_<name>` (rewritten on every run). The mod.json clip drives (state numbers of the mob scripts) are
POSES below.
"""
import json
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
MOD = HERE.parent
SDK = MOD.parent.parent
sys.path.insert(0, str(SDK / 'tools'))
sys.path.insert(0, str(HERE))
import java_anim_eval as jae   # noqa: E402
import audit_anim              # noqa: E402

E = jae.E
INPUTS = dict(walkAnimationPos=E('query.modified_distance_moved'), walkAnimationSpeed=E('query.modified_move_speed'), yRot=E('(-query.head_y_rotation)'),
              xRot=E('query.head_x_rotation'), ageInTicks=E('(query.life_time * 20)'), headRollAngle=0.0, speedValue=1.0)
LEG_MOTION = E('(query.life_time * 20 * 0.67)')   # FoxModel.legMotionPos grows by 0.67 each frame while faceplanted: per tick here
# mob -> {state number: (pose name, Java render-state flags)}; the numbers are the model states the mob scripts set (lce.entity_model_state)
POSES = {
    'fox': {1: ('sleep', dict(isSleeping=1)), 2: ('crouch', dict(isCrouching=1, crouchAmount=3.0, ageScale=1.0)), 3: ('pounce', dict(isPouncing=1)),
            4: ('sit', dict(isSitting=1)), 5: ('faceplant', dict(isFaceplanted=1))},
    'allay': {2: ('dance', dict(isDancing=1))},
    'bee': {1: ('ground', dict(isOnGround=1)), 2: ('roll', dict(rollAmount=1.0)), 3: ('angry', dict(isAngry=1))},
}
BASE = {'axolotl': dict(playingDeadFactor=E('query.factor0'), inWaterFactor=E('query.factor1'), onGroundFactor=E('query.factor2'), movingFactor=E('query.factor3')),
        'fox': dict(isSleeping=0, isCrouching=0, isSitting=0, isPouncing=0, isFaceplanted=0, crouchAmount=0.0, ageScale=1.0),
        'bee': dict(isOnGround=0, isAngry=0, hasStinger=1, rollAmount=0.0),
        'allay': dict(holdingAnimationProgress=E('query.factor0'), isDancing=0, isSpinning=0, spinningProgress=0.0)}
TO_DEG = 57.29578


def fmt(v):
    if isinstance(v, E):
        return v.s
    return round(float(v), 5)


def final(jar, mob, rest, flags):
    st = dict(INPUTS); st.update(BASE[mob]); st.update(flags)
    this_init = {'legMotionPos': LEG_MOTION} if mob == 'fox' else None
    r = jae.run_setup(jar, audit_anim.CLASSES[mob], st, rest, this_init)
    return dict(r.set)


def clip(jar, mob, flags, rest, absolute=False):
    base, pose = ({} if absolute else final(jar, mob, rest, {})), final(jar, mob, rest, flags)
    bones = {}
    for key in sorted(set(base) | set(pose), key=str):
        bone, field = key
        dflt = rest.get(bone, {}).get(field, 1.0 if field.endswith('Scale') else 1 if field == 'visible' else 0.0)
        b, p = base.get(key, dflt), pose.get(key, dflt)
        if field == 'visible':
            if bool(b) != bool(p):
                bones.setdefault(bone, {})['scale'] = [0, 0, 0] if not p else [1, 1, 1]
            continue
        d = p - b
        if not isinstance(d, E) and abs(d) < 1e-9:
            continue
        ch = bones.setdefault(bone, {})
        if field in ('xRot', 'yRot', 'zRot'):
            rot = ch.setdefault('rotation', [0, 0, 0])
            i = 'xRot yRot zRot'.split().index(field)
            deg = d * TO_DEG
            rot[i] = fmt(-deg if i else deg)
            if isinstance(deg, E) and i: rot[i] = E('(-%s)' % deg.s).s
        elif field in ('x', 'y', 'z'):
            pos = ch.setdefault('position', [0, 0, 0])
            i = 'x y z'.split().index(field)
            pos[i] = E('(-%s)' % d.s).s if isinstance(d, E) and i < 2 else fmt(-d if i < 2 else d)
    return bones


def axolotl(jar):
    """AdultAxolotlModel.setupAnim with the four blend factors as query.factor0..3 (playing dead, in water, on ground, moving), one always-on clip: the five poses
    blend exactly as in Java (the factors come from the mob script, lib/model_state.lua M.factor; Java eases them over 10 ticks with IN_OUT_SINE)."""
    rest = audit_anim.rest_pose(jar, audit_anim.CLASSES['axolotl'])
    path = MOD / 'animations' / 'axolotl.animation.json'
    doc = json.load(open(path))
    for name in list(doc['animations']):
        del doc['animations'][name]
    doc['animations']['animation.axolotl.blend'] = {'loop': True, 'bones': clip(jar, 'axolotl', {}, rest, absolute=True)}
    open(path, 'w').write(json.dumps(doc, indent=2, ensure_ascii=False) + '\n')
    print('axolotl', len(doc['animations']['animation.axolotl.blend']['bones']), 'bones')


def allay(jar):
    """AllayModel.setupAnim, one always-on clip (absolute values); query.factor0 = the holding-item animation progress 0..1 (lib/model_state.lua).
    Dancing is the pose clip driven by model state 2; the spin of the duplication is not driven."""
    rest = audit_anim.rest_pose(jar, audit_anim.CLASSES['allay'])
    path = MOD / 'animations' / 'allay.animation.json'
    doc = {'format_version': '1.8.0', 'animations': {}}
    doc['animations']['animation.allay.fly'] = {'loop': True, 'bones': clip(jar, 'allay', {}, rest, absolute=True)}
    for _state, (name, flags) in POSES['allay'].items():   # dance: state 2 (a playing jukebox / note block liking)
        doc['animations'][f'animation.allay.pose_{name}'] = {'loop': True, 'bones': clip(jar, 'allay', flags, rest)}
    open(path, 'w').write(json.dumps(doc, indent=2, ensure_ascii=False) + '\n')
    print('allay', {b: list(v) for b, v in doc['animations']['animation.allay.fly']['bones'].items()})


def main(jar):
    allay(jar)
    axolotl(jar)
    for mob, poses in POSES.items():
        if mob == 'allay':
            continue
        rest = audit_anim.rest_pose(jar, audit_anim.CLASSES[mob])
        path = MOD / 'animations' / f'{mob}.animation.json'
        doc = json.load(open(path))
        for name in [n for n in doc['animations'] if n.startswith(f'animation.{mob}.pose_')]:
            del doc['animations'][name]
        for state, (name, flags) in poses.items():
            doc['animations'][f'animation.{mob}.pose_{name}'] = {'loop': True, 'bones': clip(jar, mob, flags, rest)}
        open(path, 'w').write(json.dumps(doc, indent=2, ensure_ascii=False) + '\n')
        print(mob, {n: len(doc['animations'][f'animation.{mob}.pose_{n}']['bones']) for _, (n, _f) in poses.items()})


if __name__ == '__main__':
    main(sys.argv[1])
