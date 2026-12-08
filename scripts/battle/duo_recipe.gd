extends RefCounted
## The selected support pair owns battle-local state. Its effects use the same
## hit queue as skills, so shared health and form transitions resolve normally.
const A := preload("res://scripts/content/ability_definition.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const TARGETS := preload("res://scripts/battle/targeting.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")

var _session: WeakRef
var pair_key := ""
var kind := ""
var life := 0.0
var stacks := 0
var _status: Dictionary = {}
var indicator: Dictionary = {}

func _init(session: RefCounted) -> void:
	_session = weakref(session)
	var supports: Array = session.members.duplicate()
	supports.erase("JIA")
	if supports.size() != 2: return
	supports.sort()
	pair_key = "+".join(supports)
	configure()

func b():
	return _session.get_ref()

func m():
	return b().mechanics

func alive() -> bool:
	if kind.is_empty(): return false
	for id in b().members:
		if id != "JIA" and b().characters[id].dead: return false
	return not b().characters.JIA.dead

func hero() -> bool:
	return alive() and b().current().id == "JIA"

func step(delta: float) -> void:
	life = maxf(0.0, life - delta)
	if not _status.is_empty() and _status.remaining > 0:
		_status.remaining = maxf(0.0, float(_status.remaining) - delta)
		if _status.remaining <= 0: _status.clear()
	if not indicator.is_empty():
		indicator.life = maxf(0.0, float(indicator.life) - delta)
		if indicator.life <= 0: indicator.clear()
	update(delta)

func status(message: String, remaining: float = 0, value: int = 0) -> void:
	_status = {"id": kind, "text": message, "remaining": remaining, "value": value}

func status_row() -> Dictionary:
	return _status.duplicate()

func set_indicator(at: Vector2, radius: float, duration: float, direction: Vector2 = Vector2.RIGHT, shape: String = "ring") -> void:
	indicator = {"position":at, "radius":radius, "life":duration, "direction":direction, "shape":shape, "indicator":true}

func notify_action(at: Vector2, radius: float, direction: Vector2 = Vector2.RIGHT, shape: String = "ring") -> void:
	b().add_presentation_effect({"kind":"duo", "ability":kind, "position":at, "origin":at, "direction":direction,
		"radius":radius, "shape":shape, "life":0.46, "color":"support"})

func bonus_hit(enemy: RefCounted, context: Dictionary, damage: float, follow: bool = false) -> void:
	_queue_hit(enemy, _delivery(context, damage, follow))

func pulse(context: Dictionary, origin: Vector2, direction: Vector2, radius: float, damage: float, shape: String = "ring", follow: bool = false) -> void:
	var delivery := _delivery(context, damage, follow)
	delivery.impact_origin = origin
	delivery.impact_direction = direction
	for enemy in TARGETS.in_shape(b().enemies, origin, direction, radius, shape == "thrust", shape == "ring"):
		_queue_hit(enemy, delivery)
	notify_action(origin, radius, direction, shape)

func _delivery(context: Dictionary, damage: float, follow: bool) -> Dictionary:
	var effect: Dictionary = m().secondary(context)
	effect.ability = kind
	effect.damage = damage
	effect.duo_generated = true
	effect.duo_follow = kind if follow and not bool(context.get("duo_generated", false)) else ""
	return b().delivery_context(effect)

func _queue_hit(enemy: RefCounted, context: Dictionary) -> void:
	if not enemy.dead and enemy.targetable and float(context.damage) > 0.0:
		b()._hits.append({"target":enemy, "context":context})

func shorten(actor_id: String, ability_id: String, seconds: float) -> void:
	var cooldowns: Dictionary = b().characters[actor_id].cooldowns
	cooldowns[ability_id] = maxf(0.0, float(cooldowns.get(ability_id, 0.0)) - seconds)

func configure() -> void:
	pass

func query_reach(_ability: Resource, _source: RefCounted, _direct: bool, reach: float) -> float:
	return reach

func prepare(_cast: Dictionary) -> void:
	pass

func on_cast(_cast: Dictionary, _changes: Dictionary) -> void:
	pass

func on_hit(_enemy: RefCounted, _context: Dictionary, _applied: float, _before: Dictionary) -> void:
	pass

func on_player_hit(_actor: RefCounted, _result: Dictionary) -> void:
	pass

func on_refund(_account: Dictionary, _added: float) -> void:
	pass

func update(_delta: float) -> void:
	pass
