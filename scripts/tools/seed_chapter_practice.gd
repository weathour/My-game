extends SceneTree
## Local rehearsal only. Open the shipped preparation panel with a disposable save.
const SHELL := preload("res://scenes/chronicle/chronicle_shell.tscn")
const CAMPAIGN := preload("res://scripts/campaign/campaign_service.gd")
const CONTENT := preload("res://scripts/content/combat_catalog.gd")
const STAGES := preload("res://scripts/content/stage_catalog.gd")

func _init() -> void:
	call_deferred("_run")

func _reject(reason: String) -> void:
	push_error("CHAPTER_PRACTICE_REJECTED " + reason)
	quit(1)

func _fresh_directory(stage: String) -> bool:
	var run := OS.get_environment("MY_GAME_CHAPTER_RUN")
	if run.get_base_dir() != "/tmp" or not run.get_file().match("white-gate-practice." + stage + ".????????"):
		return false
	var homes := {"DATA":"data", "CONFIG":"config", "CACHE":"cache", "STATE":"state"}
	for key in homes:
		if OS.get_environment("XDG_" + key + "_HOME") != run.path_join(homes[key]): return false
	var path := run.path_join("data/godot/app_userdata/survivor_like")
	if ProjectSettings.globalize_path("user://").trim_suffix("/") != path: return false
	var dir := DirAccess.open("/tmp")
	for part in [run.get_file(), "data", "godot", "app_userdata", "survivor_like"]:
		if dir == null or dir.is_link(part) or dir.change_dir(part) != OK: return false
	if dir.is_link(CAMPAIGN.DIRECTORY.get_file()) or dir.dir_exists(CAMPAIGN.DIRECTORY.get_file()): return false
	var marker := run.path_join("seed.once")
	return FileAccess.file_exists(marker) and FileAccess.get_file_as_string(marker) == stage and DirAccess.remove_absolute(marker) == OK

# Walk the current campaign graph, including branches whose destination is not
# the first alternative. No synthetic edges or fake victory results are needed.
func _route(campaign: RefCounted, stage: String) -> Array:
	var first: String = campaign.data.current
	var queue := [first]
	var previous := {first:""}
	while not queue.is_empty():
		var here: String = queue.pop_front()
		if here == stage:
			var path := []
			while here != first:
				here = previous[here]
				path.push_front(here)
			return path
		for next in campaign.nodes[here].next:
			if previous.has(next): continue
			previous[next] = here
			queue.append(next)
	return []

func _seed(campaign: RefCounted, stage: String) -> bool:
	var path := _route(campaign, stage)
	if path.is_empty(): return false
	for id in path:
		if id not in campaign.data.available: return false
		campaign.data.current = id
		campaign.unlock(id)
		campaign.advance(id)
	if stage not in campaign.data.available: return false
	campaign.data.current = stage
	campaign.data.started = true
	campaign.data.reward_seed = 281800 + STAGES.ROUTE_ORDER.find(stage)
	campaign.data.party = ["F11", "N16"]
	# Mirror the chapter encounter probes, with a floor for every authored
	# manual skill. Only ownership is expanded. Route unlocks still own the pool.
	var level := 1 + int(STAGES.ROUTE_ORDER.find(stage) * .6)
	for id in CONTENT.IDS:
		var ready := maxi(level, CONTENT.entry_level(id))
		for ability in CONTENT.definition(id).manual: ready = maxi(ready, ability.unlock_level)
		campaign.data.owned[id] = CONTENT.record(id, ready)
	for id in CONTENT.IDS:
		for stat in ["hp", "mp"]: campaign.data.owned[id][stat] = campaign.resource_max(id, stat)
	return campaign.save_slot("auto")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [1, 2] or args[0] not in STAGES.ROUTE_ORDER or (args.size() == 2 and args[1] != "--check"):
		_reject("stage")
		return
	var stage := args[0]
	if not _fresh_directory(stage):
		_reject("isolation")
		return
	if not _seed(CAMPAIGN.new(), stage):
		_reject("route or save")
		return
	var shell := SHELL.instantiate()
	root.add_child(shell)
	current_scene = shell
	var session: RefCounted = shell.session
	if not session.load_slot("auto") or session.data.current != stage or session.data.owned.size() != CONTENT.IDS.size():
		_reject("load")
		return
	shell.resume_view()
	shell.open_page("preparation")
	if shell.page != "preparation" or shell.find_child("prep_start", true, false) == null:
		_reject("preparation")
		return
	if args.size() == 1: return
	for id in CONTENT.IDS:
		if id != "JIA" and not session.can_reposition_party(id, 0):
			_reject("reserve " + id)
			return
	if not session.assign("N08", 0) or not session.assign("F11", 0):
		_reject("formation")
		return
	shell.start_battle()
	if shell.page != "battle" or not session.in_battle:
		_reject("battle")
		return
	var battle: RefCounted = shell.battle_view.battle
	battle.tick(1.0 / 60.0, Vector2.ZERO)
	if not battle.director.configuration_error.is_empty() or battle.director.config.boss_definition != stage or not battle.outcome.is_empty():
		_reject("encounter")
		return
	print("CHAPTER_PRACTICE_OK ", JSON.stringify({"stage":stage, "owned":session.data.owned.size(),
		"members":battle.members, "level":battle.current().level, "completed":session.data.completed,
		"run":OS.get_environment("MY_GAME_CHAPTER_RUN")}))
	quit()
