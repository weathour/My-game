extends RefCounted
## Deployment footprints and swept interception. Projectile removal is owned by the caller.
const SPACE := preload("res://scripts/battle/battle_space.gd")
const HURTBOX := preload("res://scripts/battle/player_hurtbox.gd")
const CONTENT := preload("res://scripts/content/combat_catalog.gd")
const ABILITY := preload("res://scripts/content/ability_definition.gd")

var barriers: Array = []

func deploy(battle: RefCounted, cast: Dictionary) -> void:
	var p: Dictionary = cast.ability.params
	var point := SPACE.clamp_point(cast.origin + cast.direction * float(p.offset), Vector2(30, 30), battle.arena_bounds)
	var barrier := {"key":"barrier:%s:%d" % [cast.context.source, cast.context.cast],
		"source":cast.context.source, "ability":cast.context.ability, "cast":cast.context.cast,
		"position":point, "direction":cast.direction, "half_extents":Vector2(p.half_depth, p.half_width),
		"remaining":float(p.duration), "push":float(p.push)}
	barriers.append(barrier)
	cast.effect_origin = point
	cast.effect_radius = float(p.half_width)
	_publish_barrier(battle, barrier, "deployed")

func tick(battle: RefCounted, delta: float) -> void:
	for i in range(barriers.size() - 1, -1, -1):
		var barrier: Dictionary = barriers[i]
		barrier.remaining = maxf(0, barrier.remaining - delta)
		if barrier.remaining <= 0:
			_publish_barrier(battle, barrier, "expired")
			barriers.remove_at(i)

func barrier_fact(barrier: Dictionary) -> Dictionary:
	return {"kind":"barrier", "key":barrier.key, "source":barrier.source, "ability":barrier.ability, "cast":barrier.cast,
		"position":barrier.position, "direction":barrier.direction, "half_extents":barrier.half_extents,
		"radius":barrier.half_extents.y, "remaining":barrier.remaining}

func _publish_barrier(battle: RefCounted, barrier: Dictionary, phase: String) -> void:
	var event := barrier_fact(barrier)
	event.phase = phase
	event.time = battle.director.elapsed
	battle.add_presentation_fact(event)

func block_enemy(battle: RefCounted, contact: Dictionary) -> void:
	var enemy: RefCounted = contact.enemy
	var barrier: Dictionary = contact.barrier
	if contact.charging: battle.interrupt_enemy_action(enemy)
	var context := {"source":barrier.source, "ability":barrier.ability, "cast":barrier.cast,
		"attack":battle.characters[barrier.source].stats.attack, "damage_type":ABILITY.DamageType.PHYSICAL,
		"impact_origin":barrier.position, "impact_direction":contact.normal}
	battle.mechanics.knockback(enemy, contact.normal, barrier.push, context)
	battle.add_presentation_fact({"kind":"barrier_block", "key":barrier.key, "source":barrier.source, "cast":barrier.cast,
		"enemy_id":enemy.id, "rank":enemy.rank, "position":contact.position, "direction":contact.normal,
		"charging":contact.charging, "time":battle.director.elapsed})

func clear_in_path(battle: RefCounted, start: Vector2, finish: Vector2, radius: float, context: Dictionary) -> void:
	for i in range(battle.projectiles.size() - 1, -1, -1):
		var projectile: Dictionary = battle.projectiles[i]
		if not _clearable(projectile): continue
		var point: Vector2 = projectile.position
		var closest := start if start == finish else Geometry2D.get_closest_point_to_segment(point, start, finish)
		if closest.distance_to(point) > radius + float(projectile.get("hit_radius", 4)): continue
		_report_clear(battle, projectile, point, context)
		battle.projectiles.remove_at(i)

func intercept_time(battle: RefCounted, projectile: Dictionary, start: Vector2, actor_start: Vector2,
		cover_time: float, actor_path: Array, impact: float, pierced: bool) -> float:
	if not _clearable(projectile): return INF
	var actor: RefCounted = battle.current()
	var guard: Dictionary = battle.mechanics.living_window(actor.id, "projectile_guard")
	var support: Resource
	var companion: RefCounted
	if guard.is_empty():
		for id in battle.mechanics.projectile_guardians:
			var candidate: Resource = CONTENT.definition(id).support
			var member: RefCounted = battle.characters[id]
			if member == actor or member.dead or candidate == null or candidate.mechanic != "projectile_guard": continue
			if member.cooldowns.get(candidate.id, 0) > 0 or member.level < candidate.unlock_level: continue
			support = candidate
			companion = member
			break
	if barriers.is_empty() and guard.is_empty() and support == null: return INF
	var finish: Vector2 = projectile.position
	var radius := float(projectile.get("hit_radius", 4))
	var relative_start := start - HURTBOX.center(actor_start)
	var relative_end := finish - HURTBOX.center(battle.position)
	var contact := SPACE.barrier_contact(start, finish, radius, barriers, true)
	var barrier_time := float(contact.get("fraction", INF))
	var guard_params: Dictionary = guard if support == null else support.params
	var approaching := relative_start.dot(relative_end - relative_start) < 0 or (not actor_path.is_empty() and impact < INF)
	if not guard_params.is_empty() and int(guard_params.get("charges", 0)) > 0 and approaching:
		var guard_time := HURTBOX.sweep_time(start, finish, float(guard_params.radius) + radius - HURTBOX.RADIUS, actor_start, battle.position, actor_path)
		if guard_time < minf(barrier_time, cover_time) and guard_time <= impact:
			if support != null and battle._cast(support, companion, false):
				guard = battle.mechanics.living_window(actor.id, "projectile_guard")
			if not guard.is_empty():
				var point := start.lerp(finish, guard_time)
				guard.charges -= 1
				var context := {"source":guard.owner, "ability":guard.ability, "cast":guard.cast}
				_report_clear(battle, projectile, point, context)
				if not guard.get("countered", false):
					guard.countered = true
					var actor_point := HURTBOX.path_position(actor_path, guard_time, actor_start.lerp(battle.position, guard_time))
					var direction := (point - HURTBOX.center(actor_point)).normalized()
					battle.mechanics.projectile_counter(actor, guard, point, direction)
				return guard_time
	if not contact.is_empty() and barrier_time < cover_time and (barrier_time <= impact or pierced):
		_report_clear(battle, projectile, contact.position, contact.barrier, contact.barrier.key)
		return barrier_time
	return INF

func _clearable(projectile: Dictionary) -> bool:
	return bool(projectile.get("hostile", false)) and bool(projectile.get("clearable", true)) and not bool(projectile.get("dispelled", false))

func _report_clear(battle: RefCounted, projectile: Dictionary, point: Vector2, context: Dictionary, barrier_key: String = "") -> void:
	var velocity: Vector2 = projectile.velocity
	battle.add_presentation_fact({"kind":"projectile_cleared", "source":context.source, "ability":context.ability,
		"cast":context.cast, "position":point, "direction":velocity.normalized(), "barrier_key":barrier_key, "off_field":context.source != battle.current().id,
		"enemy_id":int(projectile.get("source_id", projectile.get("source", 0))), "definition_id":projectile.get("definition_id", ""),
		"action_serial":projectile.get("action_serial", 0), "move_id":projectile.get("move_id", ""), "burst_index":projectile.get("burst_index", 0),
		"bullet_index":projectile.get("bullet_index", -1), "radius":float(projectile.get("hit_radius", 4)), "time":battle.director.elapsed})
