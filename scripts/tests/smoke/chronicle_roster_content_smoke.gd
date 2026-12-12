extends SceneTree
const C := preload("res://scripts/content/combat_catalog.gd")
const A := preload("res://scripts/content/ability_definition.gd")
const RUNTIME := preload("res://scripts/battle/character_runtime.gd")
const BATTLE := preload("res://scripts/battle/battle_session.gd")
const ENEMY := preload("res://scripts/battle/enemy_runtime.gd")
const ENEMIES := preload("res://scripts/content/enemy_catalog.gd")
var failures := 0
var checks := 0
func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)
func _init() -> void:
	call_deferred("run")
func run() -> void:
	expect(C.IDS.size() == 38, "38 distinct roster definitions")
	expect(C.EQUIPMENT.size() == 6, "six existing equipment pieces")
	var ids := {}
	var abilities := {}
	var records := {}
	var exports: Array = []
	var mechanics := ["", "echo_record", "shield_strike", "guard", "refund_settle", "curse", "curse_cashout", "ammo_followup", "ammo_volley", "temper", "extend", "expose", "rally", "dash", "field",
		"barrier", "shield_charge", "vortex_detonate", "projectile_guard", "parry_dash", "party_heal"]
	for id in C.IDS:
		var def: Dictionary = C.definition(id)
		expect(not ids.has(id), "unique character " + id)
		ids[id] = true
		expect(not def.is_empty(), "defined " + id)
		expect(C.entry_level(id) >= 1, "valid entry level " + id)
		expect(def.manual.size() in [1, 2], "one or two manual slots " + id)
		expect(def.manual[0].unlock_level <= C.entry_level(id), "core available on acquisition " + id)
		expect(id == "JIA" or not def.owned.is_empty(), "all collectible identities have owned value " + id)
		expect(id == "JIA" or def.support != null, "all auxiliaries have actual support " + id)
		var list: Array = [def.basic, def.intro] + def.manual + def.automatic
		if def.support != null: list.append(def.support)
		for skill in list:
			expect(not abilities.has(str(skill.id)), "unique ability " + str(skill.id))
			abilities[str(skill.id)] = true
			expect(skill.cooldown > 0 and skill.reach >= 0, "valid timing/reach " + str(skill.id))
			expect(skill.mechanic in mechanics, "implemented mechanic " + str(skill.id))
			expect(not C.ability_description(skill, C.entry_level(id), 20).is_empty(), "numeric description " + str(skill.id))
			if skill in def.manual and skill.kind == A.Kind.MANA and skill.mechanic != "refund_settle": expect(skill.damage_scale < skill.mana_cost * .6, "paid MP restoration stays lossy even with one eligible refund/relay auxiliary " + str(skill.id))
			if skill not in def.manual: expect(skill.mana_cost == 0, "automatic/support never charge MP " + str(skill.id))
		var detail: Dictionary = C.character_details(id,C.entry_level(id))
		expect(detail.manual.size() == def.manual.size(), "projection manual slots " + id)
		expect(is_equal_approx(detail.basic.cooldown,1.0/detail.stats.speed), "projected basic timing " + id)
		expect(detail.support.is_empty() == (def.support == null), "support projection " + id)
		exports.append(detail)
		records[id] = C.record(id,999)
	var raw: Dictionary = C.owned_raw_bonuses(records)
	var capped: Dictionary = C.owned_bonuses(records)
	for stat in capped:
		expect(capped[stat] <= C.OWNED_CAPS[stat], "owned cap " + stat)
		expect(raw[stat] >= capped[stat], "raw/capped separation " + stat)
	var before: Dictionary = C.owned_bonuses(records)
	for rec in records.values(): rec.dead = true
	expect(C.owned_bonuses(records) == before, "death does not remove owned bonuses")
	var base: Dictionary = C.attributes("JIA",1)
	var grown: Dictionary = C.attributes("JIA",2)
	expect(grown.hp == base.hp + 16 and grown.mp == base.mp + 5 and grown.attack == base.attack + 3.5, "stable resource growth and protagonist attack growth")
	expect(C.attributes("F03",10).attack == 20 and C.attributes("F07",10).attack > 60,"functional and damage roles retain distinct attack growth")
	var equipped: Dictionary = C.attributes("JIA",1,{}, {"armor":"iron_armor"})
	expect(equipped.armor == base.armor + 4, "iron armor adds exactly four defense")
	expect(C.basic("JIA",{"weapon":"long_spear"}).kind == A.Kind.THRUST, "main weapon changes protagonist form")
	expect(C.basic("F07",{"weapon":"long_spear"}) == C.definition("F07").basic, "main weapon never changes auxiliary form")
	expect(C.definition("F07").manual[1].unlock_level == 1, "shield conversion immediately available")
	expect(C.definition("F11").manual[0].params.charges == 2 and C.definition("F11").manual[0].params.duration == 12, "early echo uses approved window")
	expect(C.definition("F06").manual[0].mana_cost == 30 and C.definition("F06").manual[0].cooldown == 10, "volley uses agreed cost and cooldown")
	var ward_view: Dictionary = C.character_details("F03",5).manual[1]
	expect(ward_view.description.contains("95护盾") and ward_view.description.contains("35%"), "ordinary WARD projection includes grant and personal total shield cap")
	var override_ward: Resource = A.make("test_ward_cap","cap fixture",A.Kind.WARD,20,0,10)
	override_ward.params = {"shield_cap_ratio":.25}
	expect(C.ability_description(override_ward).contains("25%"), "WARD description reads per-ability cap instead of hardcoding default")
	expect(not C.character_details("F09",3).manual[0].description.contains("提供"), "special WARD replacement does not advertise a shield grant")
	var live := RUNTIME.new("JIA",C.record("JIA",1),base)
	live.mp = 20
	live.tick(2)
	expect(is_equal_approx(live.mp,25.6), "natural recovery remains per actor without level-up")
	all_kit_activations()
	verify_shared_setups()
	verify_delivery_boundaries()
	for id in C.IDS:
		verify_entry(id)
		verify_chain(id)
	var output := {"schema":1,"owned_caps":C.OWNED_CAPS,"growth":C.GROWTH,"equipment":C.EQUIPMENT,"characters":exports}
	var file := FileAccess.open("/tmp/my-game-character-kit-spec.json",FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify(output,"\t")); file.close()
	expect(file != null, "export machine-readable numeric panel specification")
	print("CHRONICLE_ROSTER_CONTENT_SMOKE %s checks=%d failures=%d" % ["FAIL" if failures else "PASS",checks,failures])
	quit(1 if failures else 0)

func all_kit_activations() -> void:
	for id in C.IDS:
		var member_ids: Array = ["JIA"] if id == "JIA" else ["JIA",id]
		var records := {}
		for member in member_ids: records[member] = C.record(member,C.entry_level(member))
		var stage: Dictionary = C.stage("B01").duplicate(true)
		stage.boss_time = 9999.0
		stage.boss_kills = 99999
		stage.spawn_interval = 9999.0
		var battle := BATTLE.new({"attempt_id":"roster_"+id,"members":member_ids,"characters":records,"equipment":{},"stage":stage,"seed":7})
		battle.director.spawn_remaining = 9999
		battle.active = member_ids.find(id)
		var actor: RefCounted = battle.characters[id]
		for skill in C.definition(id).manual:
			if skill.unlock_level > actor.level: continue
			var enemy := ENEMY.new(9001,ENEMIES.definition("E01"),battle.position+Vector2(40,0))
			enemy.hp = 10000
			enemy.max_hp = 10000
			battle.enemies = [enemy]
			expect(battle._cast(skill,actor,true,true), "entry-level manual executes " + str(skill.id))
			battle.tick(.05,Vector2.ZERO)
		expect(actor.mp >= 0 and actor.mp <= actor.stats.mp, "manual MP remains valid " + id)
		if id != "JIA":
			battle.active = 0
			battle.tick(.1,Vector2.ZERO)
			expect(battle.characters.has(id) and not battle.characters[id].dead, "background kit remains a real configured actor " + id)

func action_fixture(id: String) -> RefCounted:
	var ids := ["JIA", "F08" if id == "JIA" else id]
	var records := {}
	for member in ids: records[member] = C.record(member, C.entry_level(member))
	var stage := C.stage("B01")
	stage.boss_time = 10000
	stage.boss_kills = 10000
	var b := BATTLE.new({"attempt_id":"roster_actions", "members":ids, "characters":records,
		"equipment":{}, "stage":stage, "seed":776})
	b.director.spawn_remaining = 10000
	for member in ids:
		var actor: RefCounted = b.characters[member]
		actor.stats.regen = 0
		actor.cooldowns[str(C.basic(member, {}).id)] = 1000.0
		for ability in C.definition(member).automatic: actor.cooldowns[str(ability.id)] = 1000.0
		var assist: Resource = C.definition(member).support
		if assist != null: actor.cooldowns[str(assist.id)] = 1000.0
	return b

func practice_target(b: RefCounted, offset: Vector2 = Vector2(60, 0)) -> RefCounted:
	var target: RefCounted = b.director.spawn("E01", b.position + offset)
	target.hp = 100000
	target.max_hp = target.hp
	target.poise = 1000
	target.max_poise = 1000
	target.speed = 0
	target.cooldown = 10000
	target.initialized = true
	b.enemies.append(target)
	return target

func bullet(b: RefCounted, clearable: bool) -> Dictionary:
	return {"position":b.position + Vector2(45, 0), "velocity":Vector2.ZERO, "hostile":true,
		"clearable":clearable, "life":5, "damage":1, "hit_radius":4}

func verify_entry(id: String) -> void:
	var b := action_fixture(id)
	var actor: RefCounted = b.characters[id]
	var intro: Resource = C.definition(id).intro
	actor.mp = 0
	actor.hp -= 40
	var hp: float = actor.hp
	var target := practice_target(b)
	var protected := bullet(b, false)
	var ordinary := bullet(b, true)
	b.projectiles.append_array([ordinary, protected])
	b.enemy_slow = .6
	b.enemy_slow_remaining = 3
	if id == "N15": b.mechanics.apply_curse(target.id, "JIA", 100, 6)
	b.active = 1 - b.members.find(id)
	b.request_switch(1)
	b.tick(0, Vector2.ZERO)
	var strikes: Array = b.events.filter(func(e): return e.kind == "intro_strike")
	expect(b.current() == actor and strikes.size() == 1 and strikes[0].ability == id + "_intro"
		and strikes[0].intro_kind == intro.params.intro_kind, id + " switches through one real entrance")
	expect(actor.cooldowns.get(id + "_intro", 0) == 4 and b.mechanics.last_payer.is_empty()
		and actor.mp == (9 if id == "N13" else 0), id + " free entrance, explicit MP supply only")
	if id in ["M05","M08","F01","F02","F07","N03","N10"]:
		expect(protected in b.projectiles and ordinary not in b.projectiles, id + " filters hostile bullets")
	match id:
		"M08","N03": expect(actor.shield > 0 and b.characters.JIA.shield == 0, id + " personal guard")
		"F04","N02": expect(actor.shield > 0 and b.characters.JIA.shield == 0, id + " protects the lowest ratio")
		"F10","N18": expect(actor.shield > 0 and b.characters.JIA.shield == actor.shield, id + " distributed guard")
		"F03","N16","N17":
			expect(actor.hp > hp, id + " actually heals")
			if id == "N16": expect(b.enemy_slow_remaining == 0, "doctor cleanses existing slow")
		"F09":
			for member in b.members:
				var rally: Dictionary = b.mechanics.states[member].windows.get("rally", {})
				expect(rally.get("speed_multiplier", 0) == .18 and rally.get("attack_multiplier", -1) == 0, "song speeds up each member without adding damage")
		"N13": expect(b.characters.JIA.mp == b.characters.JIA.stats.mp, "rune supply goes only to the lowest MP ratio")
		_:
			expect(target.hp < target.max_hp and target.poise < target.max_poise, id + " entrance damages and chips poise")
			if id in ["M04","M07","N05"]: expect(b.position.distance_to(target.position) < 60, id + " pull actually moves a target")
			if id in ["M02","F06","F11","N05","N07","N11","N14"]: expect(target.slow_time > 0 and target.slow > 0, id + " slows on entry")
			if id in ["M04","M06","N06"]: expect(b.mechanics.exposures.has(target.id), id + " leaves a shared opening")
			if id in ["F05","N14"]: expect(b.mechanics.curses.has(target.id), id + " establishes a finite curse")
			if id == "N15": expect(is_equal_approx(b.mechanics.curses[target.id][0].remaining, 65), "cashout consumes only 35 percent of existing curse")
			if id in ["JIA","M01","M03","M05","F08","N01","N04","N08","N12"]:
				expect(target.knockback_velocity.x > 120, id + " repels the front line")
	b.enemies.clear()
	b.projectiles.clear()
	b.request_switch(-1)
	b.tick(.5, Vector2.ZERO)
	b.request_switch(1)
	b.tick(.5, Vector2.ZERO)
	expect(b.current() == actor and actor.cooldowns[id + "_intro"] == 3
		and not b.events.any(func(e): return e.kind == "intro_strike"), id + " quick rotation cannot repeat entrance")
	var saved: Dictionary = actor.snapshot()
	var restored := RUNTIME.new(id, saved, actor.stats)
	expect(restored.cooldowns[id + "_intro"] == 3 and restored.combo_step == 1, id + " keeps only persistent timers")

func verify_chain(id: String) -> void:
	var b := action_fixture(id)
	b.active = b.members.find(id)
	var actor: RefCounted = b.current()
	var basic: Resource = C.basic(id, {})
	var first := practice_target(b)
	var side := practice_target(b, Vector2(48, 64))
	var bystander: RefCounted = b.characters[b.members[1 - b.active]]
	bystander.hp *= .5
	bystander.mp = 0
	actor.mp = 10
	if id == "F06": b.mechanics.states[id].ammo = 0
	var clearable := bullet(b, true)
	var protected := bullet(b, false)
	var initial: float = first.hp
	var damage := 0.0
	var regular_poise := 0.0
	for step in [1, 2, 3]:
		if step == 3:
			b.projectiles.append_array([clearable, protected])
			if id in ["M01","N06"]: b.mechanics._apply_exposure(first.id, {"source":"JIA","ability":"probe","cast":0},.16,2)
			if id in ["M02","F11","N12"]: first.slow_time = 2; first.slow = .3
			if id in ["M08","N03"]: actor.shield = 12
			if id in ["F05","N15"]: b.mechanics.apply_curse(first.id, "JIA", 40, 5)
		var before: float = first.poise
		var side_hp: float = side.hp
		actor.cooldowns.erase(str(basic.id))
		expect(b._cast(basic, actor, true), id + " casts basic " + str(step))
		if basic.kind == A.Kind.PROJECTILE: b._update_projectiles(.2, [])
		b._resolve_hits()
		expect(is_equal_approx(actor.cooldowns[str(basic.id)], (1.2 if step == 3 else .9) / actor.stats.speed),
			id + " respects three-step timing")
		expect(first.hp < initial and actor.combo_step == step % 3 + 1, id + " lands each step in sequence")
		expect(actor.mp == 10 + step * 2 + ((3 if id == "F09" else 2) if step == 3 and id in ["F09","N18"] else 0),
			id + " refunds one hit, including multi-target swings")
		if step == 1:
			damage = initial - first.hp
			regular_poise = before - first.poise
		if step == 3:
			var multiplier := 1.16 if id in ["M01","N06"] else 1.0
			expect(is_equal_approx(initial - first.hp, damage * 1.35 * multiplier), id + " finisher has bounded damage")
			var bonus := {"M01":24,"N06":23,"M02":20,"F11":17,"N12":28,"M08":24,"N03":22,"F05":19,"N15":21}
			expect(is_equal_approx(before - first.poise, regular_poise + 8 + bonus.get(id, 0)), id + " exact conditional poise")
			if basic.kind == A.Kind.THRUST: expect((side.hp < side_hp) == (id != "N08"), id + " finishing sweep or straight bolt")
		initial = first.hp
	match id:
		"M05","F01","N10": expect(clearable not in b.projectiles and protected in b.projectiles, id + " hit clears only ordinary rounds")
		"M06","N09": expect(b.mechanics.exposures.has(first.id), id + " marks the struck target")
		"M07","N01","N04","N08": expect(first.knockback_velocity.length() > 200, id + " heavier finishing shove")
		"F04","N13": expect(bystander.mp == (5 if id == "F04" else 6), id + " helps the lowest MP member once")
		"F06": expect(b.mechanics.states[id].ammo == 1, "one confirmed third shot replenishes one arrow")
		"F07","N17": expect(actor.shield == (8 if id == "F07" else 7) and bystander.shield == 0, id + " self shield once")
		"F09","N18": expect(bystander.mp == (3 if id == "F09" else 2), id + " gives party mana once")
		"F10","N02": expect(bystander.shield == (7 if id == "F10" else 6) and actor.shield == 0, id + " shields weakest member once")
		"N05","N07","N11","N14": expect(first.slow_time > 0 and first.slow > 0, id + " pins a target")
		"N16": expect(bystander.hp == bystander.stats.hp * .5 + 8, "doctor treats the lowest HP member once")

func verify_shared_setups() -> void:
	# Each setup is supplied by another character, then compared with the same
	# attack on a fresh target. No fixture seeds buffs or enemy status directly.
	for pair in [["N07","M02",20],["N06","M01",24],["F10","N03",22],["N14","N15",21]]:
		var giver: String = pair[0]
		var receiver: String = pair[1]
		var spent: Array[float] = []
		for prepared in [false, true]:
			var records := {}
			for id in ["JIA",giver,receiver]: records[id] = C.record(id, 10)
			var b := BATTLE.new({"attempt_id":"setup", "members":["JIA",giver,receiver], "characters":records,
				"equipment":{}, "stage":C.stage("B01"), "seed":734})
			var target := practice_target(b)
			if prepared:
				b.request_switch(1)
				b._process_switch()
				b._resolve_hits()
			var before: float = target.poise
			b.active = 2
			b.current().combo_step = 3
			expect(b._cast(C.basic(receiver, {}), b.current(), true), receiver + " real third strike")
			b._update_projectiles(.2, [])
			b._resolve_hits()
			spent.append(before - target.poise)
		expect(is_equal_approx(spent[1] - spent[0], pair[2]), giver + " sets up " + receiver + " without a pair bonus")
	var b := action_fixture("N05")
	b.active = 1
	var foe := practice_target(b)
	var sweep: Resource = C.definition("N05").manual[0]
	expect(b._cast(sweep, b.current(), true, true), "halberd sweep casts")
	b._resolve_hits()
	expect(foe.poise == foe.max_poise - sweep.poise_damage and foe.slow_time > 0, "a new slow cannot enhance the same hit")
	b.current().cooldowns.erase(str(sweep.id))
	foe.poise = sweep.poise_damage + 20
	expect(b._cast(sweep, b.current(), true, true), "halberd follow-up casts")
	b._resolve_hits()
	expect(foe.stagger_remaining > 0 and b.events.any(func(e): return e.kind == "stagger_break"),
		"a prepared hit can really interrupt and open a stagger window")

func verify_delivery_boundaries() -> void:
	for outcome in ["miss","switched","dead","full"]:
		var b := action_fixture("F06")
		b.active = 1
		var actor: RefCounted = b.current()
		var target := practice_target(b)
		actor.mp = actor.stats.mp - 1
		actor.combo_step = 3
		actor.cooldowns.clear()
		b.mechanics.states.F06.ammo = 6 if outcome == "full" else 0
		expect(b._cast(C.basic("F06", {}), actor, true), "arrow leaves before " + outcome)
		b.active = 0
		b.characters.JIA.mp = 0
		if outcome == "miss": target.position.y += 100
		if outcome == "dead": actor.dead = true; actor.hp = 0
		b._update_projectiles(.2, [])
		b._resolve_hits()
		var earned: bool = outcome in ["switched","full"]
		expect(actor.mp == actor.stats.mp - (0 if earned else 1) and b.characters.JIA.mp == 0,
			"capped mana belongs to the living archer only " + outcome)
		expect(b.mechanics.states.F06.ammo == (6 if outcome == "full" else 1 if earned else 0),
			"limited arrow inventory " + outcome)
	for id in ["N08","N04","F11","F05","M07","N05","N15"]:
		var b := action_fixture(id)
		var target := practice_target(b, Vector2(104, 0))
		var center: Vector2 = b.position + Vector2(56, 0)
		b.solid_obstacles.wall = {"a":center, "b":center, "radius":22.0}
		b.request_switch(1)
		b._process_switch()
		b._resolve_hits()
		expect(target.hp == target.max_hp and target.poise == target.max_poise and target.slow_time == 0
			and target.position == b.position + Vector2(104, 0) and not b.mechanics.curses.has(target.id),
			id + " entrance cannot damage, move or mark through solid cover")
