extends RefCounted
const HAZARDS := preload("res://scripts/battle/enemy_hazards.gd")
const EVENTS := preload("res://scripts/battle/enemy_attack_events.gd")
const PATTERNS := preload("res://scripts/battle/projectile_patterns.gd")
const SPATIAL := preload("res://scripts/battle/enemy_spatial_grid.gd")
const HURTBOX := preload("res://scripts/battle/player_hurtbox.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")
const GEOMETRY := preload("res://scripts/battle/enemy_geometry.gd")
const BOSS := preload("res://scripts/battle/boss_encounters.gd")

static func step(enemies: Array, actor: Vector2, delta: float, world: Dictionary = {}) -> Dictionary:
	var result := {"hits":[], "projectiles":[], "effects":[], "spawns":[], "events":[], "hit_sources":[],
		"barrier_blocks":[], "broken_pillars":[], "lantern_rituals":[], "configuration_errors":[]}
	var hazards: Array = world.get("hazards", [])
	var config: Dictionary = world.get("config", {})
	var pending: Array=world.get("patterns",[])
	var barriers: Array = world.get("barriers", [])
	var bounds: Rect2 = world.get("bounds", SPACE.BOUNDS)
	var solids: Dictionary = world.get("solids", {})
	var props: RefCounted = world.get("props")
	var actor_path: Array = world.get("actor_path", [])
	var actor_previous: Vector2 = world.get("actor_previous", actor)
	var grid: RefCounted=world.get("spatial")
	if grid==null: grid=SPATIAL.new();grid.rebuild(enemies)
	var hostile_count:=0
	for projectile in world.get("projectiles",[]):
		if bool(projectile.get("hostile",false)): hostile_count+=1
	result.projectile_room=maxi(0,int(config.get("projectile_cap",1200))-hostile_count)
	var used := {"major":0, "melee":0}
	# An arriving leader or a field elite must be able to take the next free
	# slot. Keep stable order inside each rank and leave the session list intact.
	var leaders: Array = []
	var elites: Array = []
	var troops: Array = []
	var anchors := {}
	var alive := {}
	for enemy in enemies:
		if enemy.dead: continue
		alive[enemy.id] = enemy
		if enemy.definition_id == "D03":
			anchors[enemy.parent_id] = int(anchors.get(enemy.parent_id, 0)) + 1
		if enemy.is_boss_body(): leaders.append(enemy)
		elif enemy.rank == "field_elite": elites.append(enemy)
		else: troops.append(enemy)
		if enemy.windup > 0 and enemy.current_action.get("action", "") == "charge" \
			and not enemy.telegraph.get("phantom", false) and enemy.position != enemy.telegraph.get("origin", enemy.position):
			enemy.cooldown = float(enemy.current_action.get("recovery", 1.6))
			enemy.interrupt_action()
			for i in range(hazards.size() - 1, -1, -1):
				var hazard: Dictionary = hazards[i]
				if hazard.phase == "tell" and hazard.owner_id == enemy.id and hazard.get("action_serial", -1) == enemy.action_serial:
					hazards.remove_at(i)
		if enemy.phase_change_pending:
			result.events.append(phase_event(enemy))
			enemy.phase_change_pending = false
			for i in range(hazards.size() - 1, -1, -1):
				if int(hazards[i].owner_id) == enemy.id: hazards.remove_at(i)
			for child in enemies:
				if child.parent_id == enemy.id and not child.targetable:
					child.dead = true; child.death_reason = "source_cancel"
	var major_groups: Dictionary={}
	for hazard in hazards:
		if hazard.phase=="tell": major_groups[str(hazard.owner_id)+":"+str(hazard.get("action_serial",0))]=true
	for enemy in enemies:
		if not enemy.dead and (enemy.windup>0 or enemy.active_remaining>0):
			if _budget(enemy.current_action)=="major": major_groups[str(enemy.id)+":"+str(enemy.action_serial)]=true
			else: used.melee+=1
	used.major=major_groups.size()
	for entry: Dictionary in pending:
		if entry.get("definition_id", "") == "L02":
			_trim_fan(entry.pattern, int(anchors.get(entry.source_id, 0)))
	PATTERNS.advance(pending,enemies,HURTBOX.center(actor),delta,result)
	HAZARDS.advance(hazards, alive, actor, delta, result, actor_path, actor_previous)
	for enemy in leaders + elites + troops:
		if enemy.dead: continue
		enemy.advance_status(delta, actor)
		if enemy.elite_rule_id == "L03": _update_escort(enemy, enemies)
		if enemy.advance_form(delta): continue
		if not enemy.initialized:
			enemy.initialized = true
			_initialize(enemy, enemies, result, config)
		if enemy.definition_id == "D05":
			if not alive.has(enemy.parent_id):
				enemy.dead = true; enemy.death_reason = "source_cancel"
			elif enemy.age >= float(enemy.params.hatch_time):
				enemy.dead = true; enemy.death_reason = "hatched"
				result.spawns.append({"definition_id":"D01", "position":enemy.position, "parent_id":enemy.parent_id})
			continue
		if not enemy.targetable and enemy.age >= float(enemy.params.get("lifetime", 1.6)):
			enemy.dead = true; enemy.death_reason = "expired"
		if enemy.rank == "object" or not enemy.targetable: continue
		if enemy.damage_owner().stagger_remaining > 0:
			enemy.state = "stagger"
			continue
		if enemy.wall_stun_remaining > 0:
			enemy.state = "wall_stun"
			continue
		if enemy.active_remaining > 0:
			var finished := _advance_charge(enemy, actor, delta, result, actor_previous, barriers, solids, actor_path)
			if not finished.is_empty():
				_shared_recovery(enemy, enemies)
				_continue_action(enemy, actor, finished, hazards, result, bounds, solids, enemies, world)
			continue
		# A committed warning never follows the controlled actor.
		if enemy.windup > 0:
			var release_time := clampf(enemy.windup / delta, 0, 1) if delta > 0 else 1.0
			var previous_windup: float = enemy.windup
			enemy.windup = maxf(0, enemy.windup - delta)
			if is_zero_approx(enemy.windup): enemy.windup = 0.0
			if not enemy.telegraph.is_empty(): enemy.telegraph.remaining = enemy.windup
			if enemy.elite_rule_id == "L02" and _trim_fan(enemy.current_action, int(anchors.get(enemy.id, 0))):
				PATTERNS.preview_volley(enemy.telegraph, enemy.current_action, solids, 92.0)
			_step_warned_advance(enemy, previous_windup, result)
			if enemy.windup <= 0:
				var contact_actor := HURTBOX.path_position(actor_path, release_time, actor)
				_release(enemy, contact_actor, enemies, hazards, result, config, pending, solids, release_time, bounds, world)
			continue
		enemy.cooldown = maxf(0, enemy.cooldown - delta)
		if enemy.cooldown > 0:
			enemy.state = "recovery"
			continue
		enemy.state = "approach"
		var owner: RefCounted = enemy.damage_owner()
		if owner.params.has("partner_body") and int(owner.params.get("turn_body", owner.id)) != enemy.id:
			_move(enemy, actor, enemies, delta, 100, grid, barriers, result.barrier_blocks, bounds, solids)
			continue
		var action := _next_action(enemy)
		if action.is_empty():
			result.configuration_errors.append("Enemy %s has no authored attacks" % enemy.definition_id)
			continue
		if enemy.rank == "boss" and action.get("action", "") == "charge" and not enemy.knockback_velocity.is_zero_approx():
			continue
		var distance: float = enemy.position.distance_to(actor)
		var recipients: Array = []
		var consume_steps := 1
		if enemy.behavior_id == "E08" and distance > float(action.range): action = enemy.actions[0].duplicate(true)
		if action.action == "heal":
			recipients = _heal_targets(enemy, enemies, float(enemy.params.heal_radius))
			if recipients.is_empty() and enemy.actions.size() > 1:
				action = enemy.actions[1].duplicate(true)
		if enemy.behavior_id == "E07" and distance > float(action.range):
			action = enemy.actions[0].duplicate(true)
		if action.action == "command":
			recipients = _followers(enemy, enemies)
			if recipients.is_empty() and enemy.rank == "boss" and enemy.actions.size() > 1:
				# Go straight to the next authored attack. Only consume the
				# skipped command if the new tell actually earns a slot.
				action = enemy.actions[(enemy.attack_index + 1) % enemy.actions.size()].duplicate(true)
				consume_steps = 2
			elif recipients.is_empty():
				# Never carry a command's volley, VFX or followups into the fallback.
				action = {"action":"swipe", "id":"command_fallback_swipe", "shape":"sector", "range":enemy.radius + 38,
					"radius":enemy.radius + 38, "spread":1.8, "windup":0.6, "recovery":1.6, "damage_scale":1.0, "major":false}
		if enemy.behavior_id == "E11" and enemy.actions.size() > 1:
			if distance > float(action.range): action = enemy.actions[0].duplicate(true)
			if action.action == "summon" and (enemy.spawned_waves >= int(enemy.params.spawn_waves)
					or enemy.spawned_total >= int(action.limit) or _derivative_room(enemies, result, config) <= 0):
				action = enemy.actions[1].duplicate(true)
		if enemy.elite_rule_id == "L02": _trim_fan(action, int(anchors.get(enemy.id, 0)))
		var range_value := float(action.get("range", 70))
		var category := _budget(action)
		var budget: Dictionary = config.get("action_budget", {"major":1, "melee":2})
		if (distance <= range_value or str(action.get("action", "")) == "heal") and int(used[category]) < int(budget.get(category, 1 if category == "major" else 2)):
			var target := actor
			if action.has("lead_time") and delta > 0:
				var walking := ((actor - actor_previous) / delta).limit_length(float(world.get("actor_speed", 215)))
				target = SPACE.clamp_point(actor + walking * float(action.lead_time), SPACE.PLAYER_MARGIN, bounds)
			var geometry := _warning(enemy, action, target, bounds, solids, props)
			if geometry.get("blocked_at_origin", false):
				_move(enemy, actor, enemies, delta, 0, grid, barriers, result.barrier_blocks, bounds, solids)
				continue
			if geometry.get("move_id", "") == "plague_lanterns" and geometry.sites.is_empty():
				enemy.attack_index += 1
				continue
			if category != "major" or str(action.get("action", "")) in ["command", "heal", "summon"] or _has_exit(geometry, enemies, hazards, actor, float(world.get("actor_speed", 215)), world.get("projectiles", []), bounds, solids):
				if str(action.get("action", "")) in ["heal", "command"]:
					geometry.beneficiaries = []
					for follower in recipients: geometry.beneficiaries.append(follower.id)
				_commit_warning(enemy, action, geometry, hazards, result)
				enemy.attack_index += consume_steps
				used[category] += 1
				continue
		_move(enemy, actor, enemies, delta, range_value, grid, barriers, result.barrier_blocks, bounds, solids, float(action.get("approach_speed", enemy.speed)))
	return result

static func _budget(action: Dictionary) -> String:
	return "major" if bool(action.get("major", str(action.get("action", "")) not in ["swipe", "strike", "shot"])) else "melee"

static func _next_action(enemy: RefCounted) -> Dictionary:
	if not enemy.actions.is_empty():
		if enemy.plague_lanterns >= 2 and enemy.actions[enemy.attack_index % enemy.actions.size()].id == "plague_lanterns":
			enemy.attack_index += 1
		return enemy.actions[enemy.attack_index % enemy.actions.size()].duplicate(true)
	return {}

static func _warning(enemy: RefCounted, action: Dictionary, actor: Vector2, bounds: Rect2,
		solids: Dictionary, props: RefCounted = null, previous: Dictionary = {}) -> Dictionary:
	var geometry := BOSS.warning(enemy, action, actor, bounds, solids, props, previous) \
		if enemy.is_boss_body() else GEOMETRY.descriptor(enemy, action, actor, bounds)
	if enemy.rank in ["ordinary", "heavy", "field_elite"]:
		if action.action == "swipe":
			# Admission measures foot-to-foot. Put the sector at the same height
			# as the player's hit core, so close attacks work from every side.
			geometry.origin = HURTBOX.center(enemy.position)
			geometry.direction = enemy.position.direction_to(actor)
			if geometry.direction.is_zero_approx(): geometry.direction = Vector2.RIGHT
		if action.action == "fan" or action.has("secondary_pattern"):
			PATTERNS.preview_volley(geometry, action, solids, 92.0)
		if action.action in ["hook", "shot"] and not solids.is_empty():
			var width := float(action.get("hit_radius", geometry.half_width))
			var hit := SPACE.obstacle_contact(geometry.origin, geometry.origin + geometry.direction * geometry.length, width, solids, true)
			if not hit.is_empty():
				geometry.length = maxf(0, geometry.length * hit.fraction - SPACE.CONTACT_GAP)
				geometry.blocked_at_origin = geometry.length < 10.0
	if not solids.is_empty() and action.get("action", "") == "charge":
		var obstruction := SPACE.obstacle_contact(geometry.origin, geometry.origin + geometry.direction * geometry.length,
			enemy.radius, _charge_solids(geometry, solids))
		if not obstruction.is_empty():
			geometry.length = maxf(0.0, geometry.length * obstruction.fraction - SPACE.CONTACT_GAP)
			geometry.obstacle_id = obstruction.obstacle_id
			geometry.blocked_at_origin = enemy.definition_id == "E03" and geometry.length < enemy.radius
	geometry.sound_definition_id = enemy.definition_id
	geometry.sound_form_index = enemy.form_index
	geometry.sound_major = bool(action.get("major", false))
	return HAZARDS.marker_series(geometry, action, bounds)

# Removing a lamp trims the outer two lanes on either side. Never move
# surviving rays after the warning, even between the two bursts.
static func _trim_fan(pattern: Dictionary, anchors: int) -> bool:
	var count := 1 + 4 * mini(2, anchors)
	if int(pattern.get("count", 1)) <= count: return false
	pattern.spread *= float(count - 1) / (int(pattern.count) - 1)
	pattern.count = count
	return true

static func _commit_warning(enemy: RefCounted, action: Dictionary, geometry: Dictionary, hazards: Array, result: Dictionary) -> void:
	if geometry.has("collaborator"):
		result.spawns.append(BOSS.collaborator_spawn(enemy, geometry))
	enemy.action_serial += 1
	geometry.action_serial = enemy.action_serial
	for extra: Dictionary in geometry.get("extra_markers", []):
		extra.action_serial = enemy.action_serial
		extra.sound_definition_id = enemy.definition_id
		extra.sound_form_index = enemy.form_index
		extra.sound_major = geometry.sound_major
		hazards.append(extra)
	if enemy.behavior_id == "E04": enemy.guard_active = false
	enemy.current_action = action
	enemy.telegraph = geometry
	enemy.aim = geometry.direction
	enemy.attack = str(action.get("action", action.get("id", "swipe")))
	enemy.windup = float(geometry.total)
	enemy.state = "tell"
	result.events.append(EVENTS.event("enemy_tell", enemy, geometry))

static func _continue_action(enemy: RefCounted, actor: Vector2, previous: Dictionary, hazards: Array,
		result: Dictionary, bounds: Rect2, solids: Dictionary, enemies: Array, world: Dictionary) -> void:
	if not enemy.current_action.has("followups"): return
	var next := BOSS.followup(enemy.current_action, previous)
	if next.is_empty(): return
	var geometry := _warning(enemy, next, actor, bounds, solids, world.get("props"), previous)
	if next.get("check_exit", false) and not _has_exit(geometry, enemies, hazards, actor,
			float(world.get("actor_speed", 215)), world.get("projectiles", []) + result.projectiles, bounds, solids):
		BOSS.remove_held(hazards, enemy.id)
		return
	_commit_warning(enemy, next, geometry, hazards, result)

static func _step_warned_advance(enemy: RefCounted, before: float, result: Dictionary) -> void:
	var g: Dictionary = enemy.telegraph
	if not g.has("advance_time") or enemy.windup >= float(g.advance_time): return
	if before >= float(g.advance_time): g.advance_from = enemy.position
	var start: Vector2 = enemy.position
	enemy.position = Vector2(g.advance_from).lerp(g.origin, 1.0 - enemy.windup / float(g.advance_time))
	if g.get("trace_advance", false): _boss_motion(enemy, g, start, enemy.position, result)

static func _move(enemy: RefCounted, actor: Vector2, enemies: Array, delta: float, reach: float, grid: RefCounted, barriers: Array, blocks: Array, bounds: Rect2, solids: Dictionary, approach_speed: float = -1.0) -> void:
	if enemy.behavior_id == "E08": return # A shrine stays anchored; kiting breaks its coverage.
	var gap: Vector2 = actor - enemy.position
	if enemy.behavior_id in ["E02", "E05", "E06", "G"] and gap.length() < minf(220, reach * 0.75): return
	var movement := gap.normalized()
	if enemy.params.has("flank_bias") and gap.length_squared() > reach * reach:
		# Alternating approach lanes converge for the last body length.
		var side := -1.0 if enemy.id % 2 == 0 else 1.0
		movement = movement.rotated(side * float(enemy.params.flank_bias) * clampf((gap.length() - reach) / 120, 0, 1))
	var neighbors: Array=grid.nearby(enemy) if grid!=null else enemies
	for other in neighbors:
		if other == enemy or other.dead or not other.targetable: continue
		var offset: Vector2 = enemy.position - other.position
		if offset.length_squared() > 0.01 and offset.length_squared() < pow(enemy.radius + other.radius, 2): movement += offset.normalized() * 0.55
	var boost := 1.15 if enemy.command_remaining > 0 else 1.0
	var speed: float = enemy.speed if approach_speed < 0 else approach_speed
	var blocker: String = enemy.steering.obstacle_id
	if not blocker.is_empty() and (not solids.has(blocker) or SPACE.solid_entry(enemy.position, actor, enemy.radius, solids[blocker]).is_empty()):
		enemy.steering.obstacle_id = ""
	var finish := SPACE.slide(enemy.position, enemy.position + movement.limit_length(1) * speed * boost * (1 - enemy.slow) * delta,
		enemy.radius, solids, bounds, Vector2.ONE * enemy.radius, enemy.steering)
	var contact := _barrier_block(enemy, finish, barriers, blocks, false)
	enemy.position = finish if contact.is_empty() else contact.position + contact.normal * 0.05
	if grid!=null: grid.moved(enemy)

static func _has_exit(proposed: Dictionary, enemies: Array, hazards: Array, actor: Vector2, actor_speed: float = 215.0, projectiles: Array = [], bounds: Rect2 = SPACE.BOUNDS, solids: Dictionary = {}) -> bool:
	# Reachability is bounded by the actual tell duration and movement speed.
	# A player may leave the proposed warning during its tell; active hazards
	# must also be avoided along the route, rather than only at its endpoint.
	var remaining := float(proposed.get("remaining", .9))
	var travel := maxf(0, actor_speed) * maxf(0, remaining) * .92
	for ring in [0.0, 0.5, 0.8, 1.0]:
		for i in (1 if ring == 0.0 else 32):
			var point: Vector2 = actor + Vector2.RIGHT.rotated(i * TAU / 32) * travel * float(ring)
			if SPACE.clamp_point(point, SPACE.PLAYER_MARGIN, bounds).distance_to(point) > 1: continue
			if not bool(proposed.get("projectile_only",false)) and GEOMETRY.contains_actor(proposed,point): continue
			if point != actor and not solids.is_empty() and not SPACE.obstacle_contact(actor, point, SPACE.PLAYER_RADIUS, solids).is_empty(): continue
			var extra_blocked:=false
			for extra: Dictionary in proposed.get("extra_markers",[]):
				if GEOMETRY.contains_actor(extra,point): extra_blocked=true;break
			if extra_blocked: continue
			var safe := true
			for other in enemies:
				if other.dead or other.telegraph.is_empty() or float(other.telegraph.get("damage", 1)) <= 0 or other.state not in ["tell", "active"] or bool(other.telegraph.get("projectile_only",false)): continue
				if GEOMETRY.contains_actor(other.telegraph, point): safe = false; break
			if safe:
				for hazard in hazards:
					if float(hazard.get("damage", 1.0)) <= 0 or str(hazard.get("kind", "")) == "slow_strip": continue
					if hazard.get("phase", "") == "tell":
						if GEOMETRY.contains_actor(hazard, point): safe = false; break
						continue
					if hazard.get("continuous", false) and GEOMETRY.contains_actor(hazard, actor) and not GEOMETRY.contains_actor(hazard, point):
						continue
					for sample in range(1, 9):
						if GEOMETRY.contains_actor(hazard, actor.lerp(point, sample / 8.0)): safe = false; break
					if not safe: break
			if safe:
				var duration := maxf(.001, remaining)
				for bullet: Dictionary in projectiles:
					if not bool(bullet.get("hostile",false)) or bullet.get("dispelled", false): continue
					var time:=minf(duration,float(bullet.get("life",0)))
					var finish: Vector2 = bullet.position + Vector2(bullet.velocity) * time
					var radius := float(bullet.get("hit_radius", 5))
					if not HURTBOX.contains_swept(bullet.position, finish, radius, actor, actor.lerp(point, time / duration)): continue
					if not solids.is_empty() and not bullet.get("ignores_cover", false):
						var cover := SPACE.obstacle_contact(bullet.position, finish, radius, solids, true)
						if not cover.is_empty() and not HURTBOX.contains_swept(bullet.position, cover.position, radius, actor, actor.lerp(point, time * cover.fraction / duration)): continue
					safe = false
					break
			if safe: return true
	return false

static func _initialize(enemy: RefCounted, enemies: Array, result: Dictionary, config: Dictionary) -> void:
	if enemy.elite_rule_id == "L02":
		for i in 2:
			if _derivative_room(enemies, result, config) > 0:
				result.spawns.append({"definition_id":"D03", "position":enemy.position + Vector2(0, -100 if i == 0 else 100), "parent_id":enemy.id})
	if enemy.elite_rule_id == "L03" and _derivative_room(enemies, result, config) > 0: result.spawns.append({"definition_id":"D01", "position":enemy.position + Vector2(75, 0), "parent_id":enemy.id})
	if enemy.params.has("partner_id"):
		result.spawns.append({"definition_id":enemy.params.partner_id, "position":enemy.position + Vector2(0, 150),
			"parent_id":enemy.id, "hp_owner_id":enemy.id})

static func _release(enemy: RefCounted, actor: Vector2, enemies: Array, hazards: Array, result: Dictionary,
		config: Dictionary, pending: Array, solids: Dictionary, contact_fraction: float, bounds: Rect2, world: Dictionary = {}) -> void:
	var action: Dictionary = enemy.current_action
	if action.is_empty() or enemy.telegraph.is_empty():
		result.configuration_errors.append("Enemy %s released without an authored action and warning" % enemy.definition_id)
		return
	var geometry: Dictionary = enemy.telegraph.duplicate(true)
	geometry.phase = "active"
	enemy.cooldown = float(geometry.recovery)
	enemy.state = "recovery"
	enemy.telegraph = {}
	var kind := str(geometry.action_id)
	var move := str(geometry.move_id)
	var delayed := float(geometry.get("impact_delay", 0.0)) > 0
	if kind == "slam" and geometry.get("breaks_pillars", false):
		for key in solids:
			var solid = solids[key]
			if _is_pillar(solid) and GEOMETRY.contains(geometry, solid.a, solid.radius):
				result.broken_pillars.append(key)
	match kind:
		"shot", "fan":
			var pattern:=PATTERNS.primary(action)
			if move == "soul_wisp":
				pattern.homing_time += enemy.plague_lanterns * .18
				pattern.turn_speed += enemy.plague_lanterns * .16
			PATTERNS.launch(pattern,_pattern_context(enemy,action,geometry,pattern),pending,HURTBOX.center(actor),result)
		"heal": _heal(enemy, enemies, float(enemy.params.heal_radius), geometry.beneficiaries, geometry.origin)
		"command":
			var count := 0
			for follower in enemies:
				if count >= 3: break
				if not follower.id in geometry.get("beneficiaries", []): continue
				if follower == enemy or follower.dead or follower.rank not in ["ordinary", "heavy"] or follower.parent_id > 0: continue
				if follower.position.distance_to(geometry.origin) > float(geometry.radius): continue
				follower.command_remaining = float(action.get("duration", 3.0))
				follower.cooldown = minf(follower.cooldown, 0.4)
				count += 1
			# No command ever deals area damage. Empty rosters use a new short-swipe tell.
		"summon":
			if move == "plague_lanterns":
				result.lantern_rituals.append({"boss":enemy, "sites":geometry.sites})
			else: _summon(enemy, action, enemies, result, config, bounds, geometry)
		"anchor":
			# Anchors alter the pulse opening but never grant immunity.
			var anchors := 0
			for child in enemies:
				if not child.dead and child.parent_id == enemy.id and child.definition_id == "D03": anchors += 1
			geometry.shape = "ring_gap" # The opening was frozen at warning admission.
			if GEOMETRY.contains_actor(geometry, actor): EVENTS.record_hit(result, geometry, contact_fraction)
		"pot":
			for i in range(hazards.size() - 1, -1, -1):
				if hazards[i].owner_id == enemy.id and str(hazards[i].get("kind", "")) == "pot": hazards.remove_at(i)
			HAZARDS.activate_pot(geometry)
			hazards.append(geometry)
		_:
			if kind == "collaboration":
				enemy.params.collaboration_index = int(enemy.params.get("collaboration_index", 0)) + 1
				result.events.append({"kind":"collaboration", "id":enemy.id, "visual_id":geometry.collaborator,
					"origin":geometry.origin, "duration":1.6})
			if delayed:
				HAZARDS.queue_impact(geometry, hazards)
			elif kind == "charge":
				var speed := float(action.get("charge_speed", 780.0))
				enemy.active_total = clampf(float(geometry.length) / speed, .14 if action.has("charge_speed") else .28, .65)
				enemy.active_remaining = enemy.active_total; enemy.active_hit = false
				geometry.remaining = enemy.active_total; geometry.total = enemy.active_total
				enemy.telegraph = geometry; enemy.state = "active"
			elif geometry.get("hit_on_release", true) and GEOMETRY.contains_actor(geometry, actor):
				EVENTS.record_hit(result, geometry, contact_fraction)
			if kind == "hook":
				geometry.kind = "slow_strip"; geometry.remaining = minf(2, float(action.get("duration", 1.5))); geometry.total = geometry.remaining; geometry.until = 0.0; geometry.interval = 0.3; geometry.slow = float(action.get("slow", 0.25)); geometry.phase = "active"
				hazards.append(geometry)
	var secondary:=PATTERNS.secondary(action)
	if not secondary.is_empty(): PATTERNS.launch(secondary,_pattern_context(enemy,action,geometry,secondary),pending,HURTBOX.center(actor),result)
	# Every delayed hit has a fresh warning; echo cannot recursively reproduce itself.
	if enemy.elite_rule_id in ["L05", "L06"]:
		var copies := 0
		for hazard in hazards:
			if hazard.owner_id == enemy.id and hazard.phase == "tell": copies += 1
		if copies < (2 if enemy.elite_rule_id == "L06" else 1):
			var echo: Dictionary = geometry.duplicate(true)
			if enemy.elite_rule_id == "L06": echo.shape = "marker"; echo.origin = HURTBOX.center(actor); echo.radius = 55.0
			echo.phase = "tell";echo.warning_policy="area";echo.projectile_only=false;echo.kind = "echo"; echo.remaining = maxf(0.8, float(enemy.params.get("echo_delay", enemy.params.get("marker_delay", 0.9)))); echo.total = echo.remaining; echo.one_shot = true
			if _has_exit(echo, enemies, hazards, actor, float(world.get("actor_speed", 215)),
					world.get("projectiles", []) + result.projectiles, bounds, solids):
				hazards.append(echo)
	var boss_body: bool = enemy.is_boss_body()
	if boss_body: BOSS.lasting_hazards(enemy, geometry, hazards, bounds)
	var supportive := kind in ["heal", "command", "summon"] and move != "plague_lanterns"
	if boss_body and not supportive:
		if kind != "charge" and not delayed: result.events.append(EVENTS.event("boss_impact", enemy, geometry))
	else:
		result.effects.append({"kind":"enemy_buff" if supportive else "line" if geometry.shape == "line" else "ring",
			"origin":geometry.origin, "end":geometry.origin + geometry.direction * float(geometry.length),
			"radius":geometry.radius, "life":.3, "hostile":not supportive, "visual_id":enemy.visual_id})
	result.events.append(EVENTS.event("enemy_release", enemy, geometry))
	if kind != "charge":
		_shared_recovery(enemy, enemies)
		_continue_action(enemy, actor, geometry, hazards, result, bounds, solids, enemies, world)

static func _update_escort(enemy: RefCounted, enemies: Array) -> void:
	if enemy.stagger_remaining > 0 or enemy.wall_stun_remaining > 0: return
	for child in enemies:
		if child.dead or child.parent_id != enemy.id or child.definition_id != enemy.params.escort_id: continue
		if child.position.distance_to(enemy.position) > float(enemy.params.tether_distance): break
		if enemy.rule_cooldown <= 0:
			enemy.protection_remaining = float(enemy.params.link_duration)
			enemy.rule_cooldown = float(enemy.params.link_cooldown)
		return
	enemy.protection_remaining = 0

static func _heal_targets(enemy: RefCounted, enemies: Array, reach: float, origin: Vector2 = Vector2.INF, locked_ids: Array = []) -> Array:
	var result: Array = []
	var locked := origin != Vector2.INF
	if not locked: origin = enemy.position
	for target in enemies:
		if result.size() >= int(enemy.params.heal_limit): break
		if locked and target.id not in locked_ids: continue
		if target.dead or target.rank not in ["ordinary", "heavy"] or target.behavior_id == "E08" or target.parent_id > 0: continue
		if target.position.distance_to(origin) > reach: continue
		if target.hp >= target.max_hp or target.healing_received >= target.max_hp * float(enemy.params.heal_received_cap): continue
		result.append(target)
	return result

static func _heal(enemy: RefCounted, enemies: Array, reach: float, locked_ids: Array = [], origin: Vector2 = Vector2.INF) -> void:
	for target in _heal_targets(enemy, enemies, reach, origin, locked_ids):
		var remaining: float = target.max_hp * float(enemy.params.heal_received_cap) - target.healing_received
		var amount := minf(target.max_hp * float(enemy.params.heal_fraction), minf(target.max_hp - target.hp, remaining))
		if amount <= 0: continue
		target.hp += amount; target.healing_received += amount

static func _summon(enemy: RefCounted, action: Dictionary, enemies: Array, result: Dictionary, config: Dictionary,
		bounds: Rect2 = SPACE.BOUNDS, geometry: Dictionary = {}) -> void:
	if bool(enemy.params.get("solo", false)) or enemy.spawned_waves >= int(enemy.params.get("spawn_waves", 999)): return
	var room := _derivative_room(enemies, result, config)
	var limit := int(action.get("limit", 4))
	var count := mini(int(action.get("spawn_count", 2)), mini(limit - enemy.spawned_total, room))
	var spawn_id := str(action.get("spawn_id", "D05" if enemy.behavior_id == "E11" else "D01"))
	var center: Vector2 = geometry.get("origin", enemy.position)
	var heading: Vector2 = geometry.get("direction", Vector2.RIGHT)
	# The ordinary bearer drops a close pair. The elite spreads its eggs
	# either side of the warned line, alternating axes between broods.
	if count <= 0: return
	if enemy.spawned_waves > 0: heading = heading.orthogonal()
	enemy.spawned_waves += 1
	var radius := float(enemy.params.get("spawn_radius", 70))
	for i in maxi(0, count):
		var direction := heading.rotated(TAU * i / maxi(2, count) + PI * .5)
		var site := SPACE.clamp_point(center + direction * radius, Vector2(30, 30), bounds)
		result.spawns.append({"definition_id":spawn_id, "position":site, "parent_id":enemy.id})
		enemy.spawned_total += 1

static func _followers(enemy: RefCounted, enemies: Array) -> Array:
	var result: Array = []
	var limit := int(enemy.params.get("command_limit", 3))
	var heavy_first := bool(enemy.params.get("prefer_heavy", false))
	for priority in (2 if heavy_first else 1):
		for follower in enemies:
			if follower == enemy or follower.dead or follower.rank not in ["ordinary", "heavy"] or follower.parent_id > 0: continue
			if heavy_first and (follower.rank == "heavy") != (priority == 0): continue
			if follower.position.distance_to(enemy.position) <= 300: result.append(follower)
			if result.size() >= limit: return result
	return result

static func _derivative_room(enemies: Array, result: Dictionary, config: Dictionary) -> int:
	var live := 0
	var boss_present := false
	for child in enemies:
		if not child.dead and child.parent_id > 0 and child.targetable and child.rank != "proxy": live += 1
		if not child.dead and child.rank == "boss": boss_present = true
	for pending in result.spawns:
		if str(pending.definition_id) in ["D01", "D03", "D05"]: live += 1
	return maxi(0, int(config.get("boss_derivative_cap", 4) if boss_present else config.get("derivative_cap", 6)) - live)

static func _shared_recovery(enemy: RefCounted, enemies: Array) -> void:
	var owner: RefCounted = enemy.damage_owner()
	if not owner.params.has("partner_id"): return
	var next_id: int = owner.id if enemy.id != owner.id else int(owner.params.get("partner_body", owner.id))
	owner.params.turn_body = next_id
	for body in enemies:
		if body.damage_owner() == owner:
			body.cooldown = enemy.cooldown
			body.state = "recovery"

static func _advance_charge(enemy: RefCounted, actor: Vector2, delta: float, result: Dictionary,
		actor_previous: Vector2, barriers: Array, solids: Dictionary, actor_path: Array) -> Dictionary:
	var g: Dictionary = enemy.telegraph
	var travel: Vector2 = g.direction * float(g.length)
	var start: Vector2 = g.origin + travel * (1 - enemy.active_remaining / enemy.active_total)
	var phantom := bool(g.get("phantom", false))
	# Every damage segment lies on the warned ray, even if an external force
	# moved the body between charge ticks.
	if not phantom and enemy.position != start:
		enemy.interrupt_action()
		return g
	var tick_fraction := minf(1.0, enemy.active_remaining / delta) if delta > 0 else 1.0
	enemy.active_remaining = maxf(0, enemy.active_remaining - delta)
	var finish: Vector2 = g.origin + travel * (1 - enemy.active_remaining / enemy.active_total)
	var contact := {} if phantom else _barrier_block(enemy, finish, barriers, result.barrier_blocks, true)
	var obstruction := SPACE.obstacle_contact(start, finish, enemy.radius, _charge_solids(g, solids))
	if not obstruction.is_empty() and float(obstruction.fraction) < float(contact.get("fraction", INF)): contact = obstruction
	var swept_end := finish if contact.is_empty() else start.lerp(finish, contact.fraction)
	var endpoint := swept_end if contact.is_empty() else swept_end.move_toward(start, SPACE.CONTACT_GAP)
	if not phantom: enemy.position = endpoint
	if g.get("breaks_pillars", false):
		for key in solids:
			var solid = solids[key]
			if _is_pillar(solid) and not SPACE.solid_entry(start, endpoint, enemy.radius, solid, true).is_empty():
				result.broken_pillars.append(key)
	g.remaining = enemy.active_remaining
	if not enemy.active_hit:
		var until := tick_fraction * float(contact.get("fraction", 1.0))
		var actor_end := actor_previous.lerp(actor, until)
		var contact_time := HURTBOX.sweep_time(start, swept_end, float(g.half_width), actor_previous, actor_end, actor_path, until)
		if contact_time < INF:
			EVENTS.record_hit(result, g, contact_time, "melee")
			enemy.active_hit = true
	var boss_body: bool = enemy.is_boss_body()
	if boss_body: _boss_motion(enemy, g, start, endpoint, result)
	if not contact.is_empty() or enemy.active_remaining <= 0:
		if not contact.is_empty() and not boss_body: enemy.interrupt_action()
		enemy.active_remaining = 0.0
		enemy.telegraph = {}
		enemy.state = "recovery"
		if enemy.definition_id == "E03" and (contact.has("obstacle_id") or (contact.is_empty() and solids.has(g.get("obstacle_id", "")))) and enemy.apply_wall_stun():
			enemy.state = "wall_stun"
		if boss_body:
			var impact := EVENTS.event("boss_impact", enemy, g)
			impact.position = endpoint
			impact.geometry.origin = endpoint
			impact.geometry.vfx = "charge_end"
			result.events.append(impact)
		return g
	return {}

static func _boss_motion(enemy: RefCounted, geometry: Dictionary, start: Vector2, finish: Vector2, result: Dictionary) -> void:
	if start.distance_squared_to(finish) < .01: return
	result.events.append({"kind":"boss_motion", "enemy_id":enemy.id, "position":finish, "origin":start,
		"direction":geometry.direction, "phantom":bool(geometry.get("phantom", false)),
		"action_serial":enemy.action_serial, "visual_id":enemy.visual_id})

static func _is_pillar(solid: Variant) -> bool:
	return solid is Dictionary and solid.get("kind", "") == "pillar"

static func _charge_solids(geometry: Dictionary, solids: Dictionary) -> Dictionary:
	if solids.is_empty() or not geometry.get("breaks_pillars", false): return solids
	var blocking := {}
	for key in solids:
		if not _is_pillar(solids[key]): blocking[key] = solids[key]
	return blocking

static func _barrier_block(enemy: RefCounted, finish: Vector2, barriers: Array, blocks: Array, charging: bool) -> Dictionary:
	if barriers.is_empty() or enemy.rank not in ["ordinary", "heavy"]: return {}
	var contact := SPACE.barrier_contact(enemy.position, finish, enemy.radius, barriers)
	if not contact.is_empty():
		contact.enemy = enemy
		contact.charging = charging
		blocks.append(contact)
	return contact

static func phase_event(enemy: RefCounted) -> Dictionary:
	return {"kind":"boss_phase", "id":enemy.id, "enemy_id":enemy.id, "position":enemy.position, "phase":enemy.form_index,
		"form_index":enemy.form_index, "definition_id":enemy.definition_id, "form_count":enemy.form_count, "form_name":enemy.form_name, "transition_remaining":enemy.transition_remaining}

static func _pattern_context(enemy: RefCounted, action: Dictionary, geometry: Dictionary, pattern: Dictionary) -> Dictionary:
	return {"origin":geometry.origin,"direction":geometry.direction,"source_id":enemy.id,"definition_id":enemy.definition_id,"form_index":enemy.form_index,
		"move_id":str(action.get("id",action.get("action",""))),"action_serial":enemy.action_serial,"visual_id":enemy.visual_id,
		"damage":enemy.damage*float(pattern.get("damage_scale",action.get("damage_scale",1.0)))}
