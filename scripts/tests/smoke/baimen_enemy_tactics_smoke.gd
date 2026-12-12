extends SceneTree
## Real stage definitions and action state machines. No campaign writes or random input.
const B := preload("res://scripts/battle/battle_session.gd")
const D := preload("res://scripts/battle/stage_director.gd")
const E := preload("res://scripts/content/enemy_catalog.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const S := preload("res://scripts/battle/enemy_system.gd")
const G := preload("res://scripts/battle/enemy_geometry.gd")
const H := preload("res://scripts/battle/player_hurtbox.gd")
const RESOLVE := preload("res://scripts/battle/combat_resolver.gd")
const PLAYER := Vector2(1600, 900)
const DT := 1.0 / 60.0
var checks := 0
var failures := 0
var director := D.new(C.stage("B01"), 311)
var seen := {}

func _init() -> void: call_deferred("run")

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func unit(id: String, offset: Vector2) -> RefCounted:
	var body := director.spawn(id, PLAYER + offset)
	body.cooldown = 0
	seen[id] = true
	return body

func run() -> void:
	expect(ProjectSettings.globalize_path("user://").begins_with("/tmp/"), "isolated enemy tactics test")
	if failures:
		quit(1)
		return
	frontline()
	cover()
	volley()
	backline()
	shrine()
	broods()
	heavy_attacks()
	priority()
	interception()
	for id in E.ordinary_ids() + ["L00"] + E.elite_ids() + ["D01", "D03", "D05"]:
		expect(seen.has(id), "executed " + id)
	print("BAIMEN_ENEMY_TACTICS_SMOKE ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(1 if failures else 0)

func frontline() -> void:
	for id in ["E01", "L00", "D01", "E04", "L03"]:
		for side in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var body := unit(id, side * (82 if id == "L00" else 45))
			var start := S.step([body], PLAYER, DT)
			expect(body.windup > 0 and start.hits.is_empty() and G.contains_actor(body.telegraph, PLAYER), id + " warns over the actual core")
			if body.behavior_id == "E04": expect(not body.guard_active, id + " exposes its front when committing")
			var locked: Dictionary = body.telegraph.duplicate()
			var end := S.step([body], PLAYER, body.windup + DT)
			expect(end.hits.size() == 1 and body.cooldown > 0 and body.telegraph.is_empty(), id + " hits once then recovers")
			expect(not G.contains_actor(locked, PLAYER + side.orthogonal() * 155), id + " sideways escape")
	var chaff := unit("E01", Vector2(-295, 0))
	var child := unit("D01", Vector2(-295, 0))
	S.step([chaff, child], PLAYER, .15)
	expect(absf(child.position.y - PLAYER.y) > 2 * absf(chaff.position.y - PLAYER.y), "reinforcement takes a wider flank")
	var shield := unit("E04", Vector2(135, 0))
	S.step([shield], PLAYER, DT)
	expect(shield.guard_active and shield.aim == Vector2.LEFT, "first shield faces the player even from the right")
	var hp: float = shield.hp
	var hit := {"damage":10.0, "slow":0.0, "duration":0.0, "direct":true, "impact_origin":PLAYER}
	RESOLVE.hit_enemy(shield, hit)
	expect(is_equal_approx(hp - shield.hp, 6), "guard actually reduces a frontal hit")
	expect(shield.apply_poise_damage(36) and not shield.guard_active, "breaking the shield drops the guard")
	var elite := unit("L03", Vector2(-140, 0))
	var escort := director.derivative(S.step([elite], PLAYER, DT).spawns[0], [elite])
	S.step([elite, escort], PLAYER, DT)
	expect(elite.protection_remaining > 0, "nearby escort starts protection")
	escort.position = elite.position + Vector2(245, 0)
	S.step([elite, escort], PLAYER, DT)
	expect(elite.protection_remaining == 0 and elite.rule_cooldown > 0, "separation severs the tether without refreshing it")
	elite.rule_cooldown = 0
	escort.position = elite.position + Vector2(50, 0)
	S.step([elite, escort], PLAYER, DT)
	expect(elite.protection_remaining > 0 and elite.apply_poise_damage(105) and elite.protection_remaining == 0, "stagger breaks the renewed tether")

func cover() -> void:
	for id in ["E03", "E10", "L05", "E02"]:
		var body := unit(id, Vector2(-285, -36))
		var world := {"hazards":[], "patterns":[], "solids":{"post":Rect2(1450, 790, 42, 150)}}
		S.step([body], PLAYER, DT, world)
		var tell: Dictionary = body.telegraph.duplicate()
		expect(tell.length < 135 and not G.contains_actor(tell, PLAYER), id + " cover clips the warning")
		var out := S.step([body], PLAYER, body.windup + DT, world)
		expect(out.hits.is_empty(), id + " cover protects on release")
		if id == "E03":
			out = S.step([body], PLAYER, body.active_remaining + DT, world)
			expect(out.hits.is_empty() and body.position.x < 1450 and body.wall_stun_remaining > 0, "beast stops at cover and is stunned")
		if id in ["E10", "L05"]:
			expect(world.hazards[0].kind == "slow_strip" and world.hazards[0].length == tell.length, id + " slowdown ends at the warned line")
			if id == "L05":
				expect(world.hazards.size() == 2 and world.hazards[1].phase == "tell" and world.hazards[1].origin == tell.origin, "mirror repeats only on its original line")
				var again := S.step([body], PLAYER, 1.03, world)
				expect(again.hits.is_empty() and world.hazards.size() == 1, "old echo cannot hit through cover or repeat")

func volley() -> void:
	for id in ["E02", "E05", "L02"]:
		var source := unit(id, Vector2(-210, -36))
		source.cooldown = .1
		var living := [source]
		var world := {"patterns":[]}
		for spawn in S.step(living, PLAYER, DT, world).spawns:
			var anchor := director.derivative(spawn, living)
			seen[anchor.definition_id] = true
			living.append(anchor)
		S.step(living, PLAYER, .11, world)
		var g: Dictionary = source.telegraph.duplicate(true)
		expect(g.warning_policy == "aim" and g.projectile_only, id + " aim is not an instant hit zone")
		if id == "L02":
			expect(g.fan_rays.size() == 9 and living.size() == 3, "two live lamps warn nine rays")
			living[1].dead = true
			S.step(living, PLAYER, DT, world)
			expect(source.telegraph.fan_rays.size() == 5, "first lamp removes outside rays even during windup")
		var off := PLAYER + Vector2(0, 180)
		var first := S.step(living, off, source.windup + DT, world)
		var expected := 1 if id == "E02" else 7 if id == "E05" else 5
		expect(first.hits.is_empty() and first.projectiles.size() == expected and world.patterns.size() == 1, id + " distinct finite opening salvo")
		if id == "L02": living[2].dead = true
		var second := S.step(living, off, .41, world)
		expect(second.projectiles.size() == (1 if id == "L02" else expected) and world.patterns.is_empty(), id + " second salvo respects anchor loss")
		for bullet in first.projectiles + second.projectiles:
			var direction: Vector2 = bullet.velocity.normalized()
			var matches := direction.is_equal_approx(g.direction)
			for tip: Vector2 in g.get("fan_rays", []):
				if direction.is_equal_approx(Vector2(g.origin).direction_to(tip)): matches = true
			expect(matches and bullet.clearable, id + " fires only along advertised, interceptable lanes")

func backline() -> void:
	var pot := unit("E06", Vector2(-240, 0))
	var world := {"hazards":[], "actor_previous":PLAYER - Vector2(3, 0)}
	S.step([pot], PLAYER, DT, world)
	var site: Vector2 = pot.telegraph.origin
	expect(site.x > PLAYER.x and site.x < PLAYER.x + 48, "pot anticipates a short walking step")
	S.step([pot], PLAYER + Vector2(0, 185), pot.windup + DT, world)
	expect(world.hazards.size() == 1 and world.hazards[0].origin == site, "pot never follows a sidestep")
	for id in ["E07", "L01"]:
		var flag := unit(id, Vector2(-146, 0))
		var group := [flag]
		for follower_id in ["E01", "E01", "E01", "E09"]:
			var follower := unit(follower_id, Vector2(-120, 45))
			follower.cooldown = 20
			group.append(follower)
		S.step(group, PLAYER, DT)
		var recipients: Array = flag.telegraph.beneficiaries
		expect(recipients.size() == 3 and (group[4].id in recipients) == (id == "L01"), id + " command chooses the right three")
		group[1].position += Vector2(500, 0)
		var out := S.step(group, PLAYER, flag.windup + DT)
		expect(group[1].command_remaining == 0 and group[2].command_remaining > 0 and out.hits.is_empty(), id + " moving outside the circle defeats the command")
		expect(group.filter(func(e): return e.command_remaining > 0).size() == 2, id + " no unannounced substitution")

func shrine() -> void:
	var healer := unit("E08", Vector2(-100, 0))
	var group := [healer]
	for i in 3:
		var troop := unit("E01", Vector2(-60, i * 20))
		troop.cooldown = 20
		troop.hp *= .4
		group.append(troop)
	S.step(group, PLAYER, DT)
	expect(healer.telegraph.beneficiaries.size() == 2, "shrine locks only two beneficiaries")
	group[1].position += Vector2(400, 0)
	S.step(group, PLAYER, healer.windup + DT)
	expect(group[1].healing_received == 0 and group[2].healing_received > 0 and group[3].healing_received == 0, "pulling one target away does not redirect healing")
	var start: Vector2 = healer.position
	healer.cooldown = 0
	S.step([healer], PLAYER + Vector2(0, 280), DT)
	expect(healer.position == start and healer.windup == 0, "unattended shrine stays anchored and spends no major slot")

func broods() -> void:
	var distances := []
	for id in ["E11", "L04"]:
		var source := unit(id, Vector2(-150, 0))
		S.step([source], PLAYER, DT)
		var out := S.step([source], PLAYER, source.windup + DT)
		expect(out.spawns.size() == 2 and out.hits.is_empty(), id + " lays a finite pair")
		var eggs := [source]
		for descriptor in out.spawns:
			var egg := director.derivative(descriptor, eggs)
			seen[egg.definition_id] = true
			eggs.append(egg)
		distances.append(eggs[1].position.distance_to(eggs[2].position))
		eggs[1].dead = true
		source.cooldown = 20
		expect(S.step(eggs, PLAYER, 1.98).spawns.is_empty(), id + " no premature hatch")
		if id == "L04": source.dead = true
		out = S.step(eggs, PLAYER, .03)
		if id == "L04":
			expect(out.spawns.is_empty() and eggs[2].death_reason == "source_cancel", "killing source on the hatch tick cancels remaining eggs")
		else:
			expect(out.spawns.size() == 1 and out.spawns[0].definition_id == "D01", "a broken egg never spawns a soldier")
			var troop := director.derivative(out.spawns[0], eggs)
			expect(troop.xp == 0 and not troop.counts_for_threshold, "no farmable hatch reward")
			source.spawned_total = 4
			source.cooldown = 0
			source.attack_index = 0
			S.step([source], source.position + Vector2(40, 0), DT)
			expect(source.attack == "swipe", "exhausted coffin switches to melee")
	expect(distances[1] > distances[0], "elite lays eggs farther apart")

func heavy_attacks() -> void:
	for id in ["E09", "L06", "E12"]:
		var body := unit(id, Vector2(-115, -36))
		var world := {"hazards":[]}
		var first_gap := 0.0
		for index in body.actions.size():
			body.cooldown = 0
			world.hazards.clear()
			S.step([body], PLAYER, DT, world)
			var tell: Dictionary = body.telegraph.duplicate()
			if index == 0: first_gap = tell.volley_gap_angle
			if index == 1: expect(first_gap * tell.volley_gap_angle < 0, id + " changes open side on the second strike")
			if tell.shape == "ring_gap":
				expect(is_equal_approx(tell.volley_gap_angle, tell.gap_angle) and tell.volley_gap_width >= tell.gap_width, "stone ring and bullets share a corridor")
			var out := S.step([body], PLAYER, body.windup + DT, world)
			expect(not out.projectiles.is_empty(), id + " impact releases actual orbs")
			for shot in out.projectiles:
				expect(absf(wrapf(shot.velocity.angle() - tell.volley_gap_angle, -PI, PI)) >= tell.volley_gap_width * .5 - .001, id + " leaves the shown escape lane clear")
			if id == "L06":
				expect(world.hazards.size() == 1 and world.hazards[0].shape == "marker" and world.hazards[0].origin == H.center(PLAYER), "thunder mark locks one delayed site")

func priority() -> void:
	var archer := unit("E02", Vector2(-200, 0))
	var boss := director.spawn("B01", PLAYER + Vector2(130, 0))
	boss.cooldown = 0
	var group := [archer, boss]
	S.step(group, PLAYER, DT, {"config":{"action_budget":{"major":1}}})
	expect(boss.windup > 0 and archer.windup == 0 and group.front() == archer, "new boss can claim the free major slot without reordering the session")
	for id in ["B07", "B14"]:
		var leader := director.spawn(id, PLAYER + Vector2(-200, 0))
		leader.cooldown = 0
		leader.attack_index = 1
		S.step([leader], PLAYER, DT)
		expect(leader.attack == "swipe" and leader.attack_index == 3, id + " skips an empty command and uses the next authored sweep once")

func interception() -> void:
	var b := B.new({"attempt_id":"archer-counter", "members":["JIA", "F02"],
		"characters":{"JIA":C.record("JIA", 10), "F02":C.record("F02", 10)},
		"equipment":{"weapon":"plain_blade", "armor":"cloth_armor", "accessory":""}, "stage":C.stage("B01"), "seed":203})
	b.director.spawn_remaining = 100
	var archer: RefCounted = b.director.spawn("E02", H.center(b.position) + Vector2(245, 0))
	archer.cooldown = 0
	b.enemies.append(archer)
	b.current().cooldowns[C.basic("JIA", b.equipment).id] = 100
	for ability in C.definition("JIA").automatic: b.current().cooldowns[ability.id] = 100
	var before: float = b.current().hp
	var cleared := false
	for tick in 123:
		b.tick(DT, Vector2.ZERO)
		for event in b.events:
			if event.kind == "projectile_cleared" and event.source == "F02" and event.enemy_id == archer.id and event.definition_id == "E02":
				cleared = true
	expect(cleared and b.current().hp == before, "real guard intercepts a real archer and preserves projectile provenance")
	b._finish("failed")
