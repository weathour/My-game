extends RefCounted

const T := preload("res://scripts/ui/chronicle/common/chronicle_theme.gd")
const INTEL := preload("res://scripts/ui/chronicle/pages/chronicle_map_intel.gd")
const MODEL := preload("res://scripts/campaign/party_summary.gd")

static func briefing(state: RefCounted, preparation: bool) -> Dictionary:
	var id: String = state.data.current
	# The menu can be opened at a fork, a story or an unclaimed reward.
	# Only a committed destination (or a single available stage) is definite.
	if not state.data.pending.is_empty() or not state.data.deferred_reward.is_empty(): return {}
	if id not in state.data.available or (not preparation and state.data.available.size() != 1): return {}
	var intel := INTEL.new(state)
	var report: Dictionary = intel.notes.get("battles", {}).get(id, {}).duplicate()
	if report.is_empty(): return {}
	var effect := intel.effect(id)
	if not effect.is_empty(): report.terrain = effect
	report.location = state.nodes[id].name
	report.boss = state.campaign.stages[id].boss_name
	return report

static func _briefing(column: VBoxContainer, report: Dictionary, compact: bool, large: bool) -> void:
	var heading := T.row(column)
	heading.add_child(T.label("下一战", 16 if compact else 20, T.GOLD, true))
	heading.add_child(T.label(report.location, 16 if compact else 20, T.LIGHT, true))
	T.space(heading)
	heading.add_child(T.label("首领  " + report.boss, 14 if compact else 17, T.MUTED))
	for kind in ["terrain", "danger"]:
		var row := T.row(column)
		var points := 14 if compact else 18 if large else 16
		row.add_child(T.label("地势" if kind == "terrain" else "敌情", points, T.GOLD))
		var line := T.label(report[kind], points, T.LIGHT)
		line.name = "party_briefing_" + kind
		row.add_child(line)
	var rule := ColorRect.new()
	rule.custom_minimum_size.y = 1
	rule.color = Color("8d774e8c")
	column.add_child(rule)

static func build(shell: Control, parent: Node) -> void:
	var model: Dictionary = shell.session.party_summary()
	var compact: bool = shell.size.y < 650
	var large: bool = shell.size.x >= 1700 and shell.size.y >= 900
	var panel := T.panel(parent, true, 8 if compact else 16, false)
	panel.name = "party_summary"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := T.box(Color("15261ed1"), Color.TRANSPARENT, 8 if compact else 16)
	style.set_border_width_all(0)
	panel.add_theme_stylebox_override("panel", style)
	var column := T.column(panel)
	column.add_theme_constant_override("separation", 2 if compact else 10 if large else 6)
	var report := briefing(shell.session, shell.page == "preparation")
	if not report.is_empty(): _briefing(column, report, compact, large)
	var heading := T.row(column)
	heading.add_child(T.label("队伍增益", 16 if compact else 18, T.GOLD, true))
	if model.attributes.is_empty():
		column.add_child(T.label("暂无额外属性加成", 15, T.MUTED))
		return
	T.space(heading)
	var details: Button = shell.quiet_action(heading, "查看来源", func():
		var sections: PackedStringArray = []
		for stat in model.attributes: sections.append(MODEL.source_text(stat))
		shell.confirm("加成来源", "\n\n".join(sections), Callable(), false), "party_bonus_sources")
	T.compact_button(details)

	var table := GridContainer.new()
	table.name = "party_attributes"
	table.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	table.columns = 2 if shell.size.x < 1220 else 3
	table.add_theme_constant_override("h_separation", 26 if compact else 64 if large else 36)
	table.add_theme_constant_override("v_separation", 1 if compact else 9 if large else 6)
	column.add_child(table)
	for stat in model.attributes:
		var entry := T.row(table)
		entry.add_theme_constant_override("separation", 8)
		entry.add_child(T.label(stat.title, 14 if compact else 17 if large else 15, T.LIGHT))
		var value := T.label(stat.text, 15 if compact else 18 if large else 16, T.GOLD)
		value.name = "party_bonus_" + stat.key
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		entry.add_child(value)
