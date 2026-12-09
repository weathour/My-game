extends RefCounted
## Destructible arena objects have no enemy rewards or spawn-budget identity.
const SPACE := preload("res://scripts/battle/battle_space.gd")
const TARGETS := preload("res://scripts/battle/targeting.gd")
const A := preload("res://scripts/content/ability_definition.gd")
const OIL_RADIUS := 154.0
const GHOST_MP := 15.0

class Prop:
	extends RefCounted
	var id: int
	var key: String
	var kind: String
	var position: Vector2
	var radius: float
	var hp: float

var items: Array[Prop] = []
var rubble: Dictionary = {}

func _init(config: Dictionary) -> void:
	for descriptor: Dictionary in config.get("arena_props", []):
		var prop := Prop.new()
		prop.id = -2 - items.size()
		prop.key = descriptor.id
		prop.kind = descriptor.kind
		prop.position = descriptor.position
		prop.radius = descriptor.radius
		prop.hp = descriptor.hp
		items.append(prop)

func spawn_footprints() -> Dictionary:
	var footprints := {}
	for prop in items:
		if prop.hp > 0:
			footprints[prop.key] = {"a":prop.position, "b":prop.position, "radius":prop.radius}
	return footprints

func nearest(origin: Vector2, reach: float, melee: bool) -> RefCounted:
	var best: Prop
	var distance := INF
	for prop in items:
		var gap := prop.position.distance_squared_to(origin)
		if prop.hp <= 0 or gap > pow(reach + (prop.radius if melee else 0.0), 2): continue
		if gap < distance:
			best = prop
			distance = gap
	return best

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
	prop.hp = maxf(0, prop.hp - float(original.damage))
	if prop.hp > 0: return
	var fact := {"kind":"prop_break", "prop_id":prop.key, "prop_kind":prop.kind, "position":prop.position,
		"radius":prop.radius, "source":original.source, "cast":original.cast, "time":battle.director.elapsed,
		"direction":original.get("impact_direction", Vector2.ZERO)}
	if prop.kind == "oil_jar":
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
		states.append({"id":prop.key, "kind":prop.kind, "a":prop.position, "b":prop.position,
			"radius":prop.radius, "broken":prop.hp <= 0})
	for key in rubble:
		var piece: Dictionary = rubble[key].duplicate()
		piece.broken = true
		states.append(piece)
	return states
