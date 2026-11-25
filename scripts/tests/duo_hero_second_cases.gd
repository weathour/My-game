extends RefCounted


static func run(suite) -> void:
	_curse(suite)
	_echo(suite)
	_field(suite)
	_mana(suite)
	_gate(suite)


static func _projectiles(b) -> void:
	for frame in 45:
		b._update_projectiles(1.0 / 60.0, [])
		b._resolve_hits()


static func _has_damage(b, ability: String, enemy) -> bool:
	for event in b.events:
		if event.kind == "damage_dealt" and event.source == "JIA" and event.ability == ability and event.enemy_id == enemy.id:
			return true
	return false


static func _curse(suite) -> void:
	var b = suite.fixture(["F05", "N14"])
	var first = suite.dummy(b)
	suite.support(b, "F05", "JIA")
	_projectiles(b)
	suite.support(b, "N14", "JIA")
	_projectiles(b)
	var next = suite.dummy(b, Vector2(205, 0))
	suite.cast(b, "JIA", 0)
	suite.expect(b.mechanics.curses.get(next.id, []).size() == 2, "hero J broadcasts two-source woven curse")
	b.events.clear()
	suite.cast(b, "JIA", 1)
	suite.expect(_has_damage(b, "hero_curse", next), "hero K settles the woven curse on its next marked target")
	suite.expect(not _has_damage(b, "hero_curse", first), "woven curse settles only on live woven marks")


static func _echo(suite) -> void:
	var b = suite.fixture(["F11", "F10"])
	var old_target = suite.dummy(b)
	suite.cast(b, "JIA", 0)
	suite.support(b, "F10", "JIA")
	b.position -= Vector2(190, 0)
	var new_target = suite.dummy(b, Vector2(-90, 0))
	b.events.clear()
	suite.cast(b, "JIA", 1)
	suite.expect(_has_damage(b, "hero_echo", old_target), "hero's paid new attack replays the anchored slash at its former position")
	suite.expect(_has_damage(b, "jia_break", new_target), "hero's own new attack still hits at his new position")
	suite.support(b, "F10", "JIA")
	b.active = b.members.find("F11")
	b.duos.step(1.0 / 60.0)
	var recipe = b.duos.recipes[0]
	suite.expect(recipe.status_row().is_empty(), "anchored echo clears after foreground switch")
	b.characters.F10.dead = true
	suite.expect(b.duo_status().is_empty(), "fallen helper disables frontline synergy")


static func _field(suite) -> void:
	var b = suite.fixture(["M03", "M04"])
	var first = suite.dummy(b)
	suite.support(b, "M03", "JIA")
	suite.support(b, "M04", "JIA")
	_projectiles(b)
	var far = suite.dummy(b, Vector2(340, 0))
	b.events.clear()
	suite.cast(b, "JIA", 1)
	suite.expect(_has_damage(b, "jia_break", far), "shield-backed formation extends hero K into the rear line")
	suite.expect(_has_damage(b, "jia_break", first), "formation K retains its near hit along the same line")
	var initial_shield: float = b.characters.JIA.shield
	suite.cast(b, "JIA", 0)
	suite.expect(b.characters.JIA.shield > initial_shield, "hero J retracts the formation and restores a shield")


static func _mana(suite) -> void:
	var b = suite.fixture(["F04", "N13"])
	var target = suite.dummy(b)
	suite.cast(b, "JIA", 1)
	suite.support(b, "N13", "JIA")
	b.mechanics.tick(2.1)
	b.duos.step(2.1)
	suite.expect(float(b.characters.JIA.cooldowns.jia_break) == 0.0, "actual talisman gain plus actual refund advances hero K")
	var previous: float = b.characters.JIA.mp
	b.events.clear()
	suite.cast(b, "JIA", 1)
	suite.expect(_has_damage(b, "jia_break", target) and b.characters.JIA.mp < previous, "advanced K still requires a second actual paid cast")
	var expired = suite.fixture(["F04", "N13"])
	suite.dummy(expired)
	suite.cast(expired, "JIA", 1)
	expired.mechanics.tick(2.1)
	expired.duos.step(2.1)
	suite.expect(float(expired.characters.JIA.cooldowns.jia_break) > 0.0, "a refund alone cannot open the advance")
	suite.support(expired, "N13", "JIA")
	expired.duos.step(0.0)
	expired.director.elapsed = 2.3
	expired.duos.step(2.3)
	suite.expect(float(expired.characters.JIA.cooldowns.jia_break) > 0.0, "an unused advance restores the remaining ordinary cooldown")


static func _gate(suite) -> void:
	var b = suite.fixture(["M01", "F01"])
	var target = suite.dummy(b, Vector2(160, 0))
	var original: Vector2 = target.position
	suite.cast(b, "JIA", 0)
	suite.support(b, "F01", "JIA")
	suite.support(b, "M01", "JIA")
	suite.expect(target.position.distance_to(b.position) < original.distance_to(b.position), "two pincer supports pull the press toward the hero")
	b.events.clear()
	suite.cast(b, "JIA", 1)
	suite.expect(_has_damage(b, "hero_gate", target), "only hero K cashes the pincer opening")
	suite.support(b, "F01", "JIA")
	suite.support(b, "M01", "JIA")
	suite.expect(target.position.distance_to(b.position) < 100.0, "successful hero K enables another opening without needing a new J")
