extends RefCounted
## Attempt-local character rules. Payloads retain immutable launch ownership.
const C := preload("res://scripts/content/combat_catalog.gd")
const A := preload("res://scripts/content/ability_definition.gd")
const TARGETS := preload("res://scripts/battle/targeting.gd")
const RESOLVER := preload("res://scripts/battle/combat_resolver.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")
const PERFECT_MP := 18.0
const PERFECT_REFUND := 1.5
const EMPOWERMENT_DURATION := 2.5
const EMPOWERMENT_DAMAGE := 1.35
const EMPOWERMENT_REACH := 1.12
var _battle: WeakRef
var states: Dictionary = {}
var curses: Dictionary = {}
var exposures: Dictionary = {}
var refunds: Array = []
var fields: Array = []
var spread_targets: Dictionary = {}
var spark_casts: Dictionary = {}
var projectile_guardians: Array[String] = []
var last_payer := ""

func _init(battle: RefCounted) -> void:
	_battle = weakref(battle)
	for id in battle.members:
		var definition: Dictionary = C.definition(id)
		if definition.support != null and definition.support.mechanic == "projectile_guard":
			projectile_guardians.append(id)
		var p: Dictionary = definition.get("trait_params", {})
		states[id] = {"trait":str(definition.get("trait", "")), "params":p.duplicate(true), "windows":{}, "rallies":[], "echo":{},
			"ammo":int(p.get("initial", 6)), "refill":float(p.get("refill_interval", 8)), "mark":0, "last_hit_cast":-1}

func battle() -> RefCounted:
	return _battle.get_ref()

func receivers(source: RefCounted, scope: String) -> Array:
	var b := battle()
	var result: Array = []
	if scope == "self":
		if not source.dead: result.append(source)
	elif scope in ["party", "lowest_hp", "lowest_mp"]:
		for id in b.members:
			if not b.characters[id].dead: result.append(b.characters[id])
		if scope != "party" and not result.is_empty():
			var resource := "hp" if scope == "lowest_hp" else "mp"
			var chosen: RefCounted = b.current() if b.current() in result else result[0]
			for actor in result:
				if float(actor.get(resource)) / maxf(1, actor.stats[resource]) < float(chosen.get(resource)) / maxf(1, chosen.stats[resource]): chosen = actor
			result = [chosen]
	else:
		if not b.current().dead: result.append(b.current())
	return result

func cost(ability: Resource, source: RefCounted, manual: bool) -> float:
	if not manual: return 0.0
	var value: float = ability.mana_cost
	if value <= 0 or last_payer.is_empty() or last_payer == source.id: return value
	var b := battle()
	var fraction := 0.0
	var minimum := 1.0
	for id in b.members:
		if b.characters[id].dead or states[id].trait != "relay": continue
		var p: Dictionary = states[id].params
		fraction = maxf(fraction, clampf(float(p.get("fraction", 0.2)), 0, 0.8))
		minimum = maxf(minimum, float(p.get("min_cost", 1)))
	return minf(value, maxf(minimum, value * (1 - fraction)))

func support_is_reactive(id: String, ability: Resource) -> bool:
	return states[id].trait in ["mark", "ammo"] or ability.mechanic in ["ammo_followup", "projectile_guard"]

func living_window(id: String, key: String) -> Dictionary:
	var windows: Dictionary = states[id].windows
	var window: Dictionary = windows.get(key, {})
	if not window.is_empty():
		var owner: RefCounted = battle().characters.get(window.owner)
		if owner == null or owner.dead or window.life <= 0:
			windows.erase(key)
			return {}
	return window

func perfect_dodge(actor: RefCounted) -> float:
	var before: float = actor.mp
	actor.mp = minf(actor.stats.mp, actor.mp + PERFECT_MP)
	for manual in C.definition(actor.id).manual:
		var key := str(manual.id)
		actor.cooldowns[key] = maxf(0, float(actor.cooldowns.get(key, 0)) - PERFECT_REFUND)
	actor.empowerment_remaining = EMPOWERMENT_DURATION
	return actor.mp - before

# Delivery deduplication lives in BattleSession. Resource rewards are paid only
# for a confirmed hit, once per swing, even if a projectile outlives a switch.
func reward_basic_hit(id: String, context: Dictionary) -> void:
	var b := battle()
	var actor: RefCounted = b.characters[id]
	if actor.dead: return
	actor.mp = minf(actor.stats.mp, actor.mp + float(C.definition(id).basic_hit_mp))
	if context.get("combo_step", 0) != 3: return
	var finish: Dictionary = context.params.get("finisher", {})
	if finish.has("clear_radius"):
		b.defenses.clear_in_path(b, b.position, b.position, float(finish.clear_radius), context)
	if finish.has("ammo"):
		var state: Dictionary = states[id]
		state.ammo = mini(int(state.params.capacity), int(state.ammo) + int(finish.ammo))
	if not finish.has("scope"): return
	for recipient in receivers(actor, finish.scope):
		var hp: float = recipient.hp
		var mp: float = recipient.mp
		var shield: float = recipient.shield
		if finish.has("heal"): heal(recipient, float(finish.heal), {})
		if finish.has("mana"): recipient.mp = minf(recipient.stats.mp, mp + float(finish.mana))
		if finish.has("shield"): add_shield(recipient, float(finish.shield))
		if recipient.hp == hp and recipient.mp == mp and recipient.shield == shield: continue
		b.add_presentation_fact({"kind":"ability_effect", "source":id, "ability":context.ability,
			"cast":context.cast, "delivery":context.delivery, "recipient":recipient.id,
			"position":b.position, "hp_delta":recipient.hp - hp, "mp_delta":recipient.mp - mp,
			"shield_delta":recipient.shield - shield, "direct":false, "secondary":true, "combo_step":3})

func _empowers(ability: Resource, source: RefCounted) -> bool:
	return source.empowerment_remaining > 0 and ability.damage_scale > 0 and (
		ability.kind in [A.Kind.SWEEP, A.Kind.THRUST, A.Kind.PROJECTILE, A.Kind.NOVA])

func query_reach(ability: Resource, source: RefCounted, direct: bool) -> float:
	var reach: float = ability.reach
	if ability.mechanic == "shield_strike":
		var cap := maxf(0.01, float(ability.params.get("shield_max", 30)))
		reach += float(ability.params.get("reach_bonus", 80)) * minf(source.shield, cap) / cap
	if direct:
		var temper := living_window(source.id, "temper")
		if not temper.is_empty() and ability.kind in [A.Kind.SWEEP, A.Kind.THRUST, A.Kind.PROJECTILE, A.Kind.NOVA]:
			reach += float(temper.get("reach_bonus", 50))
		if str(ability.id).ends_with("_basic") and source.combo_step == 3:
			reach *= C.COMBO_FINISHER_REACH
		if _empowers(ability, source): reach *= EMPOWERMENT_REACH
	return reach

func prepare(cast: Dictionary) -> Dictionary:
	# Called only after activation has paid and committed cooldowns.
	var b := battle()
	var ability: Resource = cast.ability
	var source: RefCounted = b.characters[cast.context.source]
	var context: Dictionary = cast.context.duplicate()
	var p: Dictionary = ability.params
	var direct := bool(context.direct)
	cast.reach = query_reach(ability, source, direct)
	context.combo_step = 0
	context.shielded = source.shield > 0
	context.empowered = direct and _empowers(ability, source)
	context.manual_slot = C.definition(source.id).manual.find(ability) if context.manual else -1
	context.intro_kind = str(p.get("intro_kind", ""))
	if ability.mechanic == "shield_strike":
		var cap := maxf(0.01, float(p.get("shield_max", 30)))
		var spent := minf(source.shield, cap)
		source.shield -= spent
		context.damage *= 1 + spent * float(p.get("shield_ratio", 0.06))
		context.shield_spent = spent
	elif ability.mechanic == "ammo_volley":
		var spent := mini(int(states[source.id].ammo), int(p.get("max_spend", 4)))
		states[source.id].ammo -= spent
		context.damage *= 1 + spent * float(p.get("bonus_per_arrow", 0.35))
		context.ammo_spent = spent
	elif ability.mechanic == "ammo_followup":
		if int(states[source.id].ammo) > 0:
			states[source.id].ammo -= 1
			context.ammo_spent = 1
		else:
			context.ammo_spent = 0
			context.damage *= float(p.get("normal_multiplier", 0.4))
		context.secondary = true
		context.enchant = ""
	if direct:
		var windows: Dictionary = states[source.id].windows
		if windows.has("rally"):
			context.damage *= 1 + float(windows.rally.get("attack_multiplier", 0.15))
			var speed := float(windows.rally.get("speed_multiplier", 0))
			if speed > 0 and bool(context.basic): source.cooldowns[str(ability.id)] /= 1 + speed
		var temper := living_window(source.id, "temper")
		if not temper.is_empty() and ability.kind in [A.Kind.SWEEP, A.Kind.THRUST, A.Kind.PROJECTILE, A.Kind.NOVA]:
			context.splash_radius = float(temper.get("splash_radius", 45))
			context.temper_source = temper.owner
			context.temper_ability = temper.ability
			context.temper_attack = temper.attack
			context.spark_damage = float(temper.attack) * float(temper.get("spark_scale", 0.25))
			context.knockback += float(temper.get("knockback_bonus", 0))
			context.spark_knockback = float(temper.get("spark_knockback", 0))
			# A launch snapshots permission; swapping or a later expiry cannot retag it.
		if bool(context.basic):
			context.combo_step = source.combo_step
			source.combo_step = source.combo_step % 3 + 1
			source.combo_remaining = source.COMBO_RESET
			if context.combo_step == 3:
				context.damage *= C.COMBO_FINISHER_DAMAGE
				context.knockback = float(context.knockback) * 1.5 + 65
				context.poise_damage += 8.0
				var finish: Dictionary = p.get("finisher", {})
				context.knockback += float(finish.get("knockback", 0))
				if finish.has("slow"):
					context.slow = finish.slow
					context.duration = finish.duration
				if finish.has("expose"):
					context.exposure = {"multiplier":finish.expose, "duration":finish.duration}
				if ability.kind == A.Kind.THRUST and not finish.get("keep_line", false):
					cast.shape = "sweep"
					context.ability_kind = A.Kind.SWEEP
				source.cooldowns[str(ability.id)] *= C.COMBO_HEAVY_INTERVAL
			else: source.cooldowns[str(ability.id)] *= C.COMBO_QUICK_INTERVAL
		if context.empowered:
			source.empowerment_remaining = 0.0
			context.damage *= EMPOWERMENT_DAMAGE
			context.knockback += 85.0
			context.poise_damage += 7.0
	if p.has("burst_scale"):
		context.erase("temper_source")
		context.erase("temper_ability")
		context.erase("temper_attack")
		context.splash_radius = float(p.burst_radius)
		context.spark_damage = float(context.attack) * float(p.burst_scale)
		context.spark_knockback = float(p.get("burst_knockback", 0))
	context.make_read_only()
	cast.context = context
	return cast

func _apply_window(actor: RefCounted, source: RefCounted, key: String, context: Dictionary, parameters: Dictionary) -> void:
	var window := parameters.duplicate(true)
	window.merge({"life":float(parameters.get("duration", 5)), "extended":0.0, "owner":source.id, "ability":context.ability,
		"cast":int(context.cast), "attack":float(source.stats.attack), "charges":int(parameters.get("charges", 1))}, true)
	if key == "rally":
		states[actor.id].rallies.append(window)
		_refresh_rally(states[actor.id])
	else:
		states[actor.id].windows[key] = window

func special(cast: Dictionary) -> bool:
	var b := battle()
	var ability: Resource = cast.ability
	var source: RefCounted = b.characters[cast.context.source]
	var p: Dictionary = ability.params
	var targets := receivers(source, ability.target_scope)
	if p.has("intro_kind"):
		if p.has("temper"): _apply_window(source, source, "temper", cast.context, p.temper)
		if p.has("clear_radius"):
			b.defenses.clear_in_path(b, cast.origin, cast.origin, float(p.clear_radius), cast.context)
		if p.has("pull_distance"):
			_pull_field({"position":cast.origin, "pull_speed":p.pull_distance, "radius":cast.reach,
				"key":"intro:%d" % cast.context.cast, "source":source.id, "context":cast.context,
				"requires_sight":p.intro_kind == "pull"}, 1.0)
	match ability.mechanic:
		"guard", "temper", "rally", "projectile_guard":
			for actor in targets:
				_apply_window(actor, source, ability.mechanic, cast.context, p)
			if p.has("clear_radius"):
				b.defenses.clear_in_path(b, cast.origin, cast.origin, float(p.clear_radius), cast.context)
			return true
		"barrier":
			b.defenses.deploy(b, cast)
			for actor in targets: add_shield(actor, ability.damage_scale, float(p.get("shield_cap_ratio", 0.35)))
			return true
		"refund_settle":
			for account in refunds:
				if account.owner == source.id: _refund_payment(account, account.balance)
			return true
		"extend":
			extend_windows(source.id, float(p.get("seconds", 2)), float(p.get("max_extension", 4)), p.get("allowed", ["echo", "temper"]))
			return true
		"field":
			_place_field(cast)
			return true
		"vortex_detonate":
			return _detonate_fields(cast)
		"dash", "parry_dash", "shield_charge":
			if cast.context.direct:
				var distance := float(p.get("distance", 100))
				b.dash_player(cast.origin + cast.direction * distance)
				cast.dash_end = b.position
				# The attack originates at launch. Shorten a blocked forward charge
				# by the lost travel only. A backstep never extends the shot.
				if distance > 0:
					var traveled := Vector2(cast.origin).distance_to(b.position)
					cast.reach = maxf(0.0, float(cast.reach) - maxf(0.0, distance - traveled))
				if p.has("clear_radius"):
					b.defenses.clear_in_path(b, cast.origin, b.position, float(p.clear_radius), cast.context)
				if ability.mechanic != "dash":
					b.add_presentation_fact({"kind":"skill_movement", "source":source.id, "ability":cast.context.ability,
						"cast":cast.context.cast, "origin":cast.origin, "position":b.position, "direction":cast.direction,
						"radius":float(p.get("clear_radius", 0)), "time":b.director.elapsed})
	return false

func on_paid(cast: Dictionary) -> void:
	var context: Dictionary = cast.context
	if float(context.paid) <= 0 or not context.manual or context.secondary: return
	var b := battle()
	var payer: String = context.source
	last_payer = payer
	for id in b.members:
		if b.characters[id].dead or id == payer: continue
		var state: Dictionary = states[id]
		var p: Dictionary = state.params
		match state.trait:
			"ammo": state.ammo = mini(int(p.get("capacity", 6)), int(state.ammo) + int(p.get("cast_refill", 1)))
			"refund":
				var fraction := clampf(float(p.get("fraction", 0.2)), 0, 0.8)
				var amount: float = context.paid * fraction
				var duration := maxf(0.1, float(p.get("duration", 6)))
				var ticks := maxi(1, int(p.get("ticks", 3)))
				refunds.append({"owner":id, "payer":payer, "cast":int(context.cast), "ability":str(context.ability), "balance":amount, "portion":amount / ticks, "interval":duration / ticks, "until":duration / ticks, "life":duration})
			"echo":
				if id != b.current().id and not state.echo.is_empty() and state.echo.life > 0 and state.echo.remaining > 0:
					state.echo.remaining -= 1
					_emit_echo(state.echo)
	if cast.ability.mechanic == "echo_record":
		var p: Dictionary = states[payer].params.duplicate(true)
		p.merge(cast.ability.params, true)
		var context_copy: Dictionary = secondary(context)
		context_copy.echo = true
		context_copy.damage *= float(p.get("damage_multiplier", 0.45))
		context_copy.slow *= float(p.get("slow_multiplier", 0.5))
		context_copy.duration *= float(p.get("slow_multiplier", 0.5))
		context_copy.make_read_only()
		states[payer].echo = {"context":context_copy, "ability":cast.ability, "reach":cast.reach,
			"remaining":int(p.get("charges", 2)), "capacity":int(p.get("charges", 2)), "life":float(p.get("duration", 12)), "extended":0.0}

func _emit_echo(record: Dictionary) -> void:
	var b := battle()
	var target := TARGETS.nearest(b.enemies, b.position, float(record.reach), b.target_id)
	var direction: Vector2 = b.facing if target == null else (target.position - b.position).normalized()
	b._execute_payload({"ability":record.ability, "context":record.context, "origin":b.position, "direction":direction, "reach":record.reach})
	b.add_presentation_fact({"kind":"mechanic", "id":record.context.source, "mechanic":"echo", "remaining":record.remaining})

func extend_windows(excluding: String, seconds: float, cap: float, allowed: Array) -> void:
	var b := battle()
	for id in b.members:
		if id == excluding or b.characters[id].dead: continue
		var state: Dictionary = states[id]
		if "echo" in allowed and not state.echo.is_empty() and state.echo.life > 0 and state.echo.remaining > 0: _extend(state.echo, seconds, cap)
		for key in state.windows:
			if key in allowed and state.windows[key].life > 0: _extend(state.windows[key], seconds, cap)

func _refresh_exposure(exposure: Dictionary) -> void:
	exposure.multiplier = 0.0
	exposure.life = 0.0
	for instance in exposure.instances:
		exposure.multiplier = maxf(float(exposure.multiplier), float(instance.multiplier))
		exposure.life = maxf(float(exposure.life), float(instance.life))

func _refresh_rally(state: Dictionary) -> void:
	if state.rallies.is_empty():
		state.windows.erase("rally")
		return
	var effective := {"life":0.0, "attack_multiplier":0.0, "speed_multiplier":0.0}
	for instance in state.rallies:
		effective.life = maxf(float(effective.life), float(instance.life))
		effective.attack_multiplier = maxf(float(effective.attack_multiplier), float(instance.get("attack_multiplier", 0)))
		effective.speed_multiplier = maxf(float(effective.speed_multiplier), float(instance.get("speed_multiplier", 0)))
	state.windows.rally = effective

func _extend(window: Dictionary, seconds: float, cap: float) -> void:
	var amount := minf(maxf(0, seconds), maxf(0, cap - float(window.extended)))
	window.life += amount
	window.extended += amount

func secondary(context: Dictionary) -> Dictionary:
	var copy: Dictionary = context.duplicate()
	copy.direct = false
	copy.enchant = ""
	copy.secondary = true
	copy.manual = false
	copy.basic = false
	copy.paid = 0.0
	copy.mechanic = ""
	copy.params = {}
	copy.knockback = 0.0
	copy.poise_damage = 0.0
	copy.erase("exposure")
	copy.erase("spark_damage")
	copy.erase("spark_knockback")
	copy.erase("temper_source")
	copy.erase("temper_ability")
	copy.erase("temper_attack")
	copy.erase("splash_radius")
	copy.erase("combo_step")
	copy.erase("empowered")
	copy.erase("manual_slot")
	copy.erase("intro_kind")
	return copy

# Evaluate setup against the state before impact. A slowing or exposing
# strike cannot qualify for its own bonus. Shield ownership is snapshotted.
func _setup_poise(enemy: RefCounted, context: Dictionary, params: Dictionary) -> float:
	var rule: Dictionary = params.get("finisher", {}) if context.get("combo_step", 0) == 3 else params
	if not rule.has("poise_if"): return 0.0
	var bonus := float(rule.extra_poise)
	match rule.poise_if:
		"slowed":
			if enemy.slow_time > 0 and enemy.slow > 0: return bonus
		"exposed":
			if exposures.has(enemy.id): return bonus
		"shielded":
			if context.get("shielded", false): return bonus
		"cursed":
			for layer in curses.get(enemy.id, []):
				if layer.remaining > 0 and layer.life > 0: return bonus
	return 0.0

func resolve_hit(enemy: RefCounted, original: Dictionary) -> void:
	if enemy.dead or not enemy.targetable: return
	enemy = enemy.damage_owner()
	if enemy.dead: return
	var context: Dictionary = original.duplicate()
	if exposures.has(enemy.id): context.vulnerability = float(exposures[enemy.id].multiplier)
	var params: Dictionary = context.get("params", {})
	var extra_poise := _setup_poise(enemy, context, params)
	var previous: Array = []
	if int(params.get("spread_targets", 0)) > 0:
		previous = curses.get(enemy.id, []).duplicate(true)
	if context.get("mechanic", "") == "curse_cashout":
		context.curse_settled = cashout(enemy.id, clampf(float(params.get("fraction", 0.5)), 0, 1))
	var form: int = enemy.form_index
	RESOLVER.hit_enemy(enemy, context)
	if not enemy.dead and enemy.form_index == form and not enemy.phase_protected():
		var direction: Vector2 = context.get("impact_direction", Vector2.RIGHT)
		if enemy.position != context.get("impact_origin", enemy.position) and int(context.get("ability_kind", -1)) != A.Kind.THRUST:
			direction = (enemy.position - Vector2(context.impact_origin)).normalized()
		if enemy.apply_poise_damage(float(context.get("poise_damage", 0)) + extra_poise):
			battle().begin_stagger(enemy, context, direction)
		knockback(enemy, direction, float(context.get("knockback", 0)), context)
		var mark: Dictionary = context.get("exposure", {})
		if not mark.is_empty(): _apply_exposure(enemy.id, context, float(mark.multiplier), float(mark.duration))
	if bool(context.get("secondary", false)): return
	var b := battle()
	if context.get("mechanic", "") == "curse":
		if not enemy.dead: apply_curse(enemy.id, str(context.source), float(context.get("attack", context.damage)) * float(params.get("dot_scale", 1)), float(params.get("duration", 6)), float(params.get("tick_interval", 1)))
		if not previous.is_empty() and int(params.get("spread_targets", 0)) > 0:
			var cast_key := int(context.cast)
			if not spread_targets.has(cast_key): spread_targets[cast_key] = []
			var used: Array = spread_targets[cast_key]
			for neighbor in b.enemies:
				if used.size() >= int(params.get("spread_targets", 0)): break
				if neighbor.id in used or neighbor.dead or not neighbor.targetable or neighbor.hp_owner != null or neighbor == enemy or neighbor.position.distance_to(enemy.position) > float(params.get("spread_radius", 160)): continue
				for layer in previous:
					apply_curse(neighbor.id, layer.source, float(layer.remaining) * clampf(float(params.get("spread_fraction", 0.35)), 0, 1), float(layer.life), float(layer.interval))
				used.append(neighbor.id)
			if spread_targets.size() > 256: spread_targets.erase(spread_targets.keys()[0])
	elif context.get("mechanic", "") == "expose" and not enemy.dead:
		_apply_exposure(enemy.id, context, float(params.get("multiplier", 0.15)), float(params.get("duration", 4)))
	if not bool(context.direct): return
	var source: String = context.source
	if states[source].trait == "curse" and not bool(context.get("manual", false)) and context.get("mechanic", "") != "curse" and not enemy.dead and b.characters[source].cooldowns.get("trait_curse", 0.0) <= 0:
		var p: Dictionary = states[source].params
		apply_curse(enemy.id, source, float(context.get("attack", context.damage)) * float(p.get("dot_scale", 0.3)), float(p.get("duration", 5)), 1)
		b.characters[source].cooldowns.trait_curse = float(p.get("interval", 2))
	if context.has("spark_damage") and not spark_casts.has(int(context.cast)):
		spark_casts[int(context.cast)] = true
		if spark_casts.size() > 256: spark_casts.erase(spark_casts.keys()[0])
		var spark := secondary(context)
		spark.source = context.get("temper_source", context.source)
		spark.ability = context.get("temper_ability", context.ability)
		spark.attack = context.get("temper_attack", context.attack)
		spark.damage = float(context.spark_damage)
		spark.knockback = float(context.get("spark_knockback", 0))
		spark.damage_type = A.DamageType.MAGIC
		spark.slow = 0.0
		spark.duration = 0.0
		spark.impact_origin = enemy.position
		spark.ability_kind = A.Kind.NOVA
		spark.make_read_only()
		spark = b.delivery_context(spark)
		var radius := float(context.splash_radius)
		b.add_presentation_fact({"kind":"spark_burst", "source":spark.source, "ability":spark.ability, "cast":spark.cast,
			"delivery":spark.delivery, "origin":context.impact_origin, "position":enemy.position, "direction":context.impact_direction,
			"target_id":enemy.id, "radius":radius, "time":b.director.elapsed})
		if context.has("temper_source") and spark.source != context.source:
			b.companion_support(spark, "temper_sparks", context.impact_origin, enemy.position, context.impact_direction, radius, context.source, enemy.id)
		for recipient in TARGETS.in_shape(b.enemies, enemy.position, Vector2.RIGHT, radius, false, true):
			b._hits.append({"target":recipient, "context":spark})
	# Each direct cast counts once, even when its shape hits many enemies.
	for id in b.members:
		if id == b.current().id or b.characters[id].dead: continue
		var state: Dictionary = states[id]
		if state.last_hit_cast == int(context.cast): continue
		var support: Resource = C.definition(id).support
		if support == null: continue
		if state.trait == "ammo" or support.mechanic == "ammo_followup":
			state.last_hit_cast = int(context.cast)
			b._cast(support, b.characters[id], false)
		elif state.trait == "mark" and bool(context.get("basic", false)):
			state.last_hit_cast = int(context.cast)
			state.mark = mini(int(state.params.get("hits", 3)), int(state.mark) + 1)
			if int(state.mark) >= int(state.params.get("hits", 3)) and b._cast(support, b.characters[id], false): state.mark = 0

func _apply_exposure(enemy_id: int, context: Dictionary, multiplier: float, duration: float) -> void:
	if not exposures.has(enemy_id): exposures[enemy_id] = {"instances":[], "multiplier":0.0, "life":0.0}
	var exposure: Dictionary = exposures[enemy_id]
	for instance in exposure.instances:
		if instance.source == context.source and instance.ability == context.ability and instance.cast == context.cast:
			instance.life = maxf(instance.life, duration)
			_refresh_exposure(exposure)
			return
	exposure.instances.append({"multiplier":multiplier, "life":duration, "source":str(context.source),
		"ability":str(context.ability), "cast":int(context.cast)})
	_refresh_exposure(exposure)

func knockback(enemy: RefCounted, direction: Vector2, impulse: float, context: Dictionary) -> void:
	if impulse <= 0 or direction.is_zero_approx(): return
	# A committed boss charge holds its line. Poise break can still interrupt it.
	if enemy.rank == "boss" and (enemy.windup > 0 or enemy.active_remaining > 0) and enemy.current_action.get("action", "") == "charge":
		return
	var b := battle()
	var mass: float = enemy.mass
	var braced: bool = mass == INF
	if braced:
		if enemy.form_index > 0 or not context.get("manual", false): return
		mass = float(enemy.params.get("pillar_slam_mass", INF))
		if mass == INF: return
	var push := direction.normalized() * impulse / mass
	if braced:
		# Human Lu Bu yields only if a manual blow can actually compress him
		# against an intact pillar with enough remaining speed for a slam.
		var contact := SPACE.obstacle_contact(enemy.position, enemy.position + push / 6.0, enemy.radius, b.solid_obstacles)
		var solid = b.solid_obstacles.get(contact.get("obstacle_id", ""), {})
		if not solid is Dictionary or solid.get("kind", "") != "pillar": return
		if -push.dot(contact.normal) * (1.0 - float(contact.fraction)) < 95.0: return
	if enemy.active_remaining > 0 and push.length() < 120: return
	if enemy.active_remaining > 0: b.interrupt_enemy_action(enemy)
	enemy.knockback_velocity = (enemy.knockback_velocity + push).limit_length(1050.0)
	enemy.knockback_context = secondary(context)
	b.add_presentation_fact({"kind":"knockback", "enemy_id":enemy.id, "rank":enemy.rank, "position":enemy.position,
		"source":context.source, "ability":context.ability, "cast":context.cast, "direction":push.normalized(),
		"velocity":enemy.knockback_velocity, "time":b.director.elapsed})

func step_displacement(delta: float) -> void:
	var b := battle()
	var remaining := exp(-6.0 * delta)
	for enemy in b.enemies:
		var velocity: Vector2 = enemy.knockback_velocity
		if enemy.dead or velocity.is_zero_approx(): continue
		var start: Vector2 = enemy.position
		var finish := start + velocity * (1.0 - remaining) / 6.0
		var hit := SPACE.motion_contact(start, finish, enemy.radius, b.solid_obstacles, b.arena_bounds)
		if hit.is_empty():
			enemy.position = finish
			enemy.knockback_velocity *= remaining
			if enemy.knockback_velocity.length_squared() < 144.0:
				enemy.knockback_velocity = Vector2.ZERO
				enemy.knockback_context = {}
		else:
			enemy.position = hit.position + hit.normal * 0.05
			var context: Dictionary = enemy.knockback_context
			enemy.knockback_velocity = Vector2.ZERO
			enemy.knockback_context = {}
			var collision_speed := -velocity.dot(hit.normal) * lerpf(1.0, remaining, hit.fraction)
			if collision_speed >= 95 and not context.is_empty():
				if enemy.apply_wall_stun():
					b.interrupt_enemy_action(enemy)
					enemy.state = "wall_stun"
				context.damage = maxf(8.0, float(context.get("attack", 0)) * 0.45)
				context.slow = 0.0
				context.duration = 0.0
				context.impact_direction = velocity.normalized()
				context.wall_contact = {"position":hit.position, "normal":hit.normal, "obstacle_id":hit.obstacle_id,
					"speed":collision_speed, "direction":velocity.normalized()}
				b._hits.append({"target":enemy, "context":b.delivery_context(context)})
		b.spatial.moved(enemy)

func apply_curse(enemy_id: int, source: String, amount: float, duration: float, interval: float = 1.0) -> void:
	if amount <= 0 or duration <= 0: return
	if not curses.has(enemy_id): curses[enemy_id] = []
	var layers: Array = curses[enemy_id]
	for layer in layers:
		if layer.source != source: continue
		# Refresh replaces the same source's finite pool; already accrued damage is not duplicated.
		layer.remaining = maxf(float(layer.remaining), amount)
		layer.life = maxf(float(layer.life), duration)
		layer.rate = float(layer.remaining) / maxf(0.001, float(layer.life))
		layer.accrued = 0.0
		return
	layers.append({"source":source, "remaining":amount, "life":duration, "rate":amount / duration, "interval":maxf(0.2, interval), "until":maxf(0.2, interval), "accrued":0.0})

func cashout(enemy_id: int, fraction: float) -> float:
	var amount := 0.0
	for layer in curses.get(enemy_id, []):
		var part: float = layer.remaining * fraction
		amount += part
		layer.remaining -= part
		layer.rate *= 1 - fraction
		layer.accrued *= 1 - fraction
	return amount

func receive_hit(actor: RefCounted, raw: float, equipment: Dictionary, result: Dictionary = {}) -> float:
	var b := battle()
	if actor.dead or actor.hurt_lock > 0: return 0
	var window: Dictionary = states[actor.id].windows.get("guard", {})
	var guarded: bool = not window.is_empty() and window.life > 0 and window.charges > 0 and raw > 0
	if guarded:
		raw *= 1 - clampf(float(window.get("reduction", 0.5)), 0, 0.9)
		window.charges -= 1
	var loss := RESOLVER.hit_character(actor, raw, equipment, result)
	result.guarded = guarded
	if guarded: result.guard_source = str(window.owner)
	if guarded:
		var context := {"source":str(window.owner), "ability":"guard_counter", "cast":b.cast_serial, "damage":float(window.attack) * float(window.get("counter_scale", 1.5)),
			"attack":float(window.attack), "enchant":"", "direct":false, "secondary":true, "damage_type":A.DamageType.PHYSICAL, "slow":0.0, "duration":0.0}
		context.make_read_only()
		context = b.delivery_context(context)
		for enemy in TARGETS.in_shape(b.enemies, b.position, b.facing, float(window.get("radius", 150)), false, true): b._hits.append({"target":enemy, "context":context})
		b.add_presentation_effect({"kind":"ring", "origin":b.position, "direction":b.facing, "radius":float(window.get("radius", 150)), "life":0.25, "color":"support",
			"source":str(window.owner), "ability":"guard_counter", "cast":b.cast_serial, "direct":false, "visual_time":b.director.elapsed, "secondary":true, "delivery":int(context.get("delivery",0))})
	return loss

func add_shield(actor: RefCounted, amount: float, cap_ratio: float = C.SHIELD_CAP) -> void:
	if actor.dead: return
	var room := maxf(0, actor.stats.hp * clampf(cap_ratio, 0, 1) - actor.shield)
	actor.shield += clampf(amount, 0, room)

func heal(actor: RefCounted, amount: float, params: Dictionary) -> void:
	if actor.dead: return
	var restored := clampf(amount, 0, maxf(0, actor.stats.hp - actor.hp))
	actor.hp += restored
	add_shield(actor, (amount - restored) * float(params.get("overheal_ratio", 0)), float(params.get("shield_cap_ratio", 0.35)))

func cleanse(source: RefCounted, context: Dictionary) -> void:
	var b := battle()
	if b.enemy_slow_remaining <= 0 or b.enemy_slow <= 0: return
	b.enemy_slow = 0.0
	b.enemy_slow_remaining = 0.0
	b.add_presentation_fact({"kind":"cleanse", "debuff":"slow", "source":source.id, "recipient":b.current().id,
		"ability":context.ability, "cast":context.cast, "position":b.position, "time":b.director.elapsed})

func try_emergency_rescue(actor: RefCounted) -> void:
	if actor.dead: return
	var b := battle()
	for id in b.members:
		var helper: RefCounted = b.characters[id]
		if helper == actor or helper.dead or states[id].trait != "rescue": continue
		var p: Dictionary = states[id].params
		if actor.hp > actor.stats.hp * float(p.critical_ratio) or helper.cooldowns.get("rescue", 0.0) > 0: continue
		var previous: float = actor.shield
		add_shield(actor, actor.stats.hp * float(p.shield_ratio), float(p.shield_cap_ratio))
		if actor.shield <= previous: continue
		helper.cooldowns.rescue = float(p.cooldown)
		b.cast_serial += 1
		var context := {"source":helper.id, "ability":str(C.definition(helper.id).support.id), "cast":b.cast_serial}
		b.companion_support(context, "rescue", b.position, b.position, b.facing, float(p.radius), actor.id)
		b.add_presentation_fact({"kind":"ability_effect", "source":helper.id, "ability":context.ability, "cast":context.cast,
			"cast_id":context.cast, "delivery":0, "recipient":actor.id, "position":b.position, "hp_delta":0.0,
			"mp_delta":0.0, "shield_delta":actor.shield - previous, "direct":false})

func projectile_counter(actor: RefCounted, guard: Dictionary, point: Vector2, direction: Vector2) -> void:
	var b := battle()
	var shield_before: float = actor.shield
	add_shield(actor, actor.stats.hp * float(guard.shield_ratio))
	var granted: float = actor.shield - shield_before
	if granted > 0:
		actor.timed_shield += granted
		actor.timed_shield_remaining = float(guard.shield_duration)
		b.add_presentation_fact({"kind":"ability_effect", "source":guard.owner, "ability":guard.ability, "cast":guard.cast,
			"cast_id":guard.cast, "delivery":0, "recipient":actor.id, "position":b.position, "hp_delta":0.0,
			"mp_delta":0.0, "shield_delta":granted, "direct":false})
	var radius: float = guard.counter_radius
	var attack: float = guard.attack
	var context: Dictionary = b.delivery_context({"source":guard.owner, "ability":"guard_counter", "cast":guard.cast,
		"damage":attack * float(guard.counter_scale), "attack":attack, "enchant":"", "direct":false, "secondary":true,
		"damage_type":A.DamageType.PHYSICAL, "slow":0.0, "duration":0.0, "impact_origin":b.position, "impact_direction":direction})
	for enemy in TARGETS.in_shape(b.enemies, b.position, direction, radius, false, false):
		b._hits.append({"target":enemy, "context":context})
	b.companion_support(context, "projectile_counter", b.position, point, direction, radius, actor.id)
	b.add_presentation_effect({"kind":"slash", "origin":b.position, "direction":direction, "radius":radius, "life":0.25,
		"color":"support", "source":guard.owner, "ability":context.ability, "cast":guard.cast,
		"direct":false, "visual_time":b.director.elapsed, "secondary":true, "delivery":context.delivery})

func tick(delta: float) -> void:
	var b := battle()
	for id in states:
		var state: Dictionary = states[id]
		if not state.echo.is_empty():
			state.echo.life = maxf(0, float(state.echo.life) - delta)
			if state.echo.life <= 0: state.echo.clear()
		for i in range(state.rallies.size() - 1, -1, -1):
			state.rallies[i].life -= delta
			if state.rallies[i].life <= 0: state.rallies.remove_at(i)
		_refresh_rally(state)
		for key in state.windows.keys():
			if key == "rally": continue
			state.windows[key].life -= delta
			if key in ["temper", "projectile_guard"]: living_window(id, key)
			elif state.windows[key].life <= 0: state.windows.erase(key)
		if state.trait == "ammo" and not b.characters[id].dead:
			state.refill -= delta
			var interval := maxf(0.1, float(state.params.get("refill_interval", 8)))
			while state.refill <= 0:
				state.refill += interval
				state.ammo = mini(int(state.params.get("capacity", 6)), int(state.ammo) + int(state.params.get("refill_amount", 2)))
	for i in range(refunds.size() - 1, -1, -1):
		var account: Dictionary = refunds[i]
		account.life -= delta
		account.until -= delta
		while account.until <= 0 and account.balance > 0.00001:
			_refund_payment(account, minf(float(account.balance), float(account.portion)))
			account.until += account.interval
		if account.life <= 0:
			_refund_payment(account, account.balance)
		if account.balance <= 0.00001: refunds.remove_at(i)
	for enemy_id in exposures.keys():
		var exposure: Dictionary = exposures[enemy_id]
		for i in range(exposure.instances.size() - 1, -1, -1):
			exposure.instances[i].life -= delta
			if exposure.instances[i].life <= 0: exposure.instances.remove_at(i)
		if exposure.instances.is_empty(): exposures.erase(enemy_id)
		else: _refresh_exposure(exposure)
	for enemy_id in curses.keys():
		var enemy := _enemy(enemy_id)
		if enemy == null or enemy.dead:
			curses.erase(enemy_id)
			continue
		var layers: Array = curses[enemy_id]
		for i in range(layers.size() - 1, -1, -1):
			var layer: Dictionary = layers[i]
			layer.accrued += float(layer.rate) * minf(delta, maxf(0, layer.life))
			layer.life -= delta
			layer.until -= delta
			if layer.until <= 0 or layer.life <= 0:
				var amount := minf(float(layer.remaining), float(layer.accrued))
				if layer.life <= 0: amount = layer.remaining
				_queue_dot(enemy, str(layer.source), amount)
				layer.remaining -= amount
				layer.accrued = 0.0
				layer.until = float(layer.interval)
			if layer.life <= 0 or layer.remaining <= 0.00001: layers.remove_at(i)
		if layers.is_empty(): curses.erase(enemy_id)
	for i in range(fields.size() - 1, -1, -1):
		var field: Dictionary = fields[i]
		field.until -= delta
		var alive_time := maxf(0, float(field.life))
		field.life -= delta
		if field.follow: field.position = b.position
		if field.pull_speed > 0 and delta > 0: _pull_field(field, minf(alive_time, delta))
		# Pulse only within the finite lifetime, including time zero. No extra terminal pulse.
		var overshoot := maxf(0, delta - alive_time)
		while field.until < -overshoot:
			_pulse_field(field)
			field.until += field.interval
		if field.life <= 0:
			if field.pull_speed > 0: _publish_vortex(field, "expired")
			fields.remove_at(i)

func _refund_payment(account: Dictionary, amount: float) -> void:
	var b := battle()
	amount = minf(maxf(0, amount), float(account.balance))
	account.balance -= amount
	var actor: RefCounted = b.characters.get(account.payer)
	if actor != null and not actor.dead:
		var previous: float = actor.mp
		actor.mp = minf(actor.stats.mp, actor.mp + amount)
		if amount > 0:
			b.add_presentation_fact({"kind":"mechanic", "mechanic":"refund", "id":str(account.owner), "cast":int(account.get("cast",0)), "ability":str(account.get("ability","")), "payer":str(account.payer), "amount":actor.mp - previous, "balance":float(account.balance)})

func _enemy(id: int) -> RefCounted:
	for enemy in battle().enemies:
		if enemy.id == id: return enemy
	return null

func _queue_dot(enemy: RefCounted, owner: String, amount: float) -> void:
	if amount <= 0: return
	var context := {"source":owner, "ability":"curse_dot", "cast":0, "damage":amount, "enchant":"", "direct":false, "secondary":true,
		"damage_type":A.DamageType.MAGIC, "slow":0.0, "duration":0.0}
	context.make_read_only()
	battle()._hits.append({"target":enemy, "context":context})

func _place_field(cast: Dictionary) -> void:
	var ability: Resource = cast.ability
	var p: Dictionary = ability.params
	var context := secondary(cast.context)
	var pull_speed := float(p.get("pull_speed", 0))
	var position: Vector2 = cast.target_position if bool(p.get("cluster", false)) else cast.origin
	var radius := float(p.get("radius", ability.reach))
	if cast.context.get("empowered", false): radius *= EMPOWERMENT_REACH
	var duration := float(p.get("duration", 6))
	if pull_speed > 0:
		context.exposure = {"multiplier":float(p.mark_multiplier), "duration":float(p.mark_duration)}
	context.make_read_only()
	if pull_speed > 0:
		for field in fields:
			if field.source != context.source or field.pull_speed <= 0: continue
			field.context = context
			field.radius = maxf(field.radius, radius)
			field.life = maxf(field.life, duration)
			field.pull_speed = maxf(field.pull_speed, pull_speed)
			cast.effect_origin = field.position
			cast.effect_radius = field.radius
			cast.target_id = -1
			cast.direction = Vector2(cast.origin).direction_to(field.position)
			field.direction = cast.direction
			_publish_vortex(field, "expanded")
			return
	var field := {"source":context.source, "context":context, "position":position, "life":duration,
		"interval":maxf(0.2, float(p.get("interval", 1))), "until":0.0, "radius":radius, "pull_speed":pull_speed,
		"key":"field:%s:%d" % [context.source, int(context.cast)], "direction":cast.direction,
		"heal":float(p.get("heal", 0)), "mana":float(p.get("mana", 0)), "follow":bool(p.get("follow", false)), "scope":ability.target_scope}
	fields.append(field)
	if pull_speed > 0:
		cast.effect_origin = position
		cast.effect_radius = radius
		_publish_vortex(field, "deployed")

func _detonate_fields(cast: Dictionary) -> bool:
	var b := battle()
	var detonated := false
	for i in range(fields.size() - 1, -1, -1):
		var field: Dictionary = fields[i]
		if field.source != cast.context.source or field.pull_speed <= 0: continue
		var context: Dictionary = cast.context.duplicate()
		context.impact_origin = field.position
		cast.effect_origin = field.position
		cast.effect_radius = maxf(field.radius, cast.reach)
		for enemy in TARGETS.in_shape(b.enemies, field.position, cast.direction, cast.effect_radius, false, true):
			b._hits.append({"target":enemy, "context":context})
		b.props.hit_shape(b, field.position, cast.direction, cast.effect_radius, false, true, context)
		_publish_vortex(field, "detonated", float(cast.effect_radius), int(cast.context.cast), str(cast.context.ability))
		fields.remove_at(i)
		detonated = true
	return detonated

func _pull_field(field: Dictionary, delta: float) -> void:
	var b := battle()
	for enemy in b.enemies:
		# Released charges follow their committed path; a vortex can gather them afterward.
		if enemy.dead or not enemy.targetable or enemy.rank == "boss" or enemy.mass == INF or enemy.active_remaining > 0: continue
		var from: Vector2 = enemy.position
		var gap: Vector2 = field.position - from
		var distance := gap.length()
		if distance <= 1.0 or distance > field.radius + enemy.radius: continue
		if field.get("requires_sight", false) and not SPACE.obstacle_contact(field.position, from, 0, b.solid_obstacles, true).is_empty(): continue
		var step := float(field.pull_speed) * delta / float(enemy.mass) * minf(1, distance / 35.0)
		var point := from.move_toward(field.position, step)
		var hit := SPACE.motion_contact(from, point, enemy.radius, b.solid_obstacles, b.arena_bounds)
		if not hit.is_empty(): point = hit.position + hit.normal * 0.05
		if point.is_equal_approx(from): continue
		enemy.position = point
		b.add_presentation_fact({"kind":"vortex_pull", "key":field.key, "source":field.source, "ability":field.context.ability,
			"cast":field.context.cast, "enemy_id":enemy.id, "rank":enemy.rank, "origin":from, "position":point,
			"center":field.position, "direction":gap.normalized(), "radius":field.radius, "time":b.director.elapsed})

func _field_fact(field: Dictionary) -> Dictionary:
	return {"key":field.key, "kind":"vortex_zone" if field.pull_speed > 0 else "field", "source":field.source,
		"ability":field.context.ability, "cast":field.context.cast, "remaining":maxf(0, field.life), "radius":field.radius,
		"position":field.position, "direction":field.direction, "value":field.pull_speed}

func _publish_vortex(field: Dictionary, phase: String, radius: float = -1.0, cast_id: int = -1, ability_id: String = "") -> void:
	var b := battle()
	var event := _field_fact(field)
	event.phase = phase
	event.time = b.director.elapsed
	if radius >= 0: event.radius = radius
	if cast_id >= 0: event.cast = cast_id
	if not ability_id.is_empty(): event.ability = ability_id
	b.add_presentation_fact(event)

func _pulse_field(field: Dictionary) -> void:
	var b := battle()
	var pulse: Dictionary = b.delivery_context(field.context)
	for enemy in TARGETS.in_shape(b.enemies, field.position, Vector2.RIGHT, field.radius, false, true): b._hits.append({"target":enemy, "context":pulse})
	for actor in receivers(b.characters[field.source], field.scope):
		var hp_before: float = actor.hp
		var mp_before: float = actor.mp
		# Shared controlled-body position is intentional; inactive bodies have no separate world positions.
		if b.position.distance_to(field.position) <= field.radius:
			actor.hp = minf(actor.stats.hp, actor.hp + field.heal)
			actor.mp = minf(actor.stats.mp, actor.mp + field.mana)
			if actor.hp > hp_before or actor.mp > mp_before:
				b.add_presentation_fact({"kind":"ability_effect","source":field.source,"ability":field.context.ability,"cast":field.context.cast,"delivery":int(pulse.get("delivery",0)),"recipient":actor.id,"position":b.position,"hp_delta":actor.hp-hp_before,"mp_delta":actor.mp-mp_before,"shield_delta":0.0,"direct":false,"secondary":true})
	b.add_presentation_effect({"kind":"ring", "origin":field.position, "radius":field.radius, "life":0.3, "color":"support", "direction":Vector2.RIGHT,
		"source":field.source, "ability":field.context.ability, "cast":field.context.cast, "direct":false, "visual_time":b.director.elapsed, "secondary":true, "delivery":int(pulse.get("delivery",0)), "mechanic":"field"})

func status(id: String) -> Dictionary:
	var b := battle()
	if not states.has(id): return {}
	var actor: RefCounted = b.characters[id]
	var state: Dictionary = states[id]
	var result := {"id":id, "dead":actor.dead, "shield":actor.shield, "core":str(state.trait), "label":"", "value":0.0, "max":0.0, "remaining":0.0,
		"detail":"", "support_available":not actor.dead and C.definition(id).support != null}
	var core: String = state.trait
	if core.is_empty():
		if state.windows.has("guard"): core = "guard"
		elif state.windows.has("projectile_guard"): core = "projectile_guard"
		elif state.windows.has("temper"): core = "temper"
		elif actor.shield > 0: core = "shield"
	result.core = core
	match core:
		"echo":
			result.label = "法术记录"
			if not state.echo.is_empty(): result.value = float(state.echo.remaining); result.max = float(state.echo.capacity); result.remaining = float(state.echo.life)
		"ammo":
			result.label = "箭"
			result.value = float(state.ammo)
			result.max = float(state.params.get("capacity", 6))
			result.remaining = float(state.refill)
		"refund":
			result.label = "未返魔法"
			for account in refunds:
				if account.owner == id:
					result.value += float(account.balance)
					result.remaining = maxf(result.remaining, float(account.life))
		"relay": result.label = "接续"; result.detail = last_payer
		"mark": result.label = "追击准备"; result.value = float(state.mark); result.max = float(state.params.get("hits", 3))
		"guard", "temper":
			result.label = "护势" if core == "guard" else "淬刃"
			var window: Dictionary = state.windows.get(core, {})
			if not window.is_empty(): result.remaining = float(window.life); result.value = float(window.charges) if core == "guard" else float(window.life)
		"shield": result.label = "护盾"; result.value = actor.shield; result.max = actor.stats.hp * 0.35
		"curse": result.label = "咒伤"; result.detail = "命中施咒"
		"projectile_guard":
			var window: Dictionary = state.windows.projectile_guard
			result.label = "截弹"
			result.remaining = float(window.life)
			result.value = float(window.charges)
	result.windows = []
	for key in state.windows:
		var window: Dictionary = state.windows[key]
		result.windows.append({"key":key, "remaining":float(window.life), "charges":int(window.get("charges", 0))})
	return result

func clear() -> void:
	states.clear()
	curses.clear()
	exposures.clear()
	refunds.clear()
	fields.clear()
	spread_targets.clear()
	spark_casts.clear()
	projectile_guardians.clear()
	last_payer = ""

# Detached snapshots. Stable keys identify real state instances; renderer owns all aging/transition art.
func presentation_states() -> Array[Dictionary]:
	var b := battle()
	var result: Array[Dictionary] = []
	for id in states:
		var actor: RefCounted = b.characters[id]
		if actor.dead: continue
		var state: Dictionary = states[id]
		if actor.shield > 0:
			result.append({"key":"shield:"+id,"kind":"shield","source":id,"recipient":id,"value":actor.shield,"remaining":0.0,"position":b.position})
		if not state.echo.is_empty() and state.echo.life > 0 and state.echo.remaining > 0:
			result.append({"key":"echo:%s:%d" % [id,int(state.echo.context.cast)],"kind":"echo","source":id,"recipient":id,"ability":state.echo.context.ability,"cast":state.echo.context.cast,"remaining":state.echo.life,"value":state.echo.remaining,"position":b.position})
		if state.trait in ["ammo","mark","relay"]:
			var value: float = float(state.ammo) if state.trait == "ammo" else float(state.mark) if state.trait == "mark" else float(not last_payer.is_empty() and last_payer != id)
			result.append({"key":str(state.trait)+":"+id,"kind":str(state.trait),"source":id,"recipient":id,"value":value,"remaining":float(state.refill) if state.trait == "ammo" else 0.0,"position":b.position})
		for kind in state.windows:
			if kind == "rally": continue
			var window: Dictionary = state.windows[kind]
			if window.life <= 0 or kind == "guard" and int(window.get("charges",0)) <= 0: continue
			result.append({"key":"window:%s:%s:%d" % [id,kind,int(window.get("cast",0))],"kind":kind,"source":str(window.get("owner",id)),"recipient":id,"ability":str(window.get("ability","")),"cast":int(window.get("cast",0)),"remaining":window.life,"value":float(window.get("charges",0)),"position":b.position})
		for window in state.rallies:
			result.append({"key":"rally:%s:%s:%d" % [id,window.owner,int(window.get("cast",0))],"kind":"rally","source":window.owner,"recipient":id,"ability":str(window.get("ability","")),"cast":int(window.get("cast",0)),"remaining":window.life,"value":float(window.get("attack_multiplier",0)),"position":b.position})
	for account in refunds:
		result.append({"key":"refund:%s:%s:%d" % [account.owner,account.payer,int(account.get("cast",0))],"kind":"refund","source":account.owner,"recipient":account.payer,"ability":str(account.get("ability","")),"remaining":account.life,"value":account.balance,"position":b.position})
	for field in fields:
		result.append(_field_fact(field))
	for enemy in b.enemies:
		if enemy.dead or not enemy.targetable: continue
		if enemy.hp_owner == null and enemy.max_poise > 0:
			result.append({"key":"poise:%d" % enemy.id, "kind":"poise", "target_id":enemy.id, "rank":enemy.rank,
				"position":enemy.position, "poise":enemy.poise, "max_poise":enemy.max_poise,
				"stagger_remaining":enemy.stagger_remaining, "immunity_remaining":enemy.poise_immunity_remaining})
		if enemy.slow_time > 0 and enemy.slow > 0:
			result.append({"key":"slow:%d" % enemy.id,"kind":"slow","source":"","target_id":enemy.id,"remaining":enemy.slow_time,"value":enemy.slow,"position":enemy.position})
		for layer in curses.get(enemy.id,[]):
			result.append({"key":"curse:%d:%s" % [enemy.id,layer.source],"kind":"curse","source":layer.source,"target_id":enemy.id,"remaining":layer.life,"value":layer.remaining,"position":enemy.position})
		if exposures.has(enemy.id):
			for exposure in exposures[enemy.id].instances:
				result.append({"key":"expose:%d:%s:%d" % [enemy.id,str(exposure.get("source","")),int(exposure.get("cast",0))],"kind":"expose","source":str(exposure.get("source","")),"target_id":enemy.id,"ability":str(exposure.get("ability","")),"remaining":exposure.life,"value":exposure.multiplier,"position":enemy.position})
	return result # Every record above is fresh and contains only primitive/Vector2 values.
