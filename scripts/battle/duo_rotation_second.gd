extends "res://scripts/battle/duo_recipe.gd"
## Rotation links between an actual cast, the targets it reached and its next use.

var curse_targets: Dictionary = {}
var arrow_marks: Dictionary = {}
var next_arrow_marks: Dictionary = {}
var shield_credit := 0.0
var shield_cast := -1
var shield_hits := 0
var echo_record := -1
var echo_rewarded := -1
var medicine_refund_cast := -1
var medicine_mana := false
var medicine_charge := 0.0

func configure() -> void:
	match pair_key:
		"F05+N15": kind = "curse_chain"
		"F03+F07": kind = "shield_lance"
		"F09+F11": kind = "echo_song"
		"F06+N07": kind = "arrow_chain"
		"F03+N13": kind = "medicine_wave"

func query_reach(ability: Resource, source: RefCounted, direct: bool, reach: float) -> float:
	if kind == "shield_lance" and direct and source.id == "F07" and ability.id == "bandit_thrust" and life > 0:
		return reach + minf(maxf(0, source.shield - 30.0), stacks * 8.0) * 3.0
	return reach

func prepare(cast: Dictionary) -> void:
	if kind != "shield_lance" or cast.context.ability != "bandit_thrust" or not cast.context.manual:
		return
	if shield_credit <= 0:
		return
	var actor: RefCounted = b().characters.F07
	var context: Dictionary = cast.context.duplicate()
	var original: float = float(context.get("shield_spent", 0.0))
	var extra := minf(actor.shield, stacks * 8.0) if life > 0 else 0.0
	actor.shield -= extra
	cast.reach += extra * 3.0
	var ratio := float(cast.ability.params.get("shield_ratio", 0.025))
	context.damage *= (1.0 + (original + extra) * ratio) / (1.0 + original * ratio)
	context.duo_shield_spent = minf(shield_credit, original + extra)
	shield_credit = maxf(0.0, shield_credit - original - extra)
	context.shield_spent = original + extra
	cast.context = context
	stacks = 0

func on_cast(cast: Dictionary, changes: Dictionary) -> void:
	var context: Dictionary = cast.context
	var ability: String = str(context.ability)
	match kind:
		"shield_lance":
			if ability in ["physician_heal", "physician_ward"]:
				var added := float(changes.get("F07", {}).get("shield", 0.0))
				shield_credit += maxf(0.0, added)
				if added > 0:
					status("护盾可换枪", 0.0, roundi(shield_credit))
		"echo_song":
			if context.source == "F11" and context.manual and cast.ability.mechanic == "echo_record":
				echo_record = int(context.cast)
				var record: Dictionary = m().states.F11.echo
				if stacks > 0 and life > 0 and not record.is_empty():
					record.remaining += stacks
					record.capacity += stacks
					record.duo_chorus = stacks
					status("回响复唱", float(record.life), int(record.remaining))
					stacks = 0
			elif context.manual and context.source != "F11" and float(context.paid) > 0:
				var record: Dictionary = m().states.F11.echo
				if not record.is_empty() and record.life > 0 and record.get("duo_chorus", 0) > 0 and record.remaining > 0:
					record.remaining -= 1
					record.duo_chorus -= 1
					m()._emit_echo(record)
					notify_action(cast.origin, minf(float(record.reach), 200.0))
		"arrow_chain":
			if ability == "F06_volley" and context.manual:
				if next_arrow_marks.is_empty():
					return
				for id in next_arrow_marks:
					if next_arrow_marks[id].cast != int(context.cast):
						arrow_marks[id] = float(next_arrow_marks[id].until)
				next_arrow_marks.clear()
		"medicine_wave":
			_medicine_cast(cast, changes)

func on_hit(enemy: RefCounted, context: Dictionary, applied: float, before: Dictionary) -> void:
	if applied <= 0.0:
		return
	match kind:
		"curse_chain":
			_curse_hit(enemy, context, before)
		"shield_lance":
			_shield_hit(enemy, context)
		"echo_song":
			var record: Dictionary = m().states.F11.echo
			if bool(context.get("echo", false)) and not record.is_empty() and float(record.extended) > 0.0 and int(context.cast) == echo_record and echo_rewarded != echo_record:
				echo_rewarded = echo_record
				stacks = mini(2, stacks + 1)
				life = 12.0
				status("下一次记录可复唱", life, stacks)
		"arrow_chain":
			_arrow_hit(enemy, context)
		"medicine_wave":
			if context.has("duo_medicine") and int(context.cast) != medicine_refund_cast:
				medicine_refund_cast = int(context.cast)
				var physician: RefCounted = b().characters.F03
				var previous_mp: float = physician.mp
				physician.mp = minf(physician.stats.mp, physician.mp + float(context.get("duo_medicine", 0.0)))
				if physician.mp > previous_mp:
					medicine_mana = true
					status("药浪回元", 8.0, roundi(physician.mp - previous_mp))

func on_player_hit(actor: RefCounted, result: Dictionary) -> void:
	if kind == "shield_lance" and actor.id == "F07":
		shield_credit = maxf(0.0, shield_credit - float(result.get("shield_absorbed", 0.0)))

func _curse_hit(enemy: RefCounted, context: Dictionary, before: Dictionary) -> void:
	if context.has("duo_seed"):
		if not enemy.dead and bool(context.get("duo_seed", false)):
			m().apply_curse(enemy.id, "F05", float(context.damage) * 0.64, 15.0, 1.0)
		return
	if context.ability != "N15_cashout" or not context.manual:
		return
	var budget := 0.0
	for layer in before.get("curses", []):
		if layer.source == "F05": budget += float(layer.remaining)
	if budget <= 0.0:
		return
	curse_targets[enemy.id] = true
	var count := 0
	var burst := context.duplicate()
	for nearby in TARGETS.in_shape(b().enemies, enemy.position, Vector2.RIGHT, 175.0, false, true):
		if count >= 6: break
		if nearby.damage_owner() == enemy or nearby.hp_owner != null: continue
		var new_target: bool = not curse_targets.has(nearby.id)
		var settled := 0.0
		for layer in m().curses.get(nearby.id, []):
			if layer.source == "F05":
				settled = float(layer.remaining)
				layer.remaining = 0.0
				layer.rate = 0.0
				layer.accrued = 0.0
		if not new_target and settled <= 0.0: continue
		burst.duo_seed = new_target
		curse_targets[nearby.id] = true
		bonus_hit(nearby, burst, budget * 0.64 + settled, true)
		count += 1
	if count > 0:
		notify_action(enemy.position, 175.0)
		life = 15.0
		status("咒火扩散", life, count)

func _shield_hit(enemy: RefCounted, context: Dictionary) -> void:
	var spent := float(context.get("duo_shield_spent", 0.0))
	if spent <= 0.0:
		return
	if shield_cast != int(context.cast):
		shield_cast = int(context.cast)
		shield_hits = 0
	shield_hits += 1
	if shield_hits > 4:
		return
	var amount := spent * (0.57 if shield_hits == 1 else 0.21)
	var actor: RefCounted = b().characters.F07
	var healed := minf(amount, float(actor.stats.hp) - actor.hp)
	actor.hp += healed
	var shield_before: float = actor.shield
	m().add_shield(actor, amount - healed)
	shield_credit += maxf(0.0, actor.shield - shield_before)
	stacks = mini(3, shield_hits - 1)
	life = 14.0
	status("断阵刺回盾", life, roundi(shield_credit))
	if shield_hits == 2:
		notify_action(enemy.position, 84.0)

func _arrow_hit(enemy: RefCounted, context: Dictionary) -> void:
	if context.ability == "bow_support" and context.source == "N07" and not enemy.dead:
		arrow_marks[enemy.id] = float(b().director.elapsed) + 11.0
		status("齐射箭靶", 11.0, arrow_marks.size())
		notify_action(enemy.position, 35.0)
		return
	if context.get("duo_split_arrow", false):
		if not enemy.dead:
			next_arrow_marks[enemy.id] = {"until":float(b().director.elapsed) + 13.0, "cast":int(context.cast)}
		return
	if context.ability != "F06_volley" or not context.manual or float(context.get("ammo_spent", 0.0)) <= 0.0:
		return
	if float(arrow_marks.get(enemy.id, 0.0)) <= float(b().director.elapsed):
		return
	arrow_marks.erase(enemy.id)
	var ammo: Dictionary = m().states.F06
	ammo.ammo = mini(int(ammo.params.get("capacity", 6)), int(ammo.ammo) + 1)
	var arrow := context.duplicate()
	arrow.duo_split_arrow = true
	var best: RefCounted
	var best_distance := INF
	for neighbor in TARGETS.in_shape(b().enemies, enemy.position, Vector2.RIGHT, 165.0, false, true):
		if neighbor.damage_owner() == enemy or neighbor.hp_owner != null: continue
		if arrow_marks.has(neighbor.id) or next_arrow_marks.has(neighbor.id): continue
		var distance: float = neighbor.position.distance_squared_to(enemy.position)
		if distance >= best_distance: continue
		best = neighbor
		best_distance = distance
	if best != null:
		bonus_hit(best, arrow, float(context.damage) * 0.64, true)
		notify_action(enemy.position, minf(sqrt(best_distance), 165.0), enemy.position.direction_to(best.position), "line")
	status("穿靶返箭", 8.0, int(ammo.ammo))

func _medicine_cast(cast: Dictionary, changes: Dictionary) -> void:
	var context: Dictionary = cast.context
	if context.ability == "talisman_support":
		for change in changes.values():
			if float(change.get("mp", 0.0)) > 0.0:
				medicine_mana = true
				break
	if not context.manual or float(context.paid) <= 0.0:
		return
	if context.ability == "physician_heal" and medicine_mana:
		var total := 0.0
		for change in changes.values():
			total += maxf(0.0, float(change.get("hp", 0.0)))
		if total > 0.0:
			medicine_charge = minf(160.0, medicine_charge + total)
			medicine_mana = false
			life = 18.0
			status("护命可放药浪", life, roundi(medicine_charge))
	elif context.ability == "physician_ward" and medicine_charge > 0.0 and life > 0.0:
		var wave := context.duplicate()
		wave.duo_medicine = minf(30.0, medicine_charge * 0.25)
		var radius := 170.0 + medicine_charge * 0.75
		pulse(wave, cast.origin, cast.direction, radius, float(context.attack) * 1.4 + medicine_charge * 0.9, "ring", true)
		medicine_charge = 0.0
		life = 0.0

func update(_delta: float) -> void:
	if kind == "curse_chain" and life <= 0.0:
		curse_targets.clear()
	if kind == "shield_lance":
		shield_credit = minf(shield_credit, float(b().characters.F07.shield))
	if kind == "medicine_wave" and life <= 0.0:
		medicine_charge = 0.0
	if kind == "arrow_chain":
		var now := float(b().director.elapsed)
		for id in arrow_marks.keys():
			if float(arrow_marks[id]) <= now: arrow_marks.erase(id)
		for id in next_arrow_marks.keys():
			if float(next_arrow_marks[id].until) <= now: next_arrow_marks.erase(id)
