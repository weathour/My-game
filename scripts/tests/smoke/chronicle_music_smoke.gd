extends SceneTree
## First-chapter allocation, real battle signals, and reversible scene playback.
const SHELL := preload("res://scenes/chronicle/chronicle_shell.tscn")
const CATALOG := preload("res://scripts/audio/music_catalog.gd")
const ROUTING := preload("res://scripts/audio/chronicle_music.gd")
const BGM := preload("res://scripts/audio/music_player.gd")
const STORIES := preload("res://scripts/content/story_catalog.gd")
const RESOLVER := preload("res://scripts/battle/combat_resolver.gd")
const CAMPAIGN_CUES := [
	"final_battle", "stronghold_assault", "gate_battle", "supply_road",
	"preparation", "haunted_skirmish", "enemy_commander", "aftermath",
	"old_streets", "haunted_market", "campaign_road", "tower_approach",
]
var failures := 0
var checks := 0
var complete_routes := 0
var minimum_battles := 100
var maximum_battles := 0
var route_nodes := {}
var story_events := {}

func _init() -> void: call_deferred("run")
func expect(value: bool, message: String) -> void:
	checks += 1
	if not value: failures += 1; push_error(message)
func frames(count: int = 3) -> void:
	for i in count: await process_frame

func run() -> void:
	expect(ProjectSettings.globalize_path("user://").begins_with("/tmp/"), "isolated user data required")
	if failures: quit(1); return
	var allocation_only := "--allocation-only" in OS.get_cmdline_user_args()
	verify_allocation(allocation_only)
	if allocation_only:
		print("CHRONICLE_MUSIC_ALLOCATION ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
		quit(1 if failures else 0)
		return
	if failures: quit(1); return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	root.add_child(viewport)
	var shell := SHELL.instantiate()
	shell.session.directory = "user://chronicle_music/" + str(Time.get_ticks_usec())
	viewport.add_child(shell)
	await frames()
	expect(shell.bgm.current_cue == "title_theme" and CATALOG.info(shell.bgm.current_cue).title == "妖妖梦 ～ Snow or Cherry Petal", "title plays its dedicated Touhou track")
	shell.open_page("world")
	expect(shell.bgm.current_cue == "campaign_road", "world plays Eternal Night")
	shell.session.data.current = "B04"
	shell.open_page("route")
	expect(shell.bgm.current_cue == "haunted_market", "route follows actual current-node segment")
	shell.bgm.restore_playback_position(17.25)
	shell.selected_node = "B18"
	shell.render()
	expect(shell.bgm.current_cue == "haunted_market" and is_equal_approx(shell.bgm.get_saved_playback_position(), 17.25), "inspection and render preserve actual route music and position")
	for utility in ["menu", "settings", "saves", "help", "about"]:
		shell.open_page(utility)
		expect(shell.bgm.current_cue == "haunted_market" and is_equal_approx(shell.bgm.get_saved_playback_position(), 17.25), "utility inherits owning scene: " + utility)
	shell.open_page("route")
	var snapshot: Dictionary = shell.bgm.capture_snapshot()
	shell.open_music()
	expect(shell.music_tracks.size() == 17 and shell.bgm.paused_by_script, "music room lists all 17 Touhou tracks and freezes the scene bed")
	for cue: String in shell.music_tracks:
		shell.play_track(shell.music_tracks.find(cue))
		expect(shell.music_preview.stream != null and not shell.music_preview.stream.loop, "each preview plays a complete song once: " + cue)
	expect(shell.bgm._active.stream.loop, "preview does not mutate scene loop resource")
	shell.music_preview.seek(5.0)
	shell.render()
	shell.open_page("route")
	expect(shell.bgm.capture_snapshot() == snapshot, "music room restores exact cue/position/paused/context snapshot")
	shell.open_music()
	shell.open_page("world")
	expect(shell.bgm.current_cue == "campaign_road" and not shell.bgm.paused_by_script, "another destination discards preview snapshot and resumes its music")
	shell.session.data.completed = ["S01"]
	shell.session.data.current = "B01"
	shell.session.data.available = ["B01"]
	shell.open_page("route")
	shell.bgm.restore_playback_position(12.25)
	snapshot = shell.bgm.capture_snapshot()
	var before := JSON.stringify(shell.session.data)
	expect(shell.open_story_replay("S01"), "completed story replay opens")
	expect(shell.bgm.current_cue == "hero_daily" and not shell.bgm.paused_by_script, "replay opening uses the daily music")
	shell.bgm.restore_playback_position(6.5)
	shell._advance_story_replay("s01_04")
	expect(shell.bgm.current_cue == "hero_daily" and shell.bgm._stinger_cue.is_empty() and is_equal_approx(shell.bgm.stored_playback_position, 6.5), "S01 authored line keeps full-song position with retired departure stinger removed")
	shell.close_story_replay()
	expect(JSON.stringify(shell.session.data) == before, "replay remains read-only")
	expect(shell.bgm.capture_snapshot() == snapshot, "replay closes with exact snapshot")
	shell.open_story_replay("S01")
	shell.session.data.current = "B18"
	shell.close_story_replay()
	expect(shell.bgm.current_cue == "preparation", "changed campaign invalidates replay snapshot")
	for id in ["B15", "B16", "B17", "B18"]: verify_boss_phase(shell, id)
	shell.session.data.current = "B01"
	shell.session.data.available = ["B01"]
	shell.start_battle()
	shell.battle_view.set_physics_process(false)
	expect(shell.bgm.current_cue == "gate_battle" and is_zero_approx(shell.bgm.stored_playback_position), "each battle starts selected full song at zero")
	shell.bgm.restore_playback_position(23.5)
	shell.battle_view.battle._finish("victory")
	shell.battle_view._publish_music_context()
	shell.battle_view.completed.emit(shell.battle_view.battle.result.duplicate(true))
	expect(shell.page == "reward" and shell.bgm.current_cue == "gate_battle" and is_equal_approx(shell.bgm.stored_playback_position, 23.5) and shell.bgm._stinger_cue.is_empty(), "victory result continues battle cue and position without fanfare")
	shell.session.data.pending = {}
	shell.session.data.available = ["B01"]
	shell.start_battle()
	shell.battle_view.set_physics_process(false)
	shell.battle_view.battle.outcome = "failed"
	shell.battle_view._publish_music_context()
	shell.battle_view.failed.emit()
	expect(shell.page == "failure" and shell.bgm.current_cue == "aftermath" and shell.bgm._stinger_cue.is_empty(), "failure immediately selects Evening Primrose")
	shell.session.data.available = ["B01"]
	shell.start_battle()
	shell.battle_view.set_physics_process(false)
	expect(shell.bgm.current_cue == "gate_battle" and is_zero_approx(shell.bgm.stored_playback_position), "retry restarts battle song at zero")
	shell.battle_view.cancelled.emit()
	expect(not shell.bgm.play_stinger("stinger_victory", "results_flow") and shell.bgm._stinger_cue.is_empty(), "obsolete stinger requests cannot recover retired music or result fallback")
	shell.bgm.set_cue("retired-or-unknown")
	expect(shell.bgm.current_cue == "campaign_road", "unknown cue falls back to Eternal Night")
	shell.bgm.restore_snapshot({"cue":"boss_lubu_warform", "position":42.0, "paused":false, "started":true})
	expect(shell.bgm.current_cue == "campaign_road" and is_zero_approx(shell.bgm.stored_playback_position), "retired snapshot falls back freshly without recovering old timeline")
	for id in ["B06", "B15", "B16", "B17"]:
		var event: Dictionary = story_events[id]
		shell._on_story_music_line(str(event.lines[0].id), event, false)
		expect(shell.bgm.current_cue == event.music, "independent postbattle story selects authored new cue: " + id)
	shell._on_story_music_line(str(story_events.B15.lines[0].id), story_events.B15, false)
	shell.bgm.restore_playback_position(8.5)
	shell._on_story_music_line(str(story_events.B16.lines[0].id), story_events.B16, false)
	expect(is_equal_approx(shell.bgm.stored_playback_position, 8.5), "same cue across adjacent story contexts keeps position")
	viewport.queue_free()
	await frames()
	await create_timer(0.12).timeout
	print("CHRONICLE_MUSIC_SMOKE ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(1 if failures else 0)

func verify_allocation(allocation_only: bool = false) -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG.MANIFEST))
	var routes: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/chronicle/route.json"))
	story_events = STORIES.events()
	expect(catalog.soundtrack == "touhou_project" and catalog.cues.size() == 17, "catalog identifies the complete Touhou soundtrack")
	if not allocation_only: expect(CATALOG.chapter_cues().size() == 17, "all 17 Touhou assets exist")
	expect(routes.size() == 36 and ROUTING.NODE_CUES.size() == 36, "all 36 route nodes explicitly mapped")
	for node: Dictionary in routes:
		var id := str(node.id)
		route_nodes[id] = node
		var cue := ROUTING.node_cue(id)
		expect(ROUTING.NODE_CUES.has(id) and CATALOG.has_cue(cue), "explicit soundtrack for node: " + id)
		expect(ROUTING.page_cue("route", id) == ROUTING.ROUTE_SEGMENT_CUES[int(node.segment)], "route uses authoritative segment: " + id)
		for form in [0, 1, 2]: expect(ROUTING.battle_cue(id, form) == cue, "all forms continue the node track: " + id)
		if node.kind == "spring": expect(cue == "rest_spring", "spring uses recovery music: " + id)
	var characters: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/chronicle/character_events.json"))
	for event: Dictionary in story_events.values() + characters.values():
		var cue := str(event.music)
		expect(CATALOG.has_cue(cue), "story starts with an authored track: " + str(event.id))
		for line: Dictionary in event.lines:
			cue = str(line.get("music", cue))
			expect(CATALOG.has_cue(cue) and ROUTING.story_cue(event, line.id) == cue and ROUTING.line_stinger(event, line.id).is_empty(), "story line resolves to its authored track: " + str(line.id))
	var source_hashes := {}
	for metadata: Dictionary in catalog.cues:
		var cue := str(metadata.id)
		expect(CATALOG.has_cue(cue) and not CATALOG.is_one_shot(cue), "catalog full-song loop: " + cue)
		if not allocation_only:
			var path := CATALOG.path(cue)
			expect(ResourceLoader.exists(path) and FileAccess.get_sha256(path) == metadata.render_sha256, "full-song asset matches its measured recording: " + cue)
		expect(not CATALOG.info(cue).has("phase_family"), "no cross-file phase arrangement: " + cue)
		var source: Dictionary = metadata.source
		expect(str(source.sha256).length() == 64 and not source_hashes.has(source.sha256) and str(source.page).ends_with("?p=%d" % int(source.part)), "unique recording and exact source page: " + cue)
		source_hashes[source.sha256] = true
		expect(str(metadata.render_sha256).length() == 64 and metadata.true_peak_dbtp <= -3.9, "render checksum and peak headroom: " + cue)
		expect(str(metadata.work).begins_with("东方") and not str(metadata.composer).is_empty(), "work and composer credited: " + cue)
	expect(ROUTING.page_cue("home", "B01") == "title_theme" and ROUTING.battle_cue("B18", 0) == "final_battle", "the title and final battle have distinct music")
	var pages := {"world":"campaign_road", "preparation":"preparation", "failure":"aftermath", "journal":"campaign_road", "camp":"camp_home"}
	for page: String in pages:
		expect(ROUTING.page_cue(page, "B01") == pages[page], "page allocation: " + page)
	for page in ["menu", "settings", "saves", "help", "about", "music"]:
		expect(ROUTING.page_cue(page, "B01").is_empty(), "utility inherits scene music: " + str(page))
	for page in ["roster", "equipment"]:
		expect(ROUTING.page_cue(page, "B01", "preparation") == "preparation" and ROUTING.page_cue(page, "B01", "route") == "camp_home", "party context: " + page)
	expect(ROUTING.node_cue("unknown") == "campaign_road" and ROUTING.route_cue("unknown") == "campaign_road" and ROUTING.page_cue("unknown", "unknown") == "campaign_road", "routing unknown fallback uses the campaign track")
	expect(STORIES.for_node({"id":"unknown"}).music == "campaign_road", "unproduced story fallback uses the campaign track")
	expect(STORIES.validate().is_empty(), "story and authored music metadata validate")
	walk_route("S01", {}, 0)
	expect(complete_routes == 64 and minimum_battles == 12 and maximum_battles == 15, "all 64 real routes preserve 12–15 battles and invoke all 12 campaign tracks")

func walk_route(id: String, invoked: Dictionary, battles: int) -> void:
	var songs := invoked.duplicate()
	var node: Dictionary = route_nodes[id]
	songs[ROUTING.node_cue(id)] = true
	songs[ROUTING.route_cue(id)] = true
	if node.kind in ["battle", "elite", "boss"]: battles += 1
	if story_events.has(id):
		for line: Dictionary in story_events[id].lines: songs[ROUTING.story_cue(story_events[id], line.id)] = true
	if node.next.is_empty():
		complete_routes += 1
		minimum_battles = mini(minimum_battles, battles)
		maximum_battles = maxi(maximum_battles, battles)
		for cue: String in CAMPAIGN_CUES: expect(songs.has(cue), "full route %d invokes campaign track %s" % [complete_routes, cue])
	else:
		for next: String in node.next: walk_route(next, songs, battles)

func verify_boss_phase(shell: Control, id: String) -> void:
	shell.session.data.current = id
	shell.session.data.available = [id]
	shell.start_battle()
	var view: Control = shell.battle_view
	view.set_physics_process(false)
	view.toggle_pause()
	expect(shell.bgm.paused_by_script, "real battle pause freezes music: " + id)
	view.toggle_pause()
	expect(not shell.bgm.paused_by_script, "real battle resumes music: " + id)
	view.battle.director.elapsed = float(view.battle.director.config.boss_time)
	view.battle.tick(0.0, Vector2.ZERO)
	var found := false
	for enemy in view.battle.enemies:
		if enemy.rank == "boss":
			RESOLVER.hit_enemy(enemy, {"damage":enemy.hp, "slow":0.0, "duration":0.0, "direct":true})
			found = true
	view.battle.tick(1.0 / 60.0, Vector2.ZERO)
	shell.bgm.restore_playback_position(9.0)
	shell.bgm.resume_music()
	var active: AudioStreamPlayer = shell.bgm._active
	view._publish_music_context()
	expect(found and shell.bgm.current_cue == ROUTING.node_cue(id), "actual boss depletion keeps selected song: " + id)
	expect(shell.bgm._active == active and absf(shell.bgm.stored_playback_position - 9.0) < 0.25 and shell.bgm._stinger_cue.is_empty(), "form transition retains same player and timeline without transform overlay: " + id)
	view.battle.outcome = "victory"
	view._publish_music_context()
	expect(shell.bgm.current_cue == ROUTING.node_cue(id) and shell.bgm._stinger_cue.is_empty() and shell.bgm._duck_gain == 1.0, "boss victory continues full song without fanfare: " + id)
	view.cancelled.emit()
