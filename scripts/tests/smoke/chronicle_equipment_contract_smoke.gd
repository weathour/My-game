extends SceneTree
## Exercise production projections, hit resolution and cast-time attribution.
const GEAR := preload("res://scripts/content/equipment_catalog.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const A := preload("res://scripts/content/ability_definition.gd")
const ACTOR := preload("res://scripts/battle/character_runtime.gd")
const CAST := preload("res://scripts/battle/ability_system.gd")
const ENEMY := preload("res://scripts/battle/enemy_runtime.gd")
const ENEMIES := preload("res://scripts/content/enemy_catalog.gd")
const RESOLVER := preload("res://scripts/battle/combat_resolver.gd")
const SUMMARY := preload("res://scripts/campaign/party_summary.gd")

var checks := 0
var failures := 0

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _init() -> void:
	call_deferred("run")

func run() -> void:
	catalog_order()
	weapons_and_stats()
	armor_reactions()
	enchantments()
	extension()
	print("CHRONICLE_EQUIPMENT_CONTRACT_SMOKE ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)

func catalog_order() -> void:
	var roster := ["JIA"]
	for group in [["M", 8], ["F", 11], ["N", 18]]:
		for n in range(1, group[1] + 1): roster.append("%s%02d" % [group[0], n])
	expect(C.IDS == roster and C.IDS.is_read_only(), "preserve chapter iteration order")
	expect(GEAR.slots() == ["weapon", "armor", "accessory"], "preparation slot order")
	expect(GEAR.initial_ids() == ["plain_blade", "cloth_armor", "ember_seal"], "starting inventory")
	expect(GEAR.reward_ids() == ["long_spear", "iron_armor", "frost_jade"], "elite grant order")
	expect(GEAR.slot_of("unknown") == "", "unrecognized equipment has no slot")
	var equipped := GEAR.initial_loadout()
	equipped.clear()
	expect(GEAR.initial_loadout().size() == 3, "campaign may replace its own loadout")
	var ids := []
	for item in C.EQUIPMENT:
		ids.append(item.id)
		expect(item.is_read_only() and item.slot == GEAR.slot_of(item.id), "stable slot for " + item.id)
		expect(not ("{" in item.effect or "{" in item.detail), "all equipment fields rendered for " + item.id)
	expect(ids == GEAR.ids() and ids.size() == 6, "one presentation row per item")
	expect(C.EQUIPMENT[2].effect == "受伤后移动速度提高25%，持续1.5秒", "haste projection")
	expect(C.EQUIPMENT[3].effect == "全队防御+4；受伤后获得6点护盾" and "每2秒" in C.EQUIPMENT[3].detail, "guard projection")
	expect("15%火焰" in C.EQUIPMENT[4].effect and "减速35%，持续1.5秒" in C.EQUIPMENT[5].effect, "enchantment projections")

func weapons_and_stats() -> void:
	var gear := {"weapon":"long_spear", "armor":"iron_armor", "accessory":"frost_jade"}
	var spear := C.basic("JIA", gear)
	expect(spear.kind == A.Kind.THRUST and spear.damage_scale == 1.15 and spear.reach == 180, "spear shape and damage")
	expect(spear.knockback == 112 and spear.poise_damage == 6 and spear.id == &"JIA_basic", "spear hit behavior and shared clock")
	expect(C.basic("JIA", GEAR.initial_loadout()) == C.definition("JIA").basic, "blade uses original basic")
	expect(C.basic("F07", gear) == C.definition("F07").basic, "auxiliary keeps own attack")
	var summary := SUMMARY.build({"equipped":gear, "party":[], "owned":{"JIA":C.record("JIA")}}, {})
	expect(summary.totals == {"armor":4.0} and summary.equipment[1].id == "iron_armor", "summary counts armor once")
	for id in ["JIA", "F07"]:
		var delta := float(C.attributes(id, 2, {}, gear).armor) - float(C.attributes(id, 2).armor)
		expect(delta == summary.totals.armor, "battle and summary agree for " + id)

func actor() -> RefCounted:
	return ACTOR.new("JIA", C.record("JIA"), C.attributes("JIA", 1))

func armor_reactions() -> void:
	var victim := actor()
	var cloth := GEAR.initial_loadout()
	victim.shield = 10
	RESOLVER.hit_character(victim, 1, cloth)
	expect(victim.haste == 0, "full absorption grants no reaction")
	victim.tick(0.3)
	RESOLVER.hit_character(victim, 20, cloth)
	expect(victim.haste == 1.5 and victim.movement_speed(0.2) == victim.stats.move, "haste multiplies slowed movement")
	victim.tick(1.5)
	expect(victim.movement_speed(0.0) == victim.stats.move, "haste expires")
	var iron := {"armor":"iron_armor"}
	var result := {}
	RESOLVER.hit_character(victim, 2, iron, result)
	expect(victim.shield == 6 and victim.cooldowns.armor_guard == 2 and result.shield_absorbed == 0, "shield granted after damage")
	victim.tick(0.5)
	RESOLVER.hit_character(victim, 20, iron)
	expect(victim.shield == 0, "guard persists on cooldown through another hit")
	victim.tick(1.5)
	RESOLVER.hit_character(victim, 2, iron)
	expect(victim.shield == 6, "guard is ready exactly at expiry")
	var lethal := actor()
	RESOLVER.hit_character(lethal, 10000, iron)
	expect(lethal.dead and lethal.shield == 0 and not lethal.cooldowns.has("armor_guard"), "no guard on death")

func enchantments() -> void:
	var enemy := ENEMY.new(1, ENEMIES.definition("E01"), Vector2.RIGHT * 20)
	enemy.hp = 1000
	var gear := GEAR.initial_loadout()
	var basic := C.basic("JIA", gear)
	var fire := CAST.activate(basic, actor(), Vector2.ZERO, enemy, Vector2.RIGHT, gear, true, 1)
	gear.accessory = "frost_jade"
	var impact: Dictionary = fire.context.duplicate()
	impact.curse_settled = 10
	RESOLVER.hit_enemy(enemy, impact)
	expect(is_equal_approx(1000 - enemy.hp, fire.context.damage * 1.15 + 10) and enemy.slow == 0,
		"launch-time fire excludes settled curse damage")
	var support := CAST.activate(basic, actor(), Vector2.ZERO, enemy, Vector2.RIGHT, gear, false, 2)
	RESOLVER.hit_enemy(enemy, support.context)
	expect(support.context.enchant == "" and enemy.slow == 0, "no inherited enchant for background casts")
	var frost := CAST.activate(basic, actor(), Vector2.ZERO, enemy, Vector2.RIGHT, gear, true, 3)
	RESOLVER.hit_enemy(enemy, frost.context)
	expect(enemy.slow == 0.35 and enemy.slow_time == 1.5, "frost slow and duration")
	impact = frost.context.duplicate()
	impact.slow = 0.5
	impact.duration = 3.0
	RESOLVER.hit_enemy(enemy, impact)
	expect(enemy.slow == 0.5 and enemy.slow_time == 3.0, "frost preserves stronger skill effects")

func extension() -> void:
	# A seventh item reuses existing rules with different values and no release ID.
	var items := GEAR.DATA.duplicate(true)
	items["test_guard"] = {
		"name":"fixture", "slot":"armor", "source":"elite", "mark":"T",
		"stats":{"attack":3.5}, "on_damage":{"shield":9.0, "cooldown":4.5, "haste":0.125, "duration":2.5},
		"effect":"{attack}/{shield}/{cooldown}", "detail":"{haste}%/{duration}",
	}
	expect(GEAR.reward_ids(items) == GEAR.reward_ids() + ["test_guard"], "new reward follows existing grants")
	var row := GEAR.describe("test_guard", items.test_guard)
	expect(row.effect == "3.5/9/4.5" and row.detail == "12.5%/2.5", "new values flow to descriptions")
	var victim := actor()
	var attack := float(victim.stats.attack)
	GEAR.apply_stats(victim.stats, {"armor":"test_guard"}, items)
	RESOLVER.apply_armor_reaction(victim, items.test_guard.on_damage)
	expect(victim.stats.attack == attack + 3.5 and victim.shield == 9 and victim.cooldowns.armor_guard == 4.5,
		"new stat and guard flow to combat")
	expect(victim.haste == 2.5 and victim.movement_speed(0) == victim.stats.move * 1.125, "reuse haste alongside guard")
	expect("test_guard" not in GEAR.ids(), "test content stays out of release catalog")
