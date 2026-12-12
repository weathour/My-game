extends RefCounted
## Destructible arena objects have no enemy rewards or spawn-budget identity.
const SPACE := preload("res://scripts/battle/battle_space.gd")
const TARGETS := preload("res://scripts/battle/targeting.gd")
const A := preload("res://scripts/content/ability_definition.gd")
const OIL_RADIUS := 154.0
const GHOST_MP := 15.0
const PLAGUE_RADIUS := 27.0
const PLAGUE_HP := 155.0
const PLAGUE_LIMIT := 2

class Prop:
	extends RefCounted
	var id: int
	var key: String
	var kind: String
	var position: Vector2
	var radius: float
	var hp: float
	var owner_id := 0

var items: Array[Prop] = []
var rubble: Dictionary = {}
var _next_id := -2

func _init(config: Dictionary) -> void:
	for descriptor: Dictionary in config.get("arena_props", []):
		_add(descriptor.id, descriptor.kind, descriptor.position, descriptor.radius, descriptor.hp)

func _add(key: String, kind: String, point: Vector2, radius: float, hp: float) -> Prop:
	var prop := Prop.new()
	prop.id = _next_id
	_next_id -= 1
	prop.key = key
	prop.kind = kind
	prop.position = point
	prop.radius = radius
	prop.hp = hp
	items.append(prop)
	return prop

func spawn_footprints() -> Dictionary:
	var footprints := {}
	for prop in items:
		if prop.hp > 0:
			footprints[prop.key] = {"a":prop.position, "b":prop.position, "radius":prop.radius}
	return footprints

func nearest(origin: Vector2, reach: float, melee: bool, kind: String = "") -> RefCounted:
	var best: Prop
	var distance := INF
	for prop in items:
		if not kind.is_empty() and prop.kind != kind: continue
		var gap := prop.position.distance_squared_to(origin)
		if prop.hp <= 0 or gap > pow(reach + (prop.radius if melee else 0.0), 2): continue
		if gap < distance:
			best = prop
			distance = gap
	return best

## Regular props are a fallback target. A nearby summoned lantern competes with enemies.
func pick_target(enemy: RefCounted, origin: Vector2, reach: float, melee: bool) -> RefCounted:
	if items.is_empty(): return enemy
	if enemy == null: return nearest(origin, reach, melee)
	var lantern := nearest(origin, reach, melee, "plague_lantern")
	if lantern != null and origin.distance_squared_to(lantern.position) < origin.distance_squared_to(enemy.position):
		return lantern
	return enemy

func hit_shape(battle: RefCounted, origin: Vector2, direction: Vector2, reach: float, narrow: bool, circle: bool, context: Dictionary, cover: Dictionary = {}) -> void:
	if not bool(context.get("direct", false)): return
	for prop in items:
		if prop.hp > 0 and TARGETS.matches_shape(prop.position - origin, prop.radius, direction, reach, narrow, circle, bool(context.get("empowered", false))):
			if SPACE.obstacle_contact(origin, prop.position, 0, cover, true).is_empty():
				hit_prop(battle, prop, context)

func projectile_contact(start: Vector2, finish: Vector2) -> Dictionary:
	var fraction := INF
	var selected: Prop
	for prop in items:
		if prop.hp <= 0: continue
		var hit := SPACE.circle_entry(start - prop.position, finish - prop.position, prop.radius + 5)
		if hit < fraction:
			selected = prop
			fraction = hit
	return {"prop":selected, "fraction":fraction}

func hit_prop(battle: RefCounted, prop: Prop, original: Dictionary) -> void:
	if prop.hp <= 0: return
	if prop.kind == "plague_lantern" and not original.get("direct", false): return
	prop.hp = maxf(0, prop.hp - float(original.damage))
	if prop.hp > 0: return
	var fact := {"kind":"prop_break", "prop_id":prop.key, "prop_kind":prop.kind, "position":prop.position,
		"radius":prop.radius, "source":original.source, "cast":original.cast, "time":battle.director.elapsed,
		"direction":original.get("impact_direction", Vector2.ZERO)}
	if prop.kind == "plague_lantern":
		_plague_backlash(battle, prop.owner_id, prop.key, prop.position, original)
	elif prop.kind == "oil_jar":
		var context: Dictionary = battle.delivery_context(battle.mechanics.secondary(original))
		context.merge({"damage":112.0, "knockback":465.0, "slow":0.0, "duration":0.0, "impact_origin":prop.position,
			"damage_type":A.DamageType.MAGIC, "ability_kind":A.Kind.NOVA}, true)
		for enemy in TARGETS.in_shape(battle.enemies, prop.position, Vector2.RIGHT, OIL_RADIUS, false, true):
			battle._hits.append({"target":enemy, "context":context})
		fact.radius = OIL_RADIUS
	else:
		var actor: RefCounted = battle.current()
		var before: float = actor.mp
		actor.mp = minf(actor.stats.mp, actor.mp + GHOST_MP)
		fact.mp_delta = actor.mp - before
		fact.recipient = actor.id
		fact.destination = battle.position
	battle.add_presentation_fact(fact)

func _plague_backlash(b: RefCounted, owner_id: int, prop_id: String, origin: Vector2, context: Dictionary) -> void:
	for index in range(b.hazards.size() - 1, -1, -1):
		if b.hazards[index].get("prop_id", "") == prop_id: b.hazards.remove_at(index)
	for boss in b.enemies:
		if boss.id != owner_id or boss.dead: continue
		boss.plague_lanterns = maxi(0, boss.plague_lanterns - 1)
		var cleared := 0
		for wisp: Dictionary in b.projectiles:
			if wisp.get("move_id", "") != "soul_wisp" or int(wisp.get("source_id", 0)) != owner_id or wisp.get("dispelled", false):
				continue
			var point: Vector2 = wisp.position
			if point.distance_squared_to(origin) > 310.0 * 310.0 and point.distance_squared_to(boss.position) > 310.0 * 310.0:
				continue
			# A ranged shatter can happen during the projectile iteration.
			wisp.dispelled = true
			cleared += 1
		var prior_hp: float = boss.hp
		var prior_poise: float = boss.poise
		var direction := origin.direction_to(boss.position)
		boss.receive_damage(boss.max_hp * .09, true)
		if not boss.dead and boss.apply_poise_damage(boss.max_poise * .35, true):
			b.begin_stagger(boss, context, direction)
		b.add_presentation_fact({"kind":"lantern_backlash", "prop_id":prop_id, "enemy_id":boss.id,
			"position":boss.position, "origin":origin, "direction":direction, "time":b.director.elapsed,
			"remaining_lanterns":boss.plague_lanterns, "hp_damage":prior_hp - boss.hp, "poise_damage":prior_poise - boss.poise, "wisps_cleared":cleared})
		if boss.dead:
			b.hit_resolution.remember_lethal_source(boss.id, {"source":context.source, "ability":context.ability,
				"cast":context.cast, "cast_id":context.cast, "direct":true, "direction":direction})
		break

func plague_sites(boss: RefCounted, actor: Vector2, bounds: Rect2, solids: Dictionary) -> Array[Vector2]:
	var points: Array[Vector2] = []
	var approach: Vector2 = boss.position.direction_to(actor)
	if approach.is_zero_approx(): approach = Vector2.DOWN
	var occupied := solids.merged(spawn_footprints())
	for side in [-1.0, 1.0]:
		if points.size() >= PLAGUE_LIMIT - boss.plague_lanterns: break
		var preferred: Vector2 = boss.position + approach * 112.0 + approach.orthogonal() * side * 186.0
		for attempt in 25:
			var radius := 0.0 if attempt == 0 else 68.0 + floorf((attempt - 1) / 8.0) * 67.0
			var offset := Vector2.from_angle(attempt * TAU / 8.0) * radius
			var point := SPACE.clamp_point(preferred + offset, Vector2.ONE * 72.0, bounds)
			if point.distance_to(actor) < 74.0 or point.distance_to(boss.position) < 112.0: continue
			if not SPACE.obstacle_contact(point, point, PLAGUE_RADIUS + 24.0, occupied, true).is_empty(): continue
			points.append(point)
			occupied["plague_site_%d" % points.size()] = {"a":point, "b":point, "radius":PLAGUE_RADIUS + 40.0}
			break
	return points

func summon_plague_lanterns(boss: RefCounted, sites: Array, hazards: Array) -> void:
	# Broken lanterns leave their scorch via the release event. Retire their
	# targeting entries so repeated replenishment has a constant budget.
	for index in range(items.size() - 1, -1, -1):
		if items[index].kind == "plague_lantern" and items[index].hp <= 0: items.remove_at(index)
	for point: Vector2 in sites:
		if boss.plague_lanterns >= PLAGUE_LIMIT: break
		var prop := _add("plague_%d_%d" % [boss.id, -_next_id], "plague_lantern", point, PLAGUE_RADIUS, PLAGUE_HP)
		prop.owner_id = boss.id
		boss.plague_lanterns += 1
		var tether := {"kind":"plague_tether", "phase":"active", "shape":"line", "vfx":"plague_lantern",
			"owner_id":boss.id, "action_serial":boss.action_serial, "prop_id":prop.key,
			"sound_definition_id":boss.definition_id, "sound_form_index":boss.form_index,
			"move_id":"plague_lanterns", "origin":boss.position, "anchor":point,
			"direction":boss.position.direction_to(point), "length":boss.position.distance_to(point),
			"half_width":13.0, "damage":boss.damage * .43, "arming":.48, "persistent":true,
			"continuous":true, "until":0.0, "interval":.73, "remaining":1.0, "total":1.0}
		hazards.append(tether)

func remove_owner_lanterns(owner: RefCounted) -> void:
	for index in range(items.size() - 1, -1, -1):
		if items[index].owner_id == owner.id: items.remove_at(index)
	owner.plague_lanterns = 0

func shatter_pillar(battle: RefCounted, key: String) -> void:
	var solid: Dictionary = battle.solid_obstacles.get(key, {})
	if solid.get("kind", "") != "pillar": return
	battle.remove_solid_obstacle(key)
	rubble[key] = solid
	battle.add_presentation_fact({"kind":"prop_break", "prop_id":key, "prop_kind":"pillar", "position":solid.a,
		"radius":solid.radius, "time":battle.director.elapsed})

func presentation_states(solids: Dictionary) -> Array[Dictionary]:
	var states: Array[Dictionary] = []
	for key in solids:
		var solid = solids[key]
		if solid is Dictionary: states.append(solid)
	for prop in items:
		if prop.kind == "plague_lantern" and prop.hp <= 0: continue
		states.append({"id":prop.key, "kind":prop.kind, "a":prop.position, "b":prop.position,
			"radius":prop.radius, "broken":prop.hp <= 0,
			"health_ratio":prop.hp / PLAGUE_HP if prop.kind == "plague_lantern" else 1.0})
	for key in rubble:
		var piece: Dictionary = rubble[key].duplicate()
		piece.broken = true
		states.append(piece)
	return states
