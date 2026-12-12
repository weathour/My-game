extends RefCounted
## Read-only UI projection. Battle values and shared explanations retain separate source authority.
const C := preload("res://scripts/content/combat_catalog.gd")
const INFO := preload("res://scripts/content/skill_information.gd")
const SUMMARY := preload("res://scripts/campaign/party_summary.gd")
const ATTRIBUTE_ORDER := ["hp", "mp", "attack", "armor", "speed", "move", "regen"]

# One distinguishing action on the face of a card. The two longer previews
# below it use the skill catalogue, including any equipment-dependent changes.
const CARD_ACTIONS := {
	"JIA":"重斩击退", "M01":"横戟削势", "M02":"突刺减速", "M03":"铁壁拦弹",
	"M04":"布阵聚敌", "M05":"催阵加攻速", "M06":"穿箭致易伤", "M07":"登场聚敌",
	"M08":"持盾破势", "F01":"突进清弹", "F02":"截弹反斩", "F03":"群疗转盾",
	"F04":"返还耗魔", "F05":"散播咒伤", "F06":"命中追射", "F07":"耗盾突围",
	"F08":"淬刃击退", "F09":"延长回响", "F10":"全队添盾", "F11":"重放法术",
	"N01":"普攻引出援斩", "N02":"护住伤员", "N03":"截弹自护", "N04":"直刺挑敌",
	"N05":"钩回减速", "N06":"援刺致易伤", "N07":"普攻引出追射", "N08":"贯穿援射",
	"N09":"劲弩削势", "N10":"冲阵清弹", "N11":"突刺追敌", "N12":"重骑撞阵",
	"N13":"后台回魔", "N14":"附咒减速", "N15":"提前引爆咒伤", "N16":"后台治疗",
	"N17":"多余治疗转盾", "N18":"全队回魔",
}

static func participation(data: Dictionary, id: String) -> Array[String]:
	# Only victories persist their entry roster. Today's lineup and XP cannot
	# reconstruct missing records in saves made before this field existed.
	var stages: Array[String] = []
	var records: Dictionary = data.get("battle_story_contexts", {})
	for stage in records:
		if id in records[stage]: stages.append(stage)
	return stages

static func status(data: Dictionary, id: String) -> String:
	if id == "JIA": return "主角 · 固定出战"
	if not data.owned.has(id):
		return "可抽取 · 未获得" if id in data.pool else "尚未入池 · 未获得"
	if data.owned[id].dead: return "已获得 · 阵亡"
	return "已获得 · 已编入" if id in data.party else "已获得 · 候补"

static func build(data: Dictionary, characters: Dictionary, id: String) -> Dictionary:
	var owned: bool = data.owned.has(id)
	var level: int = int(data.owned[id].level) if owned else C.entry_level(id)
	var bonuses: Dictionary = C.owned_bonuses(data.owned)
	var model: Dictionary = C.character_details(id, level, bonuses, data.equipped)
	var character_info: Dictionary = INFO.character(id)
	model.overview = str(character_info.get("overview", ""))
	model.tags = character_info.get("tags", []).duplicate()
	model.basic_info = INFO.describe(model.basic, "basic", id)
	model.intro_info = INFO.describe(model.intro, "intro", id)
	model.automatic_info = []
	for ability in model.automatic: model.automatic_info.append(INFO.describe(ability, "automatic", id))
	model.manual_info = []
	for index in model.manual.size(): model.manual_info.append(INFO.describe(model.manual[index], "manual_j" if index == 0 else "manual_k", id))
	model.support_info = INFO.describe(model.support, "support", id) if not model.support.is_empty() else {}
	model.trait_info = INFO.describe({}, "trait", id) if not str(model.trait).is_empty() else {}
	model.owned_text = precise_owned_text(id)
	model.owned = owned
	model.preview = not owned
	model.dead = owned and bool(data.owned[id].dead)
	model.configured = id == "JIA" or (id in data.party and not model.dead)
	model.in_pool = id in data.pool
	model.status = status(data, id)
	model.battles = participation(data, id)
	model.gate = str(characters[id].get("gate", ""))
	model.attribute_lines = []
	model.attribute_rows = []
	var natural: Dictionary = C.attributes(id, level)
	var with_owned: Dictionary = C.attributes(id, level, bonuses)
	for key in model.stats:
		var growth: float = float(natural[key]) - float(model.base_stats[key])
		var passive: float = float(with_owned[key]) - float(natural[key])
		var equipment: float = float(model.stats[key]) - float(with_owned[key])
		model.attribute_rows.append({"key":key,"title":str(SUMMARY.STAT_NAMES.get(key,key)),"current":float(model.stats[key]),"base":float(model.base_stats[key]),"growth":growth,"owned":passive,"equipment":equipment})
		model.attribute_lines.append("%s  %s\n  Lv.1基础 %s  累计成长 %s  持有 %s  装备 %s" % [SUMMARY.STAT_NAMES.get(key, key), String.num(model.stats[key], 3), String.num(model.base_stats[key], 3), signed(growth), signed(passive), signed(equipment)])
	model.attribute_rows.sort_custom(func(a: Dictionary,b: Dictionary): return ATTRIBUTE_ORDER.find(str(a.key)) < ATTRIBUTE_ORDER.find(str(b.key)))
	model.owned_lines = []
	model.owned_rows = owned_rows(data, id)
	var definition: Dictionary = C.definition(id)
	for key in definition.get("owned", {}):
		var amount: float = float(definition.owned[key]) * level
		var cap: float = float(C.OWNED_CAPS.get(key, 0))
		model.owned_lines.append("%s：本卡 Lv.%d %s%s；全队实际 %s，上限 %s" % [SUMMARY.STAT_NAMES.get(key, key), level, SUMMARY.amount_text(key, amount), "（预览，未计入）" if not owned else "（封顶前）", SUMMARY.amount_text(key, float(bonuses.get(key, 0))), SUMMARY.amount_text(key, cap)])
	if model.support.is_empty(): model.support_state = "无后台支援"
	elif not owned: model.support_state = "能力预览 · 获得并配置后可触发"
	elif model.dead: model.support_state = "阵亡 · 支援停止"
	elif not bool(model.support.unlocked): model.support_state = "Lv.%d 解锁 · 当前未解锁" % model.support.unlock_level
	elif not model.configured: model.support_state = "未配置 · 支援不触发"
	else: model.support_state = "已配置 · 后台时可触发"
	var record: Dictionary = data.owned.get(id, {})
	var has_xp := owned and record.has("xp")
	model.experience = {"available":has_xp,"value":float(record.xp) if has_xp else null,"required":C.xp_required(level) if has_xp else null}
	model.resources = {"available":owned,"hp":float(record.get("hp",0)) if owned else null,"mp":float(record.get("mp",0)) if owned else null,"max_hp":float(model.stats.hp),"max_mp":float(model.stats.mp)}
	model.next_unlock = {}
	var candidates: Array = [model.basic] + model.automatic + model.manual + [model.support]
	for ability in candidates:
		if ability.is_empty() or bool(ability.unlocked): continue
		if model.next_unlock.is_empty() or int(ability.unlock_level) < int(model.next_unlock.level):
			model.next_unlock = {"id":str(ability.id),"title":str(ability.title),"level":int(ability.unlock_level)}
	return model

static func precise_owned_text(id: String) -> String:
	return C.TEXT.owned_description(C.definition(id).get("owned", {}), true)

static func owned_rows(data: Dictionary, id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var is_owned: bool = data.owned.has(id)
	var level: int = int(data.owned[id].level) if is_owned else C.entry_level(id)
	var raw := C.owned_raw_bonuses(data.owned)
	for key in C.definition(id).get("owned", {}):
		var step := float(C.definition(id).owned[key])
		var card_raw := step * level
		var global_raw := float(raw.get(key, 0.0))
		var cap := float(C.OWNED_CAPS.get(key, INF))
		var actual := minf(global_raw, cap)
		var acquired := minf(global_raw + (0.0 if is_owned else card_raw), cap)
		result.append({"key": key, "title": SUMMARY.STAT_NAMES.get(key, key),
			"owned": is_owned, "level": level, "card_raw": card_raw,
			"per_level": step, "global_raw": global_raw, "actual": actual,
			"cap": cap, "capped": global_raw >= cap,
			"acquisition_delta": acquired - actual,
			"next_delta": minf(global_raw + step, cap) - actual if is_owned else minf(global_raw + card_raw + step, cap) - acquired})
	return result

static func number(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else String.num(value, 3)

static func signed(value: float) -> String:
	return ("+" if value >= 0 else "") + String.num(value, 3)
