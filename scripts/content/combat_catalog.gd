extends RefCounted
## Authoritative numeric character kits and read-only projections for battle and panels.
const A := preload("res://scripts/content/ability_definition.gd")
const STAGES := preload("res://scripts/content/stage_catalog.gd")
const KITS := preload("res://scripts/content/roster_kit_data.gd")
const GEAR := preload("res://scripts/content/equipment_catalog.gd")
static var IDS := KITS.DATA.keys()
const INITIAL_POOL := ["N01", "N04", "N07", "N13", "N16", "N17"]
const OWNED_CAPS := {"hp":180.0, "mp":100.0, "attack":15.0, "armor":20.0, "speed":0.35, "move":35.0, "regen":1.2, "supply_hp":0.3, "supply_mp":0.3}
const GROWTH := {"hp":16.0, "mp":5.0, "attack":3.0, "armor":0.5}
const INTRO_COOLDOWN := 4.0
const SHIELD_CAP := A.SHIELD_CAP
const COMBO_FINISHER_REACH := 1.18
const COMBO_FINISHER_DAMAGE := 1.35
const COMBO_QUICK_INTERVAL := 0.9
const COMBO_HEAVY_INTERVAL := 1.2
const TEXT := preload("res://scripts/content/combat_descriptions.gd")
static var EQUIPMENT := GEAR.descriptions()
static var _content: Dictionary = {}
static var _weapon_basics: Dictionary = {}

static func _static_init() -> void:
	IDS.make_read_only()

static func definition(id: String) -> Dictionary:
	if _content.is_empty(): _build()
	return _content.get(id, {})

static func _skill(spec: Dictionary) -> Resource:
	var value: Resource = A.make(spec.id, spec.title, A.Kind.get(spec.kind, A.Kind.SWEEP), float(spec.power), float(spec.reach), float(spec.cooldown), float(spec.mana_cost), int(spec.unlock_level))
	value.mechanic = spec.mechanic
	value.params = spec.params.duplicate(true)
	value.target_scope = spec.target_scope
	value.slow = float(spec.slow)
	value.duration = float(spec.duration)
	value.knockback = float(spec.get("knockback", 0.0))
	var default_poise := 0.0
	if value.kind in [A.Kind.SWEEP, A.Kind.THRUST, A.Kind.NOVA, A.Kind.PROJECTILE] and value.damage_scale > 0:
		default_poise = clampf(8.0 * value.damage_scale, 8.0, 36.0) if value.mana_cost > 0 else 3.0
	value.poise_damage = float(spec.get("poise_damage", default_poise))
	value.damage_type = A.DamageType.MAGIC if spec.magic else A.DamageType.PHYSICAL
	return value

static func _build() -> void:
	for id in IDS:
		var kit: Dictionary = KITS.DATA[id]
		var manuals: Array = []
		var automatic: Array = []
		for spec in kit.manual: manuals.append(_skill(spec))
		for spec in kit.automatic: automatic.append(_skill(spec))
		var support: Resource = _skill(kit.support) if not kit.support.is_empty() else null
		var intro: Resource
		if kit.has("intro"):
			var spec := {"id":id + "_intro", "cooldown":INTRO_COOLDOWN, "mana_cost":0.0, "unlock_level":1,
				"mechanic":"", "target_scope":"self", "slow":0.0, "duration":0.0, "magic":false}
			spec.merge(kit.intro, true)
			spec.params = spec.params.duplicate(true)
			spec.params.requires_target = false
			intro = _skill(spec)
		var item := {"name":kit.name, "entry_level":kit.entry_level, "base":kit.base.duplicate(true), "basic":_skill(kit.basic), "manual":manuals, "automatic":automatic, "support":support,
			"intro":intro, "basic_hit_mp":float(kit.get("basic_hit_mp", 0)),
			"owned":kit.owned.duplicate(true), "trait":kit.trait, "trait_params":kit.trait_params.duplicate(true), "back_text":"", "owned_text":""}
		item.owned_text = TEXT.owned_description(item.owned)
		item.back_text = TEXT.back_description(item)
		for key in ["base", "owned", "trait_params", "manual", "automatic"]: item[key].make_read_only()
		item.make_read_only()
		_content[id] = item
	for weapon in GEAR.DATA:
		var item: Dictionary = GEAR.DATA[weapon]
		if item.slot != "weapon" or not item.has("basic"): continue
		var spec: Dictionary = KITS.DATA.JIA.basic.duplicate(true)
		spec.merge(item.basic, true)
		spec.cooldown = 1.0 / KITS.DATA.JIA.base.speed
		_weapon_basics[weapon] = _skill(spec)

static func entry_level(id: String) -> int:
	return int(definition(id).get("entry_level", 1))

static func owned_raw_bonuses(records: Dictionary) -> Dictionary:
	var result := {}
	for id in records:
		var def: Dictionary = definition(str(id))
		var level: int = maxi(1, int(records[id].get("level", 1)))
		for stat in def.get("owned", {}): result[stat] = float(result.get(stat, 0.0)) + float(def.owned[stat]) * level
	return result

static func owned_bonuses(records: Dictionary) -> Dictionary:
	var result: Dictionary = owned_raw_bonuses(records)
	for stat in result: result[stat] = minf(float(result[stat]), float(OWNED_CAPS.get(stat, result[stat])))
	return result

static func growth(id: String) -> Dictionary:
	var result := GROWTH.duplicate()
	result.attack = float(KITS.DATA.get(id, {}).get("attack_growth", GROWTH.attack))
	return result

static func attributes(id: String, level: int, bonuses: Dictionary = {}, equipment: Dictionary = {}) -> Dictionary:
	var def: Dictionary = definition(id)
	if def.is_empty(): return {}
	var stats: Dictionary = def.base.duplicate()
	var rates := growth(id)
	for key in rates: stats[key] += (maxi(level, 1) - 1) * float(rates[key])
	for key in stats: stats[key] += float(bonuses.get(key, 0.0))
	GEAR.apply_stats(stats, equipment)
	return stats

static func record(id: String, level: int = 1) -> Dictionary:
	var stats: Dictionary = attributes(id, level)
	return {"level":level, "xp":0.0, "hp":stats.hp, "mp":stats.mp, "dead":false, "cooldowns":{}}

static func xp_required(level: int) -> float:
	return 18.0 + level * 12.0

static func basic(id: String, equipment: Dictionary) -> Resource:
	var base: Resource = definition(id).basic
	if id != "JIA": return base
	return _weapon_basics.get(equipment.get("weapon", ""), base)

static func stage(id: String) -> Dictionary:
	return STAGES.stage(id)

static func trait_description(id: String) -> String:
	return TEXT.trait_description(definition(id))

static func ability_description(ability: Resource, level: int = 1, attack: float = 0.0) -> String:
	return TEXT.ability_description(ability, level, attack)

static func ability_view(ability: Resource, level: int, attack: float, speed: float = 0.0) -> Dictionary:
	var view := A.snapshot(ability, level, attack, speed)
	if not view.is_empty(): view.description = TEXT.ability_description(ability, level, attack)
	return view

static func character_details(id: String, level: int, bonuses: Dictionary = {}, equipment: Dictionary = {}) -> Dictionary:
	var def: Dictionary = definition(id)
	if def.is_empty(): return {}
	var stats: Dictionary = attributes(id,level,bonuses,equipment)
	var manuals: Array = []
	var automatic: Array = []
	for ability in def.manual: manuals.append(ability_view(ability,level,stats.attack))
	for ability in def.automatic: automatic.append(ability_view(ability,level,stats.attack))
	return {
		"id":id, "name":def.name, "entry_level":entry_level(id), "level":level,
		"stats":stats, "base_stats":def.base.duplicate(true), "growth":growth(id),
		"basic":ability_view(basic(id, equipment), level, stats.attack, stats.speed),
		"automatic":automatic, "manual":manuals, "intro":ability_view(def.intro, level, stats.attack),
		"support":ability_view(def.support, level, stats.attack), "trait":def.trait,
		"trait_params":def.trait_params.duplicate(true), "trait_description":trait_description(id),
		"back_text":def.back_text, "owned_text":def.owned_text, "owned":def.owned.duplicate(true),
	}
