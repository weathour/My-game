extends RefCounted

const C := preload("res://scripts/content/combat_catalog.gd")

static func run(suite) -> void:
	_piercing(suite)
	_furnace(suite)
	_counter(suite)
	_snipe(suite)
	_charge(suite)

static func _basic(b: RefCounted) -> void:
	var basic: Resource = C.basic("JIA", b.equipment)
	b.characters.JIA.cooldowns.erase(str(basic.id))
	b._cast(basic, b.characters.JIA, true)
	b._resolve_hits()

static func _fly(b: RefCounted) -> void:
	b._update_projectiles(.3, [])
	b._resolve_hits()

static func _piercing(suite) -> void:
	var b: RefCounted = suite.fixture(["N04", "N07"])
	suite.dummy(b)
	var rear: RefCounted = suite.dummy(b, Vector2(209, 0))
	suite.support(b, "N07", "JIA")
	_fly(b)
	suite.support(b, "N04", "JIA")
	var previous: float = rear.hp
	_basic(b)
	suite.expect(rear.hp < previous, "猎户和枪手让主角的普攻贯穿后排")
	var archer_only: RefCounted = suite.fixture(["N07"])
	suite.dummy(archer_only)
	rear = suite.dummy(archer_only, Vector2(209, 0))
	suite.support(archer_only, "N07", "JIA")
	_fly(archer_only)
	previous = rear.hp
	_basic(archer_only)
	suite.expect(rear.hp == previous, "撤去枪手后，猎户援射无法使主角普攻穿阵")

static func _furnace(suite) -> void:
	var b: RefCounted = suite.fixture(["F08", "F09"])
	suite.dummy(b)
	var rear: RefCounted = suite.dummy(b, Vector2(207, 0))
	suite.support(b, "F08", "JIA")
	suite.cast(b, "JIA", 0)
	suite.support(b, "F09", "JIA")
	var previous: float = rear.hp
	b.characters.JIA.cooldowns.erase("jia_sweep")
	suite.cast(b, "JIA", 0)
	suite.expect(rear.hp < previous, "续歌消耗已命中积累的余火，带出贾第二刀的外圈")

static func _counter(suite) -> void:
	var b: RefCounted = suite.fixture(["F02", "N03"])
	suite.dummy(b)
	var rear: RefCounted = suite.dummy(b, Vector2(221, 0))
	suite.support(b, "N03", "JIA")
	suite.support(b, "F02", "JIA")
	var result := {}
	b.mechanics.receive_hit(b.current(), 37, b.equipment, result)
	b.duos.player_hit(b.current(), result)
	b._resolve_hits()
	var previous: float = rear.hp
	suite.cast(b, "JIA", 0)
	suite.expect(float(result.shield_absorbed) > 0.0 and rear.hp < previous, "真实护剑和重盾吸收让主角横扫成为远距反震")
	var shield_only: RefCounted = suite.fixture(["N03"])
	rear = suite.dummy(shield_only, Vector2(221, 0))
	suite.support(shield_only, "N03", "JIA")
	result.clear()
	shield_only.mechanics.receive_hit(shield_only.current(), 37, shield_only.equipment, result)
	shield_only.duos.player_hit(shield_only.current(), result)
	previous = rear.hp
	suite.cast(shield_only, "JIA", 0)
	suite.expect(float(result.shield_absorbed) > 0.0 and rear.hp == previous, "单独重盾实际吸收也不会让主角横扫变为反震")

static func _snipe(suite) -> void:
	var b: RefCounted = suite.fixture(["M08", "M06"])
	var target: RefCounted = suite.dummy(b)
	_basic(b)
	suite.support(b, "M08", "JIA")
	suite.support(b, "M06", "JIA")
	_fly(b)
	b.events.clear()
	suite.cast(b, "JIA", 1)
	var landed := false
	for event in b.events:
		if event.kind == "damage_dealt" and event.ability == "hero_snipe":
			landed = event.source == "JIA" and event.enemy_id == target.id
	suite.expect(landed, "两次后台命中让主角自己的破阵兑现单体定射")

static func _charge(suite) -> void:
	var b: RefCounted = suite.fixture(["N10", "F07"])
	suite.dummy(b)
	_basic(b)
	suite.support(b, "F07", "JIA")
	suite.support(b, "N10", "JIA")
	var rear: RefCounted = suite.dummy(b, Vector2(387, 0))
	b.position += Vector2(75, 0)
	b.duos.step(.5)
	var previous: float = rear.hp
	suite.cast(b, "JIA", 1)
	suite.expect(rear.hp < previous, "援斩和游骑开路后，沿线走位让主角破阵够到远端")
