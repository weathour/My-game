extends RefCounted
## Bounded first-slice query. Does not know roles, input, or the current scene.
static func nearest(enemies: Array, origin: Vector2, reach: float, previous_id: int = -1) -> RefCounted:
	var selected: RefCounted
	var previous: RefCounted
	var distance := reach * reach
	for enemy in enemies:
		if enemy.dead or not enemy.targetable: continue
		var candidate: float = origin.distance_squared_to(enemy.position)
		if enemy.id == previous_id and candidate <= reach * reach: previous = enemy
		if candidate <= distance:
			distance = candidate
			selected = enemy
	if previous != null and (selected == null or distance >= origin.distance_squared_to(previous.position) * 0.49): return previous
	return selected

## Pick a reachable cluster anchor. A lone boss is a valid target for the mark.
static func cluster_anchor(enemies: Array, origin: Vector2, reach: float, radius: float) -> RefCounted:
	var candidates: Array = []
	for enemy in enemies:
		if not enemy.dead and enemy.targetable and enemy.hp_owner == null and enemy.rank != "object" and origin.distance_squared_to(enemy.position) <= reach * reach:
			candidates.append(enemy)
	var best: RefCounted
	var best_count := 0
	var best_distance := INF
	for anchor in candidates:
		var count := 0
		for enemy in candidates:
			if anchor.position.distance_squared_to(enemy.position) <= radius * radius: count += 1
		var distance := origin.distance_squared_to(anchor.position)
		if count > best_count or (count == best_count and distance < best_distance):
			best = anchor
			best_count = count
			best_distance = distance
	return best

static func in_shape(enemies: Array, origin: Vector2, direction: Vector2, reach: float, narrow: bool, circle: bool) -> Array:
	var result: Array = []
	for enemy in enemies:
		if enemy.dead or not enemy.targetable: continue
		var offset: Vector2 = enemy.position - origin
		if offset.length() > reach + enemy.radius: continue
		if circle or (offset.dot(direction) >= -enemy.radius and (absf(offset.cross(direction)) < 22 + enemy.radius if narrow else offset.normalized().dot(direction) > 0.15)):
			result.append(enemy)
	return result
