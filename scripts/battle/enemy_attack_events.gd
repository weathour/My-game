extends RefCounted
## Immediate and delayed hits retain the identity of the committed attack.

static func record_hit(result: Dictionary, geometry: Dictionary, contact_fraction: float = 1.0,
		threat_kind: String = "") -> void:
	if threat_kind.is_empty():
		threat_kind = "melee" if geometry.get("shape", "") in ["line", "sector"] else "area"
	result.hits.append(float(geometry.damage))
	result.hit_sources.append({"enemy_id":int(geometry.get("owner_id", 0)),
		"attack":str(geometry.get("move_id", geometry.get("action_id", ""))),
		"move_id":str(geometry.get("move_id", "")), "definition_id":str(geometry.get("sound_definition_id", "")),
		"form_index":int(geometry.get("sound_form_index", 0)), "action_serial":int(geometry.get("action_serial", 0)),
		"position":geometry.get("origin", Vector2.ZERO), "threat_kind":threat_kind, "contact_fraction":contact_fraction})

static func event(kind: String, enemy: RefCounted, geometry: Dictionary) -> Dictionary:
	var result := {"kind":kind, "id":enemy.id, "enemy_id":enemy.id,
		"definition_id":geometry.get("sound_definition_id", enemy.definition_id),
		"form_index":int(geometry.get("sound_form_index", enemy.form_index)),
		"position":geometry.get("origin", enemy.position),
		"move_id":str(geometry.get("move_id", enemy.current_action.get("id", ""))),
		"action_serial":int(geometry.get("action_serial", enemy.action_serial)),
		"major":bool(geometry.get("sound_major", enemy.current_action.get("major", false))),
		"geometry":geometry.duplicate(true)}
	if kind != "enemy_hazard_release":
		result.phase = result.form_index
		result.rank = enemy.damage_owner().rank
	return result
