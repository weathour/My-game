extends RefCounted
## Drain the live impact queue in delivery order. Only kill attribution survives across drains.
const A := preload("res://scripts/content/ability_definition.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")

var _last_damage_feedback: Dictionary = {}

func remember_lethal_source(enemy_id: int, feedback: Dictionary) -> void:
	_last_damage_feedback[enemy_id] = feedback

func outgoing(b: RefCounted) -> void:
	if b._hits.is_empty(): return
	var deliveries := {}
	var basic_returns := {}
	var index := 0
	while index < b._hits.size():
		var hit: Dictionary = b._hits[index]
		index += 1
		# Intro sparks and prop bursts inherit the same line of sight as the strike.
		if hit.context.has("intro_cover_origin") and not hit.context.has("wall_contact"):
			if not SPACE.obstacle_contact(hit.context.intro_cover_origin, hit.target.position, 0, b.solid_obstacles, true).is_empty():
				continue
		var receiver: RefCounted = hit.target.damage_owner()
		var group := str(hit.context.get("delivery", -index)) + ":" + str(receiver.id)
		if deliveries.has(group): continue
		deliveries[group] = true
		var previous_budget: float = receiver.remaining_health_budget()
		var previous_phase: int = receiver.form_index
		var feedback := _enemy_feedback(hit.target)
		b.mechanics.resolve_hit(hit.target, hit.context)
		var applied := maxf(0, previous_budget - receiver.remaining_health_budget())
		if hit.context.has("wall_contact"):
			var wall: Dictionary = hit.context.wall_contact.duplicate()
			wall.merge({"kind":"wall_slam", "enemy_id":receiver.id, "rank":receiver.rank, "definition_id":receiver.definition_id,
				"source":hit.context.source, "ability":hit.context.ability, "cast":hit.context.cast, "damage":applied,
				"stun_remaining":receiver.wall_stun_remaining, "time":b.director.elapsed}, true)
			b.add_presentation_fact(wall)
		if applied > 0:
			if bool(hit.context.get("basic", false)) and not basic_returns.has(hit.context.cast):
				basic_returns[hit.context.cast] = true
				b.mechanics.reward_basic_hit(hit.context.source, hit.context)
			var direction: Vector2 = hit.context.get("impact_direction", Vector2.ZERO)
			if hit.context.get("direct", false) and hit.context.get("ability_kind", -1) in [A.Kind.NOVA, A.Kind.SWEEP]:
				var radial := Vector2(hit.context.impact_origin).direction_to(feedback.position)
				if not radial.is_zero_approx(): direction = radial
			feedback.merge({"kind":"damage_dealt", "enemy_id":receiver.id, "definition_id":receiver.definition_id, "phase":previous_phase, "amount":applied,
				"source":str(hit.context.get("source", "")), "ability":str(hit.context.get("ability", "")), "mechanic":str(hit.context.get("mechanic", "")),
				"direct":bool(hit.context.get("direct", false)), "secondary":bool(hit.context.get("secondary", false)), "manual":bool(hit.context.get("manual",false)), "ability_kind":int(hit.context.get("ability_kind",-1)), "time":b.director.elapsed,
				"cast":int(hit.context.get("cast", 0)), "cast_id":int(hit.context.get("cast", 0)), "delivery":int(hit.context.get("delivery", 0)),
				"damage_type":int(hit.context.get("damage_type", 0)), "lethal":receiver.dead,
				"combo_step":int(hit.context.get("combo_step", 0)), "empowered":bool(hit.context.get("empowered", false)),
				"manual_slot":int(hit.context.get("manual_slot", -1)), "intro_kind":str(hit.context.get("intro_kind", "")),
				"direction":direction, "slow":float(hit.context.get("slow",0)), "duration":float(hit.context.get("duration",0))}, true)
			b.events.append(feedback)
			_last_damage_feedback[receiver.id] = feedback.duplicate()
	b._hits.clear()

func _enemy_feedback(enemy: RefCounted) -> Dictionary:
	return {"enemy_id":enemy.id, "target_id":enemy.id, "definition_id":enemy.definition_id, "position":enemy.position,
		"rank":enemy.rank, "enemy_kind":enemy.kind, "target_kind":enemy.kind, "visual_id":enemy.visual_id,
		"radius":enemy.radius, "body_height":enemy.body_height, "form_count":enemy.form_count, "form_name":enemy.form_name,
		"material":str(enemy.definition.get("material", enemy.params.get("material", ""))),
		"target_is_elite":enemy.rank == "field_elite" or enemy.kind in ["card_elite", "equipment_elite"],
		"target_is_boss":enemy.kind == "boss", "phase":enemy.form_index}

func incoming_damage(b: RefCounted, actor: RefCounted, incoming: Array, incoming_sources: Array, transition_safe: bool) -> void:
	var incoming_order := range(incoming.size())
	if incoming_order.size() > 1:
		incoming_order.sort_custom(func(a: int, b: int) -> bool:
			var first := float(incoming_sources[a].get("contact_fraction", 1.0))
			var second := float(incoming_sources[b].get("contact_fraction", 1.0))
			return a < b if first == second else first < second)
	for incoming_index in incoming_order:
		if transition_safe or b._has_safe_transition(): continue
		var threat: Dictionary = incoming_sources[incoming_index]
		if bool(threat.get("dash_pierce", true)) and b._dash_protects(float(threat.get("contact_fraction", 1))):
			b._trigger_perfect_dodge(actor, float(incoming[incoming_index]), threat)
			continue
		var hit_result := {}
		var loss: float = b.mechanics.receive_hit(actor, float(incoming[incoming_index]), b.equipment, hit_result)
		if bool(hit_result.get("processed", false)):
			var player_event := threat.duplicate()
			player_event.source_position = player_event.get("position", b.position)
			player_event.direction = (b.position - Vector2(player_event.source_position)).normalized()
			player_event.merge(hit_result, true)
			player_event.merge({"kind":"player_hit", "id":actor.id, "position":b.position, "time":b.director.elapsed}, true)
			b.events.append(player_event)
			b.mechanics.try_emergency_rescue(actor)
		if loss > 0:
			b.events.append({"kind":"hurt", "amount":loss, "id":actor.id})
			var damage_event := threat.duplicate()
			damage_event.merge({"kind":"damage_taken", "amount":loss, "id":actor.id, "time":b.director.elapsed}, true)
			b.events.append(damage_event)

func remove_defeated(b: RefCounted) -> bool:
	var boss_dead := false
	for i in range(b.enemies.size() - 1, -1, -1):
		var enemy: RefCounted = b.enemies[i]
		if not enemy.dead: continue
		var killed: bool = enemy.death_reason in ["", "killed"]
		if killed:
			var had_card_reward: bool = b.director.card_elite
			var had_equipment_reward: bool = b.director.equipment_elite
			b.director.defeated(enemy)
			var final_boss: bool = enemy.kind == "boss" and enemy.hp_owner == null
			boss_dead = boss_dead or final_boss
			if final_boss: b.events.append({"kind":"boss_defeated", "id":enemy.id, "enemy_id":enemy.id, "position":enemy.position, "phase":enemy.form_index, "form_index":enemy.form_index, "definition_id":enemy.definition_id, "form_count":enemy.form_count, "form_name":enemy.form_name})
			if enemy.xp > 0: b.gems.append({"position":enemy.position, "amount":enemy.xp})
			var kill_event := _enemy_feedback(enemy)
			kill_event.merge({"source":"", "ability":"", "mechanic":"", "cast":0, "cast_id":0, "delivery":0, "direct":false, "secondary":false, "direction":Vector2.ZERO}, true)
			kill_event.merge(_last_damage_feedback.get(enemy.id, {}), true)
			# A transformed/banked death retains its causal source but its b.current
			# corpse appearance and b.position, rather than a stale impact snapshot.
			kill_event.merge(_enemy_feedback(enemy), true)
			kill_event.merge({"kind":"kill", "id":enemy.id, "living":enemy.rank != "object", "lethal":true, "time":b.director.elapsed}, true)
			b.events.append(kill_event)
			var reward_kind := "card" if b.director.card_elite and not had_card_reward else "equipment" if b.director.equipment_elite and not had_equipment_reward else ""
			if not reward_kind.is_empty():
				var reward_event := kill_event.duplicate()
				reward_event.merge({"kind":"elite_defeated", "reward_kind":reward_kind, "provisional":true, "requires_victory":true}, true)
				b.events.append(reward_event)
		else: b.events.append({"kind":"enemy_remove", "id":enemy.id, "reason":enemy.death_reason})
		_last_damage_feedback.erase(enemy.id)
		b.enemies.remove_at(i)
	return boss_dead
