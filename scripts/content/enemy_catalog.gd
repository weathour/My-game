extends RefCounted
## Immutable authored encounter definitions. Base stats precede the stage multiplier.
## Elite rule identity never determines card/equipment reward ownership.
## B15–B18 attacks are authored only in boss_forms.gd; definition() projects the first form.
const BOSS_FORMS := preload("res://scripts/content/chapters/white_gate/boss_forms.gd")
const ORDINARY := preload("res://scripts/content/chapters/white_gate/ordinary.gd")
const ELITES := preload("res://scripts/content/chapters/white_gate/elites.gd")
const BOSSES := preload("res://scripts/content/chapters/white_gate/bosses.gd")
const SUMMONS := preload("res://scripts/content/chapters/white_gate/summons.gd")
const PACKS := [ORDINARY.DEFINITIONS, ELITES.DEFINITIONS, BOSSES.DEFINITIONS, SUMMONS.DEFINITIONS]
const INDEX := preload("res://scripts/content/definition_index.gd")
static var DEFINITIONS := INDEX.collect(PACKS)

static func definition(id: String) -> Dictionary:
	var value: Dictionary = DEFINITIONS.get(id, {}).duplicate(true)
	if not value.is_empty(): BOSS_FORMS.apply(value)
	return value

static func ordinary_ids() -> Array:
	return ORDINARY.DEFINITIONS.keys()

## L00 is the introductory elite, with no special elite rule.
static func elite_ids() -> Array:
	return ELITES.DEFINITIONS.keys().filter(func(id): return ELITES.DEFINITIONS[id].elite_rule_id != "")

static func boss_ids() -> Array:
	return BOSSES.DEFINITIONS.keys()

static func derivative_ids() -> Array:
	return SUMMONS.DEFINITIONS.keys()

## Structural contract used before constructing a body; fixtures may copy a real definition.
static func runtime_errors(value: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key in ["id", "behavior_id", "rank", "visual_id", "hp", "damage", "speed", "radius", "xp", "body_height", "attacks", "params"]:
		if not value.has(key): errors.append("missing " + key)
	if not errors.is_empty(): return errors
	if str(value.id).is_empty() or str(value.visual_id).is_empty(): errors.append("missing enemy identity")
	if float(value.hp) <= 0 or float(value.radius) < 0: errors.append("invalid body stats")
	var count := maxi(1, value.get("forms", []).size())
	for id in value.params.get("collaborators", []):
		var profile = value.params.get("collaborator_profiles", {}).get(id)
		if not profile is Dictionary or not profile.has_all(["role", "shape", "visual_ids", "body_heights"]):
			errors.append("missing collaborator profile " + str(id))
			continue
		if profile.shape not in ["line", "marker"] or str(profile.role).is_empty():
			errors.append("invalid collaboration " + str(id))
		if not profile.visual_ids is Array or not profile.body_heights is Array or profile.visual_ids.size() < count or profile.body_heights.size() < count:
			errors.append("incomplete collaborator forms " + str(id))
	errors.append_array(_attack_errors(value.attacks, value.params, str(value.rank)))
	for form: Dictionary in value.get("forms", []):
		for error in _attack_errors(form.get("attacks", []), value.params, str(value.rank)):
			errors.append(str(form.get("name", "form")) + ": " + error)
	return errors

static func _attack_errors(attacks: Array, params: Dictionary, rank: String) -> Array[String]:
	var errors: Array[String] = []
	if attacks.is_empty() and rank not in ["object", "proxy"]: errors.append("no authored attacks")
	for action in attacks:
		for key in ["id", "action", "shape", "range", "windup", "recovery", "damage_scale"]:
			if not action.has(key): errors.append("attack missing " + key)
		if float(action.get("windup", 0)) <= 0 or float(action.get("recovery", 0)) <= 0: errors.append("invalid attack timing")
		if action.get("action") == "collaboration":
			if params.get("collaborators", []).is_empty(): errors.append("missing collaborators")
			if float(action.get("impact_delay", -1)) < 0: errors.append("invalid collaboration delay")
	return errors

static func validate() -> Array:
	var errors: Array = []
	var required := ["id", "name", "behavior_id", "rank", "visual_id", "hp", "damage", "speed", "radius", "xp", "body_height", "attacks", "params", "elite_rule_id", "description", "counterplay", "palette"]
	for id in DEFINITIONS:
		var value: Dictionary = DEFINITIONS[id]
		for error in runtime_errors(definition(id)): errors.append(id + ": " + error)
		for key in required:
			if not value.has(key): errors.append(id + ": missing " + key)
		if value.get("id") != id: errors.append(id + ": identity mismatch")
		if value.get("counterplay", []).size() != 2: errors.append(id + ": two counterplay entries required")
	return errors
