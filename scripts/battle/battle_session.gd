extends RefCounted
## One disposable attempt. No UI, disk access, role talents, or global scene lookups.
const HURTBOX := preload("res://scripts/battle/player_hurtbox.gd")
const SPATIAL := preload("res://scripts/battle/enemy_spatial_grid.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const CHARACTER := preload("res://scripts/battle/character_runtime.gd")
const DIRECTOR := preload("res://scripts/battle/stage_director.gd")
const ABILITIES := preload("res://scripts/battle/ability_system.gd")
const A := preload("res://scripts/content/ability_definition.gd")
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
# Only presentation provenance; never consulted by damage or reward calculations.
var _last_damage_feedback: Dictionary = {}
var mechanics: RefCounted

func _init(request: Dictionary) -> void:
	attempt_id = request.attempt_id
	members = request.members.duplicate()
	roster = request.characters.duplicate(true)
	equipment = request.equipment.duplicate(true)
	director = DIRECTOR.new(request.stage, int(request.seed))
	arena_bounds = director.bounds
	solid_obstacles = director.solids
	props = PROPS.new(director.config if director.configuration_error.is_empty() else {})
	director.props = props
	position = arena_bounds.get_center()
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

func tick(delta: float, movement: Vector2) -> void:
	if paused or not outcome.is_empty(): return
	if _fail_configuration(): return
	events.clear()
	_hits.clear()
	switch_cooldown = maxf(0, switch_cooldown - delta)
	dash_cooldown = maxf(0, dash_cooldown - delta)
	for character in characters.values(): character.tick(delta)
	for enemy in enemies: enemy.advance_control(delta)
	defenses.tick(self, delta)
	mechanics.tick(delta)
	if dash_remaining <= 0: _process_switch()
	var actor := current()
	_actor_previous_position = position
	enemy_slow_remaining = maxf(0, enemy_slow_remaining - delta)
	if enemy_slow_remaining <= 0: enemy_slow = 0
	var actor_movement_speed: float = (1 - enemy_slow) * actor.stats.move * (1.25 if actor.haste > 0 else 1.0)
	var walk_velocity := movement.limit_length(1) * actor_movement_speed
	_advance_player(delta, movement, walk_velocity)
	var ordinary_count := 0
	for enemy in enemies:
		if not enemy.dead and enemy.parent_id == 0 and enemy.rank in ["ordinary", "heavy"]: ordinary_count += 1
	var velocity := (position - _actor_previous_position) / delta if delta > 0 and (_dash_fraction > 0 or not solid_obstacles.is_empty()) else walk_velocity
	enemies.append_array(director.tick(delta, ordinary_count, position, enemies, velocity))
	spatial.rebuild(enemies)
	if _fail_configuration(): return
	target_hold = maxf(0, target_hold - delta)
	var target := TARGETS.nearest(enemies, position, 580, target_id)
	if target != null:
		if target.id != target_id and target_hold <= 0: target_id = target.id; target_hold = 0.25
		for locked in enemies:
			if locked.id == target_id and not locked.dead: facing = (locked.position - position).normalized(); break
	elif movement.length_squared() > 0.01: facing = movement.normalized()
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
	_resolve_hits()
	mechanics.step_displacement(delta)
	_resolve_hits()
	# Safety cancels already-issued hazards and salvos before they can advance.
	_collect_form_events()
	var transition_safe := _has_safe_transition()
	var hostile := ENEMIES.step(enemies, position, delta, {"hazards":hazards, "patterns":pending_patterns, "spatial":spatial, "projectiles":projectiles, "actor_previous":_actor_previous_position, "actor_path":_actor_path, "config":director.config, "actor_speed":actor_movement_speed, "barriers":defenses.barriers,
		"bounds":arena_bounds, "solids":solid_obstacles, "props":props})
	if not hostile.configuration_errors.is_empty():
		director.configuration_error = "; ".join(hostile.configuration_errors)
		_fail_configuration()
		return
	for spawn_descriptor in hostile.spawns:
		var child: RefCounted = director.derivative(spawn_descriptor, enemies)
		if child == null:
			_fail_configuration()
			return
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
	var incoming: Array = hostile.hits
	var incoming_sources: Array = hostile.hit_sources
	_update_projectiles(delta, incoming, incoming_sources)
	# All already-issued impacts resolve before terminal state. Rendering never budgets damage.
	_resolve_hits()
	var incoming_order := range(incoming.size())
	if incoming_order.size() > 1:
		incoming_order.sort_custom(func(a: int, b: int) -> bool:
			var first := float(incoming_sources[a].get("contact_fraction", 1.0))
			var second := float(incoming_sources[b].get("contact_fraction", 1.0))
			return a < b if first == second else first < second)
	for incoming_index in incoming_order:
		if transition_safe or _has_safe_transition(): continue
		var threat: Dictionary = incoming_sources[incoming_index]
		if bool(threat.get("dash_pierce", true)) and _dash_protects(float(threat.get("contact_fraction", 1))):
			_trigger_perfect_dodge(actor, float(incoming[incoming_index]), threat)
			continue
		var hit_result := {}
		var loss: float = mechanics.receive_hit(actor, float(incoming[incoming_index]), equipment, hit_result)
		if bool(hit_result.get("processed", false)):
			var player_event := threat.duplicate()
			player_event.source_position = player_event.get("position", position)
			player_event.direction = (position - Vector2(player_event.source_position)).normalized()
			player_event.merge(hit_result, true)
			player_event.merge({"kind":"player_hit", "id":actor.id, "position":position, "time":director.elapsed}, true)
			events.append(player_event)
			mechanics.try_emergency_rescue(actor)
		if loss > 0:
			events.append({"kind":"hurt", "amount":loss, "id":actor.id})
			var damage_event := threat.duplicate()
			damage_event.merge({"kind":"damage_taken", "amount":loss, "id":actor.id, "time":director.elapsed}, true)
			events.append(damage_event)
	_resolve_hits()
	_collect_form_events()
	_cleanup_sources()
	var boss_dead := false
	for i in range(enemies.size() - 1, -1, -1):
		var enemy: RefCounted = enemies[i]
		if not enemy.dead: continue
		var killed: bool = enemy.death_reason in ["", "killed"]
		if killed:
			var had_card_reward: bool = director.card_elite
			var had_equipment_reward: bool = director.equipment_elite
			director.defeated(enemy)
			var final_boss: bool = enemy.kind == "boss" and enemy.hp_owner == null
			boss_dead = boss_dead or final_boss
			if final_boss: events.append({"kind":"boss_defeated", "id":enemy.id, "enemy_id":enemy.id, "position":enemy.position, "phase":enemy.form_index, "form_index":enemy.form_index, "definition_id":enemy.definition_id, "form_count":enemy.form_count, "form_name":enemy.form_name})
			if enemy.xp > 0: gems.append({"position":enemy.position, "amount":enemy.xp})
			var kill_event := _enemy_feedback(enemy)
			kill_event.merge({"source":"", "ability":"", "mechanic":"", "cast":0, "cast_id":0, "delivery":0, "direct":false, "secondary":false, "direction":Vector2.ZERO}, true)
			kill_event.merge(_last_damage_feedback.get(enemy.id, {}), true)
			# A transformed/banked death retains its causal source but its current
			# corpse appearance and position, rather than a stale impact snapshot.
			kill_event.merge(_enemy_feedback(enemy), true)
			kill_event.merge({"kind":"kill", "id":enemy.id, "living":enemy.rank != "object", "lethal":true, "time":director.elapsed}, true)
			events.append(kill_event)
			var reward_kind := "card" if director.card_elite and not had_card_reward else "equipment" if director.equipment_elite and not had_equipment_reward else ""
			if not reward_kind.is_empty():
				var reward_event := kill_event.duplicate()
				reward_event.merge({"kind":"elite_defeated", "reward_kind":reward_kind, "provisional":true, "requires_victory":true}, true)
				events.append(reward_event)
		else: events.append({"kind":"enemy_remove", "id":enemy.id, "reason":enemy.death_reason})
		_last_damage_feedback.erase(enemy.id)
		enemies.remove_at(i)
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

func manual_cost(ability: Resource, id: String = "") -> float:
	var key: String = current().id if id.is_empty() else id
	if not characters.has(key) or not outcome.is_empty(): return ability.mana_cost
	return mechanics.cost(ability, characters[key], true)

func mechanic_status(id: String) -> Dictionary:
	if outcome.is_empty(): return mechanics.status(id)
	if not characters.has(id): return {}
	return {"id":id, "dead":characters[id].dead, "shield":0.0, "core":"", "label":"", "value":0.0, "max":0.0, "remaining":0.0, "detail":"", "support_available":false, "windows":[]}

func _resolve_hits() -> void:
	if _hits.is_empty(): return
	var deliveries := {}
	var basic_returns := {}
	var index := 0
	while index < _hits.size():
		var hit: Dictionary = _hits[index]
		index += 1
		# Intro sparks and prop bursts inherit the same line of sight as the strike.
		if hit.context.has("intro_cover_origin") and not hit.context.has("wall_contact"):
			if not SPACE.obstacle_contact(hit.context.intro_cover_origin, hit.target.position, 0, solid_obstacles, true).is_empty():
				continue
		var receiver: RefCounted = hit.target.damage_owner()
		var group := str(hit.context.get("delivery", -index)) + ":" + str(receiver.id)
		if deliveries.has(group): continue
		deliveries[group] = true
		var previous_budget: float = receiver.remaining_health_budget()
		var previous_phase: int = receiver.form_index
		var feedback := _enemy_feedback(hit.target)
		mechanics.resolve_hit(hit.target, hit.context)
		var applied := maxf(0, previous_budget - receiver.remaining_health_budget())
		if hit.context.has("wall_contact"):
			var wall: Dictionary = hit.context.wall_contact.duplicate()
			wall.merge({"kind":"wall_slam", "enemy_id":receiver.id, "rank":receiver.rank, "definition_id":receiver.definition_id,
				"source":hit.context.source, "ability":hit.context.ability, "cast":hit.context.cast, "damage":applied,
				"stun_remaining":receiver.wall_stun_remaining, "time":director.elapsed}, true)
			add_presentation_fact(wall)
		if applied > 0:
			if bool(hit.context.get("basic", false)) and not basic_returns.has(hit.context.cast):
				basic_returns[hit.context.cast] = true
				mechanics.reward_basic_hit(hit.context.source, hit.context)
			var direction: Vector2 = hit.context.get("impact_direction", Vector2.ZERO)
			if hit.context.get("direct", false) and hit.context.get("ability_kind", -1) in [A.Kind.NOVA, A.Kind.SWEEP]:
				var radial := Vector2(hit.context.impact_origin).direction_to(feedback.position)
				if not radial.is_zero_approx(): direction = radial
			feedback.merge({"kind":"damage_dealt", "enemy_id":receiver.id, "definition_id":receiver.definition_id, "phase":previous_phase, "amount":applied,
				"source":str(hit.context.get("source", "")), "ability":str(hit.context.get("ability", "")), "mechanic":str(hit.context.get("mechanic", "")),
				"direct":bool(hit.context.get("direct", false)), "secondary":bool(hit.context.get("secondary", false)), "manual":bool(hit.context.get("manual",false)), "ability_kind":int(hit.context.get("ability_kind",-1)), "time":director.elapsed,
				"cast":int(hit.context.get("cast", 0)), "cast_id":int(hit.context.get("cast", 0)), "delivery":int(hit.context.get("delivery", 0)),
				"damage_type":int(hit.context.get("damage_type", 0)), "lethal":receiver.dead,
				"combo_step":int(hit.context.get("combo_step", 0)), "empowered":bool(hit.context.get("empowered", false)),
				"manual_slot":int(hit.context.get("manual_slot", -1)), "intro_kind":str(hit.context.get("intro_kind", "")),
				"direction":direction, "slow":float(hit.context.get("slow",0)), "duration":float(hit.context.get("duration",0))}, true)
			events.append(feedback)
			_last_damage_feedback[receiver.id] = feedback.duplicate()
	_hits.clear()

func _enemy_feedback(enemy: RefCounted) -> Dictionary:
	return {"enemy_id":enemy.id, "target_id":enemy.id, "definition_id":enemy.definition_id, "position":enemy.position,
		"rank":enemy.rank, "enemy_kind":enemy.kind, "target_kind":enemy.kind, "visual_id":enemy.visual_id,
		"radius":enemy.radius, "body_height":enemy.body_height, "form_count":enemy.form_count, "form_name":enemy.form_name,
		"material":str(enemy.definition.get("material", enemy.params.get("material", ""))),
		"target_is_elite":enemy.rank == "field_elite" or enemy.kind in ["card_elite", "equipment_elite"],
		"target_is_boss":enemy.kind == "boss", "phase":enemy.form_index}

func _cast(ability: Resource, source: RefCounted, direct: bool, manual: bool = false) -> bool:
	if not manual and source.cooldowns.get(ability.id, 0.0) > 0: return false
	var query_reach: float = mechanics.query_reach(ability, source, direct)
	# Melee impacts already include each receiver's radius. Use that same
	# eligibility before aiming, without borrowing a larger neighbor's radius.
	var melee_shape: bool = ability.kind in [A.Kind.SWEEP, A.Kind.THRUST]
	var target: RefCounted
	if not ability.params.has("intro_kind"):
		var candidates: Array = TARGETS.in_shape(enemies, position, facing, query_reach, false, true) if melee_shape else enemies
		target = TARGETS.nearest(candidates, position, INF if melee_shape else query_reach, target_id)
		if bool(ability.params.get("cluster", false)):
			target = TARGETS.cluster_anchor(enemies, position, query_reach, float(ability.params.radius))
		if direct and (melee_shape or ability.kind == A.Kind.PROJECTILE):
			if target == null:
				target = props.nearest(position, query_reach, melee_shape)
			elif director.config.boss_definition == "B12":
				var lantern: RefCounted = props.nearest(position, query_reach, melee_shape, "plague_lantern")
				if lantern != null and position.distance_squared_to(lantern.position) < position.distance_squared_to(target.position):
					target = lantern
	cast_serial += 1
	var cast := ABILITIES.activate(ability, source, position, target, facing, equipment, direct, cast_serial, mechanics.cost(ability, source, manual), manual)
	if cast.has("error"):
		if manual: events.append({"kind":"message", "text":cast.error})
		return false
	cast = mechanics.prepare(cast)
	events.append({"kind":"cast", "id":source.id, "ability":str(ability.id), "paid":float(cast.context.paid), "manual":manual, "direct":direct,
		"shield_spent":float(cast.context.get("shield_spent", 0)), "ammo_spent":int(cast.context.get("ammo_spent", 0)), "time":director.elapsed,
		"position":cast.origin, "origin":cast.origin, "direction":cast.direction, "cast":int(cast.context.cast), "cast_id":int(cast.context.cast),
		"damage_type":ability.damage_type, "ability_kind":ability.kind, "reach":cast.reach,
		"combo_step":cast.context.combo_step, "empowered":cast.context.empowered,
		"manual_slot":cast.context.manual_slot, "intro_kind":cast.context.intro_kind})
	if manual: events.append({"kind":"message", "text":ability.title})
	_execute_payload(cast)
	mechanics.on_paid(cast)
	return true

func _execute_payload(cast: Dictionary) -> void:
	var sound_before := {}
	for id in members:
		var actor: RefCounted = characters[id]
		sound_before[id] = {"hp":actor.hp,"mp":actor.mp,"shield":actor.shield}
	var ability: Resource = cast.ability
	var context: Dictionary = delivery_context(cast.context)
	var intro_kind := str(context.get("intro_kind", ""))
	context.impact_origin = cast.origin
	context.impact_direction = cast.direction
	cast = cast.duplicate()
	cast.context = context
	var source: RefCounted = characters[context.source]
	var targets: Array = mechanics.receivers(source, ability.target_scope)
	if not mechanics.special(cast):
		match ability.kind:
			A.Kind.HEAL:
				for receiver in targets: mechanics.heal(receiver, ability.damage_scale + source.level * 1.5, ability.params)
				if bool(ability.params.get("cleanse", false)) and not targets.is_empty():
					mechanics.cleanse(source, context)
			A.Kind.MANA:
				for receiver in targets: receiver.mp = minf(receiver.stats.mp, receiver.mp + ability.damage_scale)
			A.Kind.WARD:
				for receiver in targets: mechanics.add_shield(receiver, ability.damage_scale, float(ability.params.get("shield_cap_ratio", 0.35)))
			A.Kind.PROJECTILE:
				projectiles.append({"position":cast.origin, "velocity":cast.direction * 420, "life":cast.reach / 420 + 0.2, "hostile":false, "context":context})
			_:
				var shape := str(cast.get("shape", ""))
				var narrow: bool = shape == "thrust" if not shape.is_empty() else ability.kind == A.Kind.THRUST
				var circle: bool = shape == "ring" if not shape.is_empty() else ability.kind == A.Kind.NOVA
				var cleave := bool(context.get("empowered", false))
				var origin: Vector2 = cast.get("effect_origin", cast.origin)
				context.impact_origin = origin
				var dash_strike := cast.has("dash_end")
				# The formation takes effect at a distance. Contact and burst entries
				# use the actual stage cover, including new roster entries.
				var melee_intro := not intro_kind.is_empty() and intro_kind != "bagua"
				if melee_intro and not solid_obstacles.is_empty(): context.intro_cover_origin = origin
				var cover := solid_obstacles if dash_strike or melee_intro else {}
				if dash_strike and not cover.is_empty():
					var end: Vector2 = cast.origin + cast.direction * cast.reach
					var contact := SPACE.obstacle_contact(cast.origin, end, 0, cover, true)
					if not contact.is_empty(): cast.reach *= float(contact.fraction)
				for enemy in TARGETS.in_shape(enemies, origin, cast.direction, cast.reach, narrow, circle, cleave):
					if not dash_strike or SPACE.obstacle_contact(origin, enemy.position, 0, cover, true).is_empty():
						_hits.append({"target":enemy, "context":context})
				props.hit_shape(self, origin, cast.direction, cast.reach, narrow, circle, context, cover)
	for id in sound_before:
		var actor: RefCounted = characters[id]
		var hp_delta: float = actor.hp-float(sound_before[id].hp)
		var mp_delta: float = actor.mp-float(sound_before[id].mp)
		var shield_delta: float = actor.shield-float(sound_before[id].shield)
		if hp_delta>0 or mp_delta>0 or shield_delta>0:
			add_presentation_fact({"kind":"ability_effect","source":source.id,"ability":str(ability.id),"cast":context.cast,"cast_id":context.cast,"delivery":int(context.get("delivery",0)),"secondary":bool(context.get("secondary",false)),"recipient":id,"position":cast.origin,"hp_delta":maxf(0,hp_delta),"mp_delta":maxf(0,mp_delta),"shield_delta":maxf(0,shield_delta),"direct":bool(context.direct),"intro_kind":str(context.get("intro_kind",""))})
	if not intro_kind.is_empty():
		add_presentation_fact({"kind":"intro_strike", "id":source.id, "source":source.id, "ability":context.ability,
			"cast":context.cast, "intro_kind":intro_kind, "origin":cast.origin, "position":cast.get("effect_origin", cast.origin),
			"direction":cast.direction, "radius":cast.reach, "time":director.elapsed, "direct":true, "ability_kind":ability.kind})
		return
	var direct: bool = context.direct
	var manual: bool = bool(context.get("manual", false))
	var color := "support" if not direct else "manual" if manual else "basic"
	var support_kind := str(ability.params.get("support_kind", ""))
	if not direct and not bool(context.get("secondary", false)) and not support_kind.is_empty():
		companion_support(context, support_kind, cast.origin, cast.get("effect_origin", cast.origin), cast.direction,
			float(cast.get("effect_radius", cast.reach)), current().id, int(cast.target_id) if ability.params.get("cluster", false) else -1)
	var beneficiary := ""
	var beneficiaries: Array = []
	if ability.kind in [A.Kind.HEAL, A.Kind.MANA, A.Kind.WARD]:
		for receiver in targets: beneficiaries.append(receiver.id)
		if not targets.is_empty(): beneficiary = targets[0].id
	add_presentation_effect({"kind":"ring" if ability.kind == A.Kind.NOVA else "slash" if ability.kind in [A.Kind.SWEEP, A.Kind.THRUST] else "cast", "origin":cast.get("effect_origin", cast.origin),
		"direction":cast.direction, "radius":cast.get("effect_radius", cast.reach if ability.kind in [A.Kind.NOVA, A.Kind.SWEEP, A.Kind.THRUST] else 25), "life":0.22, "color":color, "narrow":ability.kind == A.Kind.THRUST and cast.get("shape", "") != "sweep",
		"source":source.id, "ability":str(ability.id), "cast":context.cast, "direct":direct,
		"visual_time":director.elapsed, "beneficiary":beneficiary, "beneficiaries":beneficiaries, "delivery":int(context.get("delivery",0)),
		"ability_kind":ability.kind, "mechanic":ability.mechanic, "manual":manual, "secondary":bool(context.get("secondary",false)),
		"combo_step":int(context.get("combo_step",0)), "empowered":bool(context.get("empowered",false)), "manual_slot":int(context.get("manual_slot",-1)), "reach":cast.reach,
		"shield_spent":float(context.get("shield_spent",0)), "ammo_spent":int(context.get("ammo_spent",0)), "position_after":position,
		"footprint_radius":float(cast.get("effect_radius", ability.params.get("radius", cast.reach)))})

func _update_projectiles(delta: float, incoming: Array, incoming_sources: Array = []) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var p: Dictionary = projectiles[i]
		if p.get("dispelled", false):
			projectiles.remove_at(i)
			continue
		var start: Vector2 = p.position
		var tracking := minf(delta, float(p.get("homing_remaining", 0.0)))
		if tracking > 0:
			var heading: Vector2 = p.velocity
			var toward := start.direction_to(HURTBOX.center(position))
			var turn := clampf(heading.angle_to(toward), -float(p.turn_speed) * tracking, float(p.turn_speed) * tracking)
			p.velocity = heading.rotated(turn)
			p.homing_remaining -= tracking
		p.position += p.velocity * delta
		p.life -= delta
		var hit := false
		if p.hostile:
			var just_spawned := bool(p.get("new_this_tick", false))
			var actor_start := position if just_spawned else _actor_previous_position
			var path: Array = [] if just_spawned else _actor_path
			p.erase("new_this_tick")
			var radius := float(p.get("hit_radius", 4))
			var cover := SPACE.obstacle_contact(start, p.position, radius, solid_obstacles, true) if not p.get("ignores_cover", false) and not solid_obstacles.is_empty() else {}
			var cover_time := float(cover.get("fraction", INF))
			var actor_time := HURTBOX.sweep_time(start, p.position, radius, actor_start, position, path)
			var fraction := 1.0 if just_spawned else actor_time
			var ordinary := bool(p.get("clearable", true))
			var pierced := ordinary and _dash_protects(fraction)
			var interception: float = defenses.intercept_time(self, p, start, actor_start, cover_time, path, actor_time, pierced)
			if actor_time < minf(cover_time, interception):
				incoming.append(p.damage)
				incoming_sources.append({"enemy_id":int(p.get("source_id", p.get("source", 0))), "attack":str(p.get("move_id", "projectile")), "move_id":str(p.get("move_id", "projectile")), "definition_id":str(p.get("definition_id","")), "form_index":int(p.get("form_index",0)), "action_serial":int(p.get("action_serial",0)), "position":p.position,
					"contact_fraction":fraction, "dash_pierce":ordinary, "threat_kind":"projectile"})
				hit = not pierced
			if not hit and cover_time < INF and cover_time <= interception:
				add_presentation_fact({"kind":"cover_block", "position":cover.position, "direction":cover.normal, "obstacle_id":cover.obstacle_id})
				hit = true
			hit = hit or interception < INF
		else:
			var first: RefCounted
			var best := INF
			var padding := 13.0 if p.get("context", {}).get("empowered", false) else 5.0
			var stop_at := INF
			if not str(p.get("context", {}).get("intro_kind", "")).is_empty():
				var block := SPACE.obstacle_contact(start, p.position, 5, solid_obstacles, true)
				stop_at = float(block.get("fraction", INF))
			var prop_contact: Dictionary = props.projectile_contact(start, p.position) if not props.items.is_empty() and p.get("context", {}).get("direct", false) else {"fraction":INF}
			for enemy in enemies:
				if enemy.dead or not enemy.targetable: continue
				if Geometry2D.get_closest_point_to_segment(enemy.position, start, p.position).distance_to(enemy.position) <= enemy.radius + padding:
					var arrival := SPACE.circle_entry(start - enemy.position, p.position - enemy.position, enemy.radius + padding)
					if arrival >= stop_at or arrival > prop_contact.fraction: continue
					if arrival < best: first = enemy; best = arrival
			if first != null:
				var impact: Dictionary = delivery_context(p.context)
				impact.impact_origin = start
				impact.impact_direction = p.velocity.normalized()
				_hits.append({"target":first, "context":impact})
				# Pure presentation descriptor: the immutable launch context supplies
				# identity even when a different party member is now controlled.
				add_presentation_effect({"kind":"impact", "origin":first.position, "direction":p.velocity.normalized(), "radius":26.0,
					"life":0.22, "color":"basic" if p.context.direct else "support", "source":p.context.source,
					"ability":p.context.ability, "cast":p.context.cast, "direct":p.context.direct, "visual_time":director.elapsed,
					"delivery":int(impact.get("delivery",0)), "target_id":first.damage_owner().id, "body_height":first.body_height, "secondary":bool(p.context.get("secondary",false))})
				hit = true
			elif prop_contact.fraction < stop_at:
				props.hit_prop(self, prop_contact.prop, p.context)
				hit = true
			elif stop_at < INF:
				hit = true
		if hit or p.life <= 0: projectiles.remove_at(i)

func plague_backlash(owner_id: int, prop_id: String, origin: Vector2, context: Dictionary) -> void:
	for index in range(hazards.size() - 1, -1, -1):
		if hazards[index].get("prop_id", "") == prop_id: hazards.remove_at(index)
	for boss in enemies:
		if boss.id != owner_id or boss.dead: continue
		boss.plague_lanterns = maxi(0, boss.plague_lanterns - 1)
		var cleared := 0
		for wisp: Dictionary in projectiles:
			if wisp.get("move_id", "") != "soul_wisp" or int(wisp.get("source_id", 0)) != owner_id or wisp.get("dispelled", false):
				continue
			var point: Vector2 = wisp.position
			if point.distance_squared_to(origin) > 310.0 * 310.0 and point.distance_squared_to(boss.position) > 310.0 * 310.0:
				continue
			# A ranged shatter can happen during the projectile iteration.
			wisp.dispelled = true
			cleared += 1
		var prior_hp: float = boss.hp
		var prior_poise: float = boss.poise
		var direction := origin.direction_to(boss.position)
		boss.receive_damage(boss.max_hp * .09, true)
		if not boss.dead and boss.apply_poise_damage(boss.max_poise * .35, true):
			begin_stagger(boss, context, direction)
		add_presentation_fact({"kind":"lantern_backlash", "prop_id":prop_id, "enemy_id":boss.id,
			"position":boss.position, "origin":origin, "direction":direction, "time":director.elapsed,
			"hp_damage":prior_hp - boss.hp, "poise_damage":prior_poise - boss.poise, "wisps_cleared":cleared})
		if boss.dead:
			_last_damage_feedback[boss.id] = {"source":context.source, "ability":context.ability,
				"cast":context.cast, "cast_id":context.cast, "direct":true, "direction":direction}
		break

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
		if dead_ids.has(enemy.parent_id) and enemy.definition_id in ["D03", "D05"]:
			enemy.dead = true; enemy.death_reason = "source_cancel"
	for i in range(hazards.size() - 1, -1, -1):
		if dead_ids.has(int(hazards[i].owner_id)): hazards.remove_at(i)
	for index in range(pending_patterns.size()-1,-1,-1):
		if dead_ids.has(int(pending_patterns[index].source_id)): pending_patterns.remove_at(index)
	# Also retire a wisp cleared after its own turn by a later ranged hit.
	if director.config.boss_definition == "B12":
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
