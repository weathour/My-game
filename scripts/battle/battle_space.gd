extends RefCounted
## Shared world geometry. Camera pixels and texture dimensions never define play bounds.
const ACTOR_BODY_HEIGHT := 72.0
const SIZE := Vector2(3200, 1800)
const BOUNDS := Rect2(Vector2.ZERO, SIZE)
const CENTER := SIZE * 0.5
const PLAYER_MARGIN := Vector2(55, 65)
const FIELD_POSITIONS := [Vector2(440, 320), Vector2(2760, 320), Vector2(440, 1480), Vector2(2760, 1480)]

static func clamp_point(point: Vector2, margin: Vector2 = Vector2(30, 30)) -> Vector2:
	return point.clamp(margin, SIZE - margin)

## Entry time and outward normal of a swept point in a box. A body already
## overlapping a newly placed solid can leave without being trapped in it.
static func box_entry(start: Vector2, finish: Vector2, box: Rect2, include_inside: bool = false) -> Dictionary:
	if box.has_point(start):
		return {"fraction":0.0, "normal":(start - finish).normalized()} if include_inside else {}
	var travel := finish - start
	var entry := 0.0
	var exit := 1.0
	var normal := Vector2.ZERO
	for axis in 2:
		if is_zero_approx(travel[axis]):
			if start[axis] < box.position[axis] or start[axis] > box.end[axis]: return {}
			continue
		var a := (box.position[axis] - start[axis]) / travel[axis]
		var z := (box.end[axis] - start[axis]) / travel[axis]
		if minf(a, z) >= entry:
			entry = minf(a, z)
			normal = Vector2.ZERO
			normal[axis] = -signf(travel[axis])
		exit = minf(exit, maxf(a, z))
		if entry > exit: return {}
	return {"fraction":entry, "normal":normal} if normal != Vector2.ZERO else {}

static func circle_entry(start: Vector2, finish: Vector2, radius: float) -> float:
	var outside := start.length_squared() - radius * radius
	if outside <= 0: return 0.0
	var travel := finish - start
	var length_squared := travel.length_squared()
	var toward := start.dot(travel)
	var discriminant := toward * toward - length_squared * outside
	if length_squared <= 0 or toward >= 0 or discriminant < 0: return INF
	var entry := (-toward - sqrt(discriminant)) / length_squared
	return entry if entry <= 1.0 else INF

static func motion_contact(start: Vector2, finish: Vector2, radius: float, solids: Dictionary) -> Dictionary:
	var best := {"fraction":INF}
	var box := BOUNDS.grow(-radius)
	var travel := finish - start
	for axis in 2:
		if (travel[axis] > 0 and finish[axis] >= box.end[axis]) or (travel[axis] < 0 and finish[axis] <= box.position[axis]):
			var edge := box.end[axis] if travel[axis] > 0 else box.position[axis]
			var fraction := maxf(0.0, (edge - start[axis]) / travel[axis])
			if fraction < best.fraction:
				var normal := Vector2.ZERO
				normal[axis] = -signf(travel[axis])
				best = {"fraction":fraction, "normal":normal, "obstacle_id":""}
	for id in solids:
		var rect: Rect2 = solids[id]
		var hit := box_entry(start, finish, rect.grow(radius))
		if not hit.is_empty() and hit.fraction < best.fraction:
			best = hit
			best.obstacle_id = id
	if best.fraction == INF: return {}
	best.position = clamp_point(start.lerp(finish, best.fraction), Vector2.ONE * radius)
	return best

static func barrier_contact(start: Vector2, finish: Vector2, radius: float, barriers: Array, projectile: bool = false) -> Dictionary:
	var best := {"fraction":INF}
	for barrier: Dictionary in barriers:
		var forward: Vector2 = barrier.direction
		var side := forward.orthogonal()
		var a: Vector2 = start - barrier.position
		var z: Vector2 = finish - barrier.position
		var extents: Vector2 = barrier.half_extents
		var hit := box_entry(Vector2(a.dot(forward), a.dot(side)), Vector2(z.dot(forward), z.dot(side)),
			Rect2(-extents, extents * 2).grow(radius), projectile)
		if hit.is_empty() or hit.fraction >= best.fraction: continue
		var normal: Vector2 = hit.normal
		best = {"fraction":hit.fraction, "normal":forward * normal.x + side * normal.y, "barrier":barrier,
			"position":start.lerp(finish, hit.fraction)}
	return {} if best.fraction == INF else best

static func reinforcement(actor: Vector2, rng: RandomNumberGenerator) -> Vector2:
	# Arrivals surround the current engagement, not the far edges of a larger map.
	# This ellipse lies outside the reference camera view, with a safe approach gap.
	for attempt in 20:
		var angle := rng.randf_range(0, TAU)
		var point := actor + Vector2(cos(angle) * 760, sin(angle) * 460) * rng.randf_range(1.0, 1.25)
		if BOUNDS.grow(-45).has_point(point): return point
	return clamp_point(actor + (CENTER - actor).normalized() * 600, Vector2(45, 45))

static func challenge_position(actor: Vector2) -> Vector2:
	# Bosses and field elites arrive within the ongoing fight, including near corners.
	return clamp_point(actor + Vector2(0, 300 if actor.y < 400 else -300), Vector2(100, 100))
