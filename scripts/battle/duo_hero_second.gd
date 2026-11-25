extends "res://scripts/battle/duo_recipe.gd"

const CURSE_SOURCES := ["F05", "N14"]
const SWEEP := "jia_sweep"
const BREAK := "jia_break"

var ready_until := 0.0
var target_marks: Dictionary = {}
var resolved_casts: Dictionary = {}
var anchor: Dictionary = {}
var next_anchor: Dictionary = {}
var formation_origin := Vector2.ZERO
var formation_strength := 0.0
var formation_shield := 0.0
var refund_cast := -1
var refund_skill := ""
var cast_advanced := -1
var refund_until := 0.0
var talisman_until := 0.0
var payment_cast := -1
var advanced_skill := ""
var advance_gate_until := 0.0
var original_ready_at := 0.0
var pincer_signal_until := 0.0
var pincer_side := 1.0

func configure() -> void:
	match pair_key:
		"F05+N14": kind = "hero_curse"
		"F10+F11": kind = "hero_echo"
		"M03+M04": kind = "hero_field"
		"F04+N13": kind = "hero_mana"
		"F01+M01": kind = "hero_gate"


func query_reach(ability: Resource, source: RefCounted, direct: bool, reach: float) -> float:
	if not hero() or not direct or source.id != "JIA" or ability.id != BREAK:
		return reach
	if kind == "hero_field" and _on_formation():
		return reach + 145.0
	if kind == "hero_gate" and b().director.elapsed <= ready_until and not target_marks.is_empty():
		return reach + 95.0
	return reach


func prepare(cast: Dictionary) -> void:
	if not hero() or cast.context.source != "JIA" or not cast.context.manual:
		return
	match kind:
		"hero_field":
			if not _on_formation():
				return
			var context: Dictionary = cast.context.duplicate()
			context.duo_formed = true
			if context.ability == BREAK:
				cast.reach += 145.0
				context.damage *= 1.45
			cast.context = context
		"hero_mana":
			if cast.context.ability == advanced_skill and b().director.elapsed <= advance_gate_until:
				var context: Dictionary = cast.context.duplicate()
				context.damage *= 1.5
				cast.context = context
				advanced_skill = ""
		"hero_gate":
			if cast.context.ability == BREAK and query_reach(cast.ability, b().current(), true, 0.0) > 0:
				cast.reach += 95.0


func on_cast(cast: Dictionary, changes: Dictionary) -> void:
	if not hero():
		return
	var context: Dictionary = cast.context
	var elapsed: float = b().director.elapsed
	var jia_delta: Dictionary = changes.get("JIA", {})
	match kind:
		"hero_echo":
			if context.ability == "F10_support" and not next_anchor.is_empty() and elapsed <= float(next_anchor.until):
				anchor = next_anchor
				next_anchor = {}
				set_indicator(anchor.origin, 40.0, float(anchor.until) - elapsed)
				notify_action(anchor.origin, 59.0)
			elif context.source == "JIA" and context.paid > 0 and not anchor.is_empty() and elapsed <= float(anchor.until) and cast.origin.distance_to(anchor.origin) >= 80.0:
				var saved_context: Dictionary = anchor.context.duplicate()
				saved_context.cast = context.cast
				pulse(saved_context, anchor.origin, anchor.direction, anchor.reach, float(saved_context.damage) * 0.85, anchor.shape)
				anchor = {}
				indicator.clear()
		"hero_field":
			if context.ability == "M03_support" and jia_delta.get("shield", 0.0) > 0.0:
				formation_shield = float(jia_delta.shield)
				if formation_strength > 0.0:
					m().add_shield(b().current(), formation_strength)
					formation_strength = 0.0
				ready_until = elapsed + 8.0
		"hero_mana":
			if context.source == "JIA" and context.paid > 0:
				payment_cast = context.cast
			elif context.source == "N13" and jia_delta.get("mp", 0.0) > 0.0:
				talisman_until = elapsed + 4.0
		"hero_gate":
			if context.source == "JIA" and context.ability == SWEEP and context.paid > 0:
				pincer_signal_until = elapsed + 6.0


func on_hit(enemy: RefCounted, context: Dictionary, applied: float, before: Dictionary) -> void:
	if not hero() or applied <= 0.0 or context.secondary:
		return
	enemy = enemy.damage_owner()
	match kind:
		"hero_curse": _weave(enemy, context)
		"hero_echo": _record(context)
		"hero_field": _formation_hit(enemy, context)
		"hero_mana": _advance_hit(context)
		"hero_gate": _pincer_hit(enemy, context, before)


func on_refund(account: Dictionary, added: float) -> void:
	if kind != "hero_mana" or not hero() or added <= 0.0 or account.owner != "F04" or account.payer != "JIA":
		return
	if int(account.cast) == cast_advanced or int(account.cast) != payment_cast or str(account.ability) not in [SWEEP, BREAK]:
		return
	refund_cast = int(account.cast)
	refund_until = b().director.elapsed + 4.0
	refund_skill = account.ability


func update(_delta: float) -> void:
	if not hero():
		_restore_advance(b().director.elapsed)
		_status.clear()
		ready_until = 0.0
		target_marks.clear()
		resolved_casts.clear()
		anchor.clear()
		next_anchor.clear()
		formation_shield = 0.0
		formation_strength = 0.0
		refund_until = 0.0
		talisman_until = 0.0
		advance_gate_until = 0.0
		advanced_skill = ""
		pincer_signal_until = 0.0
		indicator.clear()
		return
	var elapsed: float = b().director.elapsed
	for id in target_marks.keys():
		if elapsed > float(target_marks[id].until):
			target_marks.erase(id)
	if resolved_casts.size() > 128:
		resolved_casts.erase(resolved_casts.keys()[0])
	match kind:
		"hero_curse":
			if not target_marks.is_empty():
				var next_expiry := INF
				for mark in target_marks.values():
					next_expiry = minf(next_expiry, float(mark.until))
				status("织咒 · 横扫散咒／破阵收咒", next_expiry - elapsed, target_marks.size())
		"hero_echo":
			if not anchor.is_empty() and elapsed <= float(anchor.until):
				status("移位夹击 · 离开刀影再出招", float(anchor.until) - elapsed)
			elif not next_anchor.is_empty() and elapsed <= float(next_anchor.until):
				status("移位夹击 · 等候护行符", float(next_anchor.until) - elapsed)
		"hero_field":
			if _on_formation():
				status("推阵守脚 · 破阵推进／横扫收阵", ready_until - elapsed)
				set_indicator(formation_origin, 230.0, ready_until - elapsed)
			elif formation_shield > 0.0 and elapsed < ready_until:
				status("推阵守脚 · 等候阵中令", ready_until - elapsed)
			else:
				indicator.clear()
		"hero_mana": _advance_payment(elapsed)
		"hero_gate":
			if not target_marks.is_empty():
				status("两戟开门 · 破阵贯穿", maxf(0.0, ready_until - elapsed), target_marks.size())
			elif pincer_signal_until > elapsed:
				status("两戟开门 · 两翼待合", pincer_signal_until - elapsed)


func _weave(enemy: RefCounted, context: Dictionary) -> void:
	var elapsed: float = b().director.elapsed
	var layers: Array = m().curses.get(enemy.id, [])
	if context.source in CURSE_SOURCES and not enemy.dead:
		var sources: Array = []
		for layer in layers:
			if layer.source in CURSE_SOURCES and layer.remaining > 0.0:
				sources.append(layer.source)
		if sources.size() >= 2 and (target_marks.has(enemy.id) or target_marks.size() < 12):
			target_marks[enemy.id] = {"until": elapsed + 5.0, "born_cast": -1}
			notify_action(enemy.position, 37.0)
		return
	if context.source != "JIA" or context.ability not in [SWEEP, BREAK] or not target_marks.has(enemy.id):
		return
	if int(target_marks[enemy.id].born_cast) == int(context.cast):
		return
	target_marks.erase(enemy.id)
	var payout := 0.0
	var owned_layers: Array = []
	for layer in layers.duplicate():
		if layer.source in CURSE_SOURCES:
			payout += float(layer.remaining)
			owned_layers.append(layer.duplicate(true))
			layers.erase(layer)
	if payout <= 0.0:
		return
	if context.ability == BREAK and not enemy.dead:
		bonus_hit(enemy, context, payout * 1.5)
	if context.ability == SWEEP:
		var spread := 0
		for other in TARGETS.in_shape(b().enemies, enemy.position, Vector2.RIGHT, 170.0, false, true):
			if other.damage_owner() != other or other == enemy or target_marks.has(other.id):
				continue
			for layer in owned_layers:
				m().apply_curse(other.id, layer.source, maxf(float(layer.remaining) * 0.65, 10.0), 5.0)
			if target_marks.size() < 12:
				target_marks[other.id] = {"until": elapsed + 4.0, "born_cast": context.cast}
			spread += 1
			if spread >= 3:
				break
	if not enemy.dead:
		m().apply_curse(enemy.id, "F05", payout * 0.30, 4.0)
		shorten("N14", "curse_support", 1.75)
	notify_action(enemy.position, 170.0 if context.ability == SWEEP else 55.0)


func _record(context: Dictionary) -> void:
	if context.source != "JIA" or context.ability not in [SWEEP, BREAK] or context.paid <= 0 or resolved_casts.has(context.cast):
		return
	resolved_casts[context.cast] = true
	var source_ability: Resource = C.definition("JIA").manual[0 if context.ability == SWEEP else 1]
	next_anchor = {
		"origin": context.impact_origin,
		"direction": context.impact_direction,
		"shape": "ring" if context.ability == SWEEP else "thrust",
		"reach": float(source_ability.reach),
		"context": context.duplicate(),
		"until": b().director.elapsed + 8.0,
	}
	shorten("F10", "F10_support", 2.0)


func _on_formation() -> bool:
	return ready_until > b().director.elapsed and formation_shield < 0.0 and b().current().shield > 0.0 and b().position.distance_to(formation_origin) <= 230.0


func _formation_hit(enemy: RefCounted, context: Dictionary) -> void:
	if context.ability == "M04_support" and formation_shield > 0.0 and ready_until > b().director.elapsed and b().current().shield > 0.0:
		formation_shield = -1.0
		formation_origin = b().position
		ready_until = b().director.elapsed + 7.0
		notify_action(formation_origin, 180.0)
		return
	if context.source != "JIA" or not context.get("duo_formed", false) or resolved_casts.has(context.cast):
		return
	resolved_casts[context.cast] = true
	formation_strength = minf(30.0, formation_strength + 16.0)
	shorten("M03", "M03_support", 3.0)
	if context.ability == SWEEP:
		m().add_shield(b().current(), 20.0)
		formation_origin = b().position
		notify_action(formation_origin, 170.0)
	elif context.ability == BREAK:
		formation_origin = context.impact_origin + Vector2(context.impact_direction) * 140.0
		notify_action(context.impact_origin, 390.0, context.impact_direction, "thrust")


func _advance_hit(context: Dictionary) -> void:
	if context.source == "JIA" and context.manual and context.paid > 0.0 and context.ability in [SWEEP, BREAK]:
		resolved_casts[context.cast] = true


func _advance_payment(elapsed: float) -> void:
	if not advanced_skill.is_empty() and elapsed > advance_gate_until:
		_restore_advance(elapsed)
	if elapsed < refund_until and elapsed < talisman_until and resolved_casts.has(refund_cast) and refund_cast > cast_advanced:
		if not refund_skill.is_empty() and advanced_skill.is_empty():
			advanced_skill = refund_skill
			cast_advanced = refund_cast
			advance_gate_until = elapsed + 2.2
			original_ready_at = elapsed + float(b().current().cooldowns.get(advanced_skill, 0.0))
			refund_until = 0.0
			talisman_until = 0.0
			refund_skill = ""
			shorten("JIA", advanced_skill, 12.0)
			notify_action(b().position, 75.0)
	if not advanced_skill.is_empty() and elapsed <= advance_gate_until:
		status("攒蓝连斩 · 横扫可再用" if advanced_skill == SWEEP else "攒蓝连斩 · 破阵可再用", advance_gate_until - elapsed)
	elif elapsed <= maxf(refund_until, talisman_until) and payment_cast >= 0:
		status("攒蓝连斩 · 筹备实收回元", maxf(refund_until, talisman_until) - elapsed)

func _restore_advance(elapsed: float) -> void:
	if advanced_skill.is_empty():
		return
	var cooldowns: Dictionary = b().characters.JIA.cooldowns
	cooldowns[advanced_skill] = maxf(float(cooldowns.get(advanced_skill, 0.0)), original_ready_at - elapsed)
	advanced_skill = ""


func _pincer_hit(enemy: RefCounted, context: Dictionary, before: Dictionary) -> void:
	var elapsed: float = b().director.elapsed
	if context.source == "F01" and not enemy.dead and pincer_signal_until > elapsed and target_marks.size() < 8:
		target_marks[enemy.id] = {"until": elapsed + 6.0, "pressed": false}
		notify_action(enemy.position + Vector2(0, 25) * pincer_side, 35.0)
	elif context.source == "M01" and not enemy.dead and target_marks.has(enemy.id) and not bool(target_marks[enemy.id].pressed):
		target_marks[enemy.id].pressed = true
		ready_until = elapsed + 5.0
		if enemy.rank == "ordinary" and enemy.hp_owner == null:
			var offset: Vector2 = enemy.position - b().position
			var direction: Vector2 = context.impact_direction
			var destination: Vector2 = b().position + direction * maxf(84.0, offset.dot(direction) - 55.0)
			enemy.position = SPACE.clamp_point(enemy.position.move_toward(destination, 55.0))
		notify_action(enemy.position - Vector2(0, 25) * pincer_side, 55.0)
	elif context.source == "JIA" and context.ability == BREAK and elapsed <= ready_until and target_marks.get(enemy.id, {}).get("pressed", false):
		target_marks.erase(enemy.id)
		if not enemy.dead:
			bonus_hit(enemy, context, float(context.damage) * 0.70)
		notify_action(enemy.position, 70.0)
		var boss: bool = enemy.kind == "boss"
		if not resolved_casts.has(context.cast) and (not boss or before.get("state", "") == "recovery"):
			resolved_casts[context.cast] = true
			pincer_signal_until = elapsed + 6.0
			pincer_side *= -1.0
			shorten("F01", "F01_support", 2.5)
			shorten("M01", "M01_support", 2.5)
