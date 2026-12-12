extends SceneTree
## Deliberately reuse B01 as a different final encounter. No second campaign
## or story is registered in the shipped catalog.
const SERVICE := preload("res://scripts/campaign/campaign_service.gd")
const CATALOG := preload("res://scripts/content/campaigns/campaign_catalog.gd")
const HOME := CATALOG.DEFAULT_ID
const TEST := "test_only"
const FIXTURE := "res://scripts/tests/fixtures/balance/legacy-campaign-v1.json"
var failures := 0
var checks := 0

class Probe extends "res://scripts/campaign/campaign_service.gd":
	var refuse := false
	func save_slot(slot: String) -> bool:
		return false if refuse else super.save_slot(slot)

class EmptyStory:
	static func events() -> Dictionary: return {}
	static func optional_events() -> Dictionary: return {}
	static func reactions() -> Dictionary: return {}
	static func lore() -> Dictionary: return {}

func _init() -> void:
	call_deferred("run")

func expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition: failures += 1; push_error(label)

func fixture() -> Dictionary:
	return {
		"id":TEST, "start":"B01", "title":"test", "segments":["test"], "stories":EmptyStory,
		"route":[{"id":"B01","kind":"boss","name":"test","next":[],"segment":0}],
		"stages":{"B01":CATALOG.WHITE_GATE.ENCOUNTERS.STAGES.B02}, "final_stage":"B01",
		"initial_pool":["F03","F07","M02","M04","M05","M06","M07"],
	}

func run() -> void:
	expect(ProjectSettings.globalize_path("user://").begins_with("/tmp/"), "isolated saves")
	if failures: quit(1); return
	var catalog := CATALOG.new()
	var bad := fixture()
	bad.route[0].next = ["B01"]
	expect(not catalog.register(bad), "reject cyclic route before registration")
	bad = fixture()
	bad.stages.B01 = {"seed":1}
	expect(not catalog.register(bad), "reject malformed stage through encounter validation")
	bad = fixture()
	bad.battle_order = ["other"]
	expect(not catalog.register(bad), "reject encounter order outside this route")
	var raw := fixture()
	expect(catalog.register(raw) and not catalog.register(fixture()), "register one local campaign")
	raw.route[0].name = "altered"
	raw.initial_pool.clear()
	expect(catalog.find(TEST).nodes.B01.name == "test" and catalog.find(TEST).initial_pool.size() == 7, "registry owns a frozen definition")
	var state := Probe.new(catalog)
	state.directory = "user://isolation_" + str(Time.get_ticks_usec())
	expect(SERVICE.new().campaign_ids() == [HOME] and state.campaign_ids() == [HOME, TEST], "isolated catalog")
	if not failures:
		switch_and_earn(state, catalog)
		defer_and_restore(state)
		recover_legacy(state)
	print("CHRONICLE_CAMPAIGN_ISOLATION_SMOKE ", "PASS" if not failures else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if not failures else 1)

func switch_and_earn(state: RefCounted, catalog: RefCounted) -> void:
	state.data.owned.F03 = state.new_character("F03")
	state.data.owned.F07 = state.new_character("F07")
	state.data.owned.F07.merge({"hp":0.0,"dead":true}, true)
	state.data.owned.JIA.merge({"hp":17.0,"mp":3.0,"cooldowns":{"jia_sweep":1.25}}, true)
	expect(state.begin_campaign() and state.assign("F03", 1) and state.save_story_checkpoint("S01","s01_01"), "save line before departure")
	var before: Dictionary = state.data.duplicate(true)
	state.refuse = true
	expect(not state.switch_campaign(TEST) and state.data == before and state.nodes.has("S01"), "failed switch restores live campaign")
	state.refuse = false
	expect(not state.switch_campaign("missing") and state.switch_campaign(HOME) and state.data == before, "invalid and same target are inert")
	expect(state.switch_campaign(TEST) and state.data.current == "B01" and state.nodes.size() == 1, "definition supplies independent entry")
	if state.campaign.id != TEST: return
	expect(state.data.story_checkpoint.is_empty() and state.data.story_contexts.is_empty() and state.data.party == ["",""], "no inherited march")
	expect(state.available_optional_stories().is_empty() and state.available_story_lore().is_empty(), "story provider scoped by campaign")
	expect(state.data.owned.JIA.hp == state.resource_max("JIA","hp") and not state.data.owned.F07.dead, "fresh local bodies")
	expect(state.assign("F07",0), "own party in second campaign")
	var request: Dictionary = state.start_battle()
	expect(request.campaign_id == TEST and request.stage.boss_definition == "B02" and request.node.name == "test", "same local ID binds different encounter")
	expect(not state.switch_campaign(HOME) and state.active_attempt == request.attempt_id and state.save_slot("1"), "guard live attempt and save entry")
	request.characters.JIA.merge({"hp":41.0,"mp":7.0,"level":2,"xp":3.5}, true)
	expect(state.complete_battle({"attempt_id":request.attempt_id,"outcome":"victory","characters":request.characters,
		"card_elite":true,"equipment_elite":true}), "second campaign victory")
	expect(state.data.pending.picks == 4 and state.data.pending.candidates.size() == 7, "local final uses final rules")
	for card in ["F07","M02","M04","M05"]: expect(state.select_card(card), "select " + card)
	var pending: Dictionary = state.data.pending.duplicate(true)
	state.refuse = true
	var before_switch: Dictionary = state.data.duplicate(true)
	var rng: int = state.reward_rng.state
	expect(not state.switch_campaign(HOME) and state.data == before_switch and state.campaign.id == TEST
		and state.reward_rng.state == rng and state.read_slot("auto").pending == pending, "failed switch cannot consume or replace a draft")
	state.refuse = false
	expect(not state.make_reward("B01",false) and state.data.pending == pending, "unclaimed cards cannot be rerolled")
	expect(state.switch_campaign(HOME) and state.data.story_checkpoint == before.story_checkpoint and state.data.party == before.party, "resume original line and formation")
	expect(state.data.owned.JIA.level == 2 and state.data.owned.JIA.xp == 3.5 and "long_spear" in state.data.inventory, "share levels, experience, inventory")
	expect(state.data.owned.JIA.hp == 17 and state.data.owned.JIA.mp == 3 and state.data.owned.JIA.cooldowns.jia_sweep == 1.25 and state.data.owned.F07.dead, "restore wounds, cooldowns and death")
	expect(state.data.pool == before.pool and state.data.log == before.log and state.equip("long_spear"), "pool and log are local, loadout is shared")
	expect(state.resolve_event() and state.data.current == "B01", "original story resumes")
	request = state.start_battle()
	expect(request.stage.boss_definition == "B01" and state.complete_battle({"attempt_id":request.attempt_id,
		"outcome":"victory","characters":request.characters}), "same ID now ordinary")
	expect(state.data.pending.picks == 2 and state.select_card(state.data.pending.candidates[0]), "partly select first draft")
	var home_pending: Dictionary = state.data.pending.duplicate(true)
	var wrong_rules: Dictionary = state.data.duplicate(true)
	wrong_rules.inactive_campaigns[TEST].pending.picks = 2
	wrong_rules.inactive_campaigns[TEST].pending.selected.clear()
	expect(not state.valid(wrong_rules), "parked draft uses its own final encounter rules")
	var restored := SERVICE.new(catalog)
	restored.directory = state.directory
	expect(restored.load_slot("auto") and restored.switch_campaign(TEST), "resume parked draft across process boundary")
	expect(restored.data.pending == pending and restored.data.reward_index == 1 and restored.data.owned.JIA.hp == 41 and restored.data.party == ["F07",""], "restore exact pending draft and resources")
	expect(restored.data.equipped.weapon == "long_spear" and restored.start_battle().is_empty() and restored.claim_reward(), "apply shared equipment and claim only once")
	expect(restored.switch_campaign(HOME) and restored.data.pending == home_pending and restored.data.owned.F07.dead and restored.data.owned.has("M02"), "new members cross over, duplicate cannot revive parked death")
	expect(restored.switch_campaign(TEST) and restored.data.finished and not restored.claim_reward() and restored.start_battle().is_empty(), "finished march cannot pay again")
	expect(restored.load_slot("1") and restored.campaign.id == TEST and "M02" not in restored.data.owned and restored.data.owned.JIA.level == 1, "manual load restores whole historical player")
	expect(restored.switch_campaign(HOME) and restored.data == before.merged({"inactive_campaigns":restored.data.inactive_campaigns},true), "manual load restores parked march too")

func defer_and_restore(state: RefCounted) -> void:
	expect(state.reset() and state.begin_campaign(), "fresh player")
	state.data.current = "B06"
	state.data.available = ["B06"]
	var request: Dictionary = state.start_battle()
	expect(state.complete_battle({"attempt_id":request.attempt_id,"outcome":"victory","characters":request.characters})
		and state.save_story_checkpoint("B06","b06_01"), "deferred reward waits for the battle scene")
	expect(state.switch_campaign(TEST) and state.save_slot("2") and state.save_slot("2"), "park deferred scene and keep backup")
	var snapshot: Dictionary = state.data.duplicate(true)
	var broken: Dictionary = snapshot.duplicate(true)
	broken.inactive_campaigns[HOME].resources.JIA.hp = -1
	expect(not state.valid(broken), "reject malformed parked vitals")
	var file := FileAccess.open(state.directory.path_join("2.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(broken))
	file.close()
	expect(state.load_slot("2") and state.data == snapshot, "invalid parked record recovers from backup")
	broken = snapshot.duplicate(true)
	broken.inactive_campaigns[HOME].resources.JIA.level = 2
	expect(not state.valid(broken), "no second level source")
	broken = snapshot.duplicate(true)
	broken.inactive_campaigns[TEST] = broken.inactive_campaigns[HOME]
	expect(not state.valid(broken), "no live campaign shadow")
	broken = snapshot.duplicate(true)
	broken.campaign_id = "unknown"
	expect(not state.valid(broken), "unknown campaign rejected")
	expect(state.switch_campaign(HOME) and state.awaiting_battle_story() and state.data.story_checkpoint.line == "b06_01"
		and state.start_battle().is_empty() and state.resolve_event() and state.data.reward_index == 1, "restore exactly one deferred draft")

func recover_legacy(state: RefCounted) -> void:
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE)).pending_reward
	var file := FileAccess.open(state.directory.path_join("3.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	expect(state.switch_campaign(TEST) and state.campaign_for(old).id == HOME and state.load_slot("3"), "schema 1 always belongs to original route")
	old.pending.picks = int(old.pending.picks)
	expect(state.campaign.id == HOME and state.data.inactive_campaigns.is_empty() and state.data.pending == old.pending
		and state.data.owned.F08.dead and state.data.owned.JIA.hp == old.owned.JIA.hp, "preserve historical draft, death and health")
