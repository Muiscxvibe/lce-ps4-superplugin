# Sculk sensor and the vibration system (built: lib/vibrations.lua, updates/wild/sculk_sensor.lua)

Built as a Lua-side event bus over the hooks 1.95 has (no engine work): place / break, damage, death, containers, explosions,
lightning, projectile landings and a step every 1/0.6 blocks walked. Java's frequency table, 8 / 16 block range, travel
delay floor(distance), wool occlusion, strength max(1, 15 - floor(distance / range * 15)), 30 (10 calibrated) active and 10
cooldown ticks, comparator = frequency (the active block's variant). Sensors are learnt on placement and on their random
ticks (a minute or so after a load); the calibrated sensor reads the signal on any side (Java: its back). The design notes below
are the original plan.


Java: `GameEvent` plus `VibrationSystem`. A sensor listens within 8 blocks, ignores events occluded by wool, and activates
with a frequency of 1..15 by event type after a delay equal to the distance in ticks. Its output signal is that
frequency (the comparator reads the last one); the calibrated sensor filters by the signal on its back. 1.95 has no game
event system (the tracking rows say "none in 1.95").

## Groundwork
1. A mod-side event bus: `lce.game_event(type, x, y, z, entity)`, emitted from the hooks that exist: footsteps, block
   place and break (`LCE_EV_BLOCK_*`), item use, projectile landing (the arrow hit the target block uses), explosions,
   container open. Frequencies are Java's `VibrationSystem` table.
2. A per-world listener registry keyed by chunk and queried by radius. The sensor needs state (phase inactive, active or
   cooldown; last frequency; the pending vibration with its arrival tick).
3. The sensor as a block family of 16 members by power (the target block already does this with `redstone_signal[16]`
   and `comparator_output[16]`), with a scheduled reset (active 40 ticks, then cooldown 10).
4. Occlusion: walk the voxels between source and sensor and stop at a wool block (needs a wool tag).

## Blockers
A block entity without an inventory and the chunk listener registry live in the engine; they are the same blockers as the
crafter. Do the event bus first: it also serves observers (`c02.observers.sculk_sensor_interactions`) and the warden.
