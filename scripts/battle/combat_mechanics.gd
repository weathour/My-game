extends RefCounted
## Orders launch, payment, hit and clock effects within one attempt. Only this owner retains a weak session reference.
const A := preload("res://scripts/content/ability_definition.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const RESOLVER := preload("res://scripts/battle/combat_resolver.gd")
const ABILITY := preload("res://scripts/battle/ability_system.gd")
const PARTY := preload("res://scripts/battle/mechanics/party_effects.gd")
const ENEMY_EFFECTS := preload("res://scripts/battle/mechanics/enemy_effects.gd")
const FIELDS := preload("res://scripts/battle/mechanics/ability_fields.gd")
const IMPACT := preload("res://scripts/battle/mechanics/impact_effects.gd")
const SUPPORT := preload("res://scripts/battle/mechanics/combat_support.gd")
const PERFECT_MP := 18.0
const PERFECT_REFUND := 1.5
const EMPOWERMENT_DURATION := 2.5

var _battle: WeakRef
var _party: PARTY
var _support: SUPPORT
var _enemies := ENEMY_EFFECTS.new()
var _fields := FIELDS.new()
var _impact := IMPACT.new()
var last_payer := ""

# Existing HUD and diagnostics inspect the live collections. Each collection
# is allocated, updated and cleared in place by its owning component.
var states: Dictionary:
	get: return _party.states
var refunds: Array:
	get: return _party.refunds
var fields: Array:
	get: return _fields.active
var curses: Dictionary:
	get: return _enemies.curses
var exposures: Dictionary:
	get: return _enemies.exposures
var spread_targets: Dictionary:
	get: return _enemies.spread_targets
var spark_casts: Dictionary:
	get: return _impact.spark_casts
var projectile_guardians: Array[String]:
	get: return _support.projectile_guardians

func _init(session: RefCounted) -> void:
	_battle = weakref(session)
	_party = PARTY.new(session.members)
	_support = SUPPORT.new(session.members)

func battle() -> RefCounted:
	return _battle.get_ref()

func tick(delta: float) -> void:
	# Buff expiry and refunds precede curse damage. Fields queue the last
	# deliveries of this phase, still before movement and switching.
	var b := battle()
	_party.tick(b, delta)
	_enemies.tick(b, delta)
	_fields.tick(b, _party, delta)

func clear() -> void:
	_party.clear()
	_enemies.clear()
	_fields.clear()
	_impact.clear()
	_support.clear()
	last_payer = ""

func receivers(source: RefCounted, scope: String) -> Array:
	return _party.receivers(battle(), source, scope)

func living_window(id: String, key: String) -> Dictionary:
	return _party.living_window(battle(), id, key)

func extend_windows(excluding: String, seconds: float, cap: float, allowed: Array) -> void:
	_party.extend_windows(battle(), excluding, seconds, cap, allowed)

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
	return id in _support.followers or ability.mechanic == "projectile_guard"

func perfect_dodge(actor: RefCounted) -> float:
	var before: float = actor.mp
	actor.mp = minf(actor.stats.mp, actor.mp + PERFECT_MP)
	for manual in C.definition(actor.id).manual:
		var key := str(manual.id)
		actor.cooldowns[key] = maxf(0, float(actor.cooldowns.get(key, 0)) - PERFECT_REFUND)
	actor.empowerment_remaining = EMPOWERMENT_DURATION
	return actor.mp - before

func query_reach(ability: Resource, source: RefCounted, direct: bool) -> float:
	var temper := living_window(source.id, "temper") if direct else {}
	return _reach(ability, source, direct, temper)

func _reach(ability: Resource, source: RefCounted, direct: bool, temper: Dictionary) -> float:
	var reach: float = ability.reach
	if ability.mechanic == "shield_strike":
		var cap := ABILITY.shield_spend_limit(ability)
		reach += float(ability.params.get("reach_bonus", 80)) * minf(source.shield, cap) / cap
	if direct:
		if not temper.is_empty() and ability.kind in ABILITY.ATTACK_KINDS:
			reach += float(temper.get("reach_bonus", 50))
		if str(ability.id).ends_with("_basic") and source.combo_step == 3:
			reach *= C.COMBO_FINISHER_REACH
		if ABILITY.empowers(ability, source): reach *= ABILITY.EMPOWERMENT_REACH
	return reach

func prepare(cast: Dictionary) -> Dictionary:
	# Called only after activation has paid and committed cooldowns.
	var b := battle()
	var ability: Resource = cast.ability
	var source: RefCounted = b.characters[cast.context.source]
	var context: Dictionary = cast.context.duplicate()
	var p: Dictionary = ability.params
	var direct := bool(context.direct)
	var temper := living_window(source.id, "temper") if direct else {}
	cast.reach = _reach(ability, source, direct, temper)
	context.combo_step = 0
	context.shielded = source.shield > 0
	context.empowered = direct and ABILITY.empowers(ability, source)
	context.manual_slot = C.definition(source.id).manual.find(ability) if context.manual else -1
	context.intro_kind = str(p.get("intro_kind", ""))
	var state: Dictionary = states[source.id]
	ABILITY.spend_resources(ability, source, state, context)
	if direct: ABILITY.apply_direct(cast, source, state.windows.get("rally", {}), temper, context)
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

func secondary(context: Dictionary) -> Dictionary:
	return ABILITY.secondary(context)

# True consumes the payload. A dash or a detonation without a field falls
# through to the regular strike with its possibly shortened reach.
func special(cast: Dictionary, targets: Array) -> bool:
	var b := battle()
	var ability: Resource = cast.ability
	var source: RefCounted = b.characters[cast.context.source]
	var p: Dictionary = ability.params
	if p.has("intro_kind"):
		if p.has("temper"): _party.grant_window(source, source, "temper", cast.context, p.temper)
		if p.has("clear_radius"):
			b.defenses.clear_in_path(b, cast.origin, cast.origin, float(p.clear_radius), cast.context)
		if p.has("pull_distance"):
			_fields.pull(b, {"position":cast.origin, "pull_speed":p.pull_distance, "radius":cast.reach,
				"key":"intro:%d" % cast.context.cast, "source":source.id, "context":cast.context,
				"requires_sight":p.intro_kind == "pull"}, 1.0)
	match ability.mechanic:
		"guard", "temper", "rally", "projectile_guard":
			for actor in targets:
				_party.grant_window(actor, source, ability.mechanic, cast.context, p)
			if p.has("clear_radius"):
				b.defenses.clear_in_path(b, cast.origin, cast.origin, float(p.clear_radius), cast.context)
			return true
		"barrier":
			b.defenses.deploy(b, cast)
			_grant_wards(ability, targets)
			return true
		"refund_settle":
			_party.settle(b, source.id)
			return true
		"extend":
			extend_windows(source.id, float(p.get("seconds", 2)), float(p.get("max_extension", 4)), p.get("allowed", ["echo", "temper"]))
			return true
		"field":
			_fields.place(b, cast)
			return true
		"vortex_detonate":
			return _fields.detonate(b, cast)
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
	last_payer = context.source
	_party.on_payment(battle(), cast)

func resolve_hit(enemy: RefCounted, original: Dictionary) -> void:
	if enemy.dead or not enemy.targetable: return
	enemy = enemy.damage_owner()
	if enemy.dead: return
	var context: Dictionary = original.duplicate()
	var b := battle()
	var params: Dictionary = context.get("params", {})
	var extra_poise := _enemies.setup_poise(enemy, context, params)
	var previous := _enemies.before_hit(enemy.id, context, params)
	var form: int = enemy.form_index
	RESOLVER.hit_enemy(enemy, context)
	if not enemy.dead and enemy.form_index == form and not enemy.phase_protected():
		_impact.apply(b, enemy, context, extra_poise)
		var mark: Dictionary = context.get("exposure", {})
		if not mark.is_empty(): _apply_exposure(enemy.id, context, float(mark.multiplier), float(mark.duration))
	if bool(context.get("secondary", false)): return
	_enemies.after_hit(b, enemy, context, params, previous)
	if not bool(context.direct): return
	var source: String = context.source
	var can_curse: bool = states[source].trait == "curse" and not context.get("manual", false) and context.get("mechanic", "") != "curse"
	if can_curse and not enemy.dead and b.characters[source].cooldowns.get("trait_curse", 0.0) <= 0:
		var p: Dictionary = states[source].params
		apply_curse(enemy.id, source, float(context.get("attack", context.damage)) * float(p.get("dot_scale", 0.3)), float(p.get("duration", 5)), 1)
		b.characters[source].cooldowns.trait_curse = float(p.get("interval", 2))
	_impact.spark_once(b, enemy, context)
	_support.on_direct_hit(b, states, context)

# The hit queue confirms each swing once, even if a projectile outlives a switch.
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
		if finish.has("heal"): _support.heal(recipient, float(finish.heal), {})
		if finish.has("mana"): recipient.mp = minf(recipient.stats.mp, mp + float(finish.mana))
		if finish.has("shield"): add_shield(recipient, float(finish.shield))
		if recipient.hp == hp and recipient.mp == mp and recipient.shield == shield: continue
		b.add_presentation_fact({"kind":"ability_effect", "source":id, "ability":context.ability,
			"cast":context.cast, "delivery":context.delivery, "recipient":recipient.id,
			"position":b.position, "hp_delta":recipient.hp - hp, "mp_delta":recipient.mp - mp,
			"shield_delta":recipient.shield - shield, "direct":false, "secondary":true, "combo_step":3})

func apply_curse(enemy_id: int, source: String, amount: float, duration: float, interval: float = 1.0) -> void:
	_enemies.apply_curse(enemy_id, source, amount, duration, interval)

func _apply_exposure(enemy_id: int, context: Dictionary, multiplier: float, duration: float) -> void:
	_enemies.apply_exposure(enemy_id, context, multiplier, duration)

func knockback(enemy: RefCounted, direction: Vector2, impulse: float, context: Dictionary) -> void:
	_impact.knockback(battle(), enemy, direction, impulse, context)

func step_displacement(delta: float) -> void:
	_impact.step_displacement(battle(), delta)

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
	if guarded:
		result.guard_source = str(window.owner)
		_support.guard_counter(b, window)
	return loss

func apply_recovery(cast: Dictionary, targets: Array) -> void:
	var ability: Resource = cast.ability
	match ability.kind:
		A.Kind.HEAL:
			var source: RefCounted = battle().characters[cast.context.source]
			for actor in targets: _support.heal(actor, A.heal_amount(ability.damage_scale, source.level), ability.params)
			if ability.params.get("cleanse", false) and not targets.is_empty():
				_support.cleanse(battle(), source, cast.context)
		A.Kind.MANA:
			for actor in targets: actor.mp = minf(actor.stats.mp, actor.mp + ability.damage_scale)
		A.Kind.WARD:
			_grant_wards(ability, targets)

func _grant_wards(ability: Resource, targets: Array) -> void:
	var cap := A.shield_limit(ability.params)
	for actor in targets: add_shield(actor, ability.damage_scale, cap)

func add_shield(actor: RefCounted, amount: float, cap_ratio: float = C.SHIELD_CAP) -> void:
	_support.add_shield(actor, amount, cap_ratio)

func try_emergency_rescue(actor: RefCounted) -> void:
	_support.try_emergency_rescue(battle(), states, actor)

func projectile_counter(actor: RefCounted, guard: Dictionary, point: Vector2, direction: Vector2) -> void:
	_support.projectile_counter(battle(), actor, guard, point, direction)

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
		"shield": result.label = "护盾"; result.value = actor.shield; result.max = actor.stats.hp * C.SHIELD_CAP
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

# Detached snapshots. Stable keys identify real state instances; renderer owns all aging/transition art.
func presentation_states() -> Array[Dictionary]:
	var b := battle()
	var result: Array[Dictionary] = []
	_party.append_states(result, b, last_payer)
	_fields.append_states(result)
	_enemies.append_states(result, b.enemies)
	return result
