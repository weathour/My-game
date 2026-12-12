extends RefCounted
## Resolve first contact along a projectile segment, including dash paths and moving defenses.
const HURTBOX := preload("res://scripts/battle/player_hurtbox.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")

static func step(b: RefCounted, delta: float, incoming: Array, incoming_sources: Array) -> void:
	for i in range(b.projectiles.size() - 1, -1, -1):
		var p: Dictionary = b.projectiles[i]
		if p.get("dispelled", false):
			b.projectiles.remove_at(i)
			continue
		var start: Vector2 = p.position
		var tracking := minf(delta, float(p.get("homing_remaining", 0.0)))
		if tracking > 0:
			var heading: Vector2 = p.velocity
			var toward := start.direction_to(HURTBOX.center(b.position))
			var turn := clampf(heading.angle_to(toward), -float(p.turn_speed) * tracking, float(p.turn_speed) * tracking)
			p.velocity = heading.rotated(turn)
			p.homing_remaining -= tracking
		p.position += p.velocity * delta
		p.life -= delta
		var hit := _hostile(b, p, start, incoming, incoming_sources) if p.hostile else _friendly(b, p, start)
		if hit or p.life <= 0: b.projectiles.remove_at(i)

static func _hostile(b: RefCounted, p: Dictionary, start: Vector2, incoming: Array, incoming_sources: Array) -> bool:
	var hit := false
	var just_spawned := bool(p.get("new_this_tick", false))
	var actor_start: Vector2 = b.position if just_spawned else b._actor_previous_position
	var path: Array = [] if just_spawned else b._actor_path
	p.erase("new_this_tick")
	var radius := float(p.get("hit_radius", 4))
	var cover := SPACE.obstacle_contact(start, p.position, radius, b.solid_obstacles, true) if not p.get("ignores_cover", false) and not b.solid_obstacles.is_empty() else {}
	var cover_time := float(cover.get("fraction", INF))
	var actor_time := HURTBOX.sweep_time(start, p.position, radius, actor_start, b.position, path)
	var fraction := 1.0 if just_spawned else actor_time
	var ordinary := bool(p.get("clearable", true))
	var pierced: bool = ordinary and b._dash_protects(fraction)
	var interception: float = b.defenses.intercept_time(b, p, start, actor_start, cover_time, path, actor_time, pierced)
	if actor_time < minf(cover_time, interception):
		incoming.append(p.damage)
		incoming_sources.append({"enemy_id":int(p.get("source_id", p.get("source", 0))), "attack":str(p.get("move_id", "projectile")), "move_id":str(p.get("move_id", "projectile")), "definition_id":str(p.get("definition_id","")), "form_index":int(p.get("form_index",0)), "action_serial":int(p.get("action_serial",0)), "position":p.position,
			"contact_fraction":fraction, "dash_pierce":ordinary, "threat_kind":"projectile"})
		hit = not pierced
	if not hit and cover_time < INF and cover_time <= interception:
		b.add_presentation_fact({"kind":"cover_block", "position":cover.position, "direction":cover.normal, "obstacle_id":cover.obstacle_id})
		hit = true
	return hit or interception < INF

static func _friendly(b: RefCounted, p: Dictionary, start: Vector2) -> bool:
	var first: RefCounted
	var best := INF
	var padding := 13.0 if p.get("context", {}).get("empowered", false) else 5.0
	var stop_at := INF
	if not str(p.get("context", {}).get("intro_kind", "")).is_empty():
		var block := SPACE.obstacle_contact(start, p.position, 5, b.solid_obstacles, true)
		stop_at = float(block.get("fraction", INF))
	var prop_contact: Dictionary = b.props.projectile_contact(start, p.position) if not b.props.items.is_empty() and p.get("context", {}).get("direct", false) else {"fraction":INF}
	for enemy in b.enemies:
		if enemy.dead or not enemy.targetable: continue
		if Geometry2D.get_closest_point_to_segment(enemy.position, start, p.position).distance_to(enemy.position) <= enemy.radius + padding:
			var arrival := SPACE.circle_entry(start - enemy.position, p.position - enemy.position, enemy.radius + padding)
			if arrival >= stop_at or arrival > prop_contact.fraction: continue
			if arrival < best: first = enemy; best = arrival
	if first != null:
		var impact: Dictionary = b.delivery_context(p.context)
		impact.impact_origin = start
		impact.impact_direction = p.velocity.normalized()
		b._hits.append({"target":first, "context":impact})
		# Pure presentation descriptor: the immutable launch context supplies
		# identity even when a different party member is now controlled.
		b.add_presentation_effect({"kind":"impact", "origin":first.position, "direction":p.velocity.normalized(), "radius":26.0,
			"life":0.22, "color":"basic" if p.context.direct else "support", "source":p.context.source,
			"ability":p.context.ability, "cast":p.context.cast, "direct":p.context.direct, "visual_time":b.director.elapsed,
			"delivery":int(impact.get("delivery",0)), "target_id":first.damage_owner().id, "body_height":first.body_height, "secondary":bool(p.context.get("secondary",false))})
		return true
	if prop_contact.fraction < stop_at:
		b.props.hit_prop(b, prop_contact.prop, p.context)
		return true
	return stop_at < INF
