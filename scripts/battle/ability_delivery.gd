extends RefCounted
## Issue one cast, then deliver its payload. Echoes reuse the payload without paying again.
const A := preload("res://scripts/content/ability_definition.gd")
const ABILITIES := preload("res://scripts/battle/ability_system.gd")
const TARGETS := preload("res://scripts/battle/targeting.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")

static func cast_ability(b: RefCounted, ability: Resource, source: RefCounted, direct: bool, manual: bool) -> bool:
	if not manual and source.cooldowns.get(ability.id, 0.0) > 0: return false
	var target := pick_target(b, ability, source, direct)
	b.cast_serial += 1
	var cast := ABILITIES.activate(ability, source, b.position, target, b.facing, b.equipment, direct, b.cast_serial, b.mechanics.cost(ability, source, manual), manual)
	if cast.has("error"):
		if manual: b.events.append({"kind":"message", "text":cast.error})
		return false
	cast = b.mechanics.prepare(cast)
	b.events.append({"kind":"cast", "id":source.id, "ability":str(ability.id), "paid":float(cast.context.paid), "manual":manual, "direct":direct,
		"shield_spent":float(cast.context.get("shield_spent", 0)), "ammo_spent":int(cast.context.get("ammo_spent", 0)), "time":b.director.elapsed,
		"position":cast.origin, "origin":cast.origin, "direction":cast.direction, "cast":int(cast.context.cast), "cast_id":int(cast.context.cast),
		"damage_type":ability.damage_type, "ability_kind":ability.kind, "reach":cast.reach,
		"combo_step":cast.context.combo_step, "empowered":cast.context.empowered,
		"manual_slot":cast.context.manual_slot, "intro_kind":cast.context.intro_kind})
	if manual: b.events.append({"kind":"message", "text":ability.title})
	deliver(b, cast)
	b.mechanics.on_paid(cast)
	return true

static func pick_target(b: RefCounted, ability: Resource, source: RefCounted, direct: bool) -> RefCounted:
	if ability.params.has("intro_kind"): return null
	var query_reach: float = b.mechanics.query_reach(ability, source, direct)
	# Melee impacts already include each receiver's radius. Use that same
	# eligibility before aiming, without borrowing a larger neighbor's radius.
	var melee_shape: bool = ability.kind in [A.Kind.SWEEP, A.Kind.THRUST]
	var candidates: Array = TARGETS.in_shape(b.enemies, b.position, b.facing, query_reach, false, true) if melee_shape else b.enemies
	var target := TARGETS.nearest(candidates, b.position, INF if melee_shape else query_reach, b.target_id)
	if bool(ability.params.get("cluster", false)):
		target = TARGETS.cluster_anchor(b.enemies, b.position, query_reach, float(ability.params.radius))
	if not direct or not (melee_shape or ability.kind == A.Kind.PROJECTILE): return target
	return b.props.pick_target(target, b.position, query_reach, melee_shape)

static func deliver(b: RefCounted, cast: Dictionary) -> void:
	var prior_resources := {}
	for id in b.members:
		var actor: RefCounted = b.characters[id]
		prior_resources[id] = {"hp":actor.hp,"mp":actor.mp,"shield":actor.shield}
	var ability: Resource = cast.ability
	var context: Dictionary = b.delivery_context(cast.context)
	context.impact_origin = cast.origin
	context.impact_direction = cast.direction
	cast = cast.duplicate()
	cast.context = context
	var source: RefCounted = b.characters[context.source]
	var targets: Array = b.mechanics.receivers(source, ability.target_scope)
	if not b.mechanics.special(cast, targets):
		match ability.kind:
			A.Kind.HEAL, A.Kind.MANA, A.Kind.WARD:
				b.mechanics.apply_recovery(cast, targets)
			A.Kind.PROJECTILE:
				b.projectiles.append({"position":cast.origin, "velocity":cast.direction * 420, "life":cast.reach / 420 + 0.2, "hostile":false, "context":context})
			_:
				_strike(b, cast)
	_record_release(b, cast, prior_resources, targets)

static func _strike(b: RefCounted, cast: Dictionary) -> void:
	var ability: Resource = cast.ability
	var context: Dictionary = cast.context
	var intro_kind := str(context.get("intro_kind", ""))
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
	if melee_intro and not b.solid_obstacles.is_empty(): context.intro_cover_origin = origin
	var cover: Dictionary = b.solid_obstacles if dash_strike or melee_intro else {}
	if dash_strike and not cover.is_empty():
		var end: Vector2 = cast.origin + cast.direction * cast.reach
		var contact := SPACE.obstacle_contact(cast.origin, end, 0, cover, true)
		if not contact.is_empty(): cast.reach *= float(contact.fraction)
	for enemy in TARGETS.in_shape(b.enemies, origin, cast.direction, cast.reach, narrow, circle, cleave):
		if not dash_strike or SPACE.obstacle_contact(origin, enemy.position, 0, cover, true).is_empty():
			b._hits.append({"target":enemy, "context":context})
	b.props.hit_shape(b, origin, cast.direction, cast.reach, narrow, circle, context, cover)

static func _record_release(b: RefCounted, cast: Dictionary, prior_resources: Dictionary, targets: Array) -> void:
	var ability: Resource = cast.ability
	var context: Dictionary = cast.context
	var source: RefCounted = b.characters[context.source]
	var intro_kind := str(context.get("intro_kind", ""))
	for id in prior_resources:
		var actor: RefCounted = b.characters[id]
		var hp_delta: float = actor.hp-float(prior_resources[id].hp)
		var mp_delta: float = actor.mp-float(prior_resources[id].mp)
		var shield_delta: float = actor.shield-float(prior_resources[id].shield)
		if hp_delta>0 or mp_delta>0 or shield_delta>0:
			b.add_presentation_fact({"kind":"ability_effect","source":source.id,"ability":str(ability.id),"cast":context.cast,"cast_id":context.cast,"delivery":int(context.get("delivery",0)),"secondary":bool(context.get("secondary",false)),"recipient":id,"position":cast.origin,"hp_delta":maxf(0,hp_delta),"mp_delta":maxf(0,mp_delta),"shield_delta":maxf(0,shield_delta),"direct":bool(context.direct),"intro_kind":str(context.get("intro_kind",""))})
	if not intro_kind.is_empty():
		b.add_presentation_fact({"kind":"intro_strike", "id":source.id, "source":source.id, "ability":context.ability,
			"cast":context.cast, "intro_kind":intro_kind, "origin":cast.origin, "position":cast.get("effect_origin", cast.origin),
			"direction":cast.direction, "radius":cast.reach, "time":b.director.elapsed, "direct":true, "ability_kind":ability.kind})
		return
	var direct: bool = context.direct
	var manual: bool = bool(context.get("manual", false))
	var color := "support" if not direct else "manual" if manual else "basic"
	var support_kind := str(ability.params.get("support_kind", ""))
	if not direct and not bool(context.get("secondary", false)) and not support_kind.is_empty():
		b.companion_support(context, support_kind, cast.origin, cast.get("effect_origin", cast.origin), cast.direction,
			float(cast.get("effect_radius", cast.reach)), b.current().id, int(cast.target_id) if ability.params.get("cluster", false) else -1)
	var beneficiary := ""
	var beneficiaries: Array = []
	if ability.kind in [A.Kind.HEAL, A.Kind.MANA, A.Kind.WARD]:
		for receiver in targets: beneficiaries.append(receiver.id)
		if not targets.is_empty(): beneficiary = targets[0].id
	b.add_presentation_effect({"kind":"ring" if ability.kind == A.Kind.NOVA else "slash" if ability.kind in [A.Kind.SWEEP, A.Kind.THRUST] else "cast", "origin":cast.get("effect_origin", cast.origin),
		"direction":cast.direction, "radius":cast.get("effect_radius", cast.reach if ability.kind in [A.Kind.NOVA, A.Kind.SWEEP, A.Kind.THRUST] else 25), "life":0.22, "color":color, "narrow":ability.kind == A.Kind.THRUST and cast.get("shape", "") != "sweep",
		"source":source.id, "ability":str(ability.id), "cast":context.cast, "direct":direct,
		"visual_time":b.director.elapsed, "beneficiary":beneficiary, "beneficiaries":beneficiaries, "delivery":int(context.get("delivery",0)),
		"ability_kind":ability.kind, "mechanic":ability.mechanic, "manual":manual, "secondary":bool(context.get("secondary",false)),
		"combo_step":int(context.get("combo_step",0)), "empowered":bool(context.get("empowered",false)), "manual_slot":int(context.get("manual_slot",-1)), "reach":cast.reach,
		"shield_spent":float(context.get("shield_spent",0)), "ammo_spent":int(context.get("ammo_spent",0)), "position_after":b.position,
		"footprint_radius":float(cast.get("effect_radius", ability.params.get("radius", cast.reach)))})
