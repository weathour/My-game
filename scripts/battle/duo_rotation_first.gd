extends "res://scripts/battle/duo_recipe.gd"

const PAIRS := {
	"furnace": ["M07", "F08"],
	"crossfire": ["M06", "N08"],
	"guard_charge": ["M02", "F02"],
	"rupture": ["M08", "M05"],
	"expanding_fields": ["M03", "M04"],
}

var heat := 0
var heat_until := 0.0
var sweep_hits: Dictionary = {}
var bolts: Dictionary = {}
var marks: Dictionary = {}
var guard_until := 0.0
var guard_targets: Dictionary = {}
var guard_key := -1
var rupture_hits: Dictionary = {}
var field_targets: Dictionary = {}
var field_keys: Array = []
var expansions := 0

func configure() -> void:
	for recipe in PAIRS:
		var ids: Array = PAIRS[recipe].duplicate()
		ids.sort()
		if pair_key == "+".join(ids):
			kind = recipe
			return

func prepare(cast: Dictionary) -> void:
	var context: Dictionary = cast.context
	match kind:
		"furnace":
			if context.ability != "M07_sweep" or not context.manual or context.get("temper_source", "") != "F08": return
			var tagged := context.duplicate()
			tagged.furnace_loop = true
			tagged.furnace_radius = 0.0
			if heat > 0 and heat_until > b().director.elapsed:
				tagged.furnace_radius = cast.reach + 27.0 * heat
			cast.context = tagged
			heat = 0
			sweep_hits.clear()
		"guard_charge":
			if context.ability != "M02_dash" or not context.manual or guard_until <= b().director.elapsed: return
			var tagged := context.duplicate()
			tagged.guard_charge = true
			cast.context = tagged
			guard_until = 0.0
			guard_key = -1

func on_cast(cast: Dictionary, _changes: Dictionary) -> void:
	var context: Dictionary = cast.context
	match kind:
		"furnace":
			var radius: float = context.get("furnace_radius", 0.0)
			if radius <= 0: return
			for enemy in TARGETS.in_shape(b().enemies, cast.origin, cast.direction, radius, false, true):
				if cast.origin.distance_to(enemy.position) > float(cast.reach) + enemy.radius:
					bonus_hit(enemy, context, float(context.attack) * 1.45, true)
			notify_action(cast.origin, radius)
		"crossfire":
			if context.ability == "N08_bolt" and context.manual:
				bolts.clear()
		"guard_charge":
			if not context.get("guard_charge", false): return
			pulse(context, b().position, cast.direction, 150.0, float(context.attack) * 2.05, "sweep", true)

func on_hit(enemy: RefCounted, context: Dictionary, applied: float, _before: Dictionary) -> void:
	if applied <= 0.0: return
	var target: RefCounted = enemy.damage_owner()
	match kind:
		"furnace": _furnace_hit(target, context)
		"crossfire": _crossfire_hit(enemy, context)
		"guard_charge": _guard_charge_hit(target, context)
		"rupture": _rupture_hit(target, context)
		"expanding_fields": _field_hit(target, context)

func _furnace_hit(enemy: RefCounted, context: Dictionary) -> void:
	if not context.get("furnace_loop", false) or sweep_hits.has(enemy.id) or heat >= 5: return
	sweep_hits[enemy.id] = true
	heat = mini(5, sweep_hits.size())
	heat_until = b().director.elapsed + 12.0
	status("炉火 · 下次扫寨扩圈", 12.0, heat)

func _crossfire_hit(enemy: RefCounted, context: Dictionary) -> void:
	if not context.get("manual", false): return
	var now: float = b().director.elapsed
	var target: RefCounted = enemy.damage_owner()
	if context.ability == "M06_dash" and not target.dead:
		marks[target.id] = now + 12.0
		status("退阵箭标 · 用贯阵弩串起两枚", 12.0, marks.size())
		notify_action(enemy.position, 34.0)
		return
	if context.ability != "N08_bolt" or float(marks.get(target.id, 0.0)) <= now or bolts.has(target.id): return
	bolts[target.id] = enemy.position
	if bolts.size() != 2: return
	var points := bolts.values()
	var origin: Vector2 = points[0]
	var finish: Vector2 = points[1]
	var axis := (finish - origin).normalized()
	var span := minf(680.0, origin.distance_to(finish) + 90.0)
	if axis == Vector2.ZERO: return
	for id in bolts:
		marks.erase(id)
	if not b().characters.M06.dead:
		shorten("M06", "M06_dash", 20.0)
	var damage := float(context.attack) * 1.35
	pulse(context, origin, axis, span, damage, "thrust")
	pulse(context, finish, -axis, span, damage, "thrust")
	status("两端互射 · 退阵射就绪", 3.0)

func on_player_hit(actor: RefCounted, result: Dictionary) -> void:
	if kind != "guard_charge" or actor.id != "M02" or actor.dead: return
	if not result.get("processed", false) or not result.get("guarded", false) or result.get("guard_source", "") != "F02": return
	if guard_until > b().director.elapsed: return
	guard_until = b().director.elapsed + 5.0
	shorten("M02", "M02_dash", 20.0)
	status("护剑反击 · 破阵突击就绪", 5.0)

func _guard_charge_hit(enemy: RefCounted, context: Dictionary) -> void:
	if not context.get("guard_charge", false) or enemy.dead: return
	if guard_key == int(context.cast) or guard_targets.has(enemy.id): return
	var window: Dictionary = m().states.M02.windows.get("guard", {})
	if window.is_empty() or window.owner != "F02" or float(window.life) <= 0.0: return
	guard_targets[enemy.id] = true
	guard_key = int(context.cast)
	window.charges = mini(3, int(window.charges) + 1)
	status("穿阵补回护剑", float(window.life), int(window.charges))

func _rupture_hit(enemy: RefCounted, context: Dictionary) -> void:
	if enemy.dead or context.get("secondary", false): return
	var id: int = enemy.id
	var now: float = b().director.elapsed
	if context.ability in ["M08_break", "M08_support"]:
		var record: Dictionary = rupture_hits.get(id, {"count":0, "last":-1, "deep":false, "until":0.0})
		record.until = now + 5.0
		rupture_hits[id] = record
		return
	if not context.get("direct", false) or not rupture_hits.has(id): return
	if not m().states[context.source].rallies.any(func(entry): return entry.owner == "M05" and entry.life > 0.0): return
	var record: Dictionary = rupture_hits[id]
	if record.until <= now or record.last == context.cast: return
	record.last = context.cast
	var power := float(context.attack)
	if record.deep and context.get("manual", false):
		bonus_hit(enemy, context, power * 2.4)
		record.deep = false
		record.until = now + 4.0
		notify_action(enemy.position, 100.0)
		status("重手撕开深层破绽", 4.0)
	record.count += 1
	if record.count < 3: return
	record.count = 0
	record.deep = true
	record.until = now + 4.0
	bonus_hit(enemy, context, power * 1.55)
	notify_action(enemy.position, 78.0)
	status("二次破裂 · 下一次关键技加重", 4.0)

func _field_hit(enemy: RefCounted, context: Dictionary) -> void:
	if not context.get("direct", false) and context.ability not in ["M03_field", "M04_field"]: return
	var iron: Dictionary = {}
	var command: Dictionary = {}
	for field in m().fields:
		if field.source == "M03": iron = field
		if field.source == "M04": command = field
	if iron.is_empty() or command.is_empty(): return
	var keys := [iron.context.cast, command.context.cast]
	if keys != field_keys:
		field_keys = keys
		field_targets.clear()
		expansions = 0
	if expansions >= 3 or field_targets.has(enemy.id): return
	if b().position.distance_to(iron.position) > float(iron.radius) or b().position.distance_to(command.position) > float(command.radius): return
	if enemy.position.distance_to(iron.position) > float(iron.radius) or enemy.position.distance_to(command.position) > float(command.radius): return
	field_targets[enemy.id] = true
	if field_targets.size() < (expansions + 1) * 2: return
	expansions += 1
	iron.radius += 38.0
	command.radius += 38.0
	var actor: RefCounted = b().current()
	m().add_shield(actor, 12.0 + 4.0 * expansions)
	notify_action(iron.position, float(iron.radius))
	notify_action(command.position, float(command.radius))
	status("并阵扩展 · 铁壁向外一层", minf(float(iron.life), float(command.life)), expansions)

func update(_delta: float) -> void:
	var now: float = b().director.elapsed
	if kind == "crossfire":
		for id in marks.keys():
			if float(marks[id]) <= now: marks.erase(id)
	elif kind == "rupture":
		for id in rupture_hits.keys():
			if float(rupture_hits[id].until) <= now: rupture_hits.erase(id)
	elif kind == "guard_charge":
		var window: Dictionary = m().states.M02.windows.get("guard", {})
		if window.is_empty() or window.get("cast", -1) != guard_targets.get("window", -1):
			guard_targets.clear()
			guard_targets.window = window.get("cast", -1)
