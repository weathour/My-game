extends RefCounted
## The two shelves scroll independently. Returning from an encounter keeps both places.
const T := preload("res://scripts/ui/chronicle/common/chronicle_theme.gd")
const PORTRAITS := preload("res://scripts/ui/chronicle/common/chronicle_portraits.gd")

const KINDS := {"object":"器物", "place":"地志", "enemy":"异闻", "custom":"风俗"}

static func build(shell: Control, column: VBoxContainer) -> void:
	var state: RefCounted = shell.session
	var row := T.row(column)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 18 if shell.size.x > 980 else 10)
	var left := T.column(row)
	left.size_flags_stretch_ratio = 1.28
	var right := T.column(row)
	var available: Array = state.available_optional_stories()
	var read: Array = state.read_optional_stories()
	var events: Dictionary = state.stories.optional_events()
	var reading: Dictionary = state.data.get("optional_story_checkpoints", {})
	var heading := T.row(left)
	heading.add_child(T.label("人物故事", 22, T.GOLD, true))
	T.space(heading)
	heading.add_child(T.label("%d 篇未读" % available.size() if available else "暂无新故事", 15, T.MUTED))
	var stories: VBoxContainer = shell.PAGES.scroll_column(left, "journal_scroll")
	if available.is_empty() and read.is_empty():
		stories.add_child(T.paragraph("旅途才刚开始。结识同伴后，再来看看他们在忙什么。"))
	var unread := []
	for id in available:
		if reading.has(id): unread.push_front(id)
		else: unread.append(id)
	for id in unread:
		_story(shell, stories, events[id], false, reading.has(id))
	if not read.is_empty():
		stories.add_child(T.label("再叙旧事", 17, T.GOLD))
		read.reverse()
		for id in read: _story(shell, stories, events[id], true, false)
	_archive(shell, right)
	if state.data.finished: column.add_child(T.label(state.campaign.title + "战役完成 · 全员已返营休整", 18, T.GOLD, true))

static func _story(shell: Control, list: Control, event: Dictionary, was_read: bool, resumable: bool) -> void:
	var id: String = event.id
	var cast: Array = event.conditions.get("owned_all", [])
	var names := PackedStringArray()
	for member in cast:
		if shell.session.characters.has(member): names.append(shell.session.characters[member].name)
	var who := "、".join(names)
	var status := "回顾" if was_read else "续读" if resumable else "未读"
	var button: Button = shell.action(list, "", func():
		if was_read: shell.open_story_replay(id, "journal")
		else: shell.open_optional_story(id), "journal_optional_" + id)
	button.disabled = not was_read and not shell.session.can_read_optional_story()
	button.tooltip_text = "%s · %s · %s" % [who, event.title, status]
	button.accessibility_name = button.tooltip_text
	var height := 92 if shell.size.y < 650 else 112
	button.custom_minimum_size.y = height
	var style := T.box(Color("1b2c24") if was_read else Color("2a3e32"), Color("445643"), 0)
	style.set_border_width_all(0)
	style.border_width_left = 3
	style.border_color = Color("566456") if was_read else T.RED if resumable else T.GOLD
	button.add_theme_stylebox_override("normal", style)
	var band := T.row(button)
	band.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_theme_constant_override("separation", 12)
	if cast:
		var face := TextureRect.new()
		var image := PORTRAITS.texture(cast.front())
		var crop := AtlasTexture.new()
		# Dialogue artwork is tall. Retain the top of the head, including on sheets.
		var edge := minf(image.get_width(), image.get_height())
		crop.atlas = image.atlas if image is AtlasTexture else image
		var start: Vector2 = image.region.position if image is AtlasTexture else Vector2.ZERO
		crop.region = Rect2(start + Vector2((image.get_width() - edge) / 2.0, 0), Vector2.ONE * edge)
		crop.filter_clip = true
		face.texture = crop
		face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.custom_minimum_size.x = height - 14
		band.add_child(face)
	var text := T.column(band)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_theme_constant_override("separation", 1)
	for label: Label in [T.label(who, 15, T.GOLD), T.label(event.title, 19 if height < 100 else 22, T.LIGHT, true), T.label(event.location, 14, T.MUTED)]:
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		text.add_child(label)
	band.add_child(T.label(status + "   ", 15, T.MUTED if was_read else T.GOLD))

static func _archive(shell: Control, right: Control) -> void:
	var state: RefCounted = shell.session
	var links := T.row(right)
	var list: VBoxContainer = shell.PAGES.scroll_column(right, "journal_archive")
	var scroll := list.get_parent() as ScrollContainer
	var stories: Array = shell.replayable_stories()
	_marker(shell, links, list, scroll, "剧情回顾", "replay")
	if stories.is_empty(): list.add_child(T.paragraph("还没有可回顾的剧情。"))
	for id in stories:
		var target: String = id
		_entry(shell, list, state.nodes[id].name, "journal_replay_" + id, func(): shell.open_story_replay(target, "journal"))
	_marker(shell, links, list, scroll, "风物志", "lore")
	var lore: Array = state.available_story_lore()
	if lore.is_empty(): list.add_child(T.paragraph("一路见过的地方与物件，都会记在这里。"))
	for item in lore:
		var target: String = item.id
		_entry(shell, list, str(KINDS.get(item.kind, "异闻")) + "   " + item.title, "journal_lore_" + target, func(): shell.open_story_lore(target))
	_marker(shell, links, list, scroll, "行军记录", "log")
	if state.data.log.is_empty(): list.add_child(T.paragraph("尚未启程。%s的传闻正从%s传来。" % [state.campaign.title, state.campaign.province]))
	for index in state.data.log.size():
		list.add_child(T.paragraph("%02d    %s" % [index + 1, state.data.log[index]], T.INK, 16))

static func _marker(shell: Control, links: Control, list: Control, scroll: ScrollContainer, title: String, key: String) -> void:
	var mark := T.label(title, 18, T.GOLD, true)
	list.add_child(mark)
	var jump: Button = shell.quiet_action(links, title, func():
		scroll.scroll_vertical = roundi(mark.position.y), "archive_" + key)
	jump.size_flags_horizontal = Control.SIZE_EXPAND_FILL

static func _entry(shell: Control, list: Control, title: String, key: String, callback: Callable) -> void:
	var button: Button = shell.quiet_action(list, title, callback, key)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.tooltip_text = title

static func show_lore(shell: Control, column: VBoxContainer) -> void:
	var entries: Array = shell.session.available_story_lore()
	var index := entries.find_custom(func(e: Dictionary): return e.id == shell.reader.lore_entry)
	if index < 0:
		shell.open_page("journal")
		return
	var entry: Dictionary = entries[index]
	var compact := shell.size.y < 650
	var spread := T.row(column)
	spread.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spread.add_theme_constant_override("separation", 18 if compact else 36)
	var plate := TextureRect.new()
	plate.name = "lore_illustration"
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.texture = load(entry.illustration)
	plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plate.size_flags_stretch_ratio = 1.08
	spread.add_child(plate)
	var page := T.column(spread)
	var text: VBoxContainer = shell.PAGES.scroll_column(page, "lore_scroll")
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 12 if compact else 22)
	text.add_child(T.label("%s    ·    %s" % [shell.session.campaign.province, KINDS.get(entry.kind, "异闻")], 17, T.GOLD))
	text.add_child(T.label(entry.title, clampi(roundi(shell.size.y * 0.047), 26, 46), T.LIGHT, true))
	var body := T.paragraph(entry.text, T.INK, clampi(roundi(shell.size.y * 0.028), 19, 29))
	body.name = "lore_body"
	body.add_theme_constant_override("line_spacing", 6 if compact else 12)
	text.add_child(body)
	if entry.get("character_ids", []):
		text.add_child(T.label("相关人物", 16, T.MUTED))
		var people := HFlowContainer.new()
		text.add_child(people)
		for id in entry.character_ids:
			var target: String = id
			shell.quiet_action(people, shell.session.characters[id].name, func(): shell.inspect_character(target, "profile"), "lore_character_" + target)
	var pager := T.row(page)
	var previous: Button = shell.quiet_action(pager, "上一则", shell.open_story_lore.bind(entries[posmod(index - 1, entries.size())].id), "lore_previous")
	T.space(pager)
	pager.add_child(T.label("%d / %d" % [index + 1, entries.size()], 17, T.MUTED))
	T.space(pager)
	var following: Button = shell.quiet_action(pager, "下一则", shell.open_story_lore.bind(entries[(index + 1) % entries.size()].id), "lore_next")
	previous.disabled = entries.size() == 1
	following.disabled = previous.disabled
