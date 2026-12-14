extends Node
## Global signal bus. Systems emit and listen here instead of holding
## references to each other. Keep this file signals-only.

# --- Room ---------------------------------------------------------------
## Room state machine moved. state is Room.State as int.
signal room_state_changed(state: int)
## Doors slammed shut: the horde begins.
signal room_sealed(depth: int)
## Horde timer ran out: no more spawns, kill what is left.
signal wave_ended
## Every enemy is dead after the wave: doors open.
signal room_cleared(depth: int)
## Player walked through an open door.
signal door_entered(side: int)

# --- Player -------------------------------------------------------------
signal player_hit(amount: float)
signal player_health_changed(current: float, maximum: float)
signal player_died

# --- Progression --------------------------------------------------------
signal xp_changed(current: int, needed: int, level: int)
## One level gained. The draft UI queues one pick per signal.
signal leveled_up(level: int)
signal upgrade_chosen(upgrade: UpgradeData)
signal item_collected(item: ItemData, stacks: int)
## Any stat changed (items, upgrades). Listeners re-read what they need.
signal stats_changed

# --- Combat -------------------------------------------------------------
signal enemy_killed(position: Vector2, xp: int)
## Chain lightning jumped from a to b (for visuals).
signal chain_arc(from: Vector2, to: Vector2)
## A bolt split into shards at position (for visuals).
signal projectile_split(position: Vector2)
