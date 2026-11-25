extends "res://scripts/battle/duo_recipe.gd"

const PAIRS := {
	"hero_pierce": ["N07", "N04"],
	"hero_furnace": ["F08", "F09"],
	"hero_counter": ["N03", "F02"],
	"hero_snipe": ["M08", "M06"],
	"hero_charge": ["N10", "F07"],
}

var deadline := 0.0
var marked_targets: Dictionary = {}
var swept_targets: Dictionary = {}
var shield_credit := 0.0
var ready_power := 0.0
var basic_started := false
var target_id := -1
var sight_id := -1
var charge_origin := Vector2.ZERO
var charge_end := Vector2.ZERO
var charge_distance := 0.0
var renewed_cast := -1
var shield_fortified_until := 0.0
var cavalry_momentum_until := 0.0

func configure() -> void:
	for recipe in PAIRS:
		var ids: Array = PAIRS[recipe].duplicate()
		ids.sort()
		if "+".join(ids) == pair_key:
			kind = recipe
			break

func query_reach(ability: Resource, source: RefCounted, direct: bool, reach: float) -> float:
	if not hero() or not direct or source.id != "JIA" or not _ready():
		return reach
	if kind == "hero_pierce" and str(ability.id).ends_with("_basic"):
		return reach + 115
	if ability.id == "jia_sweep":
		if kind == "hero_furnace": return reach + 35 + 16 * ready_power
		if kind == "hero_counter": return reach + 75
	if kind == "hero_charge" and ability.id == "jia_break": return reach + 85
	return reach

func prepare(cast: Dictionary) -> void:
	if not hero(): return
	var context: Dictionary = cast.context
	var id := str(context.ability)
	if kind == "hero_charge" and id == "bandit_support" and cavalry_momentum_until > _now():
		cast.reach += 45
		cavalry_momentum_until = 0.0
	if context.source != "JIA" or not context.direct or not _ready(): return
	var strength := ready_power
	var shape := ""
	match kind:
		"hero_pierce":
			if not context.basic: return
			shape = "thrust"
			cast.reach += 115
		"hero_furnace":
			if id != "jia_sweep" or not m().states.JIA.windows.has("temper"): return
			shape = "ring"
			cast.reach += 35 + 16 * strength
		"hero_counter":
			if id != "jia_sweep": return
			shape = "sweep"
			cast.reach += 75
		"hero_snipe":
			if id != "jia_break": return
		"hero_charge":
			if id != "jia_break" or charge_distance < 65: return
			shape = "thrust"
			cast.reach += 85
	if not shape.is_empty(): cast.shape = shape
	context = context.duplicate()
	context.hero_duo = kind
	context.hero_duo_target = target_id
	match kind:
		"hero_pierce": context.damage *= 1.38
		"hero_furnace": context.damage *= 1.25 + 0.10 * strength
		"hero_counter": context.damage *= 1.25 + minf(strength / 45.0, 0.85)
		"hero_charge": context.damage *= 1.60
	cast.context = context
	ready_power = 0
	deadline = 0
	indicator.clear()
	if kind != "hero_snipe":
		notify_action(cast.origin, cast.reach, cast.direction, shape)

func on_cast(cast: Dictionary, changes: Dictionary) -> void:
	if not hero(): return
	var id := str(cast.context.ability)
	if kind == "hero_counter" and id == "N03_support":
		if float(changes.get("JIA", {}).get("shield", 0)) > 0:
			shield_credit = minf(b().current().shield, shield_credit + float(changes.JIA.shield))
			if shield_fortified_until > _now():
				var actor: RefCounted = b().current()
				var old_shield: float = actor.shield
				m().add_shield(actor, 24)
				shield_credit += actor.shield - old_shield
				shield_fortified_until = 0.0
	elif kind == "hero_furnace" and id == "F09_support" and not swept_targets.is_empty():
		if m().states.JIA.windows.has("temper"):
			_arm(float(swept_targets.size()), 6.5, "续火 · J")
			swept_targets.clear()

func on_player_hit(actor: RefCounted, result: Dictionary) -> void:
	if kind != "hero_counter" or actor.id != "JIA" or not hero(): return
	# Base shields share a pool. Only count the amount still attributable to the
	# heavy shield and charge the counter solely on a successful guard.
	var absorbed := float(result.get("shield_absorbed", 0))
	var credited := minf(shield_credit, absorbed)
	shield_credit = minf(actor.shield, maxf(0, shield_credit - absorbed))
	if credited <= 0 or result.get("guard_source", "") != "F02": return
	_arm(minf(54, credited + ready_power), 5.5, "反震 · J")
	shorten("JIA", "jia_sweep", 2.0)

func on_hit(enemy: RefCounted, context: Dictionary, applied: float, before: Dictionary) -> void:
	if not hero() or applied <= 0 or context.get("secondary", false): return
	if context.source == "JIA" and context.direct and context.basic:
		basic_started = true
	var id := str(context.ability)
	match kind:
		"hero_pierce": _pierce_hit(enemy, context, id)
		"hero_furnace": _furnace_hit(enemy, context, id)
		"hero_counter": _counter_hit(enemy, context)
		"hero_snipe": _snipe_hit(enemy, context, id, before)
		"hero_charge": _charge_hit(enemy, context, id)

func _pierce_hit(enemy: RefCounted, context: Dictionary, id: String) -> void:
	var now := _now()
	if id == "bow_support" and not enemy.dead:
		_mark(enemy, 5.5)
		shorten("N04", "spear_support", 3)
		status("穿阵 · 等援刺", 5.5)
	elif id == "spear_support" and float(marked_targets.get(enemy.id, 0.0)) > now:
		marked_targets.erase(enemy.id)
		_arm(1, 4.0, "穿阵 · 普攻")
	elif context.get("hero_duo", "") == kind:
		if enemy.position.distance_to(Vector2(context.get("impact_origin", b().position))) <= 135.0: return
		if not enemy.dead: _mark(enemy, 5.0)
		shorten("N07", "bow_support", 1.25)

func _furnace_hit(enemy: RefCounted, context: Dictionary, id: String) -> void:
	if id != "jia_sweep" or context.source != "JIA" or not context.direct: return
	if not m().states.JIA.windows.has("temper") or swept_targets.has(enemy.id): return
	if swept_targets.size() >= 5: return
	swept_targets[enemy.id] = true
	shorten("F09", "F09_support", 1.15)
	status("余火", 4.0, swept_targets.size())

func _counter_hit(enemy: RefCounted, context: Dictionary) -> void:
	if context.get("hero_duo", "") != kind or renewed_cast == context.cast: return
	if enemy.position.distance_to(b().position) > 160: return
	renewed_cast = context.cast
	shield_fortified_until = _now() + 9.0
	shorten("N03", "N03_support", 4.0)
	shorten("F02", "F02_support", 1.75)

func _snipe_hit(enemy: RefCounted, context: Dictionary, id: String, before: Dictionary) -> void:
	if id == "M08_support" and basic_started and not enemy.dead:
		_mark(enemy, 3.6)
		if sight_id == enemy.id:
			sight_id = -1
			var exposure: Dictionary = m().exposures[enemy.id]
			exposure.instances.back().life += 1.4
			exposure.life = maxf(exposure.life, float(exposure.instances.back().life))
		shorten("M06", "M06_support", 2.7)
	elif id == "M06_support" and float(marked_targets.get(enemy.id, 0.0)) > _now() and not enemy.dead:
		marked_targets.erase(enemy.id)
		target_id = enemy.id
		_arm(1, 5.5, "定射 · K")
		shorten("JIA", "jia_break", 2.0)
	elif context.get("hero_duo", "") == kind and int(context.hero_duo_target) == enemy.id:
		if enemy.kind == "boss" and str(before.get("state", "")) != "recovery": return
		bonus_hit(enemy, context, float(context.damage) * 0.85)
		sight_id = enemy.id
		shorten("M08", "M08_support", 3.75)
		notify_action(enemy.position, 70)

func _charge_hit(enemy: RefCounted, context: Dictionary, id: String) -> void:
	if id == "bandit_support" and basic_started and not enemy.dead:
		_mark(enemy, 1.6)
		shorten("N10", "N10_support", 4)
	elif id == "N10_support" and not _ready() and float(marked_targets.get(enemy.id, 0.0)) > _now():
		marked_targets.erase(enemy.id)
		enemy.slow_time = 0
		charge_origin = b().position
		var axis: Vector2 = context.get("impact_direction", b().facing)
		charge_end = SPACE.clamp_point(charge_origin + axis * 195, SPACE.PLAYER_MARGIN)
		charge_distance = 0
		_arm(1, 5.5, "沿路蓄势 · K")
		set_indicator(charge_origin, charge_origin.distance_to(charge_end), 5.5, axis, "thrust")
	elif context.get("hero_duo", "") == kind and renewed_cast != context.cast:
		renewed_cast = context.cast
		shorten("F07", "bandit_support", 2.5)
		cavalry_momentum_until = _now() + 4.5
		status("余势 · 援斩", 4.5)
		charge_distance = 0

func update(_delta: float) -> void:
	if not hero():
		deadline = 0
		ready_power = 0
		shield_credit = 0
		target_id = -1
		sight_id = -1
		basic_started = false
		charge_distance = 0
		shield_fortified_until = 0
		cavalry_momentum_until = 0
		swept_targets.clear()
		marked_targets.clear()
		indicator.clear()
	else:
		for key in marked_targets.keys():
			if float(marked_targets[key]) <= _now(): marked_targets.erase(key)
		if kind == "hero_furnace" and not m().states.JIA.windows.has("temper"):
			swept_targets.clear()
			deadline = 0
		if kind == "hero_charge" and _ready() and charge_origin != charge_end:
			var point: Vector2 = b().position
			var along := charge_end - charge_origin
			if Geometry2D.get_closest_point_to_segment(point, charge_origin, charge_end).distance_to(point) < 38:
				charge_distance = maxf(charge_distance, (point - charge_origin).dot(along.normalized()))
			elif charge_distance > 0:
				deadline = 0
				indicator.clear()

func _now() -> float:
	return b().director.elapsed

func _ready() -> bool:
	return ready_power > 0 and deadline > _now()

func _arm(power: float, window: float, text: String) -> void:
	ready_power = power
	deadline = _now() + window
	status(text, window, ceili(power))

func _mark(enemy: RefCounted, window: float) -> void:
	if marked_targets.size() >= 16 and not marked_targets.has(enemy.id):
		marked_targets.erase(marked_targets.keys().front())
	marked_targets[enemy.id] = _now() + window
