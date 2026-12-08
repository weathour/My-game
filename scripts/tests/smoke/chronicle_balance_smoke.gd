extends SceneTree
## 2026-11-17 tuning and legacy resource ceilings; isolated synthetic save only.
const C := preload("res://scripts/content/combat_catalog.gd")
const CAMPAIGN := preload("res://scripts/campaign/campaign_service.gd")
const S := preload("res://scripts/content/stage_catalog.gd")
const E := preload("res://scripts/content/enemy_catalog.gd")
var failures := 0
var checks := 0
func _init() -> void: call_deferred("run")
func expect(value: bool, message: String) -> void:
	checks += 1
	if not value: failures += 1; push_error(message)
func run() -> void:
	expect(ProjectSettings.globalize_path("user://").begins_with("/tmp/"),"isolated synthetic save storage")
	if failures: quit(1);return
	var frozen: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://scripts/tests/fixtures/balance/baseline.json"))
	var baseline: Dictionary = frozen.parameters
	var state := CAMPAIGN.new()
	state.directory = "user://balance-legacy-"+str(Time.get_ticks_usec())
	# Baseline resources are deliberately constructed from pre-tuning +16/+5
	# and pre-tuning hp/mp held caps, not from the new attributes calculation.
	for level in [1,5,10,30,9999]:
		state.data.owned.clear()
		for id in C.IDS: state.data.owned[id] = C.record(id,level)
		var held := C.owned_raw_bonuses(state.data.owned)
		var hp_bonus := minf(float(held.get("hp",0)),180)
		var mp_bonus := minf(float(held.get("mp",0)),100)
		for id in C.IDS:
			state.data.owned[id].hp = float(baseline[id].base_stats.hp) + 16*(level-1)+hp_bonus
			state.data.owned[id].mp = float(baseline[id].base_stats.mp) + 5*(level-1)+mp_bonus
			state.data.owned[id].cooldowns = {"preserved_cooldown":2.75}
		expect(state.valid(state.data),"pre-tuning full-resource roster remains valid at level "+str(level))
		expect(state.save_slot("1"),"write isolated old-shape record")
		var loaded := state.read_slot("1")
		expect(not loaded.is_empty() and loaded.owned == state.data.owned,"store read validates before migration and preserves resources/clock")
		var invalid: Dictionary = state.data.duplicate(true)
		invalid.owned.JIA.hp += 1
		expect(not state.valid(invalid),"above-cap corruption remains rejected")
		invalid = state.data.duplicate(true);invalid.owned.F03.dead=true
		expect(not state.valid(invalid),"inconsistent death remains rejected")
	expect(C.growth("F03").attack == 1 and C.growth("F07").attack == 3.6,"functional and fighter attack growth differ")
	expect(C.OWNED_CAPS.regen == 1.2 and C.definition("N13").support.damage_scale == 16,"equipped rune support exceeds generic held regeneration")
	expect(C.definition("F04").trait_params.fraction == .4 and C.definition("F10").trait_params.fraction == .35,"professional paid-cast utility has material magnitude")
	var counter: Resource = C.definition("F02").support
	expect(counter.mechanic == "projectile_guard" and counter.params.charges == 3 and counter.params.duration < 0.5 and counter.cooldown >= 7, "projectile guard handles a short volley with a separate recovery")
	var heal: Resource = C.definition("F03").support
	expect(heal.damage_scale == 36 and heal.cooldown == 5 and heal.params.overheal_ratio == 1.0, "healer preserves cadence and converts overheal")
	expect(S.stage("B01").enemy_cap == 58 and E.definition("E01").hp == 22,"entry population and disposable enemy health preserved")
	expect(S.stage("B18").enemy_cap == 0 and S.stage("B18").waves.is_empty(),"final duel remains without mobs")
	print("CHRONICLE_BALANCE_SMOKE ","PASS" if failures==0 else "FAIL"," checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)
