extends RefCounted
## One reader per shell. Campaign scenes commit checkpoints, replays never do.
const APPEARANCE := preload("res://scripts/content/jia_appearance.gd")
const READER := preload("res://scripts/ui/chronicle/story/chronicle_story_view.gd")
const LABELS := preload("res://scripts/ui/chronicle/common/chronicle_campaign_labels.gd")
const STYLE := preload("res://scripts/ui/chronicle/common/chronicle_theme.gd")
const MUSIC := preload("res://scripts/audio/chronicle_music.gd")

var shell: Control
var optional_event := ""
var optional_return := "journal"
var lore_entry := ""
var replay_event := ""
var replay_line := ""
var replay_return := "route"
var replay_snapshot := {}

func _init(owner: Control) -> void:
	shell = owner

func content(id: String, replay: bool = false) -> Dictionary:
	var event: Dictionary = shell.session.story_event(id, replay)
	# This extra presentation field never enters the saved story context.
	event.jia_appearance = APPEARANCE.for_story(event)
	return event

func _mount(name: String, event: Dictionary, line: String, advance: Callable, leave: Callable, replay: bool = false) -> void:
	var reader := READER.new()
	shell.story_view = reader
	reader.name = name
	reader.setup(event, line)
	reader.line_presented.connect(shell._on_story_music_line.bind(event, replay))
	reader.advance_requested.connect(advance)
	reader.leave_requested.connect(leave)
	shell.body.add_child(reader)
	shell._apply_music(("replay:" if replay else "story:") + str(event.id), MUSIC.story_cue(event, line))

func open_optional(id: String) -> bool:
	if shell.page == "battle" or not shell.session.can_read_optional_story() or not shell.session.optional_story_available(id):
		return false
	optional_event = id
	optional_return = "route" if shell.page == "route" else "journal"
	shell.open_page("optional")
	return true

func open_lore(id: String) -> bool:
	if shell.page == "battle" or shell.session.in_battle: return false
	for entry in shell.session.available_story_lore():
		if entry.id == id:
			lore_entry = id
			shell.open_page("lore")
			return true
	return false

func build_scene(optional: bool) -> void:
	var state: RefCounted = shell.session
	var id: String = optional_event if optional else state.data.current
	if optional:
		if not state.can_read_optional_story() or not state.optional_story_available(id):
			shell.open_page(optional_return)
			return
	elif not state.data.pending.is_empty() or id not in state.data.available or not state.event_available(id):
		shell.page = "reward" if not state.data.pending.is_empty() else "route"
		shell.queue_render()
		return
	var event := content(id)
	var checkpoint: Dictionary = state.data.get("story_checkpoint", {})
	if optional:
		event.return_label = "返回见闻" if optional_return == "journal" else "返回路线"
		event.finish_label = "读完"
		var saved_line: String = state.data.get("optional_story_checkpoints", {}).get(id, "")
		checkpoint = {} if saved_line.is_empty() else {"event":id, "line":saved_line}
	else:
		var hint := LABELS.completion_hint(state, id, false)
		if not hint.is_empty(): event.completion_hint = hint
		if state.nodes[id].kind == "spring": event.finish_label = "饮泉休整"
	var line: String = shell.session.stories.line_id(event, checkpoint)
	var origin := optional_return if optional else "route"
	if checkpoint != {"event":id, "line":line} or not state.data.get("story_contexts", {}).has(id):
		if not _save_checkpoint(id, line, optional):
			_save_error(origin)
			return
	_mount("OptionalStory" if optional else "CampaignStory", event, line,
		advance_scene.bind(optional), shell.open_page.bind(origin))

func _save_checkpoint(id: String, line: String, optional: bool) -> bool:
	if optional: return shell.session.save_optional_story_checkpoint(id, line)
	return shell.session.save_story_checkpoint(id, line)

func _save_error(origin: String) -> void:
	var column := STYLE.column(STYLE.panel(shell.page_margin(), false, 22))
	column.add_child(STYLE.paragraph("未能保存阅读位置，请重试。", STYLE.INK, 18))
	shell.action(column, "重试", shell.render, "story_entry_retry", true)
	shell.quiet_action(column, "返回见闻" if origin == "journal" else "返回路线", shell.open_page.bind(origin), "story_entry_back")

func advance_scene(line: String, optional: bool) -> void:
	if shell.page != ("optional" if optional else "event") or not is_instance_valid(shell.story_view): return
	var reader: Control = shell.story_view
	var state: RefCounted = shell.session
	var id: String = optional_event if optional else state.data.current
	reader.set_busy(true)
	if line.is_empty():
		var completed: bool = state.complete_optional_story(id) if optional else state.resolve_event()
		if not completed: reader.show_error("未能保存本次结果，请重试。")
		elif optional: shell.open_page(optional_return)
		else: shell.resume_view()
		return
	if not shell.session.stories.has_line(content(id), line):
		reader.show_error("未找到这段对白，请返回见闻后重试。" if optional and optional_return == "journal" else "未找到这段对白，请返回路线后重试。")
		return
	if _save_checkpoint(id, line, optional): reader.show_line(line)
	else: reader.show_error("未能保存阅读位置，请重试。")

func can_replay(id: String) -> bool:
	var state: RefCounted = shell.session
	if shell.page == "battle" or state.in_battle: return false
	if id in state.read_optional_stories(): return shell.session.stories.optional_events().has(id)
	if id not in state.data.completed or not state.nodes.has(id) or not shell.session.stories.has_event(id): return false
	return state.is_story_node(id)

func replayable_stories() -> Array[String]:
	var result: Array[String] = []
	for id in shell.session.data.completed:
		if can_replay(id) and id not in result: result.append(id)
	return result

func open_replay(id: String, return_page: String) -> bool:
	if not can_replay(id): return false
	replay_snapshot = shell._music_snapshot(return_page)
	shell._last_story_music_line = ""
	replay_event = id
	replay_line = shell.session.stories.line_id(content(id, true))
	replay_return = "journal" if return_page == "journal" else "route"
	shell.open_page("replay")
	return true

func build_replay() -> void:
	if not can_replay(replay_event):
		close_replay()
		return
	var event := content(replay_event, true)
	event.replay = true
	event.return_label = "返回见闻" if replay_return == "journal" else "返回路线"
	_mount("CampaignStoryReplay", event, replay_line, advance_replay, close_replay, true)

func advance_replay(line: String) -> void:
	if shell.page != "replay" or not is_instance_valid(shell.story_view): return
	if not can_replay(replay_event) or line.is_empty():
		close_replay()
		return
	if not shell.session.stories.has_line(content(replay_event, true), line):
		shell.story_view.show_error("未找到这段对白，请结束回顾后重试。")
		return
	replay_line = line
	shell.story_view.show_line(line)

func close_replay() -> void:
	if shell.page == "replay": shell.open_page(replay_return)

func clear() -> void:
	shell._last_story_music_line = ""
	replay_snapshot = {}
	replay_event = ""
	replay_line = ""
	replay_return = "route"
