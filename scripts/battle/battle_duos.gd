extends RefCounted
## Fan-out limited to the equipped pair. A pair can offer both a frontline
## version and a version driven by the companions' own manual skills.
const RECIPES := [
	preload("res://scripts/battle/duo_rotation_first.gd"),
	preload("res://scripts/battle/duo_rotation_second.gd"),
	preload("res://scripts/battle/duo_hero_first.gd"),
	preload("res://scripts/battle/duo_hero_second.gd"),
]
const CURSE_RECIPES := ["curse_chain", "hero_curse"]

var recipes: Array = []
var _uses_curses := false

func _init(session: RefCounted) -> void:
	if session.members.size() != 3: return
	for script in RECIPES:
		var recipe = script.new(session)
		if recipe.kind.is_empty(): continue
		recipes.append(recipe)
		if recipe.kind in CURSE_RECIPES: _uses_curses = true

func statuses() -> Array:
	var rows: Array = []
	for recipe in recipes:
		if recipe.alive():
			var row: Dictionary = recipe.status_row()
			if not row.is_empty(): rows.append(row)
	return rows

func indicators() -> Array:
	var result: Array = []
	for recipe in recipes:
		if recipe.alive() and not recipe.indicator.is_empty():
			result.append(recipe.indicator)
	return result

func reach(ability: Resource, source: RefCounted, direct: bool, initial: float) -> float:
	var value := initial
	for recipe in recipes:
		if recipe.alive(): value = recipe.query_reach(ability, source, direct, value)
	return value

func prepare(cast: Dictionary) -> void:
	for recipe in recipes:
		if recipe.alive(): recipe.prepare(cast)
	cast.context.make_read_only()

func cast_done(cast: Dictionary, changes: Dictionary) -> void:
	for recipe in recipes:
		if recipe.alive(): recipe.on_cast(cast, changes)

func before_hit(enemy: RefCounted, mechanics: RefCounted) -> Dictionary:
	if recipes.is_empty() or enemy.dead or not enemy.targetable: return {}
	var receiver: RefCounted = enemy.damage_owner()
	if receiver.dead: return {}
	var curses: Array = mechanics.curses.get(receiver.id, [])
	return {"position":enemy.position, "state":enemy.state,
		"expose":float(mechanics.exposures.get(receiver.id, {}).get("multiplier", 0.0)),
		"curses":curses.duplicate(true) if _uses_curses and not curses.is_empty() else []}

func hit_done(enemy: RefCounted, context: Dictionary, applied: float, prior: Dictionary) -> void:
	if prior.is_empty(): return
	for recipe in recipes:
		if recipe.alive() and (not context.get("duo_generated", false) or context.get("duo_follow", "") == recipe.kind):
			recipe.on_hit(enemy, context, applied, prior)

func player_hit(actor: RefCounted, result: Dictionary) -> void:
	for recipe in recipes:
		if recipe.alive(): recipe.on_player_hit(actor, result)

func refund(account: Dictionary, recovered: float) -> void:
	for recipe in recipes:
		if recipe.alive(): recipe.on_refund(account, recovered)

func step(delta: float) -> void:
	for recipe in recipes:
		if recipe.alive(): recipe.step(delta)
