extends SceneTree
## Schema-1 snapshots written by 92dcfad, replayed using the production directory in isolated user data.
const CAMPAIGN := preload("res://scripts/campaign/campaign_service.gd")
const BATTLE := preload("res://scripts/battle/battle_session.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const FIXTURE := "res://scripts/tests/fixtures/balance/legacy-campaign-v1.json"
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("run")

func expect(value: bool, message: String) -> void:
	checks += 1
	if value: return
	failures += 1
	push_error(message)

func write_legacy_slot(slot: String, snapshot: Dictionary) -> bool:
	var file := FileAccess.open(CAMPAIGN.DIRECTORY.path_join(slot + ".json"), FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(snapshot))
	file.close()
	return true

func same_snapshot(actual: Variant, expected: Variant) -> bool:
	if actual is Dictionary and expected is Dictionary:
		if actual.size() != expected.size(): return false
		for key in expected:
			if not actual.has(key) or not same_snapshot(actual[key], expected[key]): return false
		return true
	# JSON uses a single numeric type; the store normalizes levels and XP on read.
	if (actual is int or actual is float) and (expected is int or expected is float):
		return absf(float(actual) - float(expected)) < 1e-10
	return actual == expected

func play_saved_battle(state: RefCounted, old: Dictionary) -> void:
	expect(state.load_slot("1"), "load baseline checkpoint through normal schema-1 store")
	if state.data.current != "B12":
		expect(false, "legacy B12 checkpoint retains current route location")
		return
	expect(same_snapshot(state.data.owned, old.owned) and state.data.party == old.party and state.data.completed == old.completed,
		"HP, MP, XP, cooldowns, deaths, lineup and earned route progress survive load")
	var request: Dictionary = state.start_battle()
	expect(not request.is_empty() and request.members == ["JIA", "F03"], "original lineup starts a production battle")
	if request.is_empty(): return
	var b := BATTLE.new(request)
	var jia: RefCounted = b.current()
	expect(jia.hp == 83.0 and jia.mp == 17.0 and jia.xp == 7.5 and jia.cooldowns.jia_sweep == 2.75
		and b.characters.F03.cooldowns.physician_support == 1.25, "new kits honor old resource amounts and skill cooldown keys")
	expect(state.save_slot("3") and same_snapshot(state.read_slot("3").owned, old.owned), "saving during combat still records the pre-entry snapshot")
	state.abandon_battle()
	expect(same_snapshot(state.data.owned, old.owned) and not state.in_battle, "abandon preserves the legacy checkpoint")

	request = state.start_battle()
	b = BATTLE.new(request)
	jia = b.current()
	var levels_before: int = jia.level
	b.grant_experience(2 * (C.xp_required(jia.level) - jia.xp))
	expect(jia.level == levels_before + 1 and is_equal_approx(jia.hp, 83.0 + jia.stats.hp * 0.35)
		and is_equal_approx(jia.mp, 17.0 + jia.stats.mp * 0.45), "first VS1 level-up works on loaded resources")
	# Start at the final hit of B12 to exercise a genuine result and reward save quickly.
	b.director.boss_spawned = true
	var boss: RefCounted = b.director.spawn("boss", b.position + Vector2(70, 0))
	boss.hp = 1.0
	b.enemies.append(boss)
	b.tick(1.0 / 60.0, Vector2.ZERO)
	expect(b.outcome == "victory" and state.complete_battle(b.result), "production victory commits a valid save over the old campaign")
	var reloaded := CAMPAIGN.new()
	expect(reloaded.load_slot("auto") and reloaded.data.pending.node == "B12" and reloaded.data.pending.picks == 2,
		"auto slot preserves the new reward draft and resumes normally")
	expect(same_snapshot(reloaded.data.owned.JIA, b.result.characters.JIA) and same_snapshot(reloaded.data.owned.F08, old.owned.F08),
		"committed battle carries the earned resources while the dead reserve is frozen")

func resume_legacy_reward(old: Dictionary) -> void:
	var state := CAMPAIGN.new()
	expect(state.load_slot("2") and same_snapshot(state.data.pending, old.pending), "legacy reward resumes with exact candidates and existing selection")
	if state.data.pending.is_empty(): return
	var previous_level: int = state.data.owned.F03.level
	var other: String = state.data.pending.candidates[0]
	expect(state.select_card(other) and state.claim_reward(), "resume and claim the legacy draft through normal actions")
	var physician: Dictionary = state.data.owned.F03
	expect(physician.level == previous_level + 1 and physician.hp == state.resource_max("F03", "hp")
		and physician.mp == state.resource_max("F03", "mp") and physician.cooldowns == old.owned.F03.cooldowns,
		"duplicate card upgrade still restores both resources and preserves existing cooldowns")
	var reloaded := CAMPAIGN.new()
	expect(reloaded.load_slot("auto") and reloaded.data.pending.is_empty() and reloaded.data.current == "S10"
		and "B12" in reloaded.data.completed and reloaded.data.owned.F08.dead,
		"claim advances the ordinary story route and preserves the dead reserve")

func run() -> void:
	expect(ProjectSettings.globalize_path("user://").begins_with("/tmp/"), "save test is isolated from real player data")
	if failures > 0:
		quit(1)
		return
	var legacy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	expect(str(legacy.baseline_commit).begins_with("92dcfad") and legacy.entry.schema == 1 and legacy.pending_reward.schema == 1,
		"fixture captures two schema-1 checkpoints from the approved base")
	expect(DirAccess.make_dir_recursive_absolute(CAMPAIGN.DIRECTORY) == OK
		and write_legacy_slot("1", legacy.entry) and write_legacy_slot("2", legacy.pending_reward), "install legacy slots in isolated production path")
	if failures == 0:
		play_saved_battle(CAMPAIGN.new(), legacy.entry)
		resume_legacy_reward(legacy.pending_reward)
	print("CHRONICLE_VS1_LEGACY_SAVE_SMOKE %s checks=%d failures=%d" % ["FAIL" if failures else "PASS", checks, failures])
	quit(0 if failures == 0 else 1)
