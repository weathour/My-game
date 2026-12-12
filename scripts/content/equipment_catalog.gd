extends RefCounted
## Order determines the preparation list and the sequence of elite drops.
## Weapons override the protagonist's base attack. Stats apply after owned caps.
## Only the victim can trigger on_damage. Enchants travel with the cast.
const DATA := {
	"plain_blade": {
		"name":"旧铁刀", "mark":"刀", "slot":"weapon", "source":"initial",
		"effect":"主角普攻：近身横斩", "detail":"宽幅横扫；辅助保留自己的攻击形态。",
	},
	"long_spear": {
		"name":"破阵长枪", "mark":"枪", "slot":"weapon", "source":"elite",
		"basic":{"title":"突刺", "kind":"THRUST", "power":1.15, "reach":180.0, "knockback":112.0, "poise_damage":6.0},
		"effect":"主角普攻：长线突刺", "detail":"攻击距离更长，命中范围更窄。",
	},
	"cloth_armor": {
		"name":"行旅布甲", "mark":"甲", "slot":"armor", "source":"initial",
		"on_damage":{"haste":0.25, "duration":1.5},
		"effect":"受伤后移动速度提高{haste}%，持续{duration}秒", "detail":"只作用于实际承伤人物。",
	},
	"iron_armor": {
		"name":"旧军铁甲", "mark":"铠", "slot":"armor", "source":"elite",
		"stats":{"armor":4.0}, "on_damage":{"shield":6.0, "cooldown":2.0},
		"effect":"全队防御+{armor}；受伤后获得{shield}点护盾", "detail":"护盾由实际承伤者获得，每{cooldown}秒至多触发一次。",
	},
	"ember_seal": {
		"name":"余烬符", "mark":"火", "slot":"accessory", "source":"initial",
		"enchant":{"damage_bonus":0.15},
		"effect":"直接攻击附加{damage_bonus}%火焰伤害", "detail":"按发出时的前台攻击判定，后台支援不继承。",
	},
	"frost_jade": {
		"name":"寒泉玉", "mark":"霜", "slot":"accessory", "source":"elite",
		"enchant":{"slow":0.35, "duration":1.5},
		"effect":"直接攻击使目标减速{slow}%，持续{duration}秒", "detail":"切人不改变已发出攻击的附魔资格。",
	},
}

static func ids() -> Array:
	return DATA.keys()

static func slot_of(id: String) -> String:
	return DATA.get(id, {}).get("slot", "")

static func initial_loadout() -> Dictionary:
	var loadout := {}
	for id in DATA:
		var item: Dictionary = DATA[id]
		if item.source == "initial": loadout[item.slot] = id
	return loadout

static func slots() -> Array:
	return initial_loadout().keys()

static func initial_ids() -> Array:
	return initial_loadout().values()

static func reward_ids(items: Dictionary = DATA) -> Array:
	var result := []
	for id in items:
		if items[id].source == "elite": result.append(id)
	return result

static func apply_stats(totals: Dictionary, equipment: Dictionary, items: Dictionary = DATA) -> void:
	for slot in equipment:
		var item: Dictionary = items.get(equipment[slot], {})
		if item.get("slot") != slot: continue
		for stat in item.get("stats", {}):
			totals[stat] = float(totals.get(stat, 0.0)) + float(item.stats[stat])

static func describe(id: String, item: Dictionary) -> Dictionary:
	var fields := {}
	for group in ["stats", "on_damage", "enchant"]:
		for key in item.get(group, {}):
			var value := float(item[group][key])
			if key in ["haste", "slow", "damage_bonus"]: value *= 100
			fields[key] = String.num(value, 3).trim_suffix(".0")
	return {"id":id, "name":item.name, "slot":item.slot, "effect":item.effect.format(fields),
		"detail":item.detail.format(fields), "mark":item.mark}

static func descriptions() -> Array:
	var rows := []
	for id in DATA:
		var row := describe(id, DATA[id])
		row.make_read_only()
		rows.append(row)
	rows.make_read_only()
	return rows
