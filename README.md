# DEEPER

A survivors-like room crawler: Isaac-style rooms and floors, Halls of Torment-style hordes.
Godot 4.7 (standard, not .NET), GDScript, GL Compatibility renderer.

## Milestone 2 (this build)

One full floor: **The Crypt**. 8-12 rooms on an Isaac-style map, a minimap,
doors between rooms, a boss lair at the far end, win and lose screens, restart.

### Run it
1. Open Godot 4.7.x, **Import**, pick `project.godot` in this folder, then **Import & Edit**.
2. Press **F5** (Run Project). The first import takes a few seconds.

### Controls
| Action | Keyboard | Gamepad |
|---|---|---|
| Move | WASD / arrows | left stick |
| Pick a level-up gift | 1 / 2 / 3 or click | X / Y / B |
| Restart (new floor) | R | Start |

Aiming and firing are automatic (nearest enemy in range).

Debug keys: **F1** Bone Fork, **F2** Eye of the Hunt, **F3** Grave Lightning, **F4** Black Ichor,
**F5** level up, **F6** god mode, **F7** end the horde timer, **F8** spawn 300 enemies,
**F9** clear this room (in the lair: kill the boss), **F10** clear every combat room and jump next to the boss.

### The floor
- Every run generates a new floor (the seed shows bottom-right and on the end screens).
- **Start room** (vestibule): calm, doors open.
- **Combat rooms**: walk in, the doors grind shut, **SURVIVE 0:40**, then slay the rest.
  One item altar rises mid-horde. Clearing heals 20% HP and has a 30% chance of a reward altar.
  Each combat room you've cleared makes new ones tougher (+15% enemy HP, +7% spawn rate).
- **Reliquary** (gold door, gold diamond on the map): a free relic, no fight.
- **Warden's lair** (red skull door, skull on the map): always the dead end furthest from the start.
- Cleared rooms stay cleared. Walk back through them freely.
- **Minimap** (top-right): rooms you've been in, plus dim outlines of the rooms next to them.

### The boss: The Ossuary Warden
- Rises a moment after the doors seal. Health bar at the top.
- Chases slowly. Every few seconds it stops, a **red line** shows where it will charge, then it charges.
- Fires **rings of bone shards** you need to slip between. Summons ghoul packs.
- Below half health it **enrages**: everything comes faster and rings come in pairs.
- Kill it: its minions crumble, shards fly to you, then **FLOOR CONQUERED**.

### Win and lose
- Win: kill the Warden. Lose: HP hits 0. Both show time, kills, rooms cleared, level, relics and seed.
- **R** / Start / the button starts a new run on a fresh floor.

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
- `scripts/core/room.gd`: the one arena node. State machine (IDLE, SEALED, MOP_UP, CLEARED) in
  CALM / COMBAT / BOSS modes, walls, doors (only where a neighbour exists, tinted by what's beyond).
- `scripts/floor/floor_layout.gd`: seeded Isaac-style generator (grows a tree of rooms from the
  centre; boss at the furthest dead end, treasure at another). `floor_room.gd` is one map cell.
- `scripts/floor/floor_director.gd`: moves you between rooms (fade, reconfigure the Room, place the
  player at the opposite door), starts each room's fight, rewards, heal on clear, win on boss death.
- `scripts/boss/boss_controller.gd`: the boss is a "driven" row in the EnemySwarm (so every mutation
  hits it) and this node moves it and runs its attacks. `scripts/enemies/hostile_bolt_pool.gd`: its shards.
- `scripts/ui/minimap.gd`, `scripts/ui/end_screen.gd`, `scripts/ui/screen_fade.gd`.
- Player = `Player` root and components: Health, Movement, AttackPipeline, Inventory, Experience.
- Tuning lives in `data/`: `characters/`, `attacks/`, `enemies/`, `items/`, `upgrades/`,
  `waves/crypt_wave.tres` (timer, spawn curve, mix, bursts, item times), `waves/boss_wave.tres`,
  `rooms/` (5 room shapes), `bosses/ossuary_warden.tres`, and `floors/crypt_floor.tres`
  (room count, which rooms and hordes, difficulty ramp, rewards, heal, treasure pool).

## Tests
```
godot --headless --path . --import
godot --headless --path . --fixed-fps 60 res://tests/smoke_test.tscn   # exit 0 = pass
godot --path . --rendering-driver opengl3 --fixed-fps 60 res://tests/screenshot.tscn -- <out_dir>
```
The smoke test (47 checks) covers 300 generated floors (size, one start/treasure/boss, boss at the
furthest dead end, reachability, determinism), the start room, door travel, a combat room's full flow
(seal, horde, attack, XP, drafts, altars, mop-up, clear, heal), backtracking, the difficulty ramp,
the boss (rise, rings, telegraph and charge, damage both ways, enrage, death), win and death
screens, and 500 enemies with every item.
