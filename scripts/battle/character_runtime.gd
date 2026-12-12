extends RefCounted
## Mutable state belongs to an attempt; scene nodes only present it.
var id: String
var level := 1
var experience_units := 0
## Sixth-points exactly represent integer XP split across one, two or three actors.
var xp: float:
	get: return experience_units / 6.0
	set(value): experience_units = int(round(value * 6.0))
var hp := 0.0
var mp := 0.0
var dead := false
var stats: Dictionary
var cooldowns: Dictionary = {}
var shield := 0.0:
	set(value):
		# Spend the expiring part first, including when a skill consumes a shield.
		timed_shield = maxf(0, timed_shield - maxf(0, shield - value))
		shield = maxf(0, value)
var timed_shield := 0.0
var timed_shield_remaining := 0.0
var haste := 0.0
var haste_bonus := 0.0
var hurt_lock := 0.0
const COMBO_RESET := 2.2
var combo_step := 1
var combo_remaining := 0.0
var empowerment_remaining := 0.0

func clear_temporary() -> void:
	shield = 0.0
	timed_shield_remaining = 0.0
	haste = 0.0
	haste_bonus = 0.0
	hurt_lock = 0.0
	combo_step = 1
	combo_remaining = 0.0
	empowerment_remaining = 0.0

func _init(key: String, record: Dictionary, attributes: Dictionary) -> void:
	id = key
	level = int(record.level)
	xp = float(record.xp)
	stats = attributes.duplicate(true)
	hp = clampf(float(record.hp), 0, stats.hp)
	mp = clampf(float(record.mp), 0, stats.mp)
	dead = record.dead
	cooldowns = record.cooldowns.duplicate(true)

func movement_speed(enemy_slow: float) -> float:
	return stats.move * (1.0 - enemy_slow) * (1.0 + haste_bonus if haste > 0 else 1.0)

func tick(delta: float) -> void:
	# Death stops capabilities, but assigned characters retain their clock.
	for key in cooldowns: cooldowns[key] = maxf(0, cooldowns[key] - delta)
	haste = maxf(0, haste - delta)
	hurt_lock = maxf(0, hurt_lock - delta)
	combo_remaining = maxf(0, combo_remaining - delta)
	if combo_remaining <= 0: combo_step = 1
	empowerment_remaining = maxf(0, empowerment_remaining - delta)
	if timed_shield_remaining > 0:
		timed_shield_remaining = maxf(0, timed_shield_remaining - delta)
		if timed_shield_remaining <= 0: shield -= timed_shield
	if not dead: mp = minf(stats.mp, mp + stats.regen * delta)

func snapshot() -> Dictionary:
	return {"level":level, "xp":xp, "hp":hp, "mp":mp, "dead":dead, "cooldowns":cooldowns.duplicate(true)}
