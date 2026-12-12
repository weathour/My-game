extends RefCounted
## Effects belong to the canonical damage owner. Every curse has a finite, per-source damage pool.
const A := preload("res://scripts/content/ability_definition.gd")

var curses: Dictionary = {}
var exposures: Dictionary = {}
var spread_targets: Dictionary = {}

func clear() -> void:
	curses.clear()
	exposures.clear()
	spread_targets.clear()

# Evaluate setup against the state before impact. A slowing or exposing
# strike cannot qualify for its own bonus. Shield ownership is snapshotted.
func setup_poise(enemy: RefCounted, context: Dictionary, params: Dictionary) -> float:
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

# Capture the donor's existing layers before the strike adds or refreshes a curse.
func before_hit(id: int, context: Dictionary, params: Dictionary) -> Array:
	if exposures.has(id): context.vulnerability = float(exposures[id].multiplier)
	match context.get("mechanic", ""):
		"curse_cashout":
			context.curse_settled = cashout(id, clampf(float(params.get("fraction", 0.5)), 0, 1))
		"curse":
			if int(params.get("spread_targets", 0)) > 0 and curses.has(id):
				return curses[id].duplicate(true)
	return []

func after_hit(b: RefCounted, enemy: RefCounted, context: Dictionary, params: Dictionary, previous: Array) -> void:
	match context.get("mechanic", ""):
		"curse":
			if not enemy.dead:
				var amount := float(context.get("attack", context.damage)) * float(params.get("dot_scale", 1))
				apply_curse(enemy.id, str(context.source), amount, float(params.get("duration", 6)), float(params.get("tick_interval", 1)))
			if not previous.is_empty():
				_spread(b.enemies, enemy, int(context.cast), params, previous)
		"expose":
			if not enemy.dead:
				apply_exposure(enemy.id, context, float(params.get("multiplier", 0.15)), float(params.get("duration", 4)))

func _spread(enemies: Array, donor: RefCounted, cast: int, params: Dictionary, previous: Array) -> void:
	if not spread_targets.has(cast): spread_targets[cast] = []
	var used: Array = spread_targets[cast]
	var limit := int(params.spread_targets)
	var radius := float(params.get("spread_radius", 160))
	var fraction := clampf(float(params.get("spread_fraction", 0.35)), 0, 1)
	for neighbor in enemies:
		if used.size() >= limit: break
		if neighbor.id in used or neighbor.dead or not neighbor.targetable or neighbor.hp_owner != null: continue
		if neighbor == donor or neighbor.position.distance_to(donor.position) > radius: continue
		for layer in previous:
			apply_curse(neighbor.id, layer.source, float(layer.remaining) * fraction, float(layer.life), float(layer.interval))
		used.append(neighbor.id)
	if spread_targets.size() > 256: spread_targets.erase(spread_targets.keys()[0])

func apply_exposure(enemy_id: int, context: Dictionary, multiplier: float, duration: float) -> void:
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

func _refresh_exposure(exposure: Dictionary) -> void:
	exposure.multiplier = 0.0
	exposure.life = 0.0
	for instance in exposure.instances:
		exposure.multiplier = maxf(float(exposure.multiplier), float(instance.multiplier))
		exposure.life = maxf(float(exposure.life), float(instance.life))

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

func tick(b: RefCounted, delta: float) -> void:
	for enemy_id in exposures.keys():
		var exposure: Dictionary = exposures[enemy_id]
		for i in range(exposure.instances.size() - 1, -1, -1):
			exposure.instances[i].life -= delta
			if exposure.instances[i].life <= 0: exposure.instances.remove_at(i)
		if exposure.instances.is_empty(): exposures.erase(enemy_id)
		else: _refresh_exposure(exposure)
	for enemy_id in curses.keys():
		var enemy := _enemy(b, enemy_id)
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
				_queue_dot(b, enemy, str(layer.source), amount)
				layer.remaining -= amount
				layer.accrued = 0.0
				layer.until = float(layer.interval)
			if layer.life <= 0 or layer.remaining <= 0.00001: layers.remove_at(i)
		if layers.is_empty(): curses.erase(enemy_id)

func _enemy(b: RefCounted, id: int) -> RefCounted:
	for enemy in b.enemies:
		if enemy.id == id: return enemy
	return null

func _queue_dot(b: RefCounted, enemy: RefCounted, owner: String, amount: float) -> void:
	if amount <= 0: return
	var context := {"source":owner, "ability":"curse_dot", "cast":0, "damage":amount, "enchant":"", "direct":false, "secondary":true,
		"damage_type":A.DamageType.MAGIC, "slow":0.0, "duration":0.0}
	context.make_read_only()
	b._hits.append({"target":enemy, "context":context})

func append_states(result: Array[Dictionary], enemies: Array) -> void:
	for enemy in enemies:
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
