extends RefCounted
## Disposable page contents, with focus, scroll and reading state kept across reflow.
var rendered_page := ""
var campaign_id := ""
var terrain: Texture2D
var scroll_memory := {}
var focus_memory := {}

func bind_campaign(campaign: Dictionary) -> bool:
	if campaign_id == campaign.id: return false
	campaign_id = campaign.id
	rendered_page = ""
	scroll_memory.clear()
	focus_memory.clear()
	var path: String = campaign.map_terrain
	terrain = load(path) as Texture2D if not path.is_empty() else null
	return true

func rebuild(shell: Control, build: Callable) -> void:
	var reading_state := {}
	var focus_name := ""
	if not rendered_page.is_empty():
		if shell.page == rendered_page and shell.page in ["event", "optional", "replay"] and is_instance_valid(shell.story_view) and shell.story_view.is_inside_tree():
			reading_state = shell.story_view.reading_state()
		focus_name = _remember(shell)
		if is_instance_valid(shell.route_map): shell.route_view_size = shell.route_map.size
	if is_instance_valid(shell.frame):
		shell.remove_child(shell.frame)
		shell.frame.queue_free()
	shell.story_view = null
	shell.route_map = null
	_create_frame(shell)
	build.call()
	if not reading_state.is_empty() and is_instance_valid(shell.story_view):
		shell.story_view.restore_reading_state(reading_state)
	for scroll in shell.frame.find_children("*", "ScrollContainer", true, false):
		if scroll_memory.get(shell.page, {}).has(str(scroll.name)):
			scroll.set_deferred("scroll_vertical", scroll_memory[shell.page][str(scroll.name)])
	rendered_page = shell.page
	_restore_focus(shell, focus_name)
	for overlay in [shell.enemy_codex, shell.character_sheet, shell.modal]:
		if is_instance_valid(overlay): shell.move_child(overlay, -1)

func _remember(shell: Control) -> String:
	if not is_instance_valid(shell.frame): return ""
	var focus_name := ""
	var focus := shell.get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus) and shell.frame.is_ancestor_of(focus):
		focus_name = str(focus.name)
		focus_memory[rendered_page] = focus_name
	var scrolls := {}
	for scroll in shell.frame.find_children("*", "ScrollContainer", true, false):
		scrolls[str(scroll.name)] = scroll.scroll_vertical
	scroll_memory[rendered_page] = scrolls
	return focus_name if shell.page == rendered_page else focus_memory.get(shell.page, "")

func _create_frame(shell: Control) -> void:
	var frame := Control.new()
	shell.frame = frame
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shell.add_child(frame)
	var background := TextureRect.new()
	background.texture = terrain
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.modulate = Color("899383")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	frame.add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation", 0)
	shell.body = Control.new()
	shell.body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(shell.body)

func _restore_focus(shell: Control, focus_name: String) -> void:
	# Readers and read-only overlays own keyboard input through reflow.
	if shell.page in ["event", "optional", "replay"]: return
	if is_instance_valid(shell.enemy_codex) or is_instance_valid(shell.character_sheet): return
	if not focus_name.is_empty():
		var replacement: Node = shell.frame.find_child(focus_name, true, false)
		if replacement is Control and replacement.focus_mode != Control.FOCUS_NONE:
			shell._focus_control.call_deferred(weakref(replacement))
		return
	for button in shell.body.find_children("*", "Button", true, false):
		if not button.disabled:
			shell._focus_control.call_deferred(weakref(button))
			break
