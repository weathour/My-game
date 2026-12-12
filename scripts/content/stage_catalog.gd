extends RefCounted
## Validate encounter structure independently of chapter balance and map position.
const ENEMIES := preload("res://scripts/content/enemy_catalog.gd")
const WHITE_GATE := preload("res://scripts/content/chapters/white_gate/stages.gd")
const ROUTE_ORDER := WHITE_GATE.ROUTE_ORDER
const STAGES := WHITE_GATE.STAGES

static func stage(id: String) -> Dictionary:
	return STAGES.get(id, {}).duplicate(true)

## Fail before simulation when a stage cannot supply its authored spawn definitions.
static func runtime_errors(value: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key in ["boss_definition", "boss_time", "boss_kills", "boss_hp", "bonus_time", "enemy_hp", "enemy_damage", "enemy_cap", "spawn_interval", "waves", "field_elites"]:
		if not value.has(key): errors.append("missing " + key)
	if not errors.is_empty(): return errors
	var boss := ENEMIES.definition(str(value.boss_definition))
	if boss.get("rank", "") != "boss": errors.append("invalid boss definition " + str(value.boss_definition))
	for error in ENEMIES.runtime_errors(boss): errors.append("boss: " + error)
	if float(value.boss_hp) <= 0: errors.append("invalid boss health")
	var duel := str(value.get("encounter_mode", "")) == "boss_duel"
	if duel:
		if float(value.boss_time) != 0 or int(value.boss_kills) != 0: errors.append("duel must begin immediately")
		if bool(value.get("fields_enabled", true)) or not value.field_elites.is_empty() or not value.waves.is_empty() or int(value.enemy_cap) != 0: errors.append("duel cannot spawn waves or field elites")
	else:
		if value.waves.is_empty() or float(value.waves[0].get("at", -1)) != 0: errors.append("ordinary encounter requires a wave at time zero")
		if bool(value.get("fields_enabled", true)) and value.field_elites.size() != 2: errors.append("two field elite definitions required")
	for elite_id in value.field_elites:
		var elite := ENEMIES.definition(str(elite_id))
		if elite.get("rank", "") != "field_elite": errors.append("invalid field elite " + str(elite_id))
		for error in ENEMIES.runtime_errors(elite): errors.append(str(elite_id) + ": " + error)
	for encounter in value.get("encounter_elites", []):
		if duel or float(encounter.get("at", -1)) < 0 or ENEMIES.definition(str(encounter.get("id", ""))).get("rank") != "field_elite":
			errors.append("invalid scheduled field elite")
	if value.has("arena_size"):
		var size: Vector2 = value.arena_size
		if size.x < 600 or size.y < 450: errors.append("arena is too small")
		var arena := Rect2(Vector2.ZERO, size)
		var ids := {}
		for solid in value.get("arena_solids", []):
			if not solid.has_all(["id", "kind", "a", "b", "radius"]) or ids.has(solid.id):
				errors.append("solid requires a unique id, capsule endpoints and radius")
				continue
			ids[solid.id] = true
			var radius := float(solid.radius)
			if radius <= 0 or not arena.grow(-radius).has_point(solid.a) or not arena.grow(-radius).has_point(solid.b):
				errors.append("invalid solid placement " + str(solid.id))
		for prop in value.get("arena_props", []):
			if not prop.has_all(["id", "kind", "position", "radius", "hp"]) or ids.has(prop.id):
				errors.append("prop requires a unique id, position, radius and health")
				continue
			ids[prop.id] = true
			if prop.kind not in ["oil_jar", "ghost_lantern"] or float(prop.hp) <= 0 or float(prop.radius) <= 0 or not arena.grow(-float(prop.radius)).has_point(prop.position):
				errors.append("invalid destructible prop " + str(prop.id))
	var previous_time := -1.0
	for wave in value.waves:
		for key in ["at", "count", "cycle"]:
			if not wave.has(key): errors.append("wave missing " + key)
		if not wave.has_all(["at", "count", "cycle"]): continue
		if float(wave.at) < previous_time or float(wave.get("interval", value.spawn_interval)) <= 0 or int(wave.count) <= 0: errors.append("invalid wave schedule")
		previous_time = float(wave.at)
		if wave.cycle.is_empty(): errors.append("empty authored wave cycle")
		for enemy_id in wave.cycle:
			var enemy := ENEMIES.definition(str(enemy_id))
			if enemy.get("rank", "") not in ["ordinary", "heavy"]: errors.append("invalid ordinary definition " + str(enemy_id))
			for error in ENEMIES.runtime_errors(enemy): errors.append(str(enemy_id) + ": " + error)
	return errors

## Validate any chapter's declared order against the stages it supplies.
static func validate(stages: Dictionary = STAGES, order: Array = ROUTE_ORDER) -> Array[String]:
	var errors: Array[String] = []
	var visited := {}
	for id in order:
		if visited.has(id): errors.append("duplicate encounter " + str(id))
		visited[id] = true
		if not stages.has(id): errors.append("unknown encounter " + str(id))
	for id in stages:
		if not visited.has(id): errors.append("unlisted encounter " + str(id))
		var encounter: Dictionary = stages[id]
		var issues := runtime_errors(encounter)
		for error in issues: errors.append(str(id) + ": " + error)
		if not issues.is_empty(): continue
		if encounter.get("encounter_mode", "") == "boss_duel":
			if int(encounter.get("derivative_cap", 0)) != 0 or int(encounter.get("boss_derivative_cap", 0)) != 0:
				errors.append(str(id) + ": duel cannot summon additional bodies")
		elif float(encounter.boss_time) <= 0 or int(encounter.boss_kills) <= 0:
			errors.append(str(id) + ": invalid gate")
	return errors
