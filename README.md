# DEEPER

A survivors-like room crawler: Isaac-style rooms and floors, Halls of Torment-style hordes.
Godot 4.7 (standard, not .NET), GDScript, GL Compatibility renderer.

## Milestone 1 (this build)

One crypt room. Its doors seal and a 75-second horde pours in. When the timer
ends you kill whatever is left, the doors open and a reward altar rises.
One auto-aimed attack runs through a single pipeline, and items mutate it.

### Run it
1. Open Godot 4.7.x, **Import**, pick `project.godot` in this folder, then **Import & Edit**.
2. Press **F5** (Run Project). The first import takes a few seconds.

### Controls
| Action | Keyboard | Gamepad |
|---|---|---|
| Move | WASD / arrows | left stick |
| Pick a level-up gift | 1 / 2 / 3 or click | X / Y / B |
| Restart | R | Start |

Aiming and firing are automatic (nearest enemy in range).

Debug keys: **F1** Bone Fork, **F2** Eye of the Hunt, **F3** Grave Lightning, **F4** Black Ichor,
**F5** level up, **F6** god mode, **F7** end the horde timer, **F8** spawn 300 enemies.

### The loop
1. **Doors grind shut** (2.5 s), then iron bars slam down: **SURVIVE 1:15**.
2. Ghouls spawn just off-screen; crypt bats join at 10 s, grave brutes at 25 s.
   Every 20 s a bat swarm pours through the door furthest from you.
3. Item altars rise at 0:15, 0:38 and 1:00. Walk onto one to take its item.
4. Kills drop soul shards (XP). Each level pauses the game and offers 3 gifts.
5. Timer ends: **SLAY THE REMAINING**. Last kill: **ROOM CLEARED**, shards fly to you,
   a reward altar rises in the middle, doors open.
6. Walk into any open door to go one depth deeper (same room, +25% enemy HP
   and spawn rate, build kept). This stands in for M2's floor map.

### Mutation items (they stack)
| Item | Per stack | What you see |
|---|---|---|
| Bone Fork | +2 shards when a bolt hits | bolts burst into a ring of shards |
| Eye of the Hunt | +4 rad/s homing | bolts curve into enemies |
| Grave Lightning | +2 chain jumps | blue arcs jump between enemies |
| Black Ichor | +8 poison dps | enemies turn green and melt |

Every item also makes bolts 8% bigger and shifts their colour toward the item's colour.
Shards from Bone Fork carry poison and homing but don't chain or split again.

## Architecture
- `scripts/autoload/events.gd`: the signal bus. Systems talk through it.
- `scripts/core/stat_block.gd`: every player number. `final = (base + adds) * (1 + mults)`.
  Items (`ItemData`) and draft gifts (`UpgradeData`) are just lists of `StatModifier`.
- `scripts/attack/attack_pipeline.gd`: the one attack. **Fire** stage (aim, volley, spread)
  and **Hit** stage (damage, poison, chain, split). A new mutation is a stat key,
  one stage in the pipeline, and a `.tres` in `data/items/`.
- `scripts/enemies/enemy_swarm.gd`: enemies are rows in packed arrays, drawn with one
  MultiMesh, with a spatial hash (`spatial_hash.gd`) for separation, hits, homing and chains.
  No per-enemy nodes or physics.
- `scripts/attack/projectile_pool.gd`, `scripts/pickups/gem_pool.gd`: same pattern for bolts and shards.
- `scripts/core/room.gd`: room state machine (IDLE, SEALED, MOP_UP, CLEARED), walls and doors.
- Player = `Player` root and components: Health, Movement, AttackPipeline, Inventory, Experience.
- Tuning lives in `data/`: `characters/`, `attacks/`, `enemies/`, `items/`, `upgrades/`,
  `waves/crypt_wave.tres` (timer, spawn curve, mix, bursts, item times), `rooms/`.

## Tests
```
godot --headless --path . --import
godot --headless --path . --fixed-fps 60 res://tests/smoke_test.tscn   # exit 0 = pass
godot --path . --rendering-driver opengl3 --fixed-fps 60 res://tests/screenshot.tscn -- <out_dir>
```
The smoke test covers the room flow, auto-attack, XP and drafts, altar pickups, each mutation
and its stacking, mop-up and clear, door to depth 2, death, and 500 enemies with every item.
