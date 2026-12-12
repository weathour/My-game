extends Control
const JIA_APPEARANCE := preload("res://scripts/content/jia_appearance.gd")
signal quit_confirmed
## Presentation coordinator. Gameplay state lives in CampaignService; combat is a disposable BattleSession.
const HOME := preload("res://scripts/ui/chronicle/pages/chronicle_home_page.gd")
const MENU_NAV := preload("res://scripts/ui/chronicle/common/chronicle_menu_navigation.gd")
const MENU_TEXT := preload("res://scripts/ui/chronicle/common/chronicle_menu_text.gd")
const NAVIGATION := preload("res://scripts/ui/chronicle/common/chronicle_navigation.gd")
const PAGE_FRAME := preload("res://scripts/ui/chronicle/common/chronicle_page_frame.gd")
const STORY_PAGES := preload("res://scripts/ui/chronicle/pages/chronicle_story_pages.gd")
const UTILITY_PAGES := NAVIGATION.UTILITY_PAGES
const STYLE := preload("res://scripts/ui/chronicle/common/chronicle_theme.gd")
const SESSION := preload("res://scripts/campaign/campaign_service.gd")
const WORLD_PAGE := preload("res://scripts/ui/chronicle/pages/chronicle_world_page.gd")
const ROUTE_PAGE := preload("res://scripts/ui/chronicle/pages/chronicle_route_page.gd")
const PAGES := preload("res://scripts/ui/chronicle/pages/chronicle_pages.gd")
const BATTLE := preload("res://scripts/ui/chronicle/battle/battle_view.gd")
const EMMA := preload("res://assets/ui/chronicle/emma.png")
const MUSIC_PREVIEW := preload("res://scripts/ui/chronicle/common/music_room_preview.gd")
const BGM := preload("res://scripts/audio/music_player.gd")
const MUSIC_CONTEXT := preload("res://scripts/audio/chronicle_music.gd")
const MUSIC := preload("res://scripts/audio/music_catalog.gd")
const CODEX := preload("res://scripts/ui/chronicle/pages/enemy_codex.gd")
const CONFIRMATION := preload("res://scripts/ui/chronicle/common/chronicle_confirmation.gd")
const CHARACTER_SHEET := preload("res://scripts/ui/chronicle/pages/chronicle_character_sheet.gd")

var session: RefCounted = SESSION.new()
var battle_script: Script = BATTLE
var page := "home"
var navigation := NAVIGATION.new()
var page_frame := PAGE_FRAME.new()
var reader := STORY_PAGES.new(self)
var navigation_contexts: Dictionary:
	get: return navigation.contexts
var quit_callback: Callable
var previous_page: String:
	get: return navigation.previous_page
var selected_province := ""
var world_tasks_open := false
var selected_node := ""
var selected_character := "JIA"
var roster_filter := "owned"
var reward_focus := ""
var party_return: String:
	get: return navigation.party_return
var enemy_codex: Control
var character_sheet: Control
var character_sheet_opener: WeakRef
var character_sheet_opener_name := ""
var character_sheet_origin := ""
var search_text := ""
var body: Control
var frame: Control
var modal: CONFIRMATION
var status: Label
var battle_view: Control
var _battle_victory_saved := false
var _battle_victory_presented := false
var _battle_save_error := ""
var story_view: Control
var route_map: Control
var route_scroll := -1.0
var route_view_size := Vector2.ZERO
var replay_event: String:
	get: return reader.replay_event
var replay_line: String:
	get: return reader.replay_line
var bgm: AudioStreamPlayer
var music_preview: MUSIC_PREVIEW
var music_index := 0
var _render_queued := false
var music_tracks: Array[String] = []
var _preview_snapshot := {}
var _return_music_snapshot := {}
var _last_story_music_line := ""
var _battle_music_outcome := ""

func _ready() -> void:
	theme = STYLE.make_theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	session.problem.connect(_on_session_problem)
	bgm = BGM.new()
	bgm.name = "ChronicleMusic"
	bgm.initial_cue = MUSIC_CONTEXT.page_cue("home", "")
	bgm.context_id = "page:home"
	add_child(bgm)
	resized.connect(queue_render)
	render()

func queue_render() -> void:
	if _render_queued or page == "battle": return
	_render_queued = true
	render.call_deferred()

func open_page(value: String) -> void:
	_change_page(value, false)

func _change_page(value: String, returning: bool) -> void:
	if page == "battle": return
	if value in UTILITY_PAGES and value != page and not returning: _capture_navigation(value)
	PAGES.PARTY.cancel_interaction(self)
	if is_instance_valid(character_sheet): close_character_sheet(false)
	if page == "music" and value != "music": close_music()
	if page == "replay" and value != "replay":
		if value == reader.replay_return: _return_music_snapshot = reader.replay_snapshot
		reader.clear()
	navigation.enter(page, value)
	page = value
	_sync_page_music()
	render()

func resume() -> void:
	if not session.read_slot("auto").is_empty() and not session.load_slot("auto"): return
	resume_view(true)

func resume_view(enter_event: bool = false) -> void:
	PAGES.PARTY.cancel_interaction(self)
	if is_instance_valid(character_sheet): close_character_sheet(false)
	reader.clear()
	route_scroll = -1.0
	selected_node = session.data.current
	page = navigation.resume_destination(session, enter_event)
	_sync_page_music()
	render()

func render() -> void:
	_render_queued = false
	if not is_inside_tree() or page == "battle": return
	if page_frame.bind_campaign(session.campaign):
		selected_province = session.campaign.province
		selected_node = session.data.current
		route_scroll = -1.0
		route_view_size = Vector2.ZERO
		world_tasks_open = false
	page_frame.rebuild(self, _build_page)

func _build_page() -> void:
	match page:
		"home": HOME.build(self)
		"world": WORLD_PAGE.build(self)
		"route": ROUTE_PAGE.build(self)
		_: PAGES.build(self, page)

func open_optional_story(id: String) -> bool:
	return reader.open_optional(id)

func open_story_lore(id: String) -> bool:
	return reader.open_lore(id)

func can_replay_story(id: String) -> bool:
	return reader.can_replay(id)

func replayable_stories() -> Array[String]:
	return reader.replayable_stories()

func open_story_replay(id: String, return_page: String = "route") -> bool:
	return reader.open_replay(id, return_page)

func close_story_replay() -> void:
	reader.close_replay()

func _advance_story(line: String) -> void:
	reader.advance_scene(line, false)

func _advance_optional_story(line: String) -> void:
	reader.advance_scene(line, true)

func _advance_story_replay(line: String) -> void:
	reader.advance_replay(line)

func _on_session_problem(message: String) -> void:
	if page == "battle" and is_instance_valid(battle_view) and battle_view.battle.outcome == "victory":
		_battle_save_error = message
	elif page in ["event", "optional"] and is_instance_valid(story_view) and story_view.is_inside_tree():
		story_view.show_error(message)
	else:
		show_notice(message)

func quiet_action(parent: Node, title: String, callback: Callable, id: String, selected: bool = false) -> Button:
	var button := STYLE.quiet_button(title, callback, selected)
	button.name = id
	parent.add_child(button)
	return button

func inspect_character(id: String, tab: String = "abilities") -> void:
	if page == "battle" or not session.characters.has(id): return
	if is_instance_valid(enemy_codex) or is_instance_valid(modal): return
	PAGES.PARTY.cancel_interaction(self)
	selected_character = id
	if is_instance_valid(character_sheet):
		character_sheet.show_character(id, tab)
		return
	var focused := get_viewport().gui_get_focus_owner()
	character_sheet_opener = weakref(focused) if is_instance_valid(focused) else null
	character_sheet_opener_name = str(focused.name) if is_instance_valid(focused) and is_instance_valid(frame) and frame.is_ancestor_of(focused) else ""
	character_sheet_origin = page
	var return_label := str({"route":"返回行军", "world":"返回天下", "roster":"返回整备", "preparation":"返回出战整备"}.get(page, "关闭"))
	character_sheet = CHARACTER_SHEET.new()
	character_sheet.name = "CharacterInspection"
	character_sheet.z_index = 30
	character_sheet.theme = STYLE.make_theme()
	character_sheet.setup(session, id, tab, return_label, JIA_APPEARANCE.for_scene(session.data, page))
	character_sheet.closed.connect(func(): close_character_sheet())
	add_child(character_sheet)
	character_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func close_character_sheet(restore_focus: bool = true) -> void:
	if not is_instance_valid(character_sheet): return
	var opener := character_sheet_opener
	var opener_name := character_sheet_opener_name
	var origin := character_sheet_origin
	remove_child(character_sheet)
	character_sheet.queue_free()
	character_sheet = null
	character_sheet_opener = null
	character_sheet_opener_name = ""
	character_sheet_origin = ""
	if restore_focus: _restore_overlay_focus.call_deferred(opener, opener_name, origin)

func _restore_overlay_focus(reference: WeakRef, opener_name: String, origin: String) -> void:
	if page != origin or is_instance_valid(character_sheet) or is_instance_valid(enemy_codex) or not is_instance_valid(frame): return
	var target: Variant = reference.get_ref() if reference != null else null
	if not is_instance_valid(target) or not target.is_inside_tree() or not frame.is_ancestor_of(target):
		target = frame.find_child(opener_name, true, false) if not opener_name.is_empty() else null
	if is_instance_valid(target) and target is Control: _focus_control(weakref(target))

func open_enemy_codex(stage_id: String = "") -> void:
	if is_instance_valid(enemy_codex): return
	var focused := get_viewport().gui_get_focus_owner()
	var opener: WeakRef = weakref(focused) if is_instance_valid(focused) else null
	var opener_name := str(focused.name) if is_instance_valid(focused) and frame.is_ancestor_of(focused) else ""
	var opener_page := page
	enemy_codex = CODEX.new(session.campaign.stages)
	enemy_codex.stage_id = stage_id
	enemy_codex.z_index = 30
	enemy_codex.theme = STYLE.make_theme()
	enemy_codex.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(enemy_codex)
	enemy_codex.closed.connect(func():
		if is_instance_valid(enemy_codex):
			enemy_codex.queue_free()
			enemy_codex = null
		_restore_overlay_focus.call_deferred(opener, opener_name, opener_page))

func open_menu() -> void:
	navigation.menu_return = page
	open_page("menu")

func action(parent: Node, title: String, callback: Callable, id: String, primary: bool = false) -> Button:
	var button := STYLE.button(title, callback, primary)
	button.name = id
	parent.add_child(button)
	if size.y < 650: STYLE.compact_button(button)
	return button

func page_margin() -> MarginContainer:
	var margin := MarginContainer.new()
	body.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 10 if size.y < 650 else 16)
	return margin

func portrait(parent: Control, width: float, bottom: float = 0.0) -> TextureRect:
	var art := TextureRect.new()
	art.texture = EMMA
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	art.offset_left = -12
	art.offset_right = width
	art.offset_top = 0
	art.offset_bottom = bottom
	return art

func new_campaign() -> void:
	confirm("重新开始行军？", "自动续档将回到贾苇索独自启程。另存的手动档保留。", func():
		if session.reset() and session.begin_campaign(): resume_view())

func readable_save_slots() -> Array[String]:
	var result: Array[String] = []
	for slot in ["auto", "1", "2", "3"]:
		if not session.read_slot(slot).is_empty(): result.append(slot)
	return result

func _capture_navigation(destination: String) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	var opener := str(focus.name) if is_instance_valid(focus) and is_instance_valid(frame) and frame.is_ancestor_of(focus) else ""
	navigation.capture(page, destination, session.data.started, opener)

func saves_read_only() -> bool:
	return navigation.saves_read_only(page, session.data.started)

func return_from_utility() -> void:
	var context := navigation.pop_utility(page)
	if context.is_empty():
		open_page(previous_page)
		return
	_change_page(context.return_page, true)
	if context.opener_name.is_empty(): return
	var opener := frame.find_child(context.opener_name, true, false)
	if opener is Control: _focus_control.call_deferred(weakref(opener))

func request_quit() -> void:
	confirm(MENU_TEXT.text("exit", "title"), MENU_TEXT.text("exit", "body"), _perform_quit, true, true, MENU_TEXT.text("exit", "confirm"), MENU_TEXT.text("exit", "cancel"))
	modal.name = "QuitConfirmation"
	MENU_NAV.wire([[modal.find_child("modal_confirm", true, false), modal.find_child("modal_cancel", true, false)]])

func _perform_quit() -> void:
	quit_confirmed.emit()
	if quit_callback.is_valid(): quit_callback.call()
	else: get_tree().quit()

func close_modal() -> void:
	if is_instance_valid(modal): modal.dismiss()
	modal = null

func start_battle() -> void:
	PAGES.PARTY.cancel_interaction(self)
	var request: Dictionary = session.start_battle()
	if request.is_empty(): return
	page = "battle"
	_battle_victory_saved = false
	_battle_victory_presented = false
	_battle_save_error = ""
	_battle_music_outcome = ""
	bgm.context_id = "battle:" + str(request.node.id)
	bgm.restart_cue(MUSIC_CONTEXT.node_cue(str(request.node.id)))
	frame.hide()
	battle_view = battle_script.new()
	battle_view.setup(request, session.characters)
	if battle_view.has_signal("music_context_changed"): battle_view.music_context_changed.connect(_on_battle_music_context)
	battle_view.music_duck.connect(bgm.set_combat_mix_gain)
	battle_view.completed.connect(finish_battle)
	battle_view.victory_presented.connect(_show_battle_outcome)
	battle_view.failed.connect(func():
		close_battle()
		session.abandon_battle()
		open_page("failure"))
	battle_view.cancelled.connect(func():
		close_battle()
		session.abandon_battle()
		resume_view())
	add_child(battle_view)

func finish_battle(result: Dictionary) -> void:
	if not _battle_victory_saved:
		_battle_save_error = ""
		_battle_victory_saved = session.complete_battle(result)
	if _battle_victory_presented: _show_battle_outcome()

func _show_battle_outcome() -> void:
	_battle_victory_presented = true
	if _battle_victory_saved:
		close_battle()
		resume_view()
	else:
		battle_view.show_save_retry(_battle_save_error)

func close_battle() -> void:
	bgm.set_combat_mix_gain(1.0)
	if is_instance_valid(battle_view):
		remove_child(battle_view)
		battle_view.queue_free()
	page = "route"
	frame.show()
	bgm.resume_music()

func show_notice(message: String) -> void:
	confirm("行军提示", message, Callable(), false)

func confirm(title: String, message: String, callback: Callable, cancellable: bool = true, default_cancel: bool = false, confirm_label: String = "", cancel_label: String = "") -> void:
	if is_instance_valid(modal): close_modal()
	modal = CONFIRMATION.new()
	add_child(modal)
	modal.setup(self, title, message, callback, cancellable, default_cancel, confirm_label, cancel_label)

func _focus_control(reference: WeakRef) -> void:
	var control: Variant = reference.get_ref()
	if is_instance_valid(control) and control is Control and control.is_inside_tree() and control.is_visible_in_tree():
		if is_instance_valid(character_sheet) and not character_sheet.is_ancestor_of(control): return
		control.grab_focus()

func open_music() -> void:
	if page == "music": return
	music_tracks = MUSIC.chapter_cues()
	if music_tracks.is_empty(): return
	_capture_navigation("music")
	navigation.enter(page, "music")
	_preview_snapshot = _music_snapshot(page)
	bgm.cancel_stinger()
	bgm.pause_music()
	music_preview = MUSIC_PREVIEW.new()
	add_child(music_preview)
	music_preview.finished.connect(render)
	page = "music"
	play_track(music_index)

func play_track(index: int) -> void:
	if not is_instance_valid(music_preview) or music_tracks.is_empty(): return
	var next_index := posmod(index, music_tracks.size())
	if not music_preview.play_recording(MUSIC.path(music_tracks[next_index])):
		show_notice("这首配乐暂时无法读取。")
		return
	music_index = next_index
	render()

func close_music() -> void:
	if is_instance_valid(music_preview):
		music_preview.stop()
		music_preview.queue_free()
		music_preview = null
	_return_music_snapshot = _preview_snapshot
	_preview_snapshot = {}

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if is_instance_valid(enemy_codex) or is_instance_valid(character_sheet): return # Overlays own Escape while open.
	if page == "battle" and not is_instance_valid(modal): return
	if event.keycode == KEY_ESCAPE:
		if is_instance_valid(modal):
			close_modal()
		elif page != "battle":
			if page == "home": request_quit()
			elif page in UTILITY_PAGES: return_from_utility()
			elif page == "reward": show_notice("请完成本关选卡；也可以保存行军档，稍后继续同一组候选。")
			elif page == "replay": close_story_replay()
			elif page == "optional": open_page(reader.optional_return)
			else: open_page(navigation.back_destination(page))
		get_viewport().set_input_as_handled()

func _session_music_key() -> String:
	return JSON.stringify(session.data)

func _music_snapshot(return_page: String) -> Dictionary:
	return {"playback":bgm.capture_snapshot(), "session":_session_music_key(), "page":return_page}

func _sync_page_music() -> void:
	if not _return_music_snapshot.is_empty():
		var saved := _return_music_snapshot
		_return_music_snapshot = {}
		if saved.get("session") == _session_music_key() and saved.get("page") == page:
			bgm.restore_snapshot(saved.playback)
			return
		bgm.resume_music()
	if page in ["music", "replay", "event", "optional", "battle"]: return
	_last_story_music_line = ""
	var cue := MUSIC_CONTEXT.page_cue(page, str(session.data.current), "preparation" if navigation.party_preparation else previous_page)
	if cue.is_empty(): return
	_apply_music("page:" + page, cue)

func _apply_music(context: String, cue: String) -> void:
	var changed: bool = bgm.context_id != context
	if changed:
		bgm.cancel_stinger()
		bgm.context_id = context
	bgm.set_cue(cue)
	if changed: bgm.resume_music()

func _on_story_music_line(line: String, event: Dictionary, replay: bool) -> void:
	var id := str(event.get("id", ""))
	_apply_music(("replay:" if replay else "story:") + id, MUSIC_CONTEXT.story_cue(event, line))
	var key := ("replay:" if replay else "story:") + id + ":" + line
	if key == _last_story_music_line: return
	_last_story_music_line = key
	var cue := MUSIC_CONTEXT.line_stinger(event, line)
	if not cue.is_empty(): bgm.play_stinger(cue)

func _on_battle_music_context(id: String, form_index: int, paused: bool, outcome: String) -> void:
	if page != "battle": return
	if paused: bgm.pause_music()
	else: bgm.resume_music()
	if not outcome.is_empty():
		if outcome == _battle_music_outcome: return
		_battle_music_outcome = outcome
		bgm.context_id = "result:" + id
		bgm.cancel_stinger()
		if outcome == "failed": bgm.set_cue("aftermath")
		return
	# Full-song battle playback is independent of Boss form changes.
	var cue := MUSIC_CONTEXT.battle_cue(id, form_index)
	if cue != bgm.current_cue: bgm.set_cue(cue)
