extends RefCounted

const C := preload("res://scripts/content/combat_catalog.gd")

static func run(suite) -> void:
	_furnace(suite)
	_crossfire(suite)
	_guard_charge(suite)
	_rupture(suite)
	_expanding_fields(suite)

static func _recipe(battle: RefCounted, kind: String) -> RefCounted:
	for recipe in battle.duos.recipes:
		if recipe.kind == kind: return recipe
	return null

static func _furnace(suite) -> void:
	for pair in [["M07", "F08"], ["M07"]]:
		var battle: RefCounted = suite.fixture(pair)
		for position in [Vector2(100, 0), Vector2(110, 40), Vector2(230, 100)]:
			suite.dummy(battle, position)
		var outer: RefCounted = suite.dummy(battle, Vector2(0, 315))
		var duo := _recipe(battle, "furnace")
		if duo != null: suite.support(battle, "F08", "M07")
		suite.cast(battle, "M07", 0)
		suite.expect(outer.hp == outer.max_hp, "initial furnace sweep cannot reach the outside target")
		if duo != null: suite.expect(duo.heat == 3, "initial sweep builds exactly three heat from actual enemies")
		for actor in battle.characters.values():
			actor.tick(9.0)
		battle.director.elapsed += 9.0
		battle.mechanics.tick(9.0)
		if duo != null: suite.support(battle, "F08", "M07")
		suite.cast(battle, "M07", 0)
		suite.expect((outer.hp < outer.max_hp) == (duo != null), "expanded sweep hits new target only with both allies")
		if duo != null: suite.expect(duo.heat == 4, "outer hit builds heat for another sweep")

static func _crossfire(suite) -> void:
	var battle: RefCounted = suite.fixture(["M06", "N08"])
	suite.dummy(battle, Vector2(100, 0))
	suite.dummy(battle, Vector2(210, 0))
	var outer: RefCounted = suite.dummy(battle, Vector2(260, 0))
	suite.cast(battle, "M06", 1)
	var duo := _recipe(battle, "crossfire")
	suite.expect(duo.marks.size() == 3, "paid retreat marks real targets")
	var hp: float = outer.hp
	suite.cast(battle, "N08", 0)
	suite.expect(battle.characters.M06.cooldowns["M06_dash"] == 0 and outer.hp < hp, "two consumed marks emit crossfire and release the retreat cooldown")
	var mana: float = battle.characters.M06.mp
	suite.cast(battle, "M06", 1)
	suite.expect(duo.marks.size() >= 2 and battle.characters.M06.mp < mana, "real paid second retreat restores marks")
	battle.director.elapsed += 13.0
	battle.duos.step(13.0)
	suite.expect(duo.marks.is_empty(), "expired marks no longer support crossfire")

static func _guard_charge(suite) -> void:
	var battle: RefCounted = suite.fixture(["M02", "F02"])
	suite.dummy(battle, Vector2(160, 0))
	suite.support(battle, "F02", "M02")
	battle.characters.M02.cooldowns["M02_dash"] = 7.0
	var result := {}
	battle.mechanics.receive_hit(battle.characters.M02, 30.0, battle.equipment, result)
	battle.duos.player_hit(battle.characters.M02, result)
	suite.expect(result.guarded and battle.characters.M02.cooldowns["M02_dash"] == 0, "actual guarded damage releases dash")
	suite.cast(battle, "M02", 0)
	suite.expect(battle.mechanics.states.M02.windows.guard.charges == 3, "real follow-up hit restores guard")
	battle.characters.M02.tick(0.4)
	result.clear()
	battle.mechanics.receive_hit(battle.characters.M02, 30.0, battle.equipment, result)
	battle.duos.player_hit(battle.characters.M02, result)
	suite.expect(battle.characters.M02.cooldowns["M02_dash"] == 0, "replenished guard feeds the next charged dash")

static func _rupture(suite) -> void:
	var battle: RefCounted = suite.fixture(["M08", "M05"])
	var enemy: RefCounted = suite.dummy(battle, Vector2(110, 0))
	suite.cast(battle, "M08", 0)
	suite.cast(battle, "M05", 1)
	battle.active = 0
	var basic: Resource = C.basic("JIA", battle.equipment)
	for attack in range(3):
		battle.characters.JIA.cooldowns.erase(basic.id)
		suite.expect(battle._cast(basic, battle.characters.JIA, true), "real front-line attack under rally")
		battle._resolve_hits()
	var duo := _recipe(battle, "rupture")
	suite.expect(duo.rupture_hits[enemy.id].deep, "third front-line hit earns deep rupture")
	suite.cast(battle, "JIA", 0)
	suite.expect(not duo.rupture_hits[enemy.id].deep and duo.rupture_hits[enemy.id].count == 1, "heavy strike consumes rupture and starts the next chain")

static func _expanding_fields(suite) -> void:
	var battle: RefCounted = suite.fixture(["M03", "M04"])
	suite.dummy(battle, Vector2(100, 0))
	suite.dummy(battle, Vector2(110, 40))
	var outer: RefCounted = suite.dummy(battle, Vector2(0, 230))
	var other_outer: RefCounted = suite.dummy(battle, Vector2(0, -230))
	suite.cast(battle, "M03", 1)
	suite.cast(battle, "M04", 0)
	suite.cast(battle, "JIA", 0)
	var duo := _recipe(battle, "expanding_fields")
	suite.expect(duo.expansions == 1 and battle.characters.JIA.shield > 0, "joint fields expand and protect after actual hits")
	battle.mechanics.tick(0.1)
	battle._resolve_hits()
	suite.expect(outer.hp < outer.max_hp and other_outer.hp < other_outer.max_hp and duo.expansions == 2, "new ring reaches untouched targets, which feed subsequent expansion")
