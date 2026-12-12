extends RefCounted
## Only this object owns stage gates and the mutually exclusive field choice.
const ENEMY := preload("res://scripts/battle/enemy_runtime.gd")
const CATALOG := preload("res://scripts/content/enemy_catalog.gd")
const STAGES := preload("res://scripts/content/stage_catalog.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")
var configuration_error := ""
var config: Dictionary
var elapsed := 0.0
var kills := 0
var boss_spawned := false
var field := -1
var card_elite := false
var equipment_elite := false
var spawn_remaining := 0.6
var serial := 0
var wave_cursor := 0
var elite_cursor := 0
var bounds := SPACE.BOUNDS
var solids: Dictionary = {}
var props: RefCounted
var field_positions: Array[Vector2] = []
var rng := RandomNumberGenerator.new()
const FIELD_POSITIONS := SPACE.FIELD_POSITIONS

func _init(value: Dictionary, seed_value: int) -> void:
	config = value.duplicate(true)
	rng.seed = seed_value
	configuration_error = "; ".join(STAGES.runtime_errors(config))
	if not configuration_error.is_empty(): return
	bounds.size = config.get("arena_size", SPACE.SIZE)
	for solid in config.get("arena_solids", []): solids[solid.id] = solid
	for point: Vector2 in FIELD_POSITIONS: field_positions.append(bounds.position + point * (bounds.size / SPACE.SIZE))

func tick(delta: float, live_count: int, actor: Vector2, living: Array = [], actor_velocity: Vector2 = Vector2.ZERO) -> Array:
	if not configuration_error.is_empty(): return []
	elapsed += delta
	var spawns: Array = []
	if not boss_spawned and (elapsed >= config.boss_time or (elapsed>=float(config.get("boss_min_time",0.0)) and kills >= config.boss_kills)):
		boss_spawned = true
		var boss := spawn("boss", SPACE.challenge_position(actor, bounds))
		if boss != null: spawns.append(boss)
	if boss_spawned: return spawns
	var elites: Array = config.get("encounter_elites", [])
	while elite_cursor < elites.size() and elapsed >= float(elites[elite_cursor].at):
		var elite := spawn(str(elites[elite_cursor].id), SPACE.challenge_position(actor, bounds))
		if elite == null: return spawns
		spawns.append(elite)
		elite_cursor += 1
	spawn_remaining -= delta
	if spawn_remaining <= 0:
		var wave: Dictionary = config.waves[0]
		for candidate in config.waves:
			if elapsed >= candidate.at: wave = candidate
		spawn_remaining += float(wave.get("interval", config.spawn_interval))
		var cycle: Array = wave.cycle
		var opening: Array = config.get("opening_ranks", [])
		var first_cycle: Array = config.get("opening_cycle", [])
		var role_counts: Dictionary={}
		for existing in living:
			if not existing.dead and existing.parent_id==0:
				var role:=str(existing.params.get("role","melee"))
				role_counts[role]=int(role_counts.get(role,0))+1
		var base_angle:=rng.randf_range(-PI,PI)
		if actor_velocity.length_squared()>1: base_angle=actor_velocity.angle()
		var formation:=str(wave.get("formation","surround"))
		var count:=mini(int(wave.count),maxi(0,config.enemy_cap-live_count))
		for i in count:
			var point: Vector2
			if not wave.has("formation"): point=SPACE.reinforcement(actor,rng,bounds)
			else:
				var angle:=base_angle
				if formation=="surround": angle+=TAU*i/maxi(1,count)+rng.randf_range(-.15,.15)
				elif formation=="flank": angle+=(-1 if i%2==0 else 1)*PI*.5+rng.randf_range(-.25,.25)
				else: angle+=(float(i)/maxi(1,count-1)-.5)*float(wave.get("formation_spread",1.1))
				var center: Vector2=actor+actor_velocity*float(wave.get("intercept_lead",1.0)) if formation=="intercept" else actor
				var radius:=float(wave.get("spawn_radius",620.0))
				point=SPACE.clamp_point(center+Vector2(cos(angle)*radius,sin(angle)*radius*.70),Vector2(45,45),bounds)
				if point.distance_to(actor)<260: point=SPACE.reinforcement(actor,rng,bounds)
			if wave_cursor < opening.size():
				# Keep spawn clocks, counts and RNG progression. A moving player
				# can close with a rank, but nobody spawns on top of them.
				var entry: Vector2 = config.get("entry", bounds.get_center())
				var fixed: Vector2 = entry + opening[wave_cursor]
				if fixed.distance_to(actor) >= 240: point = fixed
			var kind := str(first_cycle[wave_cursor] if wave_cursor < first_cycle.size() else cycle[wave_cursor % cycle.size()])
			var definition:=CATALOG.definition(kind)
			var role:=str(definition.get("params",{}).get("role","melee"))
			if int(role_counts.get(role,0))<int(config.get("role_caps",{}).get(role,999)):
				var enemy:=spawn(kind,point)
				if enemy==null: return spawns
				spawns.append(enemy);role_counts[role]=int(role_counts.get(role,0))+1
			wave_cursor+=1
	return spawns

func spawn(kind: String, point: Vector2) -> RefCounted:
	if not configuration_error.is_empty(): return null
	var definition_id := kind
	if kind == "boss": definition_id = str(config.boss_definition)
	if kind in ["card_elite", "equipment_elite"]:
		var slot := 0 if kind == "card_elite" else 1
		if not bool(config.get("fields_enabled", true)) or config.field_elites.size() <= slot:
			configuration_error = "No field elite definition for " + kind
			return null
		definition_id = str(config.field_elites[slot])
	var definition := CATALOG.definition(definition_id)
	var errors := CATALOG.runtime_errors(definition)
	if not errors.is_empty():
		configuration_error = "Enemy %s: %s" % [definition_id, "; ".join(errors)]
		return null
	serial += 1
	var enemy := ENEMY.new(serial, definition, point, bounds)
	if kind in ["card_elite", "equipment_elite"]:
		enemy.kind = kind
		enemy.reward_tag = "card" if kind == "card_elite" else "equipment"
	if enemy.rank != "boss": enemy.hp *= float(config.enemy_hp)
	else: enemy.hp = float(config.boss_hp)
	enemy.max_hp = enemy.hp
	if enemy.rank == "boss":
		var poise: Array = config.get("boss_poise", [])
		for i in mini(poise.size(), enemy.forms.size()): enemy.forms[i].max_poise = float(poise[i])
		var recovery_scale := float(config.get("boss_recovery_scale", 1.0))
		if recovery_scale != 1.0:
			for form: Dictionary in enemy.forms:
				for action: Dictionary in form.attacks: action.recovery = float(action.get("recovery", 1.0)) * recovery_scale
		enemy.configure_form_budget(float(config.boss_hp))
		if config.has("pillar_slam_mass"): enemy.params.pillar_slam_mass = float(config.pillar_slam_mass)
	var blocked := solids
	if props != null and not props.items.is_empty(): blocked = solids.merged(props.spawn_footprints())
	if bounds != SPACE.BOUNDS or not blocked.is_empty():
		enemy.position = SPACE.open_point(point, enemy.radius, blocked, bounds)
		if not SPACE.obstacle_contact(enemy.position, enemy.position, enemy.radius, blocked, true).is_empty():
			configuration_error = "No clear spawn for " + definition_id
			return null
		enemy.anchor_position = enemy.position
	enemy.damage *= float(config.enemy_damage)
	return enemy

func derivative(descriptor: Dictionary, living: Array) -> RefCounted:
	var enemy := spawn(str(descriptor.definition_id), descriptor.position)
	if enemy == null: return null
	if descriptor.has("visual_id"): enemy.visual_id = str(descriptor.visual_id)
	if descriptor.has("body_height"): enemy.body_height = float(descriptor.body_height)
	enemy.parent_id = int(descriptor.get("parent_id", 0))
	enemy.counts_for_threshold = false
	enemy.xp = 0
	enemy.reward_tag = ""
	if descriptor.has("lifetime"): enemy.params.lifetime = float(descriptor.lifetime)
	if descriptor.has("hp_owner_id"):
		for owner in living:
			if owner.id == int(descriptor.hp_owner_id):
				enemy.hp_owner = owner; enemy.hp_owner_id = owner.id
				enemy.hp = owner.hp; enemy.max_hp = owner.max_hp; enemy.damage = owner.damage; enemy.speed = owner.speed
				enemy.cooldown = 2.0
				owner.params.partner_body = enemy.id
				owner.params.turn_body = owner.id
	return enemy

func choose_field(index: int) -> bool:
	if not bool(config.get("fields_enabled", true)): return false
	if field != -1 or index < 0 or index > 3: return false
	field = index
	return true

func defeated(enemy: RefCounted) -> void:
	if enemy.death_reason not in ["", "killed"]: return
	if enemy.reward_tag == "card" or enemy.kind == "card_elite": card_elite = true
	if enemy.reward_tag == "equipment" or enemy.kind == "equipment_elite": equipment_elite = true
	if enemy.counts_for_threshold: kills += 1
