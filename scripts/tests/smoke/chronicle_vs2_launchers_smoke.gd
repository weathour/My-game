extends SceneTree
const CAMPAIGN := preload("res://scripts/campaign/campaign_service.gd")
const CONTENT := preload("res://scripts/content/combat_catalog.gd")
const BATTLE := preload("res://scripts/battle/battle_session.gd")
const CORE := ["F02", "F03", "F08", "JIA", "M03", "M04"]
const LAUNCHER := "res://scripts/tools/launch_vertical_slice.sh"
const OUTPUT := "my-game/playtest-vertical-slice"
const EXPECTED := {"B12":["JIA", "M04", "F08"], "B18":["JIA", "M03", "F02"]}
var checks := 0
var failures := 0

func _init() -> void: call_deferred("run")

func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func snapshot(dir: String) -> Dictionary:
	var files := {}
	for entry in DirAccess.get_files_at(dir):
		var path := dir.path_join(entry)
		files[entry] = {"hash":FileAccess.get_sha256(path), "modified":FileAccess.get_modified_time(path)}
	return files

func run() -> void:
	var formal := ProjectSettings.globalize_path(CAMPAIGN.DIRECTORY)
	expect(formal.begins_with("/tmp/"), "launcher smoke uses a sacrificial formal save directory")
	if failures: quit(1); return
	var formal_state := CAMPAIGN.new()
	expect(formal_state.begin_campaign() and formal_state.save_slot("1"), "sacrificial formal autosave and slot exist")
	var original := snapshot(formal)
	expect(not original.is_empty(), "formal snapshot is nonempty")
	var harness := ProjectSettings.globalize_path("user://vs2-launcher-check")
	for stage in EXPECTED:
		var stdout := []
		var code := OS.execute("/usr/bin/env", ["XDG_STATE_HOME=" + harness, "GODOT_BIN=" + OS.get_executable_path(),
			ProjectSettings.globalize_path(LAUNCHER), stage, "--headless", "--quit-after", "5"], stdout, true)
		var output := "\n".join(PackedStringArray(stdout))
		expect(code == 0 and output.contains("VERTICAL_SLICE_BOOTSTRAP_OK stage=" + stage), "real launcher boots " + stage + " " + output)
		expect(snapshot(formal) == original, "launcher boot writes nothing to the inherited formal data folder " + stage)
		var stage_root := harness.path_join(OUTPUT).path_join(stage)
		var runs := DirAccess.get_directories_at(stage_root)
		expect(runs.size() == 1, "fresh per-stage state container " + stage)
		if runs.size() != 1: continue
		var run_dir := stage_root.path_join(runs[0])
		var render_log := FileAccess.get_file_as_string(run_dir.path_join("godot.log"))
		expect(render_log.contains("Godot Engine") and not render_log.contains("ERROR:"), "production main scene starts cleanly " + stage)
		var checkpoint := CAMPAIGN.new()
		checkpoint.directory = run_dir.path_join("data/godot/app_userdata/survivor_like/chronicle_campaign_v1")
		expect(checkpoint.load_slot("auto"), "production loader accepts seeded autosave " + stage)
		var owned: Array = checkpoint.data.owned.keys()
		owned.sort()
		expect(owned == CORE and checkpoint.data.started and checkpoint.data.current == stage and checkpoint.roster() == EXPECTED[stage],
			"checkpoint starts at the correct stage with exactly the six core characters and the selected party")
		for id in owned:
			var actor: Dictionary = checkpoint.data.owned[id]
			var manual: Array = CONTENT.definition(id).manual
			expect(not actor.dead and actor.hp == checkpoint.resource_max(id, "hp") and actor.mp == checkpoint.resource_max(id, "mp")
				and manual.all(func(skill): return int(actor.level) >= int(skill.unlock_level)), "ready and all manual skills unlocked for " + stage + " " + id)
			if id != "JIA" and id not in EXPECTED[stage]:
				expect(checkpoint.assign(id, 0) and checkpoint.data.party[0] == id, "reserve can be selected through normal formation " + id)
		var request: Dictionary = checkpoint.start_battle()
		expect(not request.is_empty() and request.node.id == stage and BATTLE.new(request).director.configuration_error.is_empty(),
			"seeded checkpoint opens its normal encounter " + stage)
		expect(snapshot(formal) == original, "changing isolated formation leaves formal autosave and slot intact " + stage)
	print("CHRONICLE_VS2_LAUNCHERS_SMOKE ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
