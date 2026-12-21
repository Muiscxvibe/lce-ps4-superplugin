"""Code-driven animation audit: the committed clips of the mobs whose Java model animates in code (setupAnim) against Java's own maths.

  python3 -I mods/backport/tools/audit_anim.py <client jar> [--md out.md]

tools/java_anim_eval.py runs the Java model class's constructor and setupAnim on a JVM-subset interpreter for a scenario (a render-state
dict); the mod side evaluates the committed Bedrock clips the way models195 lm195_model_setup does (rest pose from the geometry + the
active clips' deltas, Bedrock -> Java axes: rotation (x, -y, -z), position (-x, -y, z)). Both are sampled over time, walk position / speed,
head yaw / pitch and age, and every part field (rotation, position, scale / visible) is compared. A scenario the mod cannot express (no clip
and no state for it) is a FAIL row with its measured difference, never a documented limit.
"""
import json
import math
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
MOD = HERE.parent
SDK = MOD.parent.parent
sys.path.insert(0, str(SDK / 'tools'))
import java_anim_eval as jae   # noqa: E402
import java_model_geo as jmg   # noqa: E402

M = 'net.minecraft.client.model.'
CLASSES = {
    'bee': M + 'animal.bee.AdultBeeModel', 'fox': M + 'animal.fox.AdultFoxModel', 'goat': M + 'animal.goat.GoatModel',
    'hoglin': M + 'monster.hoglin.HoglinModel', 'zoglin': M + 'monster.hoglin.HoglinModel', 'axolotl': M + 'animal.axolotl.AdultAxolotlModel',
    'bogged': M + 'monster.skeleton.BoggedModel', 'allay': M + 'animal.allay.AllayModel',
}
# per mob: scenarios = (name, Java render-state extras, mod state number or None). The mod plays `always` clips, `walk` / `idle` by speed, and
# `stateN` clips while the model state (lce.entity_model_state) is N, so a scenario names the state the mod's script would set.
SCEN = {
    'bee': [('flying', dict(isOnGround=0, isAngry=0, hasStinger=1, rollAmount=0.0), None),
            ('on the ground', dict(isOnGround=1, isAngry=0, hasStinger=1, rollAmount=0.0), 'ground'),
            ('angry flying', dict(isOnGround=0, isAngry=1, hasStinger=1, rollAmount=0.0), 'angry'),
            ('rolling (pollen)', dict(isOnGround=0, isAngry=0, hasStinger=1, rollAmount=1.0), 'roll'),
            ('stinger lost', dict(isOnGround=0, isAngry=0, hasStinger=0, rollAmount=0.0), (None, 1))],
    'fox': [('standing / walking', dict(), None),
            ('sleeping', dict(isSleeping=1), 'sleep'), ('crouching', dict(isCrouching=1, crouchAmount=3.0, ageScale=1.0), 'crouch'),
            ('pouncing', dict(isPouncing=1), 'pounce'), ('sitting', dict(isSitting=1), 'sit'),
            ('faceplanted', dict(isFaceplanted=1), 'faceplant')],
    'goat': [('standing / walking', dict(hasLeftHorn=1, hasRightHorn=1, rammingXHeadRot=0.0), None),
             ('ramming', dict(hasLeftHorn=1, hasRightHorn=1, rammingXHeadRot=0.5), 'ram'),
             ('no left horn', dict(hasLeftHorn=0, hasRightHorn=1, rammingXHeadRot=0.0), (None, 1)),
             ('no right horn', dict(hasLeftHorn=1, hasRightHorn=0, rammingXHeadRot=0.0), (None, 2))],
    'hoglin': [('standing / walking', dict(attackAnimationRemainingTicks=0), None),
               ('attacking (headbutt, 10 ticks)', dict(attackAnimationRemainingTicks=5), 'attack')],
    'axolotl': [('swimming', dict(inWaterFactor=1.0, movingFactor=1.0, onGroundFactor=0.0, playingDeadFactor=0.0), 'swim'),
                ('hovering in water', dict(inWaterFactor=1.0, movingFactor=0.0, onGroundFactor=0.0, playingDeadFactor=0.0), 'hover'),
                ('crawling on ground', dict(inWaterFactor=0.0, movingFactor=1.0, onGroundFactor=1.0, playingDeadFactor=0.0), 'crawl'),
                ('lying still on ground', dict(inWaterFactor=0.0, movingFactor=0.0, onGroundFactor=1.0, playingDeadFactor=0.0), 'lay'),
                ('playing dead', dict(inWaterFactor=1.0, movingFactor=0.0, onGroundFactor=0.0, playingDeadFactor=1.0), 'dead'),
                ('blending (every factor between 0 and 1)', dict(inWaterFactor=0.6, movingFactor=0.5, onGroundFactor=0.4, playingDeadFactor=0.25), None)],
    'bogged': [('standing / walking', dict(isAggressive=0, isSheared=0), None),
               ('aiming the bow', dict(isAggressive=1, isSheared=0, rightArmPose='BOW_AND_ARROW', leftArmPose='BOW_AND_ARROW'), 'aim'),
               ('sheared', dict(isAggressive=0, isSheared=1), (None, 1))],
}
SCEN['zoglin'] = SCEN['hoglin']
SAMPLES = [dict(age=a, pos=p, speed=s, yaw=y, pitch=pt, attack=at) for a in (0.0, 7.3, 31.0) for p in (0.0, 1.7) for s in (0.0, 0.6)
           for y, pt in ((0.0, 0.0), (35.0, -20.0)) for at in (0.15, 0.5, 0.85)]


def molang(expr, v):
    if isinstance(expr, (int, float)): return float(expr)
    e = re.sub(r'\bq\.', 'query.', str(expr))
    class Q: pass
    q = Q()
    for k, val in v.items(): setattr(q, k, val)
    class Mt:
        cos = staticmethod(lambda d: math.cos(math.radians(d))); sin = staticmethod(lambda d: math.sin(math.radians(d)))
        max = staticmethod(max); min = staticmethod(min); abs = staticmethod(abs); sqrt = staticmethod(math.sqrt)
        floor = staticmethod(math.floor); clamp = staticmethod(lambda a, lo, hi: max(lo, min(hi, a)))
    return float(eval(e, {'math': Mt, 'query': q, 'this': 0.0}))


def vec(x, v):
    if isinstance(x, (int, float)): return [float(x)] * 3
    return [molang(c, v) for c in x]


def rest_pose(jar, cls, method='createBodyLayer'):
    jmg.CURRENT.append(cls)
    parts = jmg.run(jmg.method_body(jmg.javap(jar, cls), method), jar)[0]
    jmg.CURRENT.pop()
    out = {}
    for p in parts:
        out[p.name] = {'x': p.offset[0], 'y': p.offset[1], 'z': p.offset[2], 'xRot': p.rot[0], 'yRot': p.rot[1], 'zRot': p.rot[2]}
    return out


def mod_clips(mob):
    anim = json.load(open(MOD / 'animations' / f'{mob}.animation.json'))['animations']
    ents = {e['key']: e for e in json.load(open(MOD / 'mod.json'))['entity_models']}
    clips = ents.get(f'backport:{mob}', {}).get('clips') or {}
    out = []
    for name, c in anim.items():
        drive = clips.get(name) or ('walk' if re.search(r'[._]walk$', name) else 'idle' if 'idle' in name else 'attack' if 'attack' in name else 'always')
        out.append((name, drive, c))
    return out


def mod_final(mob, clips, rest, mod_state, smp, extra_vars, aux=0.0):
    """{(bone, field): value} the mod's clips give for this sample: rest + deltas (Java axes)."""
    v = {'life_time': smp['age'] / 20.0, 'modified_distance_moved': smp['pos'], 'modified_move_speed': smp['speed'], 'head_x_rotation': smp['pitch'],
         'head_y_rotation': -smp['yaw'], 'anim_time': 0.0, 'attack_time': extra_vars.get('attack_time', 0.0), 'is_baby': 0.0, 'state': 0.0, 'aux': float(aux),
         'state_time': 0.95493 if mod_state == 'ram' else 0.0, 'pulse': 0.0}
    v.update({k: x for k, x in extra_vars.items() if k.startswith('factor')})
    delta, scale = {}, {}
    for name, drive, c in clips:
        if drive == 'always': w = 1.0
        elif drive == 'idle': w = 1.0 - smp['speed']
        elif drive == 'walk': w = smp['speed']
        elif drive == 'attack': w = 1.0 if mod_state == 'attack' else 0.0
        elif drive.startswith('state'): w = 1.0 if mod_state == (STATE_NAMES.get((mob, int(drive[5:])))) else 0.0
        else: w = 0.0
        if not w: continue
        for bone, ch in c['bones'].items():
            if 'rotation' in ch:
                r = vec(ch['rotation'], v)
                d = delta.setdefault(bone, {})
                for k, val in zip(('xRot', 'yRot', 'zRot'), (r[0], -r[1], -r[2])): d[k] = d.get(k, 0.0) + math.radians(val) * w
            if 'position' in ch:
                p = vec(ch['position'], v)
                d = delta.setdefault(bone, {})
                for k, val in zip(('x', 'y', 'z'), (-p[0], -p[1], p[2])): d[k] = d.get(k, 0.0) + val * w
            if 'scale' in ch:
                s = vec(ch['scale'], v)
                scale[bone] = s
    out = {}
    for bone, d in delta.items():
        for k, val in d.items(): out[(bone, k)] = rest.get(bone, {}).get(k, 0.0) + val
    for bone, s in scale.items():
        for k, val in zip(('xScale', 'yScale', 'zScale'), s): out[(bone, k)] = val
    return out


STATE_NAMES = {}   # (mob, n) -> scenario state name; filled from the clips' state numbers in `state_names`


def state_names(mob):
    """The scenario state a stateN clip stands for: fox sleep / crouch / pounce are states 1 / 2 / 3, axolotl play_dead 1, bogged aim 1."""
    mapping = {('bee', 1): 'ground', ('bee', 2): 'roll', ('bee', 3): 'angry', ('fox', 1): 'sleep', ('fox', 2): 'crouch', ('fox', 3): 'pounce', ('fox', 4): 'sit', ('fox', 5): 'faceplant',
               ('goat', 1): 'ram', ('axolotl', 1): 'dead', ('bogged', 1): 'aim'}
    STATE_NAMES.update(mapping)
    # model states of other scenarios (added with their clips): bee, goat, hoglin
    for (m, n), name in json.load(open(MOD / 'tools' / 'anim_states.json')).items() if (MOD / 'tools' / 'anim_states.json').exists() else []:
        STATE_NAMES[(m, n)] = name


def java_final(jar, mob, scen_extra, rest, smp):
    st = dict(walkAnimationPos=smp['pos'], walkAnimationSpeed=smp['speed'], yRot=smp['yaw'], xRot=smp['pitch'], ageInTicks=smp['age'],
              headRollAngle=0.0, speedValue=1.0)
    st.update(scen_extra)
    r = jae.run_setup(jar, CLASSES[mob], st, rest, {'legMotionPos': 0.67 * smp['age']} if mob == 'fox' else None)
    out = dict(r.set)
    if mob == 'bogged':   # the clothes overlay is the same model on its own (deformed) parts: its animation is the body's
        out.update({('g1_' + b, f): v for (b, f), v in r.set.items() if b != 'mushrooms'})
    out['_unknown'] = r.unknown
    return out


TOL = {'xRot': 0.004, 'yRot': 0.004, 'zRot': 0.004, 'x': 0.03, 'y': 0.03, 'z': 0.03, 'xScale': 0.01, 'yScale': 0.01, 'zScale': 0.01, 'visible': 0.5}


def audit(jar):
    """-> rows [(status, mob, scenario, detail)]"""
    rows = []
    for mob in CLASSES:
        state_names(mob)
        rest = rest_pose(jar, CLASSES[mob])
        clips = mod_clips(mob)
        for sname, extra, mstate in SCEN[mob]:
            mstate, maux = mstate if isinstance(mstate, tuple) else (mstate, 0)   # (model state name, query.aux value)
            worst = {}
            unknown = set()
            for smp in SAMPLES:
                ex = dict(extra)
                if mob in ('hoglin', 'zoglin') and mstate == 'attack': ex['attackAnimationRemainingTicks'] = 10.0 * (1.0 - smp['attack'])   # Java counts 10 -> 0, the mod's attack_time runs 0 -> 1
                if mob == 'bogged': ex['speedValue'] = 1.0
                jf = java_final(jar, mob, ex, rest, smp)
                unknown |= jf.pop('_unknown')
                mf = mod_final(mob, clips, rest, mstate, smp, {'attack_time': smp['attack'], 'factor0': extra.get('playingDeadFactor', 0.0), 'factor1': extra.get('inWaterFactor', 0.0),
                                                  'factor2': extra.get('onGroundFactor', 0.0), 'factor3': extra.get('movingFactor', 0.0)}, maux)
                keys = set(jf) | set(mf)
                for (bone, field) in keys:
                    base = rest.get(bone, {}).get(field, 1.0 if field.endswith('Scale') else 0.0)
                    jv = jf.get((bone, field), base)
                    if field == 'visible': jv = 1.0 if jv else 0.0
                    mv = mf.get((bone, field), base)
                    if field == 'visible': mv = 1.0 if mf.get((bone, 'xScale'), 1.0) else 0.0
                    if field.endswith('Scale') and (bone, 'visible') in jf: continue
                    dv = abs(jv - mv)
                    if dv > TOL[field] and dv > worst.get((bone, field), (0, 0, 0))[0]: worst[(bone, field)] = (dv, jv, mv)
            if worst:
                top = sorted(worst.items(), key=lambda kv: -kv[1][0])[:3]
                detail = '; '.join(f'{b}.{f}: Java {jv:.3f}, mod {mv:.3f}' for (b, f), (dv, jv, mv) in top) + (f' (+{len(worst) - 3} more)' if len(worst) > 3 else '')
                rows.append(('FAIL', mob, sname, detail))
            else:
                rows.append(('PASS', mob, sname, 'rotation / position / scale of every part within tolerance over %d samples' % len(SAMPLES)))
            if unknown: rows.append(('NOTE', mob, sname, 'interpreter skipped: ' + ', '.join(sorted(unknown))))
    return rows


if __name__ == '__main__':
    jar = sys.argv[1]
    rows = audit(jar)
    for r in rows: print(*r, sep=' | ')
    sys.exit(1 if any(r[0] == 'FAIL' for r in rows) else 0)
