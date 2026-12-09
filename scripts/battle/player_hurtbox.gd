extends RefCounted
## One shared world-space danger core. Attack reach, pickup and body spacing stay separate.
const SPACE := preload("res://scripts/battle/battle_space.gd")
const RADIUS := 4.0

# Actor positions remain ground/foot anchors; animation bounds never move the core.
static func center(actor_position: Vector2) -> Vector2:
	return actor_position + Vector2(0, -SPACE.ACTOR_BODY_HEIGHT * 0.5)

static func contains_swept(projectile_start: Vector2, projectile_end: Vector2, projectile_radius: float, actor_start: Vector2, actor_end: Vector2) -> bool:
	return sweep_time(projectile_start, projectile_end, projectile_radius, actor_start, actor_end) < INF

# Path entries hold a world point and the fraction of the physics tick it was
# reached. Used during a dash because a chord can cut across a rounded solid.
static func path_position(path: Array, fraction: float, fallback: Vector2) -> Vector2:
	if path.is_empty(): return fallback
	for i in range(1, path.size()):
		var after: Dictionary = path[i]
		if fraction > after.at: continue
		var before: Dictionary = path[i - 1]
		return Vector2(before.point).lerp(after.point, inverse_lerp(before.at, after.at, fraction))
	return path.back().point

static func sweep_time(start: Vector2, finish: Vector2, radius: float, actor_start: Vector2, actor_end: Vector2,
		path: Array = [], end_fraction: float = 1.0) -> float:
	var combined := RADIUS + maxf(0, radius)
	if path.is_empty():
		var entry := SPACE.circle_entry(start - center(actor_start), finish - center(actor_end), combined)
		return entry * end_fraction if entry < INF else INF
	var from: Vector2 = path[0].point
	var at := 0.0
	for i in range(1, path.size()):
		var next: Dictionary = path[i]
		var until := minf(next.at, end_fraction)
		var to := from.lerp(next.point, inverse_lerp(at, next.at, until))
		var moving_start := start.lerp(finish, at / end_fraction) if end_fraction > 0 else start
		var moving_end := start.lerp(finish, until / end_fraction) if end_fraction > 0 else finish
		var entry := SPACE.circle_entry(moving_start - center(from), moving_end - center(to), combined)
		if entry < INF: return lerpf(at, until, entry)
		if until >= end_fraction: break
		from = to
		at = until
	return INF
