extends SceneTree
## VS3A action rules and their production input, HUD, and feedback paths.
const BATTLE := preload("res://scripts/battle/battle_session.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const INFO := preload("res://scripts/content/skill_information.gd")
const SETTINGS := preload("res://scripts/shared/settings.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")
const HURTBOX := preload("res://scripts/battle/player_hurtbox.gd")
const GEOMETRY := preload("res://scripts/battle/enemy_geometry.gd")
const VIEW := preload("res://scripts/ui/chronicle/battle/battle_view.gd")
const THEME := preload("res://scripts/ui/chronicle/common/chronicle_theme.gd")
const CORE := {"JIA":[1.45, 2.6, 5.5], "F08":[1.05, 5.2, 5.8], "M04":[1.0, 5.8, 7.0],
	"M03":[1.0, 7.5, 6.4], "F02":[1.25, 4.8, 4.2], "F03":[1.0, 6.5, 7.5]}
var failures := 0
var checks := 0
var viewport: SubViewport
var view: Control
var confirmed: Array[Dictionary] = []
var capture_dir := ""

func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture_dir = arg.trim_prefix("--capture=")
	call_deferred("run")

func expect(ok: bool, message: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(message)

func near(actual: float, expected: float, message: String) -> void:
	expect(absf(actual - expected) < .001, "%s (actual %.4f expected %.4f)" % [message, actual, expected])

func request(members: Array, stage_id: String = "B01") -> Dictionary:
	var stage := C.stage(stage_id)
	if stage_id == "B01":
		stage.boss_time = 1000.0
		stage.boss_kills = 1000
	var records := {}
	for id in members: records[id] = C.record(id, 8)
	return {"attempt_id":"white-gate-vs3a", "members":members, "characters":records, "equipment":{},
		"stage":stage, "seed":4321, "node":{"id":stage_id, "name":"白门楼动作检查"}}

func isolate(b: RefCounted) -> void:
	b.director.spawn_remaining = 1000
	for id in b.members:
		var actor: RefCounted = b.characters[id]
		actor.stats.regen = 0.0
		actor.cooldowns[str(C.basic(id, {}).id)] = 1000
		var support: Resource = C.definition(id).support
		if support != null: actor.cooldowns[str(support.id)] = 1000

func battle(members: Array = ["JIA"], stage_id: String = "B01") -> RefCounted:
	var b := BATTLE.new(request(members, stage_id))
	isolate(b)
	return b

func foe(b: RefCounted, offset: Vector2, kind: String = "E01") -> RefCounted:
	var enemy: RefCounted = b.director.spawn(kind, b.position + offset)
	enemy.hp = 8000.0
	enemy.max_hp = enemy.hp
	enemy.speed = 0.0
	enemy.cooldown = 1000.0
	enemy.initialized = true
	b.enemies.append(enemy)
	return enemy

func bullet(point: Vector2, clearable: bool = true) -> Dictionary:
	return {"position":point, "velocity":Vector2.ZERO, "hostile":true, "clearable":clearable,
		"life":5.0, "damage":24.0, "hit_radius":4.0}

func facts(events: Array, kind: String, ability: String = "") -> Array:
	return events.filter(func(event): return event.kind == kind and (ability.is_empty() or event.get("ability", "") == ability))

func verify_dash() -> void:
	var b := battle(["JIA", "F08"])
	var actor: RefCounted = b.current()
	actor.mp = 10.0
	actor.cooldowns.jia_sweep = 3.0
	actor.cooldowns.jia_break = 1.2
	b.characters.F08.cooldowns.F08_temper = 3.0
	var hp: float = actor.hp
	var start: Vector2 = b.position
	var core := HURTBOX.center(start)
	b.projectiles.append_array([bullet(core + Vector2(32, 0)), bullet(core + Vector2(55, 0)), bullet(core + Vector2(110, 0))])
	b.request_dash()
	b.tick(.06, Vector2.RIGHT)
	near(b.position.x - start.x, 60.0, "dash follows movement at burst speed")
	near(b.dash_cooldown, 1.3, "dash starts its full shared cooldown")
	near(b.dash_remaining, .12, "dash window lasts 0.18 seconds")
	near(actor.hp, hp, "dash is invulnerable on crossing real bullet cores")
	expect(b.projectiles.size() == 3, "dash pierces bullets and leaves their trajectories alive")
	near(actor.mp, 28.0, "multiple crossings award exactly 18 MP")
	near(actor.cooldowns.jia_sweep, 1.44, "J receives exactly 1.5 seconds of additional recovery")
	near(actor.cooldowns.jia_break, 0.0, "K cooldown refund clamps at zero")
	near(b.characters.F08.cooldowns.F08_temper, 2.94, "background cooldown receives only ordinary time")
	near(actor.empowerment_remaining, 2.5, "perfect dodge powers the active actor for 2.5 seconds")
	var dodges := facts(b.events, "perfect_dodge")
	expect(dodges.size() == 1 and dodges[0].id == "JIA" and dodges[0].direction == Vector2.RIGHT
		and dodges[0].threat_kind == "projectile" and start.distance_to(dodges[0].position) < 60,
		"perfect dodge includes the swept contact point, actor, direction and threat")
	b.request_dash()
	b.tick(.12, Vector2.RIGHT)
	near(b.position.x - start.x, 180.0, "one accepted dash covers the full burst distance")
	expect(facts(b.events, "perfect_dodge").is_empty() and facts(b.events, "dash_start").is_empty(),
		"additional contacts and a second key press cannot rearm the current dash")
	near(actor.mp, 28.0, "later contacts in the same dash award no more MP")
	var target := foe(b, Vector2(108, 0))
	var flank := foe(b, Vector2(1, 128))
	var basic: Resource = C.basic("JIA", {})
	actor.cooldowns.erase(str(basic.id))
	b.tick(0, Vector2.ZERO)
	var hits := facts(b.events, "damage_dealt", str(basic.id))
	expect(hits.size() == 2 and hits.all(func(hit): return hit.empowered), "empowered sweep extends reach and catches the flank")
	near(target.max_hp - target.hp, actor.stats.attack * 1.35, "empowered basic deals 35 percent more damage")
	expect(flank.hp < flank.max_hp and target.knockback_velocity.length() > basic.knockback, "empowerment boosts actual cleave and knockback")
	near(actor.empowerment_remaining, 0.0, "the confirmed direct attack consumes empowerment")
	near(actor.mp, 30.0, "basic MP award counts once across a cleave")
	b.enemies.clear()
	b.projectiles = [bullet(HURTBOX.center(b.position))]
	b.tick(.1, Vector2.ZERO)
	expect(actor.hp < hp and not facts(b.events, "player_hit").is_empty(), "a hit after the burst damages normally")
	b.tick(1.07, Vector2.ZERO)
	near(b.dash_cooldown, .01, "dash is still locked just before 1.3 seconds")
	b.request_dash()
	b.tick(0, Vector2.ZERO)
	expect(facts(b.events, "dash_start").is_empty(), "cooldown blocks a fresh attempt")
	b.facing = Vector2.UP
	b.request_dash()
	b.tick(.01, Vector2.ZERO)
	expect(facts(b.events, "dash_start").size() == 1 and b.dash_direction == Vector2.UP,
		"stationary dash follows facing as soon as its cooldown expires")
	near(actor.mp, 30.0, "dash itself never spends magic or awards magic on a whiff")
	expect(not actor.snapshot().has("combo_step") and not actor.snapshot().has("empowerment_remaining"),
		"transient action timers are absent from the campaign snapshot")

func verify_contact_order() -> void:
	for reversed in [false, true]:
		var b := battle()
		var actor: RefCounted = b.current()
		actor.mp = 0.0
		var core := HURTBOX.center(b.position)
		var early := bullet(core + Vector2(53, 0))
		var late := bullet(core + Vector2(330.5, 0))
		late.velocity = Vector2(-500, 0)
		b.projectiles = [late, early] if reversed else [early, late]
		b.request_dash()
		b.tick(.30, Vector2.ZERO)
		var label := "reversed" if reversed else "forward"
		var dodges := facts(b.events, "perfect_dodge")
		var damage := facts(b.events, "damage_taken")
		expect(dodges.size() == 1 and damage.size() == 1, label + " order awards the dodge and takes the late hit")
		if dodges.size() == 1 and damage.size() == 1:
			near(dodges[0].position.x - core.x, 45.0, label + " dodge resolves at fraction .15")
			near(damage[0].contact_fraction, .95, label + " hit resolves at fraction .95")
			expect(b.events.find(dodges[0]) < b.events.find(damage[0]), label + " facts follow contact time")
		near(actor.mp, 18.0, label + " order grants the exact Perfect Dodge reward")

	var b := battle()
	var core := HURTBOX.center(b.position)
	b.projectiles = [bullet(core), bullet(core, false)]
	b.request_dash()
	b.tick(.04, Vector2.RIGHT)
	expect(facts(b.events, "player_hit").size() == 1 and facts(b.events, "perfect_dodge").is_empty(),
		"equal fractions retain collection order and the first hit sets hurt lock")

func verify_empowered_skill() -> void:
	var b := battle(["JIA", "M04"])
	b.active = 1
	var actor: RefCounted = b.current()
	b.projectiles.append(bullet(HURTBOX.center(b.position)))
	b.request_dash()
	b.tick(.18, Vector2.RIGHT)
	b.projectiles.clear()
	b.request_skill(0)
	b.tick(0, Vector2.ZERO)
	var field: Resource = C.definition("M04").manual[0]
	var casts := facts(b.events, "cast", str(field.id))
	expect(casts.size() == 1 and casts[0].empowered and actor.empowerment_remaining == 0,
		"the next damaging J also consumes the perfect dodge buff")
	expect(b.mechanics.fields.size() == 1, "empowered J creates a real Bagua field")
	if b.mechanics.fields.size() == 1:
		var active_field: Dictionary = b.mechanics.fields[0]
		near(active_field.radius, field.params.radius * 1.12, "the empowered field covers a larger area")
		near(active_field.context.damage, actor.stats.attack * field.damage_scale * 1.35, "the field snapshots the damage boost")

func verify_obstacles_and_melee() -> void:
	for length in [0.0, 85.0]:
		var b := battle()
		var start: Vector2 = b.position
		var cap := start + Vector2(75, 33)
		var solid := {"a":cap, "b":cap + Vector2(0, length), "radius":26.0}
		b.solid_obstacles["rounded"] = solid
		b.request_dash()
		b.tick(.18, Vector2.RIGHT)
		expect(b.position.x > cap.x and b.position.y < start.y - 30, "swept dash rounds the cap and slides along the obstacle")
		var last := start
		for leg: Dictionary in b._actor_path:
			var point: Vector2 = leg.point
			var closest := cap if length == 0 else Geometry2D.get_closest_point_to_segment(point, solid.a, solid.b)
			expect(point.distance_to(closest) >= solid.radius + SPACE.PLAYER_RADIUS, "dash waypoint stays outside the rounded solid")
			expect(SPACE.solid_entry(last, point, SPACE.PLAYER_RADIUS, solid).is_empty(), "each actual slide leg is clear of the solid")
			last = point
	var bounds := battle()
	var limit: Vector2 = bounds.arena_bounds.end - SPACE.PLAYER_MARGIN
	bounds.position = limit - Vector2(7, 23)
	bounds.request_dash()
	bounds.tick(.18, Vector2.ONE)
	expect(bounds.position.is_equal_approx(limit), "even a full diagonal burst clamps to the arena inset")

	for shape in ["sector", "disc"]:
		var b := battle()
		var core := HURTBOX.center(b.position)
		var enemy := foe(b, Vector2(35, -36))
		var action := {"action":"swipe", "id":"dash_test_swipe", "shape":shape, "radius":92.0, "spread":2.5,
			"windup":.03, "recovery":1.0, "damage_scale":1.0}
		enemy.current_action = action
		enemy.telegraph = GEOMETRY.descriptor(enemy, action, b.position)
		enemy.windup = action.windup
		b.current().mp = b.current().stats.mp - 3
		b.request_dash()
		b.tick(.12, Vector2.LEFT)
		var dodges := facts(b.events, "perfect_dodge")
		expect(dodges.size() == 1 and dodges[0].threat_kind == ("melee" if shape == "sector" else "area"),
			"real hostile release checks the dash position at contact rather than its safe endpoint")
		near(b.current().mp, b.current().stats.mp, "perfect dodge clamps magic at maximum")
		expect(facts(b.events, "player_hit").is_empty() and b.position.x < core.x - 100, "dash safely exits the active footprint")

	var b := battle()
	b.current().hurt_lock = .28
	b.projectiles.append(bullet(HURTBOX.center(b.position)))
	b.request_dash()
	b.tick(.04, Vector2.RIGHT)
	expect(facts(b.events, "perfect_dodge").is_empty(), "pre-existing hit protection cannot earn a perfect dodge")
	b = battle()
	b.projectiles.append(bullet(HURTBOX.center(b.position), false))
	b.request_dash()
	b.tick(.04, Vector2.RIGHT)
	expect(facts(b.events, "perfect_dodge").is_empty() and facts(b.events, "player_hit").size() == 1,
		"protected projectiles follow their existing damage rules")
	b = battle()
	var cover: Vector2 = b.position + Vector2(75, -24)
	b.solid_obstacles.cover = {"a":cover, "b":cover, "radius":30.0}
	var covered := bullet(HURTBOX.center(b.position) + Vector2(151, 0))
	covered.velocity = Vector2(-1000, 0)
	b.projectiles.append(covered)
	b.request_dash()
	b.tick(.15, Vector2.RIGHT)
	expect(facts(b.events, "cover_block").size() == 1 and facts(b.events, "perfect_dodge").is_empty(),
		"a bullet stopped by a pillar never qualifies for the dodge reward")
	b = battle()
	cover = b.position + Vector2(153, -31)
	b.solid_obstacles.cover = {"a":cover, "b":cover, "radius":26.0}
	var through := bullet(HURTBOX.center(b.position) + Vector2(18, 0))
	through.velocity = Vector2(700, 0)
	b.projectiles.append(through)
	b.request_dash()
	b.tick(.18, Vector2.RIGHT)
	expect(facts(b.events, "perfect_dodge").size() == 1 and facts(b.events, "cover_block").size() == 1 and b.projectiles.is_empty(),
		"a bullet that passes through the dash can still strike cover later in that tick")
	b = battle()
	var late := bullet(HURTBOX.center(b.position) + Vector2(310, 0))
	late.velocity = Vector2(-550, 0)
	b.projectiles.append(late)
	b.request_dash()
	b.tick(.30, Vector2.RIGHT)
	expect(facts(b.events, "player_hit").size() == 1 and facts(b.events, "perfect_dodge").is_empty(),
		"a late contact in the non-invulnerable part of a long tick still hits")

func verify_combo() -> void:
	var b := battle()
	var actor: RefCounted = b.current()
	var basic: Resource = C.basic("JIA", {})
	var damage: Array[float] = []
	var impulse: Array[float] = []
	var poise_chip: Array[float] = []
	for step in [1, 2, 3, 1]:
		b.enemies.clear()
		var target := foe(b, Vector2(100, 0))
		target.max_poise = 200
		target.poise = 200
		var edge := foe(b, Vector2(basic.reach * 1.09 + target.radius, 0))
		actor.cooldowns.erase(str(basic.id))
		b.tick(0, Vector2.ZERO)
		var casts := facts(b.events, "cast", str(basic.id))
		var hits := facts(b.events, "damage_dealt", str(basic.id))
		expect(casts.size() == 1 and casts[0].combo_step == step and hits.size() >= 1
			and hits.all(func(hit): return hit.combo_step == step), "combo index agrees on cast and damage facts")
		expect((edge.hp < edge.max_hp) == (step == 3), "only the finisher reaches an enemy beyond the base reach")
		if not casts.is_empty():
			near(casts[0].reach, basic.reach * (1.18 if step == 3 else 1.0), "finisher range is exactly 18 percent longer")
		near(actor.cooldowns[str(basic.id)], (1.2 if step == 3 else .9) / actor.stats.speed, "live cadence commits the intended interval")
		damage.append(target.max_hp - target.hp)
		impulse.append(target.knockback_velocity.length())
		poise_chip.append(target.max_poise - target.poise)
	near(damage[2], damage[0] * 1.35, "finisher deals 1.35 times basic damage")
	expect(impulse[2] > impulse[0] * 1.5 and poise_chip[2] > poise_chip[0], "finisher delivers heavier impulse and extra poise damage")
	b.enemies.clear()
	b.tick(2.21, Vector2.ZERO)
	expect(actor.combo_step == 1 and facts(b.events, "cast", str(basic.id)).is_empty(), "idle expiry resets a partially primed combo")
	for id in CORE:
		var kit := C.definition(id)
		var values: Array = CORE[id]
		var increase := float(kit.base.speed) / float(values[0])
		expect(increase >= 1.20 and increase <= 1.30, id + " baseline attack speed gains 20–30 percent")
		near(kit.manual[0].cooldown, values[1], id + " J cooldown matches the tuned catalog")
		near(kit.manual[1].cooldown, values[2], id + " K cooldown matches the tuned catalog")
		expect(INFO.describe(C.character_details(id, 8).intro, "intro", id).trigger.contains("4 秒"),
			id + " character sheet reflects the current intro cooldown")

func verify_intros() -> void:
	for id in CORE:
		var other := "F08" if id == "JIA" else str(id)
		var b := battle(["JIA", other, "N01"])
		if id == "JIA": b.active = 1
		b.characters.N01.dead = true
		b.characters.N01.hp = 0.0
		var actor: RefCounted = b.characters[id]
		actor.mp = 0.0
		var intro: Resource = C.definition(id).intro
		var front := foe(b, Vector2(99, 0))
		var back := foe(b, Vector2(-99, 0))
		front.max_poise = 200
		front.poise = 200
		var gap: float = b.position.distance_to(front.position)
		var clearable := bullet(HURTBOX.center(b.position) + Vector2(74, 0))
		var protected := bullet(HURTBOX.center(b.position) + Vector2(83, 0), false)
		b.projectiles.append_array([clearable, protected])
		actor.hp -= 40
		var actor_hp: float = actor.hp
		var incoming_direction := -1 if id == "JIA" else 1
		b.request_switch(incoming_direction)
		b.tick(0, Vector2.ZERO)
		var intro_facts := facts(b.events, "intro_strike")
		expect(b.current() == actor and intro_facts.size() == 1 and intro_facts[0].id == id
			and intro_facts[0].intro_kind == intro.params.intro_kind and intro_facts[0].direction == Vector2.RIGHT
			and float(intro_facts[0].radius) > 100 and intro_facts[0].position == b.position,
			id + " switch publishes one directional, located intro fact")
		near(actor.cooldowns.get(str(intro.id), 0.0), 4.0, id + " starts a four-second internal cooldown")
		near(actor.mp, 0.0, id + " intro is free even without any MP")
		if id != "F03": expect(front.hp < front.max_hp, id + " intro does real damage")
		match id:
			"JIA": expect(front.knockback_velocity.x > 200 and back.hp == back.max_hp, "leap crescent hits and pushes frontal targets")
			"F08":
				expect(not b.mechanics.living_window(id, "temper").is_empty(), "forge slam starts or refreshes active temper")
				expect(facts(b.events, "spark_burst", str(intro.id)).size() == 1, "forge slam sprays real secondary sparks")
			"M04": expect(b.position.distance_to(front.position) < gap - 20 and b.mechanics.exposures.has(front.id),
				"Bagua immediately pulls and marks the mob")
			"M03": expect(front.knockback_velocity.x > 225 and front.poise <= 162, "shield shockwave pushes and strips meaningful poise")
			"F02": expect(clearable not in b.projectiles and protected in b.projectiles and facts(b.events, "projectile_cleared", str(intro.id)).size() == 1,
				"draw slash clears ordinary hostile projectiles and retains protected ones")
			"F03": expect(actor.hp > actor_hp and b.characters.JIA.shield > 0 and b.characters.N01.hp == 0,
				"medicine heals the incoming fighter, shields a full-HP ally, and skips the dead")
		b.enemies.clear()
		b.projectiles.clear()
		b.request_switch(-incoming_direction)
		b.tick(.5, Vector2.ZERO)
		expect(facts(b.events, "intro_strike").size() == 1, "other fighter can spend a separate intro cooldown")
		b.request_switch(incoming_direction)
		b.tick(.5, Vector2.ZERO)
		expect(b.current() == actor and facts(b.events, "intro_strike").is_empty(), "switch is allowed while the incoming intro cools down")
		b.request_switch(-incoming_direction)
		b.tick(.5, Vector2.ZERO)
		b.request_switch(incoming_direction)
		b.tick(2.5, Vector2.ZERO)
		expect(facts(b.events, "intro_strike").size() == 1, id + " can re-enter with a strike at four seconds")
		var dead := battle(["JIA", other])
		dead.characters[other].dead = true
		dead.request_switch(1)
		dead.tick(0, Vector2.ZERO)
		expect(dead.current().id == "JIA" and facts(dead.events, "intro_strike").is_empty(), "Q/E cannot trigger a dead member's intro")

func verify_intro_cover() -> void:
	for stage_id: String in ["B12", "B18"]:
		var obstacle_id := "cart_west" if stage_id == "B12" else "pillar_nw"
		for id: String in ["JIA", "F08", "M03", "F02"]:
			var b := battle(["JIA", "F08" if id == "JIA" else id], stage_id)
			b.enemies.clear()
			var obstacle: Dictionary = b.solid_obstacles[obstacle_id]
			var cap: Vector2 = obstacle.b
			var radius: float = obstacle.radius
			b.position = cap + Vector2(radius * .7, radius + 14)
			b.facing = Vector2.UP
			var covered := foe(b, Vector2(0, -2 * (radius + 14)))
			var exposed := foe(b, cap + Vector2(radius + 24, -20) - b.position)
			var covered_prop: RefCounted = b.props._add("covered_intro", "ghost_lantern", covered.position, 19, 1000)
			var exposed_prop: RefCounted = b.props._add("exposed_intro", "ghost_lantern",
				cap + Vector2(radius + 51, 18), 19, 1000)
			var intro: Resource = C.definition(id).intro
			var label := id + " at " + obstacle_id
			expect(b.position.distance_to(covered.position) <= intro.reach + covered.radius
				and b.position.distance_to(covered_prop.position) <= intro.reach + covered_prop.radius,
				label + " covered fixtures are in reach")
			b.active = 1 if id == "JIA" else 0
			b.request_switch(-1 if id == "JIA" else 1)
			b.tick(0, Vector2.ZERO)
			expect(facts(b.events, "intro_strike", str(intro.id)).size() == 1, label + " triggers the intro on switch")
			expect(covered.hp == covered.max_hp and covered_prop.hp == 1000, label + " blocks enemy and prop damage")
			expect(exposed.hp < exposed.max_hp and exposed_prop.hp < 1000, label + " hits both exposed targets")
			if id == "F08":
				expect(covered.position.distance_to(exposed.position) < float(intro.params.burst_radius)
					and facts(b.events, "spark_burst", str(intro.id)).size() == 1, label + " tests sparks reaching the cover")

func press(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	event.shift_pressed = code == KEY_SHIFT
	viewport.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	viewport.push_input(event, true)

func watch_playbacks(feedback: Node, playbacks: Array[WeakRef]) -> void:
	for voice: AudioStreamPlayer in feedback.voices:
		if voice.has_stream_playback(): playbacks.append(weakref(voice.get_stream_playback()))

func check_hud(dimensions: Vector2i, layout: String) -> void:
	viewport.size = dimensions
	view.hud.set_layout(layout)
	view.refresh()
	await process_frame
	view.refresh()
	var hud: Control = view.hud.presentation
	var label: Label = hud.dash_label
	var screen := Rect2(Vector2.ZERO, Vector2(dimensions)).grow(-8)
	expect(screen.encloses(label.get_global_rect()) and label.text.contains("绝闪"), "dash feedback fits %s %s" % [layout, dimensions])
	var adjacent: Array = [hud.switch_label, hud.experience_label] if layout == SETTINGS.HUD_LAYOUT_TEAM_BAND else [hud.actor_name, hud.skills[0].hit, hud.skills[1].hit]
	for control: Control in adjacent:
		expect(not label.get_global_rect().intersects(control.get_global_rect()), "dash status clears adjacent HUD items")
	if DisplayServer.get_name() == "headless": return
	view.canvas.refresh(false)
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	expect(image.get_size() == dimensions, "HUD is rendered at the native test resolution")
	var center: Vector2 = view.canvas.origin + HURTBOX.center(view.battle.position) * view.canvas.world_scale
	var red := false
	for y in range(-2, 3):
		for x in range(-2, 3):
			var pixel := image.get_pixelv(Vector2i(center.round()) + Vector2i(x, y))
			red = red or (pixel.r > .87 and pixel.g < .25 and pixel.b < .40)
	expect(red, "red hurtbox renders above the perfect-dodge ring")
	if not capture_dir.is_empty(): image.save_png(capture_dir.path_join("%s-%d.png" % [layout, dimensions.x]))

func verify_presentation() -> void:
	SETTINGS.save_keycode(SETTINGS.ACTION_INTERACT, KEY_R)
	var definitions := {}
	for person in JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/chronicle/characters.json")): definitions[person.id] = person
	viewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	view = VIEW.new()
	view.theme = THEME.make_theme()
	view.setup(request(["JIA", "F08", "F03"]), definitions)
	viewport.add_child(view)
	view.set_physics_process(false)
	var b: RefCounted = view.battle
	isolate(b)
	view.canvas.presentation_events.connect(func(rows: Array): confirmed.append_array(rows))
	var feedback: Node = view.canvas.combat_feedback
	var playbacks: Array[WeakRef] = []
	feedback.trace_enabled = true
	await process_frame
	expect(SETTINGS.load_keycode(SETTINGS.ACTION_INTERACT) == KEY_R, "dash input registration preserves the saved story binding")
	view._physics_process(0)
	var buttons := view.find_children("*", "Button", true, false)
	if not buttons.is_empty(): buttons[0].grab_focus()
	press(KEY_SPACE)
	view._physics_process(.06)
	watch_playbacks(feedback, playbacks)
	expect(not b.paused and facts(confirmed, "dash_start").size() == 1, "Space starts a real dash with a focused pause button")
	view._physics_process(1.25)
	press(KEY_E)
	view._physics_process(0)
	watch_playbacks(feedback, playbacks)
	press(KEY_Q)
	view._physics_process(.5)
	watch_playbacks(feedback, playbacks)
	var intros := facts(confirmed, "intro_strike")
	expect(intros.size() == 2 and intros[0].id == "F08" and intros[1].id == "JIA", "physical E and Q activate their incoming strikes")
	expect(feedback.trace_records.any(func(row): return row.stage == "intro_strike" and row.cue == "weapon_entry"),
		"confirmed intro starts a layered weapon entry in the shared mixer")
	b.projectiles.append(bullet(HURTBOX.center(b.position) + b.facing * 22))
	b.current().mp = 20.0
	press(KEY_SHIFT)
	view._physics_process(.04)
	watch_playbacks(feedback, playbacks)
	expect(facts(confirmed, "dash_start").size() == 2 and facts(confirmed, "perfect_dodge").size() == 1, "physical Shift works as the alternate dash key")
	expect(feedback.trace_records.any(func(row): return row.cue == "perfect_chime"), "perfect dodge has a distinct metallic chime")
	expect(view.canvas.impacts.marks.any(func(mark): return mark.kind == "dash") and view.canvas.impacts.marks.any(func(mark): return mark.kind == "perfect_dodge"),
		"dash trail and dodge glint follow confirmed facts")
	for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]:
		for layout in [SETTINGS.HUD_LAYOUT_SIMPLE, SETTINGS.HUD_LAYOUT_TEAM_BAND]:
			await check_hud(dimensions, layout)

	view._physics_process(.14)
	var enemy := foe(b, Vector2(101, 0))
	b.current().combo_step = 3
	b.current().combo_remaining = 1.0
	b.current().cooldowns.JIA_basic = 0.0
	view._physics_process(1.0 / 60)
	watch_playbacks(feedback, playbacks)
	expect(view.canvas.camera.shake == Vector2.ZERO, "confirmed combo-3 applies no camera shake")
	expect(feedback.trace_records.any(func(row): return row.cue == "heavy_contact"), "finisher layers a heavy contact transient")
	enemy.position = b.position + Vector2(101, 0)
	b.current().mp = b.current().stats.mp
	b.current().cooldowns.jia_sweep = 0.0
	b.request_skill(0)
	view._physics_process(0)
	expect(not facts(confirmed, "damage_dealt", "jia_sweep").is_empty() and view.canvas.camera.shake == Vector2.ZERO,
		"confirmed J contact carries local feedback without camera shake")
	enemy.position = b.position + Vector2(101, 0)
	b.current().mp = b.current().stats.mp
	b.current().cooldowns.jia_break = 0.0
	b.request_skill(1)
	view._physics_process(0)
	watch_playbacks(feedback, playbacks)
	var shaken: Vector2 = view.canvas.camera.shake
	var base_scale := minf(viewport.size.x / 1280.0, viewport.size.y / 720.0)
	near(shaken.length(), 1.6 * base_scale, "confirmed K makes a single restrained camera nudge")
	var clock: float = view.canvas.impacts.clock
	view.toggle_pause()
	view._physics_process(.1)
	expect(view.canvas.camera.shake == shaken and view.canvas.impacts.clock == clock, "pause freezes shake and effect aging")
	SETTINGS.save_comfort("reduced_motion", true)
	SETTINGS.save_comfort("reduced_flash", true)
	SETTINGS.save_audio_muted(true)
	view._physics_process(.1)
	expect(view.canvas.camera.shake == Vector2.ZERO and view.canvas.impacts.reduced_flash,
		"low-motion and low-flash settings take effect during pause")
	view.toggle_pause()
	var started: int = feedback.audio.counters.started
	b.current().cooldowns.jia_break = 0.0
	b.current().mp = b.current().stats.mp
	b.request_skill(1)
	view._physics_process(0)
	expect(not facts(confirmed, "damage_dealt", "jia_break").is_empty() and enemy.hp < enemy.max_hp, "muted and reduced-motion play still resolves the K attack")
	expect(view.canvas.camera.shake == Vector2.ZERO and feedback.audio.counters.started == started
		and feedback.audio.records.all(func(row): return row.is_empty()), "reduced motion suppresses impact shake and mute stops all combat layers")
	SETTINGS.save_audio_muted(false)
	SETTINGS.save_sfx_volume(0)
	expect(not feedback.audio.play_cue("perfect_chime", b.position, {"category":"player_skill"}), "zero SFX volume also suppresses the new sounds")
	for player in view.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	viewport.queue_free()
	await process_frame
	# AudioStreamPlayer.stop() releases playback on the mixer thread.
	var deadline := Time.get_ticks_msec() + 1000
	while playbacks.any(func(ref): return ref.get_ref() != null) and Time.get_ticks_msec() < deadline:
		await create_timer(maxf(.001, AudioServer.get_time_to_next_mix() + .001)).timeout
	expect(playbacks.all(func(ref): return ref.get_ref() == null), "combat playbacks release before test shutdown")

func run() -> void:
	expect(ProjectSettings.globalize_path("user://").begins_with("/tmp/"), "settings and saves use isolated storage")
	if failures: quit(1); return
	verify_dash()
	verify_contact_order()
	verify_empowered_skill()
	verify_obstacles_and_melee()
	verify_combo()
	verify_intros()
	verify_intro_cover()
	await verify_presentation()
	print("CHRONICLE_VS3_ACTION_SMOKE ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
