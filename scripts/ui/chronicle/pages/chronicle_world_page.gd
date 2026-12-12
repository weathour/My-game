extends RefCounted
## The world is an inspection surface; only its campaign action starts or resumes play.
const T := preload("res://scripts/ui/chronicle/common/chronicle_theme.gd")
const INTEL := preload("res://scripts/ui/chronicle/pages/chronicle_map_intel.gd")
const MAP := preload("res://scripts/ui/chronicle/pages/chronicle_map.gd")
const CHROME := preload("res://scripts/ui/chronicle/common/chronicle_campaign_chrome.gd")
const ROUTE_PAGE := preload("res://scripts/ui/chronicle/pages/chronicle_route_page.gd")
const LABELS := preload("res://scripts/ui/chronicle/common/chronicle_campaign_labels.gd")
const DETAIL_INK := Color("302d23")
const DETAIL_MUTED := Color("5b5544")

static func build(shell: Control) -> void:
	var slots: Dictionary = CHROME.build(shell, shell.body, "world")
	var state: RefCounted = shell.session
	var campaign: Dictionary = state.campaign
	var phase := LABELS.phase(state)
	var intel := INTEL.new(state)
	var victories := 0
	for id in state.data.completed:
		if state.nodes[id].kind in ["battle", "elite", "boss"]: victories += 1
	var context: VBoxContainer = slots.context
	context.add_child(T.label("天下 · " + campaign.title, CHROME.font_size(25, shell.size, 21), T.LIGHT, true))
	context.add_child(T.label("已获同伴 %d　已入池 %d　已过战斗 %d" % [maxi(0, state.data.owned.size() - 1), state.data.pool.size(), victories], CHROME.font_size(14, shell.size, 13), T.MUTED))
	var canvas := MAP.new()
	canvas.name = "CampaignWorldMap"
	canvas.selected = shell.selected_province
	canvas.province_id = campaign.province
	canvas.sites = intel.sites
	slots.map.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.province_selected.connect(func(id: String): shell.selected_province = id; shell.render())
	for value in MAP.LOCATIONS:
		var province := str(value)
		var button: Button = shell.quiet_action(canvas, province, func(): shell.selected_province = province; shell.render(), "province_" + province, province == shell.selected_province)
		button.custom_minimum_size = Vector2(54, 28) * ROUTE_PAGE.page_scale(shell)
		button.add_theme_font_size_override("font_size", CHROME.font_size(13, shell.size, 13))
		button.size = button.custom_minimum_size
		var position_province := func(): button.position = canvas.province_position(province) - button.size / 2
		canvas.resized.connect(position_province)
		position_province.call_deferred()
	var campaign_card: Button = shell.quiet_action(canvas, campaign.title + " · " + phase + "\n" + intel.headline + " · " + campaign_status(state), func(): shell.selected_province = campaign.province; shell.world_tasks_open = true; shell.render(), "world_campaign_card")
	campaign_card.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	campaign_card.tooltip_text = campaign_card.text
	var scale_factor: float = minf(shell.size.x / 1280.0, shell.size.y / 720.0)
	campaign_card.visible = not shell.world_tasks_open
	canvas.callout = campaign_card
	campaign_card.draw.connect(canvas.draw_site)
	for key in ["normal", "hover", "pressed"]:
		var skin := T.box(Color("152a21ed") if key == "normal" else Color("344938"), Color("afa57e9e"), 3)
		if not intel.sites.is_empty(): skin.content_margin_left = 109 * scale_factor
		campaign_card.add_theme_stylebox_override(key, skin)
	campaign_card.add_theme_font_size_override("font_size", CHROME.font_size(15, shell.size, 13))
	# The 13 px reading minimum at 960 makes long chapter names wider
	# than a scaled inset. Reserve their actual width beside the miniature.
	var font := campaign_card.get_theme_font("font")
	var text_width := font.get_multiline_string_size(campaign_card.text, HORIZONTAL_ALIGNMENT_LEFT, -1, campaign_card.get_theme_font_size("font_size")).x
	var inset := campaign_card.get_theme_stylebox("normal").get_minimum_size().x
	campaign_card.custom_minimum_size = Vector2(maxf(290 * scale_factor, ceilf(text_width + inset + 10)), 90 * scale_factor)
	campaign_card.size = campaign_card.custom_minimum_size
	var position_campaign := func():
		var anchor := canvas.province_position(campaign.province) if MAP.LOCATIONS.has(campaign.province) else canvas.size * .5
		var point := anchor + Vector2(18, 116) * scale_factor
		campaign_card.position = Vector2(clampf(point.x, 8, maxf(8, canvas.size.x - campaign_card.size.x - 8)), clampf(point.y, 8, maxf(8, canvas.size.y - campaign_card.size.y - 8)))
		canvas.queue_redraw()
	canvas.resized.connect(position_campaign)
	position_campaign.call_deferred()
	var tasks: Button = shell.quiet_action(slots.map_tools, "任务", func(): shell.world_tasks_open = not shell.world_tasks_open; shell.render(), "world_tasks", shell.world_tasks_open)
	ROUTE_PAGE.style_map_tool(tasks, shell, true)
	slots.choice_panel.visible = shell.world_tasks_open
	if shell.world_tasks_open:
		build_tasks(shell, slots.choices, phase, intel)
		ROUTE_PAGE.fit_choice_panel(shell, slots)
	build_detail(shell, slots.detail, intel)
	if shell.selected_province == campaign.province: build_action(shell, slots.actions)
	elif not state.data.pending.is_empty():
		var resume_reward: Button = shell.action(slots.actions, "完成本关选卡", func(): shell.open_page("reward"), "world_resume_reward", true)
		ROUTE_PAGE.style_primary_action(resume_reward, shell)
	elif state.data.started and not state.data.finished:
		var resume: Button = shell.quiet_action(slots.actions, "返回%s行军" % campaign.title, shell.resume_view, "world_resume")
		ROUTE_PAGE.style_primary_action(resume, shell)

static func build_tasks(shell: Control, parent: VBoxContainer, phase: String, intel: INTEL) -> void:
	var campaign: Dictionary = shell.session.campaign
	var header := T.row(parent)
	header.add_child(T.label("任务", CHROME.font_size(22, shell.size, 18), T.LIGHT, true))
	T.space(header)
	var close: Button = shell.quiet_action(header, "×", func():
		shell.world_tasks_open = false
		shell.render()
		var opener := shell.frame.find_child("world_tasks", true, false) as Button
		if opener != null: shell._focus_control.call_deferred(weakref(opener)), "world_tasks_close")
	close.add_theme_font_size_override("font_size", CHROME.font_size(16, shell.size, 14))
	var button: Button = shell.quiet_action(parent, "%s · %s\n%s" % [campaign.province, campaign.title, phase], func(): shell.selected_province = campaign.province; shell.render(), "world_task_" + campaign.ui_key, shell.selected_province == campaign.province)
	button.custom_minimum_size.y = maxf(58, 76 * ROUTE_PAGE.page_scale(shell))
	button.add_theme_font_size_override("font_size", CHROME.font_size(16, shell.size, 14))
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	parent.add_child(T.paragraph(intel.location, T.MUTED, CHROME.font_size(14, shell.size, 14)))
	if not shell.session.data.pending.is_empty(): parent.add_child(T.label("待完成本关选卡", CHROME.font_size(14, shell.size, 13), T.GOLD))
	elif shell.session.data.finished: parent.add_child(T.label("战役已完成", CHROME.font_size(14, shell.size, 13), T.GOLD))

static func build_detail(shell: Control, parent: VBoxContainer, intel: INTEL) -> void:
	var campaign: Dictionary = shell.session.campaign
	parent.add_theme_constant_override("separation", 5)
	parent.add_child(T.label(shell.selected_province + (" · " + intel.headline if shell.selected_province == campaign.province else ""), CHROME.font_size(23, shell.size, 19), DETAIL_INK, true))
	var scroll := ScrollContainer.new()
	scroll.name = "world_detail_scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.focus_mode = Control.FOCUS_ALL
	parent.add_child(scroll)
	var detail := T.column(scroll)
	detail.add_theme_constant_override("separation", 4)
	if shell.selected_province != campaign.province:
		detail.add_child(T.paragraph("暂无可赴战役。", DETAIL_MUTED, CHROME.font_size(14, shell.size, 14)))
		return
	detail.add_child(T.paragraph(intel.report, DETAIL_INK, CHROME.font_size(14, shell.size, 14)))
	if not shell.session.data.finished: detail.add_child(T.paragraph(intel.location, DETAIL_INK, CHROME.font_size(13, shell.size, 13)))
	if not shell.session.data.pending.is_empty(): detail.add_child(T.label("完成本关选卡后继续行军。", CHROME.font_size(13, shell.size, 13), DETAIL_MUTED))

static func build_action(shell: Control, parent: VBoxContainer) -> void:
	var state: RefCounted = shell.session
	var text: String = "完成选卡" if not state.data.pending.is_empty() else "查看战果" if state.data.finished else "继续行军" if state.data.started else "进入" + state.campaign.title
	var action: Button = shell.action(parent, text, func():
		if not state.data.pending.is_empty(): shell.open_page("reward")
		elif state.data.finished: shell.open_page("journal")
		elif state.data.started: shell.resume_view()
		elif state.begin_campaign(): shell.resume_view(), "world_enter", true)
	ROUTE_PAGE.style_primary_action(action, shell)

static func campaign_status(state: RefCounted) -> String:
	if not state.data.pending.is_empty(): return "待完成选卡"
	if state.awaiting_battle_story(): return "待续剧情"
	if state.data.finished: return "战役告捷"
	var count := 0
	for id in state.data.available:
		if ROUTE_PAGE.MAP.state_for(state, str(id)) == "available": count += 1
	return "前路%d处" % count
