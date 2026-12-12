extends Resource
## Shared content, never stores cooldowns or a current target.
const SHIELD_CAP := 0.35
enum Kind { SWEEP, THRUST, PROJECTILE, NOVA, HEAL, MANA, WARD }
enum DamageType { PHYSICAL, MAGIC }
@export var id: StringName
@export var title: String
@export var kind: Kind = Kind.SWEEP
@export var damage_type: DamageType = DamageType.PHYSICAL
@export var damage_scale := 1.0
@export var reach := 110.0
@export var cooldown := 1.0
@export var mana_cost := 0.0
@export var unlock_level := 1
@export var slow := 0.0
@export var duration := 0.0
@export var knockback := 0.0
@export var poise_damage := 0.0
@export var mechanic: String = ""
@export var params: Dictionary = {}
@export var target_scope: String = "active"

func needs_target() -> bool:
	return bool(params.get("requires_target", kind in [Kind.SWEEP, Kind.THRUST, Kind.PROJECTILE]))

static func heal_amount(power: float, level: int) -> float:
	return power + level * 1.5

static func shield_limit(parameters: Dictionary) -> float:
	return float(parameters.get("shield_cap_ratio", SHIELD_CAP))

## Shared, detached facts for pre-battle details and live skill inspection.
static func snapshot(ability: Resource, level: int, attack: float, speed: float) -> Dictionary:
	if ability == null: return {}
	var basic: bool = str(ability.id).ends_with("_basic") and speed > 0
	return {
		"id":str(ability.id), "title":ability.title, "unlock_level":ability.unlock_level,
		"unlocked":level >= ability.unlock_level, "level":level, "attack":attack,
		"cooldown":1.0 / speed if basic else ability.cooldown, "mana_cost":ability.mana_cost,
		"reach":ability.reach, "kind":Kind.keys()[ability.kind], "damage_scale":ability.damage_scale,
		"slow":ability.slow, "duration":ability.duration, "damage_type":DamageType.keys()[ability.damage_type],
		"knockback":ability.knockback, "poise_damage":ability.poise_damage,
		"mechanic":ability.mechanic, "params":ability.params.duplicate(true), "target_scope":ability.target_scope,
	}

static func make(key: String, label: String, type: Kind, power: float, distance: float, interval: float, cost: float = 0.0, level: int = 1) -> Resource:
	var value := load("res://scripts/content/ability_definition.gd").new() as Resource
	value.id = StringName(key)
	value.title = label
	value.kind = type
	value.damage_scale = power
	value.reach = distance
	value.cooldown = interval
	value.mana_cost = cost
	value.unlock_level = level
	return value
