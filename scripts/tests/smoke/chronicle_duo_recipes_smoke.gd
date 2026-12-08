extends SceneTree
## Pair mechanics use production casts, damage resolution and resource rules.
const B := preload("res://scripts/battle/battle_session.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const EXPECTED_PAIRS := {
	"furnace": ["M07","F08"],
	"crossfire": ["M06","N08"],
	"guard_charge": ["M02","F02"],
	"rupture": ["M08","M05"],
	"expanding_fields": ["M03","M04"],
	"curse_chain": ["F05","N15"],
	"shield_lance": ["F03","F07"],
	"echo_song": ["F11","F09"],
	"arrow_chain": ["F06","N07"],
	"medicine_wave": ["F03","N13"],
	"hero_pierce": ["N07","N04"],
	"hero_furnace": ["F08","F09"],
	"hero_counter": ["N03","F02"],
	"hero_snipe": ["M08","M06"],
	"hero_charge": ["N10","F07"],
	"hero_curse": ["F05","N14"],
	"hero_echo": ["F11","F10"],
	"hero_field": ["M03","M04"],
	"hero_mana": ["F04","N13"],
	"hero_gate": ["M01","F01"],
}
const CASES := [
	"res://scripts/tests/helpers/duo_rotation_first_cases.gd",
	"res://scripts/tests/helpers/duo_rotation_second_cases.gd",
	"res://scripts/tests/helpers/duo_hero_first_cases.gd",
	"res://scripts/tests/helpers/duo_hero_second_cases.gd",
]
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("run")

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func fixture(pair: Array) -> RefCounted:
	var roster := {}
	for id in C.IDS:
		roster[id] = C.record(id, 15)
	var stage := C.stage("B01")
	stage.boss_time = 10000.0
	stage.boss_kills = 10000
	var battle := B.new({"attempt_id":"duo_test", "members":["JIA"] + pair, "characters":roster,
		"equipment":{"weapon":"plain_blade","armor":"cloth_armor","accessory":"ember_seal"}, "stage":stage, "seed":1712})
	battle.director.spawn_remaining = 10000.0
	for id in battle.members:
		var actor: RefCounted = battle.characters[id]
		actor.hp = actor.stats.hp
		actor.mp = actor.stats.mp
		actor.stats.regen = 0.0
		actor.cooldowns[str(C.basic(id,battle.equipment).id)] = 10000.0
		for ability in C.definition(id).automatic: actor.cooldowns[str(ability.id)] = 10000.0
		var support_ability: Resource = C.definition(id).support
		if support_ability != null: actor.cooldowns[str(support_ability.id)] = 10000.0
	return battle

func dummy(battle: RefCounted, offset: Vector2 = Vector2(90,0), enemy_definition: String = "E01") -> RefCounted:
	var enemy: RefCounted = battle.director.spawn(enemy_definition, battle.position + offset)
	enemy.hp = 100000.0
	enemy.max_hp = enemy.hp
	enemy.speed = 0.0
	enemy.cooldown = 10000.0
	battle.enemies.append(enemy)
	return enemy

func cast(battle: RefCounted, id: String, slot: int) -> bool:
	battle.active = battle.members.find(id)
	var ability: Resource = C.definition(id).manual[slot]
	var ok: bool = battle._cast(ability, battle.characters[id], true, true)
	battle._resolve_hits()
	return ok

func support(battle: RefCounted, id: String, active_id: String) -> bool:
	battle.active = battle.members.find(active_id)
	var ability: Resource = C.definition(id).support
	battle.characters[id].cooldowns.erase(str(ability.id))
	var ok: bool = battle._cast(ability, battle.characters[id], false)
	battle._resolve_hits()
	return ok

func advance_projectiles(battle: RefCounted, seconds: float) -> void:
	for _i in range(ceili(seconds * 60.0)):
		battle._update_projectiles(1.0 / 60.0, [], [])
		battle._resolve_hits()

func check_registration() -> void:
	var seen := {}
	expect(EXPECTED_PAIRS.size() == 20, "all twenty approved recipes are covered")
	for id in EXPECTED_PAIRS:
		var pair: Array = EXPECTED_PAIRS[id].duplicate()
		pair.reverse()
		var battle := fixture(pair)
		var ids: Array = battle.duos.recipes.map(func(recipe): return recipe.kind)
		expect(id in ids and not seen.has(id), "approved pair maps to one runtime recipe: " + str(id))
		seen[id] = true
		battle.characters[pair[0]].dead = true
		expect(battle.duos.recipes.all(func(recipe): return not recipe.alive()), "death disables both links for " + str(id))
		expect(fixture([pair[0]]).duos.recipes.is_empty(), "single support cannot activate " + str(id))
	expect(fixture([]).duos.recipes.is_empty(), "solo starts with no pair recipe")

func check_frontline_inputs() -> void:
	for pair in [[], ["F08"], ["F09"], ["F08","F09"]]:
		var battle := fixture(pair)
		for id in pair:
			battle.characters[id].cooldowns.erase(str(C.definition(id).support.id))
		for angle in range(5):
			dummy(battle, Vector2.from_angle(angle * TAU / 5.0) * 95.0)
		var rear := dummy(battle, Vector2(220, 0))
		var rear_damage := 0.0
		var casts := 0
		for frame in range(430):
			if frame in [45, 365]: battle.request_skill(0)
			battle.tick(1.0/60.0, Vector2.ZERO)
			for event in battle.events:
				if event.kind == "cast" and event.id == "JIA" and event.ability == "jia_sweep":
					casts += 1
				elif event.kind == "damage_dealt" and event.enemy_id == rear.id and event.source == "JIA" and event.ability == "jia_sweep":
					rear_damage += float(event.amount)
		expect(casts == 2, "both presses perform Jia's paid sweep with " + str(pair))
		expect((rear_damage > 0.0) == (pair.size() == 2), "only both supports extend Jia's own sweep to the rear")

func run() -> void:
	check_registration()
	check_frontline_inputs()
	for file in CASES:
		var cases: Script = load(file)
		expect(cases != null, "load " + file)
		if cases != null: cases.run(self)
	print("CHRONICLE_DUO_RECIPES_SMOKE ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
