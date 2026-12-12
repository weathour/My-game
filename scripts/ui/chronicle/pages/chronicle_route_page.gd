extends RefCounted
## Route inspection stays in UI state; only the explicit forward action commits a node.
const T := preload("res://scripts/ui/chronicle/common/chronicle_theme.gd")
const INTEL := preload("res://scripts/ui/chronicle/pages/chronicle_map_intel.gd")
const MAP := preload("res://scripts/ui/chronicle/pages/chronicle_route_map.gd")
const LABELS := preload("res://scripts/ui/chronicle/common/chronicle_campaign_labels.gd")

const CHROME := preload("res://scripts/ui/chronicle/common/chronicle_campaign_chrome.gd")
const DETAIL_INK := Color("302d23")
const DETAIL_MUTED := Color("5b5544")

static func build(shell: Control) -> void:
	var slots: Dictionary = CHROME.build(shell, shell.body, "route")
	var context: VBoxContainer = slots.context
	context.add_child(T.label(shell.session.campaign.title + " · " + LABELS.phase(shell.session), CHROME.font_size(25, shell.size, 21), T.LIGHT, true))
	var intel := INTEL.new(shell.session)
	var location := T.label(intel.location, CHROME.font_size(15, shell.size, 14), T.MUTED)
	location.name = "route_frontier"
	context.add_child(location)
	var locator: Button = shell.quiet_action(slots.map_tools, "定位前路", func(): locate_current(shell), "route_current")
	style_map_tool(locator, shell, false)
	var map_region: Control = slots.map
	shell.route_map = MAP.new()
	shell.route_map.name = "CampaignRouteMap"
	shell.route_map.preserve_left_overlay = true
	shell.route_map._previous_view_size = shell.route_view_size
	shell.route_map.session = shell.session
	shell.route_map.intel = intel
	shell.route_map.terrain = shell.page_frame.terrain
	shell.route_map.selected = shell.selected_node
	shell.route_map.scroll_offset = shell.route_scroll
	shell.route_map.offset_changed.connect(func(value: float):
		shell.route_scroll = value
		var direction: int = shell.route_map.frontier_direction()
		locator.text = "← 回前路" if direction < 0 else "回前路 →" if direction > 0 else "定位前路"
		location.text = intel.location if direction == 0 else "远眺中　·　" + intel.location
		location.add_theme_color_override("font_color", T.GOLD if direction else T.MUTED))
	shell.route_map.node_selected.connect(func(id: String): select_node(shell, id))
	map_region.add_child(shell.route_map)
	shell.route_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	build_choices(shell, slots.choices, intel)
	fit_choice_panel(shell, slots)
	build_details(shell, slots.detail, intel)
	build_action(shell, slots.actions, shell.selected_node, MAP.state_for(shell.session, shell.selected_node))

static func build_choices(shell: Control, parent: VBoxContainer, intel: INTEL) -> void:
	parent.add_theme_constant_override("separation", 6)
	if shell.session.data.finished:
		parent.add_child(T.label(intel.headline, CHROME.font_size(21, shell.size, 18), T.LIGHT, true))
		parent.add_child(T.paragraph(intel.report, T.MUTED, CHROME.font_size(14, shell.size, 13)))
		return
	parent.add_child(T.label("待结算" if not shell.session.data.pending.is_empty() else "择路" if intel.fork else "前路", CHROME.font_size(21, shell.size, 18), T.LIGHT, true))
	var ids: Array = shell.session.data.available.duplicate()
	if not shell.session.data.pending.is_empty():
		var pending: Dictionary = shell.session.data.pending
		parent.add_child(T.paragraph(shell.session.nodes[pending.node].name + " · 待选奖励", T.LIGHT, CHROME.font_size(16, shell.size, 14)))
		parent.add_child(T.label("已选 %d / %d" % [pending.selected.size(), pending.picks], CHROME.font_size(14, shell.size, 13), T.GOLD))
		return
	elif shell.session.awaiting_battle_story(): ids = [shell.session.data.current]
	if ids.is_empty():
		parent.add_child(T.label("暂无可前往节点", CHROME.font_size(14, shell.size, 13), T.MUTED))
		return
	if intel.fork:
		var merge: String = intel.notes.get("merges", {}).get(ids[0], "")
		if merge.is_empty():
			merge = "可先战精英，也可直接前往%s。" % shell.session.nodes[ids.back()].name if shell.session.nodes[ids.front()].kind == "elite" else "择一路前往。"
		var outcome := T.paragraph(merge, T.MUTED, CHROME.font_size(14, shell.size, 13))
		outcome.name = "route_merge"
		parent.add_child(outcome)
	for value in ids:
		var id := str(value)
		if not shell.session.nodes.has(id): continue
		var node: Dictionary = shell.session.nodes[id]
		var state := MAP.state_for(shell.session, id)
		var selected: bool = shell.selected_node == id
		var card := Button.new()
		card.name = "route_choice_" + id
		card.custom_minimum_size.y = maxf(90, 105 * page_scale(shell))
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.pressed.connect(func(): select_node(shell, id))
		for key in ["normal", "hover", "pressed", "disabled"]:
			var fill := Color("60352e") if selected or key == "pressed" else Color("354934") if key == "hover" else Color("20372a")
			var surface := T.box(fill, T.GOLD if selected else Color("b6a68444"), 6)
			surface.set_border_width_all(0)
			surface.border_width_left = 3 if selected else 1
			card.add_theme_stylebox_override(key, surface)
		var focus := T.box(Color.TRANSPARENT, Color("d1c8a7"), 0)
		focus.set_border_width_all(1)
		card.add_theme_stylebox_override("focus", focus)
		parent.add_child(card)
		var margin := MarginContainer.new()
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(margin)
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for side in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, int(8 * page_scale(shell)))
		var content := T.column(margin)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_theme_constant_override("separation", int(4 * maxf(1, page_scale(shell))))
		var heading := T.row(content)
		heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
		heading.add_child(kind_icon(node.kind, int(22 * page_scale(shell))))
		var title := T.label(node.name, CHROME.font_size(18, shell.size, 15), T.LIGHT, true)
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.add_child(title)
		var type_name := MAP.kind_label(node.kind) if state == "available" else MAP.state_label(state)
		heading.add_child(T.label(type_name, CHROME.font_size(13, shell.size, 12), T.MUTED))
		var battle: Dictionary = intel.notes.get("battles", {}).get(id, {})
		var brief: String = battle.get("danger", node_summary(node))
		var impact: String = intel.notes.get("consequences", {}).get(id, intel.effect(id))
		if impact.is_empty() and not intel.fork: impact = battle.get("terrain", "")
		if shell.session.awaiting_battle_story():
			brief = "战斗已结束，读完战后剧情再选卡。"
			impact = ""
		var detail := T.paragraph(brief, T.LIGHT, CHROME.font_size(14, shell.size, 12))
		detail.name = "route_danger_" + id
		content.add_child(detail)
		if not impact.is_empty():
			var note := T.paragraph(impact, T.GOLD, CHROME.font_size(14, shell.size, 12))
			note.name = "route_effect_" + id
			content.add_child(note)
		card.tooltip_text = brief + ("\n" + impact if not impact.is_empty() else "")

static func fit_choice_panel(shell: Control, slots: Dictionary) -> void:
	# Absolute campaign regions can shrink to their actual cards without
	# reserving an empty management sidebar beneath the final choice.
	var fit := func():
		if not is_instance_valid(slots.choice_panel): return
		var panel: PanelContainer = slots.choice_panel
		panel.size.y = panel.get_combined_minimum_size().y
		var actions: Control = slots.actions
		actions.position.y = panel.position.y + panel.size.y + 16.0 * shell.size.y / 720.0
	fit.call_deferred()

static func style_map_tool(button: Button, shell: Control, round_tool: bool) -> void:
	var side := 48.0 * page_scale(shell)
	button.custom_minimum_size = Vector2(maxf(78, 101 * page_scale(shell)), maxf(38, side))
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", CHROME.font_size(17, shell.size, 14))
	for key in ["normal", "hover", "pressed"]:
		var style := T.box(Color("354934") if key == "hover" else Color("592e28") if key == "pressed" else Color("17291e"), Color("bcae8899"), 3)
		style.set_border_width_all(1)
		if round_tool: style.set_corner_radius_all(4)
		button.add_theme_stylebox_override(key, style)

static func select_node(shell: Control, id: String) -> void:
	if not shell.session.nodes.has(id): return
	shell.selected_node = id
	reset_detail_scroll(shell)
	shell.render()

static func locate_current(shell: Control) -> void:
	shell.selected_node = shell.session.data.current
	shell.route_scroll = -1.0
	reset_detail_scroll(shell)
	shell.page_frame.focus_memory.erase("route")
	shell.render()

static func reset_detail_scroll(shell: Control) -> void:
	if is_instance_valid(shell.frame):
		var scroll := shell.frame.find_child("route_detail_scroll", true, false) as ScrollContainer
		if scroll != null: scroll.scroll_vertical = 0
	if shell.page_frame.scroll_memory.has("route"): shell.page_frame.scroll_memory.route.erase("route_detail_scroll")

static func build_details(shell: Control, column: VBoxContainer, intel: INTEL) -> void:
	column.add_theme_constant_override("separation", 4)
	var id: String = shell.selected_node
	var node: Dictionary = shell.session.nodes[id]
	var key := MAP.state_for(shell.session, id)
	var metadata := T.row(column)
	var icon := kind_icon(node.kind, int(18 * page_scale(shell)))
	icon.name = "route_detail_icon"
	metadata.add_child(icon)
	metadata.add_theme_constant_override("separation", 6)
	var title := T.label(node.name, CHROME.font_size(21, shell.size, 17), DETAIL_INK, true)
	title.name = "route_node_title"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.tooltip_text = node.name
	metadata.add_child(title)
	var state_label := T.label(MAP.state_label(key), CHROME.font_size(12, shell.size, 12), DETAIL_MUTED)
	state_label.name = "route_node_status"
	metadata.add_child(state_label)
	var scroll := ScrollContainer.new()
	scroll.name = "route_detail_scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	var detail := T.column(scroll)
	detail.add_theme_constant_override("separation", 4)
	var speaker := CHROME.presenter_id(shell)
	var aside := intel.comment(id, speaker, key)
	var line := node_summary(node)
	if not aside.is_empty():
		# The standing portrait already names the speaker on narrow screens.
		line = "「%s」" % aside
		if shell.size.x >= 1160: line = shell.session.characters[speaker].name + "　" + line
	if intel.fork and key == "available" and not aside.is_empty():
		var terrain: String = intel.notes.get("battles", {}).get(id, {}).get("terrain", "")
		if not terrain.is_empty():
			detail.add_child(T.paragraph(terrain, DETAIL_MUTED, CHROME.font_size(14, shell.size, 12)))
	var summary := T.paragraph(line, DETAIL_INK, CHROME.font_size(15, shell.size, 13))
	summary.name = "route_node_summary"
	detail.add_child(summary)
	if key in ["locked", "skipped", "unavailable"]:
		detail.add_child(T.paragraph(state_explanation(key), DETAIL_MUTED, CHROME.font_size(12, shell.size, 12)))
	var effect := "" if key == "completed" else effect_text(shell, id)
	if not effect.is_empty(): detail.add_child(T.paragraph(effect, DETAIL_INK, CHROME.font_size(12, shell.size, 12)))
	var invitations := INTEL.invitations(shell.session, speaker)
	var battle: bool = node.kind in ["battle", "elite", "boss"]
	if invitations.is_empty() and not battle: return
	var tools := T.row(column)
	tools.add_theme_constant_override("separation", 4)
	if battle:
		var enemy: Button = shell.quiet_action(tools, "查看敌情", func(): shell.open_enemy_codex(id), "route_enemy_codex")
		_paper_button(enemy, shell)
	if not invitations.is_empty(): _story_actions(shell, tools, invitations)

static func _story_actions(shell: Control, tools: HBoxContainer, ids: Array[String]) -> void:
	var state: RefCounted = shell.session
	var catalog: Dictionary = state.stories.optional_events()
	# This cursor is transient, like the route pan. Never persist a selection
	# in the story or carry it to another march with overlapping local IDs.
	var cursor_key := "%s/%s/%s" % [state.campaign.id, state.data.reward_seed, state.data.current]
	var saved: Dictionary = shell.get_meta("route_invitation_cursor", {})
	var current := {"index":0}
	if saved.get("key") == cursor_key and saved.get("id") in ids:
		if bool(saved.get("read")) == (saved.id in state.read_optional_stories()):
			current.index = ids.find(saved.id)
	var open := Button.new()
	open.name = "route_invitation"
	open.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	open.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tools.add_child(open)
	_paper_button(open, shell)
	var display := func():
		var id: String = ids[current.index]
		var entry: Dictionary = catalog[id]
		var person: String = state.characters[entry.character_ids.front()].name
		var label := "回顾" if id in state.read_optional_stories() else "续读" if state.data.optional_story_checkpoints.has(id) else "未读"
		open.text = "%s · %s　%s" % [label, person, entry.title]
		open.tooltip_text = open.text + " · " + entry.location
		open.set_meta("story_id", id)
		shell.set_meta("route_invitation_cursor", {"key":cursor_key, "id":id, "read":id in state.read_optional_stories()})
	display.call()
	open.pressed.connect(func():
		var id: String = ids[current.index]
		if id in state.read_optional_stories(): shell.open_story_replay(id, "route")
		else: shell.open_optional_story(id))
	if ids.size() > 1:
		var cycle: Button = shell.quiet_action(tools, "换一则", func():
			current.index = (current.index + 1) % ids.size()
			display.call(), "route_invitation_next")
		_paper_button(cycle, shell)

static func _paper_button(button: Button, shell: Control) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for status in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_color_override("font_color" if status == "normal" else "font_" + status + "_color", DETAIL_INK)
		var fill := Color("b7a47b9c") if status == "hover" or status == "pressed" else Color("b9a68254") if status == "normal" else Color.TRANSPARENT
		var surface := T.box(fill, Color("79694a"), 4)
		surface.set_border_width_all(1 if status == "focus" else 0)
		button.add_theme_stylebox_override(status, surface)
	button.custom_minimum_size.y = maxf(26, 31 * page_scale(shell))
	button.add_theme_font_size_override("font_size", CHROME.font_size(14, shell.size, 12))

static func kind_icon(kind: String, pixels: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = MAP.kind_icon(kind)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2.ONE * pixels
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

static func build_action(shell: Control, parent: Control, id: String, key: String) -> void:
	var action: Button
	if not shell.session.data.pending.is_empty():
		action = shell.action(parent, "完成%s选卡" % shell.session.nodes[shell.session.data.pending.node].name, func(): shell.open_page("reward"), "route_reward", true)
	elif key == "completed":
		if shell.can_replay_story(id):
			action = shell.action(parent, "回顾 · " + shell.session.nodes[id].name, func(): shell.open_story_replay(id), "route_replay", true)
	elif key in ["available", "unavailable"]:
		var node: Dictionary = shell.session.nodes[id]
		var event: bool = node.kind in ["event", "spring"] or shell.session.event_available(id)
		action = shell.action(parent, "暂不可前往" if key == "unavailable" else "前往 · " + node.name, func():
			if shell.session.choose_node(id): shell.open_page("event" if event else "preparation"), "route_forward", true)
		action.disabled = key == "unavailable"
	if action != null:
		style_primary_action(action, shell)
		action.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		action.tooltip_text = action.text

static func effect_text(shell: Control, id: String) -> String:
	return LABELS.completion_hint(shell.session, id, true)

static func state_color(key: String) -> Color:
	if key in ["available", "reward"]: return T.GOLD
	if key == "completed": return Color("acbea4")
	return T.MUTED

static func state_explanation(key: String) -> String:
	return str({"completed":"节点已完成，不能再次领取收益。", "available":"可从这里继续行军。",
		"locked":"尚未到达此节点。", "skipped":"当前行军已选择其他前路，无法再进入。",
		"reward":"请先完成本关选卡，再继续行军。", "unavailable":"此节点尚未开放，暂不可前往。"}.get(key, ""))

static func node_summary(node: Dictionary) -> String:
	var summary := str(node.get("map_summary", "")).strip_edges()
	return str(node.get("summary", "")) if summary.is_empty() else summary

static func page_scale(shell: Control) -> float:
	return minf(shell.size.x / 1280.0, shell.size.y / 720.0)

static func style_primary_action(button: Button, shell: Control) -> void:
	button.custom_minimum_size.y = maxf(42, 48 * page_scale(shell))
	button.add_theme_font_size_override("font_size", CHROME.font_size(16, shell.size, 14))
