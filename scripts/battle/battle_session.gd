extends RefCounted
## One disposable attempt. No UI, disk access, role talents, or global scene lookups.
const HURTBOX := preload("res://scripts/battle/player_hurtbox.gd")
const SPATIAL := preload("res://scripts/battle/enemy_spatial_grid.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const CHARACTER := preload("res://scripts/battle/character_runtime.gd")
const SITUATION := preload("res://scripts/battle/battle_situation.gd")
const DIRECTOR := preload("res://scripts/battle/stage_director.gd")
const DELIVERY := preload("res://scripts/battle/ability_delivery.gd")
const MOTION := preload("res://scripts/battle/projectile_motion.gd")
const HITS := preload("res://scripts/battle/hit_resolution.gd")
const TARGETS := preload("res://scripts/battle/targeting.gd")
const ENEMIES := preload("res://scripts/battle/enemy_system.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")
const MECHANICS := preload("res://scripts/battle/combat_mechanics.gd")
const DEFENSES := preload("res://scripts/battle/battle_defenses.gd")
const PROPS := preload("res://scripts/battle/battle_props.gd")
const LEVEL_HP_RECOVERY := 0.35
const LEVEL_MP_RECOVERY := 0.45
const DASH_COOLDOWN := 1.3
const DASH_DURATION := 0.18
const DASH_SPEED := 1000.0

var attempt_id: String
var members: Array
var characters: Dictionary = {}
var roster: Dictionary
var equipment: Dictionary
var situation := SITUATION.new()
var director: RefCounted
var position := SPACE.CENTER
var facing := Vector2.RIGHT
var active := 0
var switch_cooldown := 0.0
var dash_cooldown := 0.0
var dash_remaining := 0.0
var dash_direction := Vector2.RIGHT
var _dash_perfect := false
var _dash_fraction := 0.0
var enemies: Array = []
var projectiles: Array = []
var pending_patterns: Array = []
var spatial := SPATIAL.new()
var arena_bounds := SPACE.BOUNDS
var solid_obstacles: Dictionary = {}
var props: RefCounted
var defenses := DEFENSES.new()
var _actor_previous_position := SPACE.CENTER
var _actor_path: Array[Dictionary] = []
var gems: Array = []
var effects: Array = []
var hazards: Array = []
var telegraphs: Array = []
var delivery_serial := 0
# Cosmetic facts have their own identity and never consume gameplay delivery ids.
var presentation_serial := 0
var target_hold := 0.0
var enemy_slow := 0.0
var enemy_slow_remaining := 0.0
var events: Array = []
var outcome := ""
var result: Dictionary = {}
var paused := false
var target_id := -1
var cast_serial := 0
var _switch_intent := 0
var _dash_intent := false
var _skill_intents: Array[int] = []
var _hits: Array = []
var hit_resolution := HITS.new()
var mechanics: RefCounted

func _init(request: Dictionary) -> void:
	attempt_id = request.attempt_id
	members = request.members.duplicate()
	roster = request.characters.duplicate(true)
	equipment = request.equipment.duplicate(true)
	director = DIRECTOR.new(situation.prepare(request.stage, request.get("completed", [])), int(request.seed))
	arena_bounds = director.bounds
	solid_obstacles = director.solids
	props = PROPS.new(director.config if director.configuration_error.is_empty() else {})
	director.props = props
	position = director.config.get("entry", arena_bounds.get_center())
	situation.focus = position
	var bonuses := C.owned_bonuses(roster)
	for id in members: characters[id] = CHARACTER.new(id, roster[id], C.attributes(id, int(roster[id].level), bonuses, equipment))
	mechanics = MECHANICS.new(self)
	if _fail_configuration(): return
	if str(director.config.get("encounter_mode", "")) == "boss_duel":
		enemies.append_array(director.tick(0, 0, position, enemies))

func current() -> RefCounted:
	return characters[members[active]]

func request_switch(direction: int) -> void:
	if not paused and outcome.is_empty(): _switch_intent = signi(direction)

func request_skill(slot: int) -> void:
	if not paused and outcome.is_empty() and slot in [0, 1] and slot not in _skill_intents: _skill_intents.append(slot)

func request_dash() -> void:
	if not paused and outcome.is_empty(): _dash_intent = true

func set_paused(value: bool) -> void:
	paused = value
	_switch_intent = 0
	_dash_intent = false
	_skill_intents.clear()

## A frame has four damage boundaries. Flush each batch before a later action
## can move a body, enter a new form, or hand control to another party member.
func tick(delta: float, movement: Vector2) -> void:
	if paused or not outcome.is_empty() or _fail_configuration(): return
	_advance_clocks(delta)
	var actor := current()
	var speed: float = actor.movement_speed(enemy_slow)
	_move_and_spawn(delta, movement, speed)
	if _fail_configuration(): return
	_update_target(delta, movement)
	_party_actions(actor)
	_resolve_hits()
	mechanics.step_displacement(delta)
	_resolve_hits()
	_collect_form_events()
	var transition_safe := _has_safe_transition()
	var hostile := _step_enemies(delta, speed)
	if _fail_configuration(): return
	_update_projectiles(delta, hostile.hits, hostile.hit_sources)
	_resolve_hits()
	hit_resolution.incoming_damage(self, actor, hostile.hits, hostile.hit_sources, transition_safe)
	_resolve_hits()
	_collect_form_events()
	_cleanup_sources()
	var boss_dead := hit_resolution.remove_defeated(self)
	situation.advance(self)
	_finish_frame(actor, boss_dead, delta)

func _advance_clocks(delta: float) -> void:
	events.clear()
	_hits.clear()
	switch_cooldown = maxf(0, switch_cooldown - delta)
	dash_cooldown = maxf(0, dash_cooldown - delta)
	for character in characters.values(): character.tick(delta)
	for enemy in enemies: enemy.advance_control(delta)
	defenses.tick(self, delta)
	mechanics.tick(delta)
	if dash_remaining <= 0: _process_switch()
	enemy_slow_remaining = maxf(0, enemy_slow_remaining - delta)
	if enemy_slow_remaining <= 0: enemy_slow = 0

func _move_and_spawn(delta: float, movement: Vector2, speed: float) -> void:
	_actor_previous_position = position
	var walk_velocity := movement.limit_length(1) * speed
	_advance_player(delta, movement, walk_velocity)
	var ordinary_count := 0
	for enemy in enemies:
		if not enemy.dead and enemy.parent_id == 0 and enemy.rank in ["ordinary", "heavy"]: ordinary_count += 1
	var velocity := (position - _actor_previous_position) / delta if delta > 0 and (_dash_fraction > 0 or not solid_obstacles.is_empty()) else walk_velocity
	enemies.append_array(director.tick(delta, ordinary_count, position, enemies, velocity))
	spatial.rebuild(enemies)

func _update_target(delta: float, movement: Vector2) -> void:
	target_hold = maxf(0, target_hold - delta)
	var target := TARGETS.nearest(enemies, position, 580, target_id)
	if target != null:
		if target.id != target_id and target_hold <= 0: target_id = target.id; target_hold = 0.25
		for locked in enemies:
			if locked.id == target_id and not locked.dead: facing = (locked.position - position).normalized(); break
	elif movement.length_squared() > 0.01: facing = movement.normalized()

func _party_actions(actor: RefCounted) -> void:
	if _dash_fraction <= 0:
		for slot in _skill_intents:
			var manuals: Array = C.definition(actor.id).manual
			if slot < manuals.size(): _cast(manuals[slot], actor, true, true)
		_skill_intents.clear()
		_cast(C.basic(actor.id, equipment), actor, true)
		for ability in C.definition(actor.id).automatic: _cast(ability, actor, true)
	mechanics.try_emergency_rescue(actor)
	for id in members:
		if id == actor.id or characters[id].dead: continue
		var support: Resource = C.definition(id).support
		if support != null and not mechanics.support_is_reactive(id, support): _cast(support, characters[id], false)

func _step_enemies(delta: float, speed: float) -> Dictionary:
	var hostile := ENEMIES.step(enemies, position, delta, {
		"hazards":hazards, "patterns":pending_patterns, "spatial":spatial, "projectiles":projectiles,
		"actor_previous":_actor_previous_position, "actor_path":_actor_path, "actor_speed":speed,
		"config":director.config, "barriers":defenses.barriers, "bounds":arena_bounds,
		"solids":solid_obstacles, "props":props,
	})
	if not hostile.configuration_errors.is_empty():
		director.configuration_error = "; ".join(hostile.configuration_errors)
		return {}
	for spawn_descriptor in hostile.spawns:
		var child: RefCounted = director.derivative(spawn_descriptor, enemies)
		if child == null:
			return {}
		enemies.append(child)
	for ritual: Dictionary in hostile.lantern_rituals:
		props.summon_plague_lanterns(ritual.boss, ritual.sites, hazards)
	events.append_array(hostile.events)
	for key: String in hostile.broken_pillars: props.shatter_pillar(self, key)
	for contact in hostile.barrier_blocks: defenses.block_enemy(self, contact)
	for event in hostile.events:
		if event.kind == "enemy_slow": enemy_slow = float(event.slow); enemy_slow_remaining = float(event.duration)
	_refresh_telegraphs()
	_cancel_transition_sources()
	projectiles.append_array(hostile.projectiles)
	effects.append_array(hostile.effects)
	return hostile

func _finish_frame(actor: RefCounted, boss_dead: bool, delta: float) -> void:
	if characters.JIA.dead:
		_finish("failed")
		return
	if actor.dead:
		active = 0
		target_id = -1
		dash_remaining = 0
		events.append({"kind":"message", "text":"%s阵亡，贾苇索接战。" % actor.id})
	if boss_dead:
		var swept_amount := 0.0
		var swept_count := gems.size()
		for gem in gems: grant_experience(gem.amount)
		for gem in gems: swept_amount += float(gem.amount)
		if swept_count > 0: events.append({"kind":"xp_pickup", "amount":swept_amount, "position":position, "count":swept_count, "collection":"victory_sweep", "time":director.elapsed})
		gems.clear()
		if director.elapsed <= director.config.bonus_time: grant_experience(18.0)
		_finish("victory")
		return
	_update_gems(delta)
	if director.field == -1 and director.config.get("fields_enabled", true):
		for i in 4:
			if position.distance_to(director.field_positions[i]) < 38: choose_field(i); break
	for i in range(effects.size() - 1, -1, -1):
		effects[i].life -= delta
		if effects[i].life <= 0: effects.remove_at(i)

func _process_switch() -> void:
	var direction := _switch_intent
	_switch_intent = 0
	if direction == 0 or switch_cooldown > 0: return
	for offset in range(1, members.size()):
		var next := posmod(active + direction * offset, members.size())
		if not characters[members[next]].dead:
			var previous: String = current().id
			active = next
			switch_cooldown = 0.5
			target_id = -1
			add_presentation_fact({"kind":"active_switch", "previous":previous, "source":current().id,
				"position":position, "direction":facing, "time":director.elapsed})
			var intro: Resource = C.definition(current().id).intro
			if intro != null: _cast(intro, current(), true)
			return

func _advance_player(delta: float, movement: Vector2, walk_velocity: Vector2) -> void:
	_actor_path.clear()
	_dash_fraction = 0.0
	if _dash_intent and is_zero_approx(dash_cooldown) and not current().dead:
		dash_direction = facing.normalized() if movement.is_zero_approx() else movement.normalized()
		if dash_direction.is_zero_approx(): dash_direction = Vector2.RIGHT
		dash_cooldown = DASH_COOLDOWN
		dash_remaining = DASH_DURATION
		_dash_perfect = false
		add_presentation_fact({"kind":"dash_start", "id":current().id, "position":position,
			"direction":dash_direction, "time":director.elapsed})
	_dash_intent = false
	if dash_remaining <= 0:
		move_player(position + walk_velocity * delta)
		return
	var burst_time := minf(delta, dash_remaining)
	dash_remaining = maxf(0, dash_remaining - delta)
	if is_zero_approx(dash_remaining): dash_remaining = 0.0
	_dash_fraction = burst_time / delta if delta > 0 else 1.0
	var trace: Array[Vector2] = [position]
	var start := position
	move_player(position + dash_direction * DASH_SPEED * burst_time, trace)
	_actor_path.append({"point":start, "at":0.0})
	var time := 0.0
	for i in range(1, trace.size()):
		var distance := trace[i].distance_to(trace[i - 1])
		if distance <= 0.00001 or delta <= 0: continue
		time = minf(_dash_fraction, time + distance / (DASH_SPEED * delta))
		_actor_path.append({"point":trace[i], "at":time})
		if time >= _dash_fraction: break
	if time < _dash_fraction: _actor_path.append({"point":position, "at":_dash_fraction})
	if not position.is_equal_approx(start):
		add_presentation_fact({"kind":"dash_travel", "id":current().id, "origin":start, "position":position,
			"direction":dash_direction, "time":director.elapsed})
	if burst_time < delta:
		move_player(position + walk_velocity * (delta - burst_time))
		_actor_path.append({"point":position, "at":1.0})

func _dash_protects(fraction: float) -> bool:
	return _dash_fraction > 0 and fraction <= _dash_fraction

func _trigger_perfect_dodge(actor: RefCounted, raw: float, threat: Dictionary) -> void:
	if _dash_perfect or actor.dead or actor.hurt_lock > 0 or raw <= 0: return
	_dash_perfect = true
	var restored: float = mechanics.perfect_dodge(actor)
	var point := HURTBOX.path_position(_actor_path, float(threat.get("contact_fraction", 1)), position)
	add_presentation_fact({"kind":"perfect_dodge", "id":actor.id, "position":point, "direction":dash_direction,
		"threat_kind":threat.threat_kind, "mp_restored":restored, "time":director.elapsed})

## Inspection shares the direct cast query without claiming a target or a cast ID.
func has_ability_target(ability: Resource, actor: RefCounted) -> bool:
	return outcome.is_empty() and DELIVERY.pick_target(self, ability, actor, true) != null

func manual_cost(ability: Resource, id: String = "") -> float:
	var key: String = current().id if id.is_empty() else id
	if not characters.has(key) or not outcome.is_empty(): return ability.mana_cost
	return mechanics.cost(ability, characters[key], true)

func mechanic_status(id: String) -> Dictionary:
	if outcome.is_empty(): return mechanics.status(id)
	if not characters.has(id): return {}
	return {"id":id, "dead":characters[id].dead, "shield":0.0, "core":"", "label":"", "value":0.0, "max":0.0, "remaining":0.0, "detail":"", "support_available":false, "windows":[]}

func _resolve_hits() -> void:
	hit_resolution.outgoing(self)

func _cast(ability: Resource, source: RefCounted, direct: bool, manual: bool = false) -> bool:
	return DELIVERY.cast_ability(self, ability, source, direct, manual)

func _execute_payload(cast: Dictionary) -> void:
	DELIVERY.deliver(self, cast)

func _update_projectiles(delta: float, incoming: Array, incoming_sources: Array = []) -> void:
	MOTION.step(self, delta, incoming, incoming_sources)

func begin_stagger(enemy: RefCounted, context: Dictionary, direction: Vector2) -> void:
	interrupt_enemy_action(enemy)
	enemy.state = "stagger"
	add_presentation_fact({"kind":"stagger_break", "enemy_id":enemy.id, "rank":enemy.rank, "position":enemy.position,
		"definition_id":enemy.definition_id, "form_index":enemy.form_index, "duration":enemy.stagger_remaining,
		"vulnerability":enemy.STAGGER_VULNERABILITY, "source":str(context.source), "ability":str(context.ability),
		"cast":int(context.cast), "time":director.elapsed, "direction":direction})

func _update_gems(delta: float) -> void:
	for i in range(gems.size() - 1, -1, -1):
		var gap: Vector2 = position - gems[i].position
		if gap.length() < 125: gems[i].position += gap.normalized() * 330 * delta
		if gap.length() < 35:
			events.append({"kind":"xp_pickup", "amount":float(gems[i].amount), "position":gems[i].position, "count":1, "collection":"contact", "time":director.elapsed})
			grant_experience(gems[i].amount)
			gems.remove_at(i)

func grant_experience(amount: float, only_id: String = "") -> void:
	var recipients: Array = members if only_id.is_empty() else [only_id]
	var previous_levels := {}
	for id in recipients:
		var character: RefCounted = characters[id]
		character.xp += amount / recipients.size()
	while true:
		# Recipients gained the same share. The largest surplus crossed its
		# threshold first, with ties sharing the new owned bonuses.
		var surplus := -1
		var leveled: Array = []
		for id in recipients:
			var character: RefCounted = characters[id]
			var overflow: int = character.experience_units - roundi(C.xp_required(character.level) * 6)
			if overflow < 0 or overflow < surplus: continue
			if overflow > surplus:
				surplus = overflow
				leveled.clear()
			leveled.append(id)
		if leveled.is_empty(): break
		for id in leveled:
			var character: RefCounted = characters[id]
			previous_levels.get_or_add(id, character.level)
			character.experience_units = surplus
			character.level += 1
			roster[id].level = character.level
		var bonuses := C.owned_bonuses(roster)
		for id in members:
			var character: RefCounted = characters[id]
			character.stats = C.attributes(id, character.level, bonuses, equipment)
			if id in leveled and not character.dead:
				character.hp = minf(character.stats.hp, character.hp + character.stats.hp * LEVEL_HP_RECOVERY)
				character.mp = minf(character.stats.mp, character.mp + character.stats.mp * LEVEL_MP_RECOVERY)
	for id in recipients:
		var character: RefCounted = characters[id]
		roster[id] = character.snapshot()
		if previous_levels.has(id):
			events.append({"kind":"level", "id":id, "level":character.level, "levels_gained":character.level - previous_levels[id]})

func choose_field(index: int) -> bool:
	if paused or not outcome.is_empty() or not director.choose_field(index): return false
	var actor := current()
	match index:
		0:
			var bonuses := C.owned_bonuses(roster)
			actor.hp = minf(actor.stats.hp, actor.hp + actor.stats.hp * (0.6 + bonuses.get("supply_hp", 0.0)))
			actor.mp = minf(actor.stats.mp, actor.mp + actor.stats.mp * (0.6 + bonuses.get("supply_mp", 0.0)))
		1: grant_experience(24.0, actor.id)
		2, 3:
			var elite: RefCounted = director.spawn("card_elite" if index == 2 else "equipment_elite", SPACE.challenge_position(position, arena_bounds))
			if elite == null:
				_fail_configuration()
				return false
			enemies.append(elite)
	events.append({"kind":"message", "text":["补给已使用", "当前人物获得修习经验", "额外选卡精英已出现", "装备精英已出现"][index]})
	return true

func _fail_configuration() -> bool:
	if director.configuration_error.is_empty(): return false
	_finish("failed")
	result.configuration_error = director.configuration_error
	events.append({"kind":"configuration_error", "message":director.configuration_error})
	return true

func _finish(value: String) -> void:
	if not outcome.is_empty(): return
	outcome = value
	var records := {}
	for id in members: records[id] = characters[id].snapshot()
	result = {"attempt_id":attempt_id, "outcome":outcome, "characters":records,
		"card_elite":director.card_elite, "equipment_elite":director.equipment_elite,
		"elapsed":director.elapsed, "kills":director.kills, "fast_clear":director.elapsed <= float(director.config.get("bonus_time", 0.0))}
	projectiles.clear()
	pending_patterns.clear()
	hazards.clear()
	telegraphs.clear()
	for enemy in enemies:
		if enemy.plague_lanterns > 0: props.remove_owner_lanterns(enemy)
		enemy.telegraph.clear(); enemy.windup = 0; enemy.active_remaining = 0; enemy.state = "removed"; enemy.death_reason = "combat_end"
	effects.clear()
	_hits.clear()
	mechanics.clear()
	defenses.barriers.clear()
	for actor in characters.values(): actor.clear_temporary()

func delivery_context(original: Dictionary) -> Dictionary:
	delivery_serial += 1
	var copy := original.duplicate()
	copy.delivery = delivery_serial
	return copy

func _refresh_telegraphs() -> void:
	telegraphs.clear()
	for enemy in enemies:
		if not enemy.dead and not enemy.telegraph.is_empty(): telegraphs.append(enemy.telegraph)
	for hazard in hazards:
		if hazard.phase == "tell": telegraphs.append(hazard)

func _cleanup_sources() -> void:
	var dead_ids := {}
	for enemy in enemies:
		if enemy.dead:
			dead_ids[enemy.id] = true
			if enemy.plague_lanterns > 0: props.remove_owner_lanterns(enemy)
	for enemy in enemies:
		if enemy.hp_owner != null:
			enemy.hp = enemy.hp_owner.hp
			if enemy.hp_owner.dead: enemy.dead = true; enemy.death_reason = "source_cancel"
		if dead_ids.has(enemy.parent_id) and bool(enemy.params.get("remove_with_owner", false)):
			enemy.dead = true; enemy.death_reason = "source_cancel"
	for i in range(hazards.size() - 1, -1, -1):
		if dead_ids.has(int(hazards[i].owner_id)): hazards.remove_at(i)
	for index in range(pending_patterns.size()-1,-1,-1):
		if dead_ids.has(int(pending_patterns[index].source_id)): pending_patterns.remove_at(index)
	# Also retire a wisp cleared after its own turn by a later ranged hit.
	for index in range(projectiles.size() - 1, -1, -1):
		if projectiles[index].get("dispelled", false): projectiles.remove_at(index)
	_refresh_telegraphs()

func _collect_form_events() -> void:
	for enemy in enemies:
		if enemy.phase_change_pending:
			# A larger second form at the base of a wall must have room to move.
			enemy.position = SPACE.open_point(enemy.position, enemy.radius, solid_obstacles, arena_bounds)
			events.append(ENEMIES.phase_event(enemy))
			enemy.phase_change_pending = false
			var push := float(director.config.get("phase_shock_push", 0.0))
			if enemy.kind == "boss" and push > 0:
				for key: String in solid_obstacles.keys(): props.shatter_pillar(self, key)
				var before := position
				var direction: Vector2 = enemy.position.direction_to(position)
				if direction == Vector2.ZERO: direction = Vector2.DOWN
				move_player(position + direction * push)
				add_presentation_fact({"kind":"phase_shockwave", "position":enemy.position, "player_from":before,
					"player_to":position, "enemy_id":enemy.id, "damage":0.0})
	_cancel_transition_sources()

func _cancel_transition_sources() -> void:
	var transitioning := {}
	for enemy in enemies:
		if enemy.transition_remaining > 0: transitioning[enemy.id] = true
	if transitioning.is_empty(): return
	# Phantom collaborators may own a pending action of their own. Retire its
	# source together with the old form before any delayed attack advances.
	for child in enemies:
		if transitioning.has(child.parent_id) and not child.targetable:
			transitioning[child.id] = true
			child.dead = true
			child.death_reason = "source_cancel"
	for i in range(hazards.size() - 1, -1, -1):
		if transitioning.has(int(hazards[i].owner_id)): hazards.remove_at(i)
	for i in range(projectiles.size() - 1, -1, -1):
		if bool(projectiles[i].get("hostile", false)) and transitioning.has(int(projectiles[i].get("source_id", projectiles[i].get("source", -1)))): projectiles.remove_at(i)
	for index in range(pending_patterns.size()-1,-1,-1):
		if transitioning.has(int(pending_patterns[index].source_id)): pending_patterns.remove_at(index)

func _has_safe_transition() -> bool:
	for enemy in enemies:
		if not enemy.dead and enemy.transition_remaining > 0: return true
	return false

func register_solid_obstacle(id: String, bounds: Rect2) -> void:
	if not id.is_empty() and bounds.has_area(): solid_obstacles[id] = bounds

func remove_solid_obstacle(id: String) -> void:
	solid_obstacles.erase(id)

func move_player(destination: Vector2, trace: Array[Vector2] = []) -> void:
	position = SPACE.slide(position, destination, SPACE.PLAYER_RADIUS, solid_obstacles, arena_bounds, SPACE.PLAYER_MARGIN, {}, trace)

func dash_player(destination: Vector2) -> void:
	var inset := SPACE.PLAYER_MARGIN - Vector2.ONE * SPACE.PLAYER_RADIUS
	var bounds := arena_bounds.grow_individual(-inset.x, -inset.y, -inset.x, -inset.y)
	var contact := SPACE.motion_contact(position, destination, SPACE.PLAYER_RADIUS, solid_obstacles, bounds)
	position = destination if contact.is_empty() else Vector2(contact.position).move_toward(position, SPACE.CONTACT_GAP)

func arena_presentation() -> Array[Dictionary]:
	return props.presentation_states(solid_obstacles)

func interrupt_enemy_action(enemy: RefCounted) -> void:
	var body_ids := [enemy.id]
	enemy.interrupt_action()
	if enemy.params.has("partner_body"):
		for body in enemies:
			if body.hp_owner == enemy and not body.dead:
				body.interrupt_action()
				body_ids.append(body.id)
	for i in range(hazards.size() - 1, -1, -1):
		if hazards[i].owner_id in body_ids and (hazards[i].phase == "tell" or hazards[i].get("held", false)):
			hazards.remove_at(i)
	for i in range(pending_patterns.size() - 1, -1, -1):
		if pending_patterns[i].source_id in body_ids: pending_patterns.remove_at(i)

static func hurt_radius() -> float:
	return HURTBOX.RADIUS

# These records are presentation facts only; no consumer is permitted to resolve hits.
func add_presentation_effect(effect: Dictionary) -> void:
	presentation_serial += 1
	var descriptor := effect.duplicate(true)
	descriptor.presentation_id = presentation_serial
	effects.append(descriptor)
	if str(descriptor.get("kind", "")) != "impact":
		var fact := descriptor.duplicate(true)
		fact.effect_kind = str(fact.kind)
		fact.kind = "ability_release"
		events.append(fact)

func presentation_states() -> Array[Dictionary]:
	if not outcome.is_empty(): return []
	var states: Array[Dictionary] = mechanics.presentation_states()
	for barrier in defenses.barriers: states.append(defenses.barrier_fact(barrier))
	return states

func companion_support(context: Dictionary, support_kind: String, origin: Vector2, point: Vector2, direction: Vector2, radius: float, recipient: String, enemy_id: int = -1) -> void:
	add_presentation_fact({"kind":"companion_support", "support_kind":support_kind, "companion_id":context.source,
		"source":context.source, "ability":context.ability, "cast":context.cast, "origin":origin, "position":point,
		"direction":direction, "radius":radius, "recipient":recipient, "target_id":enemy_id, "time":director.elapsed})

func add_presentation_fact(fact: Dictionary) -> void:
	presentation_serial += 1
	var entry := fact.duplicate(true)
	entry.presentation_id = presentation_serial
	events.append(entry)
