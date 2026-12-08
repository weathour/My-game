extends SceneTree
const BATTLE := preload("res://scripts/battle/battle_session.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")
const HURTBOX := preload("res://scripts/battle/player_hurtbox.gd")
const GEOMETRY := preload("res://scripts/battle/enemy_geometry.gd")
const DT := 1.0 / 60
var checks := 0
var failures := 0

func _init() -> void: call_deferred("run")

func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func fixture(stage: String) -> RefCounted:
	var config := C.stage(stage)
	if stage != "B18":
		config.merge({"boss_time":1000.0, "boss_kills":10000, "encounter_elites":[]}, true)
	var b := BATTLE.new({"attempt_id":"vs2-arena", "members":["JIA"], "characters":{"JIA":C.record("JIA", 10)},
		"equipment":{}, "stage":config, "seed":1912})
	b.director.spawn_remaining = 1000.0
	b.current().cooldowns.JIA_basic = 1000.0
	b.current().stats.regen = 0
	return b

func step(b: RefCounted, count: int = 1, movement: Vector2 = Vector2.ZERO) -> Array:
	var events := []
	for i in count:
		b.tick(DT, movement)
		events.append_array(b.events)
	return events

func facts(events: Array, kind: String) -> Array:
	return events.filter(func(event): return event.kind == kind)

func topology() -> void:
	for stage in C.STAGES.ROUTE_ORDER:
		var b := fixture(stage)
		var size := Vector2(2600, 1160) if stage == "B12" else Vector2(1900, 1500) if stage == "B18" else SPACE.SIZE
		expect(b.arena_bounds.size == size and b.position == size * .5, "stage bounds and entry anchor " + stage)
		for a in b.solid_obstacles.values():
			for z in b.solid_obstacles.values():
				if a.id == z.id: continue
				expect(SPACE.solid_entry(a.a, a.b, a.radius + 8 * SPACE.PLAYER_RADIUS, z, true).is_empty(),
					"authored solids leave four player widths between " + a.id + " and " + z.id)
	var b := fixture("B12")
	expect(b.solid_obstacles.size() == 6 and b.director.field_positions[3].x < b.arena_bounds.end.x, "alley has six authored solids and in-bounds field choices")
	for id in ["lamp_north", "cart_west"]:
		var solid: Dictionary = b.solid_obstacles[id]
		b.position = solid.a - Vector2(solid.radius + SPACE.PLAYER_RADIUS + .1, 0)
		var start: Vector2 = b.position
		var clear := true
		for i in 130:
			b.tick(DT, Vector2(1, .41))
			clear = clear and SPACE.solid_entry(b.position, b.position, SPACE.PLAYER_RADIUS - .015, solid, true).is_empty()
			if i == 11: expect(b.position.y > start.y + 9, "oblique player movement keeps its tangent against " + id)
		expect(clear and b.position.x > solid.b.x + solid.radius + 82, "body slides around the rounded flank without tunneling or snagging " + id)
	b = fixture("B12")
	var lamp: Dictionary = b.solid_obstacles.lamp_east
	var mob: RefCounted = b.director.spawn("E01", lamp.a - Vector2(180, 0))
	b.enemies.append(mob)
	b.position = lamp.a + Vector2(171, 0)
	var clear := true
	var deflected := false
	for i in 370:
		b.tick(DT, Vector2.ZERO)
		clear = clear and SPACE.solid_entry(mob.position, mob.position, mob.radius - .01, lamp, true).is_empty()
		deflected = deflected or absf(mob.position.y - lamp.a.y) > lamp.radius
	expect(clear and deflected and mob.position.x > lamp.a.x + 18, "an ordinary enemy routes around a head-on round obstacle")

func cover_and_slam() -> void:
	var b := fixture("B12")
	var lamp: Dictionary = b.solid_obstacles.lamp_east
	b.position = lamp.a + Vector2(150, 36)
	var hp: float = b.current().hp
	b.projectiles.append({"position":lamp.a - Vector2(118, 0), "velocity":Vector2(22000, 0),
		"life":1.0, "hostile":true, "damage":75.0, "hit_radius":4.0})
	var events := step(b)
	var covers := facts(events, "cover_block")
	expect(covers.size() == 1 and covers[0].obstacle_id == lamp.id and b.projectiles.is_empty(), "swept hostile projectile hits cover first")
	expect(b.current().hp == hp and facts(events, "player_hit").is_empty(), "cover actually protects the red hurtbox")
	b.projectiles.append({"position":HURTBOX.center(b.position) - Vector2(48, 0), "velocity":Vector2(9000, 0),
		"life":1.0, "hostile":true, "damage":75.0, "hit_radius":4.0})
	events = step(b)
	expect(b.current().hp < hp and facts(events, "player_hit").size() == 1, "unobstructed projectile still deals damage")
	b = fixture("B12")
	lamp = b.solid_obstacles.lamp_south
	b.position = lamp.a - Vector2(146, 0)
	var mob: RefCounted = b.director.spawn("E01", lamp.a - Vector2(76, 0))
	mob.hp = 1000
	mob.max_hp = 1000
	mob.cooldown = 1000
	b.enemies.append(mob)
	b.request_skill(0)
	var impacts := facts(step(b, 17), "wall_slam")
	expect(impacts.size() == 1 and impacts[0].enemy_id == mob.id and impacts[0].obstacle_id == lamp.id,
		"real J sweep registers a rounded obstacle wall-slam")
	if not impacts.is_empty():
		expect(absf(float(impacts[0].stun_remaining) - .6) < .001 and float(impacts[0].damage) > 0, "wall-slam adds damage and the full stun")
	expect(mob.wall_stun_remaining > 0 and mob.state == "wall_stun", "collision stun controls the mob")

func destructibles() -> void:
	var b := fixture("B12")
	var oil: RefCounted = b.props.items[0]
	b.position = oil.position - Vector2(76, 0)
	var mob: RefCounted = b.director.spawn("E01", oil.position + Vector2(126, 0))
	var before: Vector2 = mob.position
	mob.hp = 1500
	mob.max_hp = 1500
	mob.cooldown = 1000
	b.enemies.append(mob)
	b.request_skill(0)
	var events := step(b, 7)
	var broken := facts(events, "prop_break")
	expect(broken.size() == 1 and broken[0].prop_kind == "oil_jar" and broken[0].radius > 100, "oil jar breaks once and publishes the scorch footprint")
	expect(mob.hp == 1388 and mob.position.x > before.x + 14 and b.gems.is_empty() and b.director.kills == 0,
		"oil blast reaches beyond J, damages and displaces a mob without prop rewards")
	b = fixture("B12")
	var lantern: RefCounted = b.props.items[4]
	b.position = lantern.position - Vector2(69, 0)
	b.current().mp = 46
	b.current().cooldowns.JIA_basic = 0
	events = step(b)
	broken = facts(events, "prop_break")
	expect(broken.size() == 1 and broken[0].prop_kind == "ghost_lantern" and absf(float(broken[0].mp_delta) - 15) < .01,
		"unassisted basic auto-targets a nearby lantern and releases a 15-MP wisp")
	expect(absf(b.current().mp - 61.0) < .025 and lantern.hp == 0 and b.director.kills == 0, "lantern restores the current fighter only")

func pillars() -> void:
	var b := fixture("B18")
	expect(b.solid_obstacles.size() == 4 and b.enemies.size() == 1, "duel begins with cover and exactly one enemy")
	var boss: RefCounted = b.enemies[0]
	var intact: Dictionary = b.solid_obstacles.pillar_ne
	boss.position = intact.a - Vector2(float(intact.radius) + boss.radius + 11.0, 0)
	boss.cooldown = 1000
	b.position = boss.position - Vector2(85, 0)
	b.request_skill(0)
	var contacts := facts(step(b, 11), "wall_slam")
	expect(contacts.size() == 1 and contacts[0].enemy_id == boss.id and contacts[0].obstacle_id == intact.id
		and b.solid_obstacles.has(intact.id), "a human-form manual sweep can use a solid pillar as a wall-slam anchor")
	var before: Vector2 = b.position
	var hp: float = b.current().hp
	boss.receive_damage(boss.hp)
	var events := step(b)
	var breaks := facts(events, "prop_break")
	var shock := facts(events, "phase_shockwave")
	expect(boss.form_index == 1 and boss.transition_remaining > 0 and facts(events, "boss_phase").size() == 1, "human form defeat confirms a safe phase change")
	expect(breaks.size() == 4 and b.solid_obstacles.is_empty() and b.props.rubble.size() == 4, "phase change shatters all remaining pillars and clears their collision")
	expect(shock.size() == 1 and shock[0].damage == 0.0 and b.current().hp == hp and absf(before.distance_to(b.position) - 84.0) < .01,
		"phase shock moves the player radially once without losing health")
	expect(facts(step(b, 2), "prop_break").is_empty(), "pillar shatter cannot repeat")
	# An intact pillar in a war-form fixture is broken only by a committed strike.
	for move_index in [0, 1]:
		b = fixture("B18")
		boss = b.enemies[0]
		var pillar: Dictionary = b.solid_obstacles.pillar_ne
		boss.receive_damage(boss.hp)
		step(b, 106)
		b.solid_obstacles[pillar.id] = pillar
		b.props.rubble.erase(pillar.id)
		boss.position = pillar.a - Vector2(215, 0)
		b.position = pillar.a + Vector2(172, 36)
		var action: Dictionary = boss.actions[move_index]
		boss.current_action = action
		boss.telegraph = GEOMETRY.descriptor(boss, action, b.position, b.arena_bounds)
		boss.windup = DT
		boss.state = "tell"
		breaks = facts(step(b, 34), "prop_break")
		expect(breaks.size() == 1 and breaks[0].prop_id == pillar.id and not b.solid_obstacles.has(pillar.id),
			"war-form " + str(action.action) + " shatters a pillar in its actual footprint")

func run() -> void:
	topology()
	cover_and_slam()
	destructibles()
	pillars()
	print("CHRONICLE_VS2_ARENA_SMOKE ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
