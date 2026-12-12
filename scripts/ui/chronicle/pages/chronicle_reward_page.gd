extends RefCounted
const LABELS := preload("res://scripts/ui/chronicle/common/chronicle_campaign_labels.gd")
const T := preload("res://scripts/ui/chronicle/common/chronicle_theme.gd")
const CARD := preload("res://scripts/ui/chronicle/pages/chronicle_card.gd")
const DETAILS := preload("res://scripts/ui/chronicle/common/character_detail_projection.gd")
const SUMMARY := preload("res://scripts/campaign/party_summary.gd")
const C := preload("res://scripts/content/combat_catalog.gd")

static func passive_preview(data: Dictionary, id: String) -> String:
	var lines: Array[String] = []
	for row in DETAILS.owned_rows(data, id):
		var gain := float(row.next_delta) if row.owned else float(row.acquisition_delta)
		lines.append("%s  %s" % [row.title, "已达上限" if is_zero_approx(gain) else SUMMARY.amount_text(row.key, gain)])
	return "\n".join(lines)

static func _gain(data: Dictionary, id: String) -> String:
	if not data.owned.has(id): return "新获得 · Lv.%d" % C.entry_level(id)
	var record: Dictionary = data.owned[id]
	return "Lv.%d → %d · %s" % [record.level, record.level + 1, "不复活" if record.dead else "回满"]

# Project selected levels first, exactly as claim_reward does. An unselected
# alternative after the draft is full must not assume a free extra slot.
static func forecast(data: Dictionary, id: String) -> Dictionary:
	var pending: Dictionary = data.pending
	var others: Dictionary = data.owned.duplicate()
	var full: bool = pending.selected.size() == int(pending.picks) and id not in pending.selected
	if not full:
		for picked in pending.selected:
			if picked != id: others[picked] = {"level":_next_level(data, picked)}
	var passive := passive_preview({"owned":others}, id)
	var prefix := "单卡预览" if full else "领取后" if id in pending.selected else "若选此卡"
	var effect: String
	if data.owned.get(id, {}).get("dead", false):
		effect = "升至 Lv.%d，仍然阵亡，持有加成保留" % _next_level(data, id)
	else:
		var level := _next_level(data, id)
		others[id] = {"level":level}
		var stats := C.attributes(id, level, C.owned_bonuses(others), data.equipped)
		var action := "升级回满" if id in data.owned else "新获得"
		effect = "%s   生命 %s   魔法 %s" % [action, DETAILS.number(stats.hp), DETAILS.number(stats.mp)]
	return {"effect":prefix + " · " + effect, "passive":passive}

static func _next_level(data: Dictionary, id: String) -> int:
	return int(data.owned[id].level) + 1 if id in data.owned else C.entry_level(id)

static func build(shell: Control) -> void:
	var state: RefCounted = shell.session
	if state.data.pending.is_empty():
		var empty: VBoxContainer = shell.PAGES.scaffold(shell, "关末战果", "当前没有待领取的战果。")
		shell.action(empty, "返回行军", shell.resume_view, "reward_return", true)
		return
	var pending: Dictionary = state.data.pending
	var final: bool = pending.node == state.campaign.final_stage
	var compact: bool = shell.size.y < 650
	var large: bool = shell.size.x >= 1700 and shell.size.y >= 900
	var column := T.column(T.panel(shell.page_margin(), true, 16 if compact else 28))
	column.add_theme_constant_override("separation", 6 if compact else 12)
	var heading := T.row(column)
	heading.add_child(T.label("章末战果" if final else "关末战果", 29 if compact else 36, T.LIGHT, true))
	heading.add_child(T.label(state.nodes[pending.node].name, 18, T.GOLD))
	T.space(heading)
	var count: int = pending.candidates.size()
	var rule := "%d 选 %d" % [count, pending.picks]
	if pending.extra and not final: rule += "  ·  精英奖励多选 1 张"
	heading.add_child(T.label(rule, 16, T.GOLD))
	shell.quiet_action(heading, "菜单", shell.open_menu, "reward_menu")
	var hint := "再选已获得的人物，升 1 级，保留经验，回满本人的生命与魔法。阵亡者只升级，不复活。"
	hint += LABELS.reward_hint(state, pending.node)
	column.add_child(T.label(hint, 13 if compact else 16 if large else 15, T.MUTED))
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(center)
	var display := T.column(center)
	display.add_theme_constant_override("separation", 10 if compact else 16)
	var deck := T.row(display)
	deck.name = "reward_deck"
	var gap := 8 if compact else 14
	deck.add_theme_constant_override("separation", gap)
	var available: float = shell.size.x - (56 if compact else 88)
	var card_width := minf(floorf((available - (count - 1) * gap) / count), 316)
	var card_height := minf(card_width * 1.32 + (74 if compact else 90), shell.size.y - (286 if compact else 366))
	var info := T.column(display)
	info.add_theme_constant_override("separation", 5)
	var detail_heading := T.row(info)
	var person_name := T.label("", 18 if compact else 22, T.GOLD, true)
	detail_heading.add_child(person_name)
	var gain := T.label("", 14 if compact else 16, T.LIGHT)
	gain.name = "reward_person_gain"
	detail_heading.add_child(gain)
	T.space(detail_heading)
	var detail_button: Button = shell.quiet_action(detail_heading, "人物详情", func(): shell.inspect_character(shell.reward_focus, "abilities"), "reward_details")
	T.compact_button(detail_button)
	var descriptions := T.row(info)
	descriptions.add_theme_constant_override("separation", 12 if compact else 24)
	var labels: Array[Label] = []
	for title in ["前台登场", "后台支援", "持有加成变化"]:
		var block := T.column(descriptions)
		block.add_theme_constant_override("separation", 2)
		block.add_child(T.label(title, 14 if not large else 16, T.GOLD))
		var words := T.paragraph("", T.LIGHT, 13 if compact else 17 if large else 15)
		words.mouse_filter = Control.MOUSE_FILTER_PASS
		words.custom_minimum_size.y = 52 if large else 44
		block.add_child(words)
		labels.append(words)
	labels[0].name = "reward_playstyle_summary"
	labels[1].name = "reward_support_summary"
	labels[2].name = "reward_owned_preview"
	var show_person := func(id: String):
		shell.reward_focus = id
		person_name.text = state.characters[id].name
		var detail := DETAILS.build(state.data, state.characters, id)
		var preview := forecast(state.data, id)
		gain.text = preview.effect
		gain.add_theme_color_override("font_color", Color("ffba9d") if detail.dead else T.LIGHT)
		labels[0].text = str(detail.intro_info.summary)
		labels[0].tooltip_text = str(detail.overview)
		labels[1].text = str(detail.support_info.get("summary", detail.support_state))
		labels[1].tooltip_text = str(detail.support_info.get("trigger", ""))
		labels[2].text = preview.passive
		labels[2].tooltip_text = detail.owned_text
	if shell.reward_focus not in pending.candidates: shell.reward_focus = pending.candidates[0]
	show_person.call(shell.reward_focus)
	for id in pending.candidates:
		var target: String = id
		var person: Dictionary = state.characters[id]
		var card := CARD.new()
		card.name = "reward_card_" + id
		card.compact = compact or card_width < 180
		card.important = person.kind == "重要人物"
		card.fallen = bool(state.data.owned.get(id, {}).get("dead", false))
		card.specialty = DETAILS.CARD_ACTIONS.get(id, person.role)
		card.configure(id, person.name, _gain(state.data, id), "", id in pending.selected, person.get("rarity", "common"))
		card.custom_minimum_size = Vector2(card_width, card_height)
		card.focus_entered.connect(show_person.bind(target))
		card.mouse_entered.connect(show_person.bind(target))
		card.pressed.connect(func():
			shell.reward_focus = target
			if state.select_card(target): shell.render())
		deck.add_child(card)
	var bottom := T.row(column)
	var remaining: int = int(pending.picks) - pending.selected.size()
	bottom.add_child(T.label("已选 %d / %d" % [pending.selected.size(), pending.picks], 19, T.GOLD))
	var names: Array[String] = []
	for id in pending.selected: names.append(state.characters[id].name)
	bottom.add_child(T.label("、".join(names), 14 if compact else 16, T.LIGHT))
	T.space(bottom)
	bottom.add_child(T.label("还可选 %d 张" % remaining if remaining else "再按已选卡可取消", 14, T.MUTED))
	var claim: Button = shell.action(bottom, "确认领取", func():
		if state.claim_reward(): shell.resume_view(true), "reward_claim", true)
	claim.custom_minimum_size.x = 160 if compact else 190
	claim.disabled = remaining != 0
