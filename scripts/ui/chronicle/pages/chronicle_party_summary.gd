extends RefCounted

const T := preload("res://scripts/ui/chronicle/common/chronicle_theme.gd")
const MODEL := preload("res://scripts/campaign/party_summary.gd")

static func build(shell: Control, parent: Node) -> void:
	var model: Dictionary = shell.session.party_summary()
	var panel := T.panel(parent, true, 14, false)
	panel.name = "party_summary"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var column := T.column(panel)
	column.add_theme_constant_override("separation", 10)
	var heading := T.row(column)
	heading.add_child(T.label("队伍增益", 18, T.GOLD, true))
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
	table.columns = 2 if shell.size.x < 1500 else 3
	table.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	table.add_theme_constant_override("h_separation", 26)
	table.add_theme_constant_override("v_separation", 7)
	column.add_child(table)
	for stat in model.attributes:
		var entry := T.row(table)
		entry.add_theme_constant_override("separation", 12)
		entry.add_child(T.label(stat.title, 15, T.LIGHT))
		var value := T.label(stat.text, 16, T.GOLD)
		value.name = "party_bonus_" + stat.key
		value.custom_minimum_size.x = 72
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		entry.add_child(value)
