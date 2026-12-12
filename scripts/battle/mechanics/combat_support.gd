extends RefCounted
## Reactive support triggers retain party order. Eligibility and cooldowns are checked at the time of the hit.
const C := preload("res://scripts/content/combat_catalog.gd")
const A := preload("res://scripts/content/ability_definition.gd")
const TARGETS := preload("res://scripts/battle/targeting.gd")

var projectile_guardians: Array[String] = []
var rescuers: Array[String] = []
var followers: Array[String] = []

func _init(members: Array) -> void:
	for id in members:
		var definition: Dictionary = C.definition(id)
		var support: Resource = definition.support
		if definition.trait == "rescue": rescuers.append(id)
		if support == null: continue
		if support.mechanic == "projectile_guard": projectile_guardians.append(id)
		if definition.trait in ["ammo", "mark"] or support.mechanic == "ammo_followup":
			followers.append(id)

func clear() -> void:
	projectile_guardians.clear()
	rescuers.clear()
	followers.clear()

func on_direct_hit(b: RefCounted, states: Dictionary, context: Dictionary) -> void:
	# Each direct cast counts once, even when its shape hits many enemies.
	for id in followers:
		if id == b.current().id or b.characters[id].dead: continue
		var state: Dictionary = states[id]
		if state.last_hit_cast == int(context.cast): continue
		var support: Resource = C.definition(id).support
		if state.trait == "ammo" or support.mechanic == "ammo_followup":
			state.last_hit_cast = int(context.cast)
			b._cast(support, b.characters[id], false)
		elif state.trait == "mark" and bool(context.get("basic", false)):
			state.last_hit_cast = int(context.cast)
			var required := int(state.params.get("hits", 3))
			state.mark = mini(required, int(state.mark) + 1)
			if state.mark >= required and b._cast(support, b.characters[id], false): state.mark = 0

# Guard retaliates in a circle at the current serial. Interception retains
# the guardian's launch serial and swings toward the projectile.
func _queue_counter(b: RefCounted, guard: Dictionary, radius: float, direction: Vector2, circle: bool) -> Dictionary:
	var attack := float(guard.attack)
	var context := {"source":str(guard.owner), "ability":"guard_counter", "cast":b.cast_serial if circle else guard.cast,
		"damage":attack * float(guard.get("counter_scale", 1.5)), "attack":attack, "enchant":"", "direct":false,
		"secondary":true, "damage_type":A.DamageType.PHYSICAL, "slow":0.0, "duration":0.0}
	if not circle:
		context.impact_origin = b.position
		context.impact_direction = direction
	var delivery: Dictionary = b.delivery_context(context)
	for enemy in TARGETS.in_shape(b.enemies, b.position, direction, radius, false, circle):
		b._hits.append({"target":enemy, "context":delivery})
	return delivery

func guard_counter(b: RefCounted, window: Dictionary) -> void:
	var radius := float(window.get("radius", 150))
	var context := _queue_counter(b, window, radius, b.facing, true)
	b.add_presentation_effect({"kind":"ring", "origin":b.position, "direction":b.facing, "radius":radius, "life":0.25,
		"color":"support", "source":context.source, "ability":context.ability, "cast":context.cast,
		"direct":false, "visual_time":b.director.elapsed, "secondary":true, "delivery":context.delivery})

func add_shield(actor: RefCounted, amount: float, cap_ratio: float = C.SHIELD_CAP) -> void:
	if actor.dead: return
	var room := maxf(0, actor.stats.hp * clampf(cap_ratio, 0, 1) - actor.shield)
	actor.shield += clampf(amount, 0, room)

func heal(actor: RefCounted, amount: float, params: Dictionary) -> void:
	if actor.dead: return
	var restored := clampf(amount, 0, maxf(0, actor.stats.hp - actor.hp))
	actor.hp += restored
	add_shield(actor, (amount - restored) * float(params.get("overheal_ratio", 0)), A.shield_limit(params))

func cleanse(b: RefCounted, source: RefCounted, context: Dictionary) -> void:
	if b.enemy_slow_remaining <= 0 or b.enemy_slow <= 0: return
	b.enemy_slow = 0.0
	b.enemy_slow_remaining = 0.0
	b.add_presentation_fact({"kind":"cleanse", "debuff":"slow", "source":source.id, "recipient":b.current().id,
		"ability":context.ability, "cast":context.cast, "position":b.position, "time":b.director.elapsed})

func try_emergency_rescue(b: RefCounted, states: Dictionary, actor: RefCounted) -> void:
	if actor.dead: return
	for id in rescuers:
		var helper: RefCounted = b.characters[id]
		if helper == actor or helper.dead: continue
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

func projectile_counter(b: RefCounted, actor: RefCounted, guard: Dictionary, point: Vector2, direction: Vector2) -> void:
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
	var context := _queue_counter(b, guard, radius, direction, false)
	b.companion_support(context, "projectile_counter", b.position, point, direction, radius, actor.id)
	b.add_presentation_effect({"kind":"slash", "origin":b.position, "direction":direction, "radius":radius, "life":0.25,
		"color":"support", "source":guard.owner, "ability":context.ability, "cast":guard.cast,
		"direct":false, "visual_time":b.director.elapsed, "secondary":true, "delivery":context.delivery})
