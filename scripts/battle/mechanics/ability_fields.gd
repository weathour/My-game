extends RefCounted
## Fields own their lifetime, delivery intervals and spatial footprint. Pulses retarget the live party.
const TARGETS := preload("res://scripts/battle/targeting.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")
const ABILITY := preload("res://scripts/battle/ability_system.gd")
const PARTY := preload("res://scripts/battle/mechanics/party_effects.gd")

var active: Array = []

func clear() -> void:
	active.clear()

func tick(b: RefCounted, party: PARTY, delta: float) -> void:
	for i in range(active.size() - 1, -1, -1):
		var field: Dictionary = active[i]
		field.until -= delta
		var alive_time := maxf(0, float(field.life))
		field.life -= delta
		if field.follow: field.position = b.position
		if field.pull_speed > 0 and delta > 0: pull(b, field, minf(alive_time, delta))
		# Pulse only within the finite lifetime, including time zero. No extra terminal pulse.
		var overshoot := maxf(0, delta - alive_time)
		while field.until < -overshoot:
			_pulse_field(b, party, field)
			field.until += field.interval
		if field.life <= 0:
			if field.pull_speed > 0: _publish_vortex(b, field, "expired")
			active.remove_at(i)

func place(b: RefCounted, cast: Dictionary) -> void:
	var ability: Resource = cast.ability
	var p: Dictionary = ability.params
	var context := ABILITY.secondary(cast.context)
	var pull_speed := float(p.get("pull_speed", 0))
	var position: Vector2 = cast.target_position if bool(p.get("cluster", false)) else cast.origin
	var radius := float(p.get("radius", ability.reach))
	if cast.context.get("empowered", false): radius *= ABILITY.EMPOWERMENT_REACH
	var duration := float(p.get("duration", 6))
	if pull_speed > 0:
		context.exposure = {"multiplier":float(p.mark_multiplier), "duration":float(p.mark_duration)}
	context.make_read_only()
	if pull_speed > 0:
		for field in active:
			if field.source != context.source or field.pull_speed <= 0: continue
			field.context = context
			field.radius = maxf(field.radius, radius)
			field.life = maxf(field.life, duration)
			field.pull_speed = maxf(field.pull_speed, pull_speed)
			cast.effect_origin = field.position
			cast.effect_radius = field.radius
			cast.target_id = -1
			cast.direction = Vector2(cast.origin).direction_to(field.position)
			field.direction = cast.direction
			_publish_vortex(b, field, "expanded")
			return
	var field := {"source":context.source, "context":context, "position":position, "life":duration,
		"interval":maxf(0.2, float(p.get("interval", 1))), "until":0.0, "radius":radius, "pull_speed":pull_speed,
		"key":"field:%s:%d" % [context.source, int(context.cast)], "direction":cast.direction,
		"heal":float(p.get("heal", 0)), "mana":float(p.get("mana", 0)), "follow":bool(p.get("follow", false)), "scope":ability.target_scope}
	active.append(field)
	if pull_speed > 0:
		cast.effect_origin = position
		cast.effect_radius = radius
		_publish_vortex(b, field, "deployed")

func detonate(b: RefCounted, cast: Dictionary) -> bool:
	var detonated := false
	for i in range(active.size() - 1, -1, -1):
		var field: Dictionary = active[i]
		if field.source != cast.context.source or field.pull_speed <= 0: continue
		var context: Dictionary = cast.context.duplicate()
		context.impact_origin = field.position
		cast.effect_origin = field.position
		cast.effect_radius = maxf(field.radius, cast.reach)
		for enemy in TARGETS.in_shape(b.enemies, field.position, cast.direction, cast.effect_radius, false, true):
			b._hits.append({"target":enemy, "context":context})
		b.props.hit_shape(b, field.position, cast.direction, cast.effect_radius, false, true, context)
		_publish_vortex(b, field, "detonated", float(cast.effect_radius), int(cast.context.cast), str(cast.context.ability))
		active.remove_at(i)
		detonated = true
	return detonated

func pull(b: RefCounted, field: Dictionary, delta: float) -> void:
	for enemy in b.enemies:
		# Released charges follow their committed path; a vortex can gather them afterward.
		if enemy.dead or not enemy.targetable or enemy.rank == "boss" or enemy.mass == INF or enemy.active_remaining > 0: continue
		var from: Vector2 = enemy.position
		var gap: Vector2 = field.position - from
		var distance := gap.length()
		if distance <= 1.0 or distance > field.radius + enemy.radius: continue
		if field.get("requires_sight", false) and not SPACE.obstacle_contact(field.position, from, 0, b.solid_obstacles, true).is_empty(): continue
		var step := float(field.pull_speed) * delta / float(enemy.mass) * minf(1, distance / 35.0)
		var point := from.move_toward(field.position, step)
		var hit := SPACE.motion_contact(from, point, enemy.radius, b.solid_obstacles, b.arena_bounds)
		if not hit.is_empty(): point = hit.position + hit.normal * 0.05
		if point.is_equal_approx(from): continue
		enemy.position = point
		b.add_presentation_fact({"kind":"vortex_pull", "key":field.key, "source":field.source, "ability":field.context.ability,
			"cast":field.context.cast, "enemy_id":enemy.id, "rank":enemy.rank, "origin":from, "position":point,
			"center":field.position, "direction":gap.normalized(), "radius":field.radius, "time":b.director.elapsed})

func _field_fact(field: Dictionary) -> Dictionary:
	return {"key":field.key, "kind":"vortex_zone" if field.pull_speed > 0 else "field", "source":field.source,
		"ability":field.context.ability, "cast":field.context.cast, "remaining":maxf(0, field.life), "radius":field.radius,
		"position":field.position, "direction":field.direction, "value":field.pull_speed}

func _publish_vortex(b: RefCounted, field: Dictionary, phase: String, radius: float = -1.0, cast_id: int = -1, ability_id: String = "") -> void:
	var event := _field_fact(field)
	event.phase = phase
	event.time = b.director.elapsed
	if radius >= 0: event.radius = radius
	if cast_id >= 0: event.cast = cast_id
	if not ability_id.is_empty(): event.ability = ability_id
	b.add_presentation_fact(event)

func _pulse_field(b: RefCounted, party: PARTY, field: Dictionary) -> void:
	var pulse: Dictionary = b.delivery_context(field.context)
	for enemy in TARGETS.in_shape(b.enemies, field.position, Vector2.RIGHT, field.radius, false, true):
		b._hits.append({"target":enemy, "context":pulse})
	# Party members share the controlled body's position. Re-evaluate the scope
	# once per pulse, including after a switch or the death of a member.
	if b.position.distance_to(field.position) <= field.radius:
		for actor in party.receivers(b, b.characters[field.source], field.scope):
			var hp_before: float = actor.hp
			var mp_before: float = actor.mp
			actor.hp = minf(actor.stats.hp, actor.hp + field.heal)
			actor.mp = minf(actor.stats.mp, actor.mp + field.mana)
			if actor.hp > hp_before or actor.mp > mp_before:
				b.add_presentation_fact({"kind":"ability_effect", "source":field.source, "ability":field.context.ability,
					"cast":field.context.cast, "delivery":int(pulse.delivery), "recipient":actor.id, "position":b.position,
					"hp_delta":actor.hp - hp_before, "mp_delta":actor.mp - mp_before, "shield_delta":0.0,
					"direct":false, "secondary":true})
	b.add_presentation_effect({"kind":"ring", "origin":field.position, "radius":field.radius, "life":0.3, "color":"support", "direction":Vector2.RIGHT,
		"source":field.source, "ability":field.context.ability, "cast":field.context.cast, "direct":false, "visual_time":b.director.elapsed, "secondary":true, "delivery":int(pulse.get("delivery",0)), "mechanic":"field"})

func append_states(result: Array[Dictionary]) -> void:
	for field in active:
		result.append(_field_fact(field))
