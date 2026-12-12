extends SceneTree
## Production warnings and releases for every body, phase and collaborator.
## The moving actor is deliberately scripted. Route balance has its own driver.
const FX := preload("res://scripts/ui/chronicle/presentation/boss_skill_effects.gd")
const VFX := preload("res://scripts/ui/chronicle/presentation/chronicle_vfx_library.gd")
const AUDIO := preload("res://scripts/audio/skill_sound_catalog.gd")
const ACCENTS := preload("res://scripts/audio/boss_sound.gd")
const CATALOG := preload("res://scripts/content/enemy_catalog.gd")
const STAGES := preload("res://scripts/content/stage_catalog.gd")
const DIRECTOR := preload("res://scripts/battle/stage_director.gd")
const PROPS := preload("res://scripts/battle/battle_props.gd")
const SYSTEM := preload("res://scripts/battle/enemy_system.gd")
const SIGNATURES := preload("res://scripts/battle/boss_encounters.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")
const GEO := preload("res://scripts/battle/enemy_geometry.gd")
const CORE := preload("res://scripts/battle/player_hurtbox.gd")
const PATTERNS := preload("res://scripts/battle/projectile_patterns.gd")
const FOOT := Vector2(0, SPACE.ACTOR_BODY_HEIGHT * .5)
var checks := 0
var failures := 0
var impacts := 0
var releases := 0
var bodies := 0
var moves := {}

func _init() -> void:
	call_deferred("run")

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	for id: String in CATALOG.boss_ids() + ["B10_R"]:
		var def := CATALOG.definition(id)
		for form in maxi(1, def.get("forms", []).size()):
			bodies += 1
			var actions: Array = def.forms[form].attacks if def.has("forms") else def.attacks
			for i in actions.size():
				var action: Dictionary = actions[i]
				expect(not moves.has(action.id) and not str(action.get("title", "")).is_empty(), id + " named signature " + action.id)
				moves[action.id] = true
				run_move(id, form, i, 0)
				if action.action == "collaboration": run_move(id, form, i, 1)
	test_contacts()
	test_cover_and_walls()
	test_no_exit()
	expect(bodies == 23 and moves.size() == 59 and releases == 78 and impacts >= 80, "18 encounters, four second forms and both lock guards")
	print("CHRONICLE_CHAPTER_BOSS_SMOKE ", "PASS" if failures == 0 else "FAIL", " checks=", checks,
		" failures=", failures, " bodies=", bodies, " moves=", moves.size(), " releases=", releases, " impact_effects=", impacts)
	quit(0 if failures == 0 else 1)

func run_move(id: String, form: int, index: int, collaborator: int) -> void:
	var director := DIRECTOR.new(STAGES.stage(id.left(3)), 1702)
	director.props = PROPS.new(director.config)
	var center: Vector2 = director.bounds.get_center()
	var boss := director.spawn("boss", center - Vector2(154, 0))
	var living := [boss]
	if id == "B10_R":
		boss.initialized = true
		boss.cooldown = 30
		boss = director.derivative({"definition_id":id, "position":center - Vector2(154, 0),
			"parent_id":boss.id, "hp_owner_id":boss.id}, living)
		living.append(boss)
		boss.hp_owner.params.turn_body = boss.id
	if form > 0: boss._apply_form(form)
	boss.initialized = true
	boss.cooldown = 0
	boss.attack_index = index
	boss.params.collaboration_index = collaborator
	var actor: Vector2 = boss.position + Vector2(154, 0) + FOOT
	var action: Dictionary = boss.actions[index]
	var tag: String = id + "/" + action.id + "/" + str(collaborator)
	if action.action == "command":
		var follower := director.spawn("E01", boss.position + Vector2.DOWN * 80)
		follower.cooldown = 30
		living.append(follower)
	var world := {"bounds":director.bounds, "solids":director.solids, "props":director.props,
		"hazards":[], "patterns":[], "actor_speed":215.0, "config":director.config}
	var opening := SYSTEM.step(living, actor, .01, world)
	if action.action == "collaboration":
		expect(opening.spawns.size() == 1 and opening.spawns[0].definition_id == ["M03_WAR", "M04_WAR"][collaborator],
			tag + " one matching apparition")
	for beat in 1 + action.get("followups", []).size():
		expect(boss.windup > 0 and boss.telegraph.get("move_id", "") == action.id, tag + " admits beat " + str(beat))
		if boss.windup <= 0: return
		var g: Dictionary = boss.telegraph.duplicate(true)
		expect(g.beat == beat and g.total >= .7 and g.owner_id == boss.id, tag + " readable warning with owner")
		var profile := AUDIO.enemy(id, form, g.move_id)
		for stage in ["tell", "release", "impact"]:
			var cue: String = profile.get(stage + "_by_vfx", {}).get(g.vfx, profile.get(stage, ""))
			expect(not AUDIO.cue(cue).is_empty() or ACCENTS.DURATIONS.has(cue), tag + " bound sound " + stage)
		if g.shape == "union": expect(not g.parts.is_empty(), tag + " nonempty compound footprint")
		if action.action != "summon":
			expect(SYSTEM._has_exit(g, [], [], actor, 215, [], director.bounds, director.solids), tag + " reachable in actual arena")
		if beat == 0 and action.action == "collaboration" and collaborator == 1:
			expect(1 + g.extra_markers.size() == (3 if form == 0 else 5), tag + " separate Chen markers")
		if action.id == "war_formation" and collaborator == 0:
			expect(g.shape == "union" and g.parts.size() == 3, tag + " three parallel Gao ranks")
		var shifted := actor + Vector2(0, 18)
		SYSTEM.step(living, shifted, .1, world)
		expect(boss.telegraph.origin == g.origin and boss.telegraph.direction == g.direction
			and boss.telegraph.get("parts", []) == g.get("parts", []), tag + " move after tell cannot drag it")
		var released := SYSTEM.step(living, shifted, boss.windup, world)
		var hits: Array = released.events.filter(func(event): return event.kind == "enemy_release" and event.id == boss.id)
		expect(hits.size() == 1 and hits[0].action_serial == g.action_serial, tag + " single matching release")
		releases += hits.size()
		check_effects(released, director.bounds, tag)
		if g.has("volley_gap_width") or g.has("fan_rays"):
			check_volley(g, released, world.patterns, living, shifted, tag)
		if action.id == "hunter_aim":
			expect(released.projectiles.size() == 1 and Vector2(released.projectiles[0].velocity).normalized().is_equal_approx(g.direction),
				tag + " each arrow flies on its own locked aim")
		if action.action == "command":
			expect(released.hits.is_empty() and released.projectiles.is_empty() and living.back().command_remaining > 0,
				tag + " order buffs a real follower without a hidden hit")
		if boss.active_remaining > 0:
			var finish: Vector2 = g.origin + g.direction * g.length
			var stop := SYSTEM.step(living, shifted, boss.active_remaining, world)
			check_effects(stop, director.bounds, tag)
			if not g.get("phantom", false):
				expect(boss.position.distance_to(finish) < .001, tag + " physical stop agrees with the warning")
		actor = shifted
	expect(boss.windup == 0 and boss.active_remaining == 0 and boss.state == "recovery"
		and is_equal_approx(boss.cooldown, action.recovery), tag + " final beat keeps its attack window")
	if action.action == "collaboration" and collaborator == 1:
		expect(world.hazards.size() == int(action.marker_count) and world.hazards.all(func(h): return h.phase == "tell"),
			tag + " all delayed impacts remain warned")
		var sequence: float = .9 + (action.marker_count - 1) * action.marker_delay
		var delayed := SYSTEM.step(living, actor, sequence + .001, world)
		check_effects(delayed, director.bounds, tag)
		expect(delayed.events.filter(func(event): return event.kind == "enemy_hazard_release").size() == int(action.marker_count)
			and boss.cooldown > (1.24 if form == 1 else .15), tag + " time to counter after the last blast")

func check_effects(output: Dictionary, bounds: Rect2, tag: String) -> void:
	for event: Dictionary in output.events:
		if event.kind != "boss_impact": continue
		var style := FX.style_for(event.geometry)
		if style in ["lantern_wall", "cross_fissure", ""]: continue
		var fx := FX.new()
		var vfx := VFX.new()
		fx.consume(event, 0)
		fx._collect_releases(vfx, bounds)
		expect(not vfx.ground.is_empty() or not vfx.foreground.is_empty(), tag + " actual impact produces visible " + style)
		impacts += 1

func check_volley(g: Dictionary, released: Dictionary, pending: Array, living: Array, actor: Vector2, tag: String) -> void:
	var first: Array = released.projectiles
	if g.has("fan_rays"):
		expect(g.warning_policy == "aim" and first.size() == g.fan_rays.size() and first.size() >= 2, tag + " all first fan rays shown")
		for i in mini(first.size(), g.fan_rays.size()):
			var heading := Vector2(g.origin).direction_to(g.fan_rays[i])
			expect(heading.is_zero_approx() or heading.is_equal_approx(Vector2(first[i].velocity).normalized()), tag + " preview and ray agree")
	if not g.has("volley_gap_width"): return
	if g.shape == "ring_gap":
		expect(is_equal_approx(g.gap_angle, g.volley_gap_angle) and is_equal_approx(g.gap_width, g.volley_gap_width), tag + " shared safe wedge")
	PATTERNS.advance(pending, living, actor + Vector2(55, -85), 2, released)
	expect(pending.is_empty() and not released.projectiles.is_empty(), tag + " real volley emitted")
	for shot: Dictionary in released.projectiles:
		var distance := absf(wrapf(Vector2(shot.velocity).angle() - g.volley_gap_angle, -PI, PI))
		expect(distance >= float(g.volley_gap_width) * .5 - .0001 and shot.clearable, tag + " all bursts leave the shown opening")

func test_contacts() -> void:
	# Compare a real hit and a real miss at known sites, independent of the
	# admission sampler. Every overlap in a compound strike counts just once.
	for sample in [
		["B02", 0, Vector2(120, 110), Vector2(120, 0)],
		["B07", 0, Vector2(150, 0), Vector2(229, 79)],
		["B10", 0, Vector2(266, 0), Vector2(150, 0)],
		["B14", 0, Vector2(150, 149), Vector2(150, 0)],
		["B16", 1, Vector2(168, 0), Vector2(147, 84)]]:
		for at in [2, 3]:
			var d := DIRECTOR.new(STAGES.stage(sample[0]), 17)
			var boss := d.spawn("boss", d.bounds.get_center())
			if sample[0] == "B16": boss._apply_form(1)
			boss.initialized = true
			boss.cooldown = 0
			boss.attack_index = sample[1]
			var start: Vector2 = boss.position
			SYSTEM.step([boss], start + Vector2(150, 0) + FOOT, .01)
			var output := SYSTEM.step([boss], start + sample[at] + FOOT, boss.windup)
			expect(output.hits.size() == (1 if at == 2 else 0), sample[0] + " damage matches intended lane " + str(at))

func test_cover_and_walls() -> void:
	for id in ["B02", "B14"]:
		var street := DIRECTOR.new(STAGES.stage(id), 17)
		var guard := street.spawn("boss", street.bounds.get_center())
		for side_x in [-1, 1]:
			for side_y in [-1, 1]:
				var sign_xy := Vector2(side_x, side_y)
				var corner: Vector2 = street.bounds.get_center() + (street.bounds.size * .5 - SPACE.PLAYER_MARGIN) * sign_xy
				for offset in [Vector2(12, 4), Vector2(24, 0), Vector2(36, 4), Vector2(52, 8), Vector2(64, 8)]:
					guard.position = corner - offset * sign_xy
					var rows := SYSTEM._warning(guard, guard.actions[0], corner, street.bounds, {})
					expect(not rows.parts.is_empty() and not GEO.contains_actor(rows, corner),
						id + " clipped flanks leave a real safe centre at every corner")
	var d := DIRECTOR.new(STAGES.stage("B12"), 17)
	var boss := d.spawn("boss", d.bounds.get_center())
	var actor: Vector2 = boss.position + Vector2(100, 36)
	var prior := 0.0
	for lights in [2, 1, 0]:
		boss.plague_lanterns = lights
		var wall := SYSTEM._warning(boss, boss.actions[1], actor, d.bounds, d.solids)
		var lane: Dictionary = wall.parts[0]
		var width: float = lane.gap_high - lane.gap_low
		expect(width > prior and not GEO.contains(lane, lane.origin), "removing a lantern widens the next real lane")
		for edge in [d.bounds.position + SPACE.PLAYER_MARGIN, d.bounds.end - SPACE.PLAYER_MARGIN]:
			var warning := SYSTEM._warning(boss, boss.actions[1], edge, d.bounds, d.solids)
			for row: Dictionary in warning.parts:
				for strip: Dictionary in row.parts:
					expect(strip.length > 0, "wall segments always have positive length near either curb")
		prior = width
	var court := DIRECTOR.new(STAGES.stage("B18"), 18)
	boss = court.spawn("boss", Vector2(350, 95))
	boss._apply_form(1)
	var edge := SYSTEM._warning(boss, boss.actions[1], Vector2(550, 95) + FOOT, court.bounds, {})
	expect(edge.phantom_origin.y > 300, "pincer chooses the open flank near the top wall")
	var counter := SIGNATURES.followup(boss.actions[1], edge)
	var phantom := SYSTEM._warning(boss, counter, edge.phantom_origin + FOOT, court.bounds, {}, null, edge)
	expect(is_equal_approx(Vector2(phantom.direction).length(), 1.0), "standing at a phantom source cannot collapse its direction")

	var hunter := DIRECTOR.new(STAGES.stage("B15"), 15)
	boss = hunter.spawn("boss", Vector2(460, 380))
	var cover := {"cover":Rect2(boss.position + Vector2(215, -50), Vector2(50, 100))}
	var aimed := SYSTEM._warning(boss, boss.actions[0], boss.position + Vector2(450, 0) + FOOT, hunter.bounds, cover)
	expect(is_equal_approx(aimed.length, 215.0 - boss.actions[0].hit_radius), "the aiming line stops where an arrow will hit cover")
	var merlon := DIRECTOR.new(STAGES.stage("B13"), 13)
	boss = merlon.spawn("boss", Vector2(460, 380))
	cover = {"cover":Rect2(boss.position + Vector2(620, -50), Vector2(50, 100))}
	var charge := SYSTEM._warning(boss, boss.actions[0], boss.position + Vector2(430, 0) + FOOT, merlon.bounds, cover)
	boss.position = charge.origin + charge.direction * charge.length
	var fall := SYSTEM._warning(boss, SIGNATURES.followup(boss.actions[0], charge), actor, merlon.bounds, cover, null, charge)
	expect(fall.parts.size() == 2, "cover shortens the trail of bricks")
	for brick: Dictionary in fall.parts:
		expect(brick.origin.x < boss.position.x and brick.origin.x > charge.origin.x,
			"no brick beyond the real charge endpoint")
	expect(not GEO.contains(fall, Vector2(fall.parts[0].origin).lerp(fall.parts[1].origin, .5)),
		"the path between bricks is walkable")

func test_no_exit() -> void:
	var d := DIRECTOR.new(STAGES.stage("B06"), 6)
	var boss := d.spawn("boss", d.bounds.get_center())
	boss.cooldown = 0
	var actor: Vector2 = boss.position + Vector2(179, 0) + FOOT
	SYSTEM.step([boss], actor, .01)
	expect(boss.windup > 0, "shrine first stomp admitted at walking speed")
	var result := SYSTEM.step([boss], actor, boss.windup, {"actor_speed":1.0})
	expect(not result.hits.is_empty() and boss.windup == 0 and boss.cooldown > 0, "skip a second stomp with no reachable exit")
