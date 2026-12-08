extends RefCounted

const C := preload("res://scripts/content/combat_catalog.gd")

static func run(suite) -> void:
	_curses(suite)
	_shield(suite)
	_echo(suite)
	_arrows(suite)
	_medicine(suite)

static func _land_projectiles(b: RefCounted) -> void:
	b._update_projectiles(0.6, [])
	b._resolve_hits()

static func _curses(suite) -> void:
	for pair in [["F05", "N15"], ["N15"]]:
		var b: RefCounted = suite.fixture(pair)
		suite.dummy(b)
		var neighbor: RefCounted = suite.dummy(b, Vector2(180, 32))
		suite.expect(suite.cast(b, pair[0], 0), "curse cycle starts from a paid curse")
		_land_projectiles(b)
		suite.expect(suite.cast(b, "N15", 1), "priest pays for cashout")
		_land_projectiles(b)
		suite.expect(b.mechanics.curses.has(neighbor.id) == (pair.size() == 2), "cashout seeds a surviving neighbor only with Qingheng assigned")

static func _shield(suite) -> void:
	var b: RefCounted = suite.fixture(["F03", "F07"])
	suite.dummy(b)
	suite.dummy(b, Vector2(170, 0))
	suite.expect(suite.cast(b, "F03", 0), "real overheal supplies shield")
	var before_shield := float(b.characters.F07.shield)
	suite.expect(suite.cast(b, "F07", 1), "Bandit pays for her shield thrust")
	suite.expect(float(b.characters.F07.shield) > before_shield - 30.0, "effective thrust returns a portion of consumed shield")
	for actor in b.characters.values():
		actor.tick(10.2)
	b.duos.step(10.2)
	suite.expect(suite.cast(b, "F03", 0) and suite.cast(b, "F07", 1), "shield cycle repeats after native cooldown")
	var expanded := false
	for event in b.events:
		if event.kind == "cast" and event.ability == "bandit_thrust" and float(event.shield_spent) > 30.0:
			expanded = true
	suite.expect(expanded, "another thrust consumes beyond the normal cap after two distinct hits")

static func _echo(suite) -> void:
	var b: RefCounted = suite.fixture(["F09", "F11"])
	suite.dummy(b)
	suite.expect(suite.cast(b, "F11", 0), "Emma records Frost Circle")
	suite.support(b, "F09", "F11")
	suite.expect(suite.cast(b, "JIA", 0), "another paid attack triggers the sung echo")
	suite.expect(suite.cast(b, "F11", 1), "Emma pays to record a new spell")
	suite.expect(int(b.mechanics.states.F11.echo.capacity) == 3, "actual sung echo gives the next record an extra repeat")
	suite.expect(suite.cast(b, "JIA", 1), "another paid skill releases the repeat")
	suite.expect(int(b.mechanics.states.F11.echo.remaining) == 1, "one paid skill consumes base and extra repeats")

static func _arrows(suite) -> void:
	var b: RefCounted = suite.fixture(["F06", "N07"])
	suite.dummy(b)
	var neighbor: RefCounted = suite.dummy(b, Vector2(145, 68))
	var basic: Resource = C.basic("JIA", b.equipment)
	b.characters.N07.cooldowns.erase(C.definition("N07").support.id)
	for i in range(3):
		b.characters.JIA.cooldowns.erase(basic.id)
		b._cast(basic, b.characters.JIA, true)
		b._resolve_hits()
	_land_projectiles(b)
	suite.expect(suite.cast(b, "F06", 0), "Qin pays for an ammo volley")
	var first_wave_health := float(neighbor.hp)
	suite.expect(first_wave_health < 100000.0, "off-line neighbor struck by a split arrow")
	for actor in b.characters.values():
		actor.tick(10.2)
	b.duos.step(10.2)
	b.position.y += 68.0
	b.target_id = neighbor.id
	var ammo_before := int(b.mechanics.states.F06.ammo)
	var max_spend := int(C.definition("F06").manual[0].params.max_spend)
	suite.expect(suite.cast(b, "F06", 0), "Qin can pay for the next volley")
	suite.expect(float(neighbor.hp) < first_wave_health and int(b.mechanics.states.F06.ammo) == ammo_before - mini(ammo_before, max_spend) + 1,
		"next volley hits the split arrow's new mark and earns a fresh arrow")

static func _medicine(suite) -> void:
	for pair in [["F03", "N13"], ["F03"]]:
		var b: RefCounted = suite.fixture(pair)
		var enemy: RefCounted = suite.dummy(b)
		b.characters.F03.hp -= 50.0
		b.characters.F03.mp -= 25.0
		if pair.size() == 2:
			suite.support(b, "N13", "F03")
		suite.expect(suite.cast(b, "F03", 0), "Physician pays for actual party healing")
		var before_mp := float(b.characters.F03.mp)
		suite.expect(suite.cast(b, "F03", 1), "Physician pays for Ward on the established K slot")
		var refunded: bool = float(b.characters.F03.mp) > before_mp - float(C.definition("F03").manual[1].mana_cost)
		suite.expect((float(enemy.hp) < 100000.0) == (pair.size() == 2) and refunded == (pair.size() == 2), "medicine wave damages and restores mana only with actual talisman support")
