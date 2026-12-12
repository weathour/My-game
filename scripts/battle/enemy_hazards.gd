extends RefCounted
## Timers, contact samples and transitions for attacks that outlive their caster's windup.
const SPACE := preload("res://scripts/battle/battle_space.gd")
const GEOMETRY := preload("res://scripts/battle/enemy_geometry.gd")
const HURTBOX := preload("res://scripts/battle/player_hurtbox.gd")
const BOSS := preload("res://scripts/battle/boss_encounters.gd")
const EVENTS := preload("res://scripts/battle/enemy_attack_events.gd")

static func marker_series(geometry: Dictionary, action: Dictionary, bounds: Rect2) -> Dictionary:
	var count := clampi(int(action.get("marker_count", 1)), 1, 5)
	var pot: bool = geometry.action_id == "pot"
	if count <= 1 or (geometry.shape != "marker" and not pot): return geometry
	var points: Array[Dictionary] = []
	var side := Vector2(geometry.direction).orthogonal()
	var spacing := float(action.get("marker_spacing", 180))
	var interval := maxf(.12, float(action.get("marker_delay", .22)))
	for index in count:
		var marker := geometry.duplicate(true)
		marker.origin = SPACE.clamp_point(Vector2(geometry.origin) + side * (index - (count - 1) * .5) * spacing,
			Vector2(35, 35), bounds)
		marker.marker_index = index
		marker.warning_policy = "area"
		marker.projectile_only = false
		# The caster owns the first windup. Subsequent seals count down from
		# admission, so their timers already include any post-release delay.
		if index > 0:
			marker.remaining = float(geometry.remaining) + index * interval + float(geometry.get("impact_delay", 0.0))
			marker.total = marker.remaining
		marker.one_shot = true
		marker.kind = "pot_marker" if pot else "marker_series"
		points.append(marker)
	var first: Dictionary = points.pop_front()
	first.extra_markers = points
	return first

static func queue_impact(geometry: Dictionary, hazards: Array) -> void:
	var marker := geometry.duplicate(true)
	marker.phase = "tell"
	marker.warning_policy = "area"
	marker.projectile_only = false
	marker.kind = "collaboration_array"
	marker.remaining = geometry.impact_delay
	marker.total = marker.remaining
	hazards.append(marker)

static func activate_pot(geometry: Dictionary) -> void:
	geometry.kind = "pot"
	geometry.phase = "active"
	geometry.remaining = float(geometry.get("pot_duration", 3.0))
	geometry.total = geometry.remaining
	geometry.until = .5
	geometry.interval = .7

static func advance(hazards: Array, active_owners: Dictionary, actor: Vector2, delta: float, result: Dictionary,
		actor_path: Array, previous: Vector2) -> void:
	for i in range(hazards.size() - 1, -1, -1):
		var hazard: Dictionary = hazards[i]
		var owner: RefCounted = active_owners.get(int(hazard.owner_id))
		if owner == null or owner.dead:
			hazards.remove_at(i)
			continue
		if hazard.get("kind", "") == "plague_tether":
			hazard.origin = owner.position
			hazard.direction = owner.position.direction_to(hazard.anchor)
			hazard.length = owner.position.distance_to(hazard.anchor)
		if hazard.get("continuous", false):
			_advance_strip(hazard, actor, previous, actor_path, delta, result)
			if hazard.remaining <= 0: hazards.remove_at(i)
			continue
		var due := float(hazard.remaining) if hazard.phase == "tell" else float(hazard.until)
		var fraction := clampf(due / delta, 0, 1) if delta > 0 else 1.0
		var actor_point := HURTBOX.path_position(actor_path, fraction, actor)
		hazard.remaining -= delta
		if hazard.phase == "tell":
			if hazard.remaining > 0: continue
			_release(hazard, owner, actor_point, fraction, result)
			match str(hazard.get("kind", "")):
				"pot_marker": activate_pot(hazard)
				"sky_plant": hazards[i] = BOSS.planted_sky_halberd(hazard)
				_: hazards.remove_at(i)
			continue
		hazard.until -= delta
		if hazard.until <= 0 and hazard.remaining > 0:
			if GEOMETRY.contains_actor(hazard, actor_point):
				if hazard.get("kind", "") == "slow_strip":
					result.events.append({"kind":"enemy_slow", "duration":.4, "slow":float(hazard.get("slow", .25))})
				else:
					EVENTS.record_hit(result, hazard, fraction, "area")
			hazard.until += hazard.interval
		if hazard.remaining <= 0: hazards.remove_at(i)

static func _release(hazard: Dictionary, owner: RefCounted, actor: Vector2, fraction: float, result: Dictionary) -> void:
	if hazard.get("kind", "") != "pot_marker" and GEOMETRY.contains_actor(hazard, actor):
		EVENTS.record_hit(result, hazard, fraction, "area")
	var released := EVENTS.event("enemy_hazard_release", owner, hazard)
	released.geometry.phase = "active"
	result.events.append(released)
	if owner.is_boss_body():
		result.events.append(EVENTS.event("boss_impact", owner, released.geometry))

static func _advance_strip(hazard: Dictionary, actor: Vector2, previous: Vector2, path: Array,
		delta: float, result: Dictionary) -> void:
	if delta <= 0: return
	var available := minf(delta, float(hazard.remaining))
	var travel := Vector2(hazard.get("velocity", Vector2.ZERO)) * available
	var ready := maxf(float(hazard.until), float(hazard.get("arming", 0.0)))
	if ready <= available:
		var contact := GEOMETRY.strip_contact(hazard, path, previous, actor, travel, maxf(0.0, ready / delta), available / delta)
		if contact < INF:
			EVENTS.record_hit(result, hazard, contact, "area")
			hazard.until = float(hazard.interval) + contact * delta
	hazard.until = maxf(0.0, float(hazard.until) - delta)
	if hazard.has("arming"): hazard.arming = maxf(0.0, float(hazard.arming) - delta)
	if not travel.is_zero_approx(): GEOMETRY.translate(hazard, travel)
	if not hazard.get("persistent", false): hazard.remaining -= delta
