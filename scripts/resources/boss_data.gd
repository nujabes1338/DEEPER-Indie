class_name BossData
extends Resource
## Tuning for a floor boss. The body is a row in the EnemySwarm (so every
## mutation hits it); BossController drives it with the numbers here.

@export var display_name: String = "The Ossuary Warden"
@export var subtitle: String = "Keeper of the first floor"
## Body: radius, rim colour, contact dps and XP come from this.
@export var body: EnemyData
@export var max_health: float = 5500.0
@export var chase_speed: float = 70.0

@export_group("Charge")
## Seconds between charges.
@export var charge_interval: float = 5.5
## Wind-up before a charge: the boss stops and a line shows where it goes.
@export var telegraph_time: float = 0.8
@export var charge_speed: float = 720.0
@export var charge_time: float = 0.55
## Damage dealt once if a charge runs into the player.
@export var charge_damage: float = 22.0
@export var recover_time: float = 0.6

@export_group("Bone volley")
## Seconds between rings of bone shards.
@export var ring_interval: float = 3.2
@export var ring_count: int = 14
@export var bolt_speed: float = 230.0
@export var bolt_damage: float = 9.0
@export var bolt_radius: float = 9.0
@export var bolt_color: Color = Color(1.0, 0.32, 0.2)

@export_group("Summons")
@export var summon_enemy: EnemyData
@export var summon_interval: float = 9.0
@export var summon_count: int = 8

@export_group("Enrage")
## Below this fraction of HP the boss enrages.
@export_range(0.0, 1.0) var enrage_at: float = 0.5
## All its intervals are multiplied by this once enraged (smaller = faster).
@export var enrage_interval_mult: float = 0.65
## Rings fire this many extra rings in quick succession when enraged.
@export var enrage_extra_rings: int = 1
