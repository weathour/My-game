extends RefCounted
const HURTBOX := preload("res://scripts/battle/player_hurtbox.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")
## This descriptor is the single source for warning drawing and player collision.
static func contains(g: Dictionary, point: Vector2, padding: float = HURTBOX.RADIUS) -> bool:
	var origin: Vector2 = g.get("origin", Vector2.ZERO)
	var direction: Vector2 = g.get("direction", Vector2.RIGHT)
	var offset := point - origin
	var radius := float(g.get("radius", 60))
	match str(g.get("shape", "disc")):
		"union":
			for part: Dictionary in g.get("parts", []):
				if contains(part, point, padding): return true
			return false
		"line":
			return Geometry2D.get_closest_point_to_segment(point, origin, origin + direction * float(g.get("length", 240))).distance_to(point) <= float(g.get("half_width", 18)) + padding
		"sector", "fan":
			if offset.length() > radius + padding: return false
			if offset.length() <= padding: return true
			return absf(wrapf(offset.angle() - direction.angle(), -PI, PI)) <= float(g.get("spread", 1.4)) * 0.5 + asin(minf(1, padding / offset.length()))
		"ring", "ring_gap":
			if offset.length() > radius + padding: return false
			if offset.length() < float(g.get("inner_radius", 0)) - padding: return false
			if g.shape == "ring": return true
			var half_gap := float(g.get("gap_width", 1.2)) * 0.5
			var clearance := asin(minf(1, padding / maxf(padding, offset.length())))
			return absf(wrapf(offset.angle() - float(g.get("gap_angle", direction.angle())), -PI, PI)) >= maxf(0, half_gap - clearance)
		_: return offset.length() <= radius + padding

static func contains_actor(g: Dictionary, actor_position: Vector2, padding: float = HURTBOX.RADIUS) -> bool:
	return contains(g, HURTBOX.center(actor_position), padding)

static func translate(g: Dictionary, offset: Vector2) -> void:
	g.origin += offset
	for part: Dictionary in g.get("parts", []): translate(part, offset)

# Swept contact with a live strip in the strip's frame of reference. Movement
# traces preserve a dash's bends around cover, as well as its exact hit time.
static func strip_contact(g: Dictionary, actor_path: Array, previous: Vector2, actor: Vector2,
		travel: Vector2, earliest: float, latest: float) -> float:
	if earliest > latest: return INF
	var trace := actor_path
	if trace.is_empty(): trace = [{"point":previous, "at":0.0}, {"point":actor, "at":1.0}]
	for i in range(1, trace.size()):
		var begin := maxf(earliest, trace[i - 1].at)
		var end := minf(latest, trace[i].at)
		if end < begin: continue
		var shift := travel / maxf(latest, .00001)
		var start := HURTBOX.center(HURTBOX.path_position(trace, begin, previous)) - shift * begin
		var finish := HURTBOX.center(HURTBOX.path_position(trace, end, actor)) - shift * end
		var contact := _strip_entry(g, start, finish)
		if contact < INF: return lerpf(begin, end, contact)
	return INF

static func _strip_entry(g: Dictionary, start: Vector2, finish: Vector2) -> float:
	if g.shape == "union":
		var first := INF
		for part: Dictionary in g.parts: first = minf(first, _strip_entry(part, start, finish))
		return first
	var capsule := {"a":g.origin, "b":g.origin + g.direction * g.length, "radius":g.half_width}
	return float(SPACE.solid_entry(start, finish, HURTBOX.RADIUS, capsule, true).get("fraction", INF))

# The actor argument is its ground anchor, while descriptors lock the danger core.
static func descriptor(enemy: RefCounted, action: Dictionary, actor: Vector2, bounds: Rect2 = SPACE.BOUNDS) -> Dictionary:
	var target_point := HURTBOX.center(actor)
	var direction: Vector2 = (target_point - enemy.position).normalized()
	if direction == Vector2.ZERO: direction = Vector2.RIGHT
	direction = direction.rotated(float(action.get("aim_offset", 0.0)))
	var shape := str(action.get("shape", "sector"))
	var kind := str(action.get("action", action.get("id", "")))
	var origin: Vector2 = target_point if shape == "marker" or kind in ["pot", "marker"] else enemy.position
	var length := float(action.get("length", 240))
	# Clip along the locked ray. Clamping x/y independently changes its angle;
	# reusing that endpoint's distance with the original direction can overshoot.
	if shape == "line": length = bounded_ray_length(origin, direction, length, enemy.radius, bounds)
	var windup := float(action.get("windup", .9))
	var projectile_only := kind in ["shot", "fan"]
	var g := {"action_id":kind, "move_id":str(action.get("id", kind)), "owner_id":enemy.id,
		"action_serial":enemy.action_serial, "attack_step":enemy.attack_index, "phase":"tell", "shape":shape,
		"origin":origin, "direction":direction, "length":length, "radius":float(action.get("radius", action.get("range", 70))),
		"half_width":float(action.get("half_width", enemy.radius)), "spread":float(action.get("spread", 1.7)),
		"inner_radius":float(action.get("inner_radius", 0)), "gap_angle":direction.angle() + float(action.get("gap_angle", 0)),
		"gap_width":float(action.get("gap_width", 1.2)), "remaining":windup, "total":windup,
		"recovery":float(action.get("recovery", 1.6)), "projectile_only":projectile_only, "visual_id":enemy.visual_id,
		"warning_policy":str(action.get("warning_policy", "none" if projectile_only else "area")),
		"damage":0.0 if kind in ["heal", "command", "summon"] else enemy.damage * float(action.get("damage_scale", 1))}
	if kind == "pot": g.pot_duration = float(action.get("duration", 3.0))
	return g

static func bounded_ray_length(origin: Vector2, direction: Vector2, requested: float, body_radius: float, bounds: Rect2 = SPACE.BOUNDS) -> float:
	var lower := bounds.position + Vector2.ONE * body_radius
	var upper := bounds.end - Vector2.ONE * body_radius
	var length := maxf(0, requested)
	for axis in 2:
		if absf(direction[axis]) <= 0.000001: continue
		var boundary: float = upper[axis] if direction[axis] > 0 else lower[axis]
		length = minf(length, maxf(0, (boundary - origin[axis]) / direction[axis]))
	return length
