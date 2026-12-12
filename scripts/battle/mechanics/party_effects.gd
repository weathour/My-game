extends RefCounted
## Persistent party effects for one attempt. CharacterRuntime owns personal resources and cooldowns.
const C := preload("res://scripts/content/combat_catalog.gd")
const TARGETS := preload("res://scripts/battle/targeting.gd")
const ABILITY := preload("res://scripts/battle/ability_system.gd")

var states: Dictionary = {}
var refunds: Array = []

func _init(members: Array) -> void:
	for id in members:
		var definition: Dictionary = C.definition(id)
		var p: Dictionary = definition.get("trait_params", {})
		states[id] = {"trait":str(definition.get("trait", "")), "params":p.duplicate(true), "windows":{}, "rallies":[], "echo":{},
			"ammo":int(p.get("initial", 6)), "refill":float(p.get("refill_interval", 8)), "mark":0, "last_hit_cast":-1}

func clear() -> void:
	states.clear()
	refunds.clear()

func receivers(b: RefCounted, source: RefCounted, scope: String) -> Array:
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

func living_window(b: RefCounted, id: String, key: String) -> Dictionary:
	var windows: Dictionary = states[id].windows
	var window: Dictionary = windows.get(key, {})
	if not window.is_empty() and window.has("owner"):
		var owner: RefCounted = b.characters.get(window.owner)
		if owner == null or owner.dead or window.life <= 0:
			windows.erase(key)
			return {}
	return window

func grant_window(actor: RefCounted, source: RefCounted, key: String, context: Dictionary, parameters: Dictionary) -> void:
	var window := parameters.duplicate(true)
	window.merge({"life":float(parameters.get("duration", 5)), "extended":0.0, "owner":source.id, "ability":context.ability,
		"cast":int(context.cast), "attack":float(source.stats.attack), "charges":int(parameters.get("charges", 1))}, true)
	if key == "rally":
		states[actor.id].rallies.append(window)
		_refresh_rally(states[actor.id])
	else:
		states[actor.id].windows[key] = window

func extend_windows(b: RefCounted, excluding: String, seconds: float, cap: float, allowed: Array) -> void:
	for id in b.members:
		if id == excluding or b.characters[id].dead: continue
		var state: Dictionary = states[id]
		if "echo" in allowed and not state.echo.is_empty() and state.echo.life > 0 and state.echo.remaining > 0: _extend(state.echo, seconds, cap)
		for key in state.windows:
			if key in allowed and state.windows[key].life > 0: _extend(state.windows[key], seconds, cap)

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

func on_payment(b: RefCounted, cast: Dictionary) -> void:
	var context: Dictionary = cast.context
	var payer: String = context.source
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
					_emit_echo(b, state.echo)
	if cast.ability.mechanic == "echo_record":
		var p: Dictionary = states[payer].params.duplicate(true)
		p.merge(cast.ability.params, true)
		var context_copy: Dictionary = ABILITY.secondary(context)
		context_copy.echo = true
		context_copy.damage *= float(p.get("damage_multiplier", 0.45))
		context_copy.slow *= float(p.get("slow_multiplier", 0.5))
		context_copy.duration *= float(p.get("slow_multiplier", 0.5))
		context_copy.make_read_only()
		states[payer].echo = {"context":context_copy, "ability":cast.ability, "reach":cast.reach,
			"remaining":int(p.get("charges", 2)), "capacity":int(p.get("charges", 2)), "life":float(p.get("duration", 12)), "extended":0.0}

func _emit_echo(b: RefCounted, record: Dictionary) -> void:
	var target := TARGETS.nearest(b.enemies, b.position, float(record.reach), b.target_id)
	var direction: Vector2 = b.facing if target == null else (target.position - b.position).normalized()
	b._execute_payload({"ability":record.ability, "context":record.context, "origin":b.position, "direction":direction, "reach":record.reach})
	b.add_presentation_fact({"kind":"mechanic", "id":record.context.source, "mechanic":"echo", "remaining":record.remaining})

func settle(b: RefCounted, owner: String) -> void:
	for account in refunds:
		if account.owner == owner: _refund_payment(b, account, account.balance)

func tick(b: RefCounted, delta: float) -> void:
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
			if key in ["temper", "projectile_guard"]: living_window(b, id, key)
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
			_refund_payment(b, account, minf(float(account.balance), float(account.portion)))
			account.until += account.interval
		if account.life <= 0:
			_refund_payment(b, account, account.balance)
		if account.balance <= 0.00001: refunds.remove_at(i)

func _refund_payment(b: RefCounted, account: Dictionary, amount: float) -> void:
	amount = minf(maxf(0, amount), float(account.balance))
	account.balance -= amount
	var actor: RefCounted = b.characters.get(account.payer)
	if actor != null and not actor.dead:
		var previous: float = actor.mp
		actor.mp = minf(actor.stats.mp, actor.mp + amount)
		if amount > 0:
			b.add_presentation_fact({"kind":"mechanic", "mechanic":"refund", "id":str(account.owner), "cast":int(account.get("cast",0)), "ability":str(account.get("ability","")), "payer":str(account.payer), "amount":actor.mp - previous, "balance":float(account.balance)})

func append_states(result: Array[Dictionary], b: RefCounted, last_payer: String) -> void:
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
