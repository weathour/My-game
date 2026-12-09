extends RefCounted
## Shared world geometry. Camera pixels and texture dimensions never define play bounds.
const ACTOR_BODY_HEIGHT := 72.0
const SIZE := Vector2(3200, 1800)
const BOUNDS := Rect2(Vector2.ZERO, SIZE)
const CENTER := SIZE * 0.5
const PLAYER_RADIUS := 18.0
const PLAYER_MARGIN := Vector2(55, 65)
const FIELD_POSITIONS := [Vector2(440, 320), Vector2(2760, 320), Vector2(440, 1480), Vector2(2760, 1480)]
const CONTACT_GAP := 0.06

static func courtyard_floor(bounds: Rect2) -> Rect2:
	return bounds.grow_individual(-42.0, -58.0, -42.0, -48.0)

static func clamp_point(point: Vector2, margin: Vector2 = Vector2(30, 30), bounds: Rect2 = BOUNDS) -> Vector2:
	return point.clamp(bounds.position + margin, bounds.end - margin)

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

## Rounded solids use a segment and radius. Coincident endpoints are a circle.
static func solid_entry(start: Vector2, finish: Vector2, radius: float, solid: Variant, include_inside: bool = false) -> Dictionary:
	if solid is Rect2: return box_entry(start, finish, solid.grow(radius), include_inside)
	var a: Vector2 = solid.a
	var b: Vector2 = solid.b
	var extent := float(solid.radius) + radius
	var padding := Vector2.ONE * extent
	if not Rect2(start.min(finish), (finish - start).abs()).grow(.01).intersects(
		Rect2(a.min(b) - padding, a.max(b) - a.min(b) + padding * 2)):
		return {}
	var axis := b - a
	var closest := a if a == b else Geometry2D.get_closest_point_to_segment(start, a, b)
	var offset := start - closest
	if offset.length_squared() <= extent * extent:
		if not include_inside and (finish - start).dot(offset) >= 0: return {}
		var normal := offset.normalized()
		if normal.is_zero_approx(): normal = (start - finish).normalized()
		return {"fraction":0.0, "normal":normal}
	var best := {"fraction":INF}
	if a != b:
		var forward := axis.normalized()
		var side := forward.orthogonal()
		var travel := finish - a
		var relative := start - a
		var hit := box_entry(Vector2(relative.dot(forward), relative.dot(side)), Vector2(travel.dot(forward), travel.dot(side)),
			Rect2(0, -extent, axis.length(), extent * 2))
		if not hit.is_empty():
			var normal: Vector2 = hit.normal
			best = {"fraction":hit.fraction, "normal":forward * normal.x + side * normal.y}
	for cap: Vector2 in ([a] if a == b else [a, b]):
		var fraction := circle_entry(start - cap, finish - cap, extent)
		if fraction < best.fraction:
			best = {"fraction":fraction, "normal":(start.lerp(finish, fraction) - cap).normalized()}
	return {} if best.fraction == INF else best

static func obstacle_contact(start: Vector2, finish: Vector2, radius: float, solids: Dictionary, include_inside: bool = false) -> Dictionary:
	var best := {"fraction":INF}
	for id in solids:
		var hit := solid_entry(start, finish, radius, solids[id], include_inside)
		if not hit.is_empty() and hit.fraction < best.fraction:
			best = hit
			best.obstacle_id = id
	if best.fraction == INF: return {}
	best.position = start.lerp(finish, best.fraction)
	return best

static func motion_contact(start: Vector2, finish: Vector2, radius: float, solids: Dictionary, bounds: Rect2 = BOUNDS) -> Dictionary:
	var best := {"fraction":INF}
	var box := bounds.grow(-radius)
	var travel := finish - start
	for axis in 2:
		if (travel[axis] > 0 and finish[axis] >= box.end[axis]) or (travel[axis] < 0 and finish[axis] <= box.position[axis]):
			var edge := box.end[axis] if travel[axis] > 0 else box.position[axis]
			var fraction := maxf(0.0, (edge - start[axis]) / travel[axis])
			if fraction < best.fraction:
				var normal := Vector2.ZERO
				normal[axis] = -signf(travel[axis])
				best = {"fraction":fraction, "normal":normal, "obstacle_id":""}
	var solid := obstacle_contact(start, finish, radius, solids)
	if not solid.is_empty() and solid.fraction < best.fraction: best = solid
	if best.fraction == INF: return {}
	best.position = clamp_point(start.lerp(finish, best.fraction), Vector2.ONE * radius, bounds)
	return best

# Seed trace with start to record the actual swept path through slide contacts.
static func slide(start: Vector2, finish: Vector2, radius: float, solids: Dictionary, bounds: Rect2, margin: Vector2, steering: Dictionary = {}, trace: Array[Vector2] = []) -> Vector2:
	var point := start
	var step := finish - start
	for iteration in 3:
		var clipped := clamp_point(point + step, margin, bounds)
		var hit := {} if solids.is_empty() else obstacle_contact(point, clipped, radius, solids)
		if hit.is_empty():
			if not trace.is_empty(): trace.append(clipped)
			return clipped
		var normal: Vector2 = hit.normal
		var remaining: Vector2 = (clipped - point) * (1.0 - float(hit.fraction))
		point = clamp_point(hit.position + normal * CONTACT_GAP, margin, bounds)
		if not trace.is_empty(): trace.append(point)
		step = remaining.slide(normal)
		if not steering.is_empty():
			var tangent := normal.orthogonal()
			if steering.obstacle_id == "":
				steering.obstacle_id = hit.obstacle_id
				steering.side = -1.0 if tangent.dot(remaining) < -.01 else 1.0
			# The direct approach can point back toward the middle of a long
			# obstacle each tick. Keep moving toward the chosen end.
			if steering.obstacle_id == hit.obstacle_id:
				step = tangent * float(steering.side) * remaining.length() * .85
		if step.length_squared() < .0001: break
	return clamp_point(point, margin, bounds)

static func open_point(point: Vector2, radius: float, solids: Dictionary, bounds: Rect2) -> Vector2:
	var margin := Vector2.ONE * radius
	point = clamp_point(point, margin, bounds)
	for solid in solids.values():
		if solid is Rect2:
			var rect: Rect2 = solid.grow(radius)
			if rect.has_point(point): point.x = rect.position.x - CONTACT_GAP
			continue
		var axis := Vector2(solid.b) - Vector2(solid.a)
		var anchor: Vector2 = solid.a if axis == Vector2.ZERO else Geometry2D.get_closest_point_to_segment(point, solid.a, solid.b)
		var offset := point - anchor
		var extent := float(solid.radius) + radius
		if offset.length_squared() <= extent * extent:
			var normal := offset.normalized() if offset != Vector2.ZERO else (Vector2.UP if axis == Vector2.ZERO else axis.orthogonal().normalized())
			point = anchor + normal * (extent + CONTACT_GAP)
	return clamp_point(point, margin, bounds)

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

static func reinforcement(actor: Vector2, rng: RandomNumberGenerator, bounds: Rect2 = BOUNDS) -> Vector2:
	# Arrivals surround the current engagement, not the far edges of a larger map.
	# This ellipse lies outside the reference camera view, with a safe approach gap.
	for attempt in 20:
		var angle := rng.randf_range(0, TAU)
		var point := actor + Vector2(cos(angle) * 760, sin(angle) * 460) * rng.randf_range(1.0, 1.25)
		if bounds.grow(-45).has_point(point): return point
	return clamp_point(actor + (bounds.get_center() - actor).normalized() * 600, Vector2(45, 45), bounds)

static func challenge_position(actor: Vector2, bounds: Rect2 = BOUNDS) -> Vector2:
	# Bosses and field elites arrive within the ongoing fight, including near corners.
	return clamp_point(actor + Vector2(0, 300 if actor.y - bounds.position.y < 400 else -300), Vector2(100, 100), bounds)
