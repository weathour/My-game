extends SceneTree
## Mechanical contracts exercised through real battle ticks, casts and enemy releases.
const BATTLE := preload("res://scripts/battle/battle_session.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const ENEMY := preload("res://scripts/content/enemy_catalog.gd")
const A := preload("res://scripts/content/ability_definition.gd")
const HURTBOX := preload("res://scripts/battle/player_hurtbox.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")
const RULES := "res://scripts/tests/fixtures/balance/white-gate-vs1.json"
const DT := 1.0 / 60.0
var rules: Dictionary
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("run")

func expect(value: bool, message: String) -> void:
	checks += 1
	if value: return
	failures += 1
	push_error(message)

func near(value: float, expected: float, message: String) -> void:
	expect(absf(value - expected) < 0.001, "%s (actual %.4f, expected %.4f)" % [message, value, expected])

func fixture(members: Array = ["JIA"], stage_id: String = "B01") -> RefCounted:
	var stage := C.stage(stage_id)
	if stage_id != "B18":
		stage.boss_time = 1000.0
		stage.boss_kills = 1000
	var records := {}
	for id in members: records[id] = C.record(id, 8)
	var b := BATTLE.new({"attempt_id":"white-gate-vs1", "members":members, "characters":records, "equipment":{}, "stage":stage, "seed":4321})
	b.director.spawn_remaining = 1000
	for actor in b.characters.values():
		actor.stats.regen = 0
		actor.cooldowns[str(C.basic(actor.id, {}).id)] = 1000
	return b

func enemy(b: RefCounted, kind: String, point: Vector2, stationary: bool = true) -> RefCounted:
	var body: RefCounted = b.director.spawn(kind, point)
	b.enemies.append(body)
	if stationary:
		body.hp = 10000
		body.max_hp = 10000
		body.cooldown = 1000
		body.speed = 0
	return body

func rows(events: Array, kind: String) -> Array:
	return events.filter(func(event): return event.kind == kind)

func events_for(events: Array, kind: String, ability: String) -> Array:
	return rows(events, kind).filter(func(event): return event.get("ability", "") == ability)

func advance(b: RefCounted, frames: int) -> Array:
	var events := []
	for frame in frames:
		b.tick(DT, Vector2.ZERO)
		events.append_array(b.events)
	return events

func bullet(point: Vector2, velocity: Vector2, index: int, clearable: bool = true) -> Dictionary:
	return {"position":point, "velocity":velocity, "hostile":true, "life":5.0, "damage":35.0, "clearable":clearable,
		"hit_radius":5.0, "source_id":901, "action_serial":34, "bullet_index":index}

func knockback_and_wall_slam() -> void:
	var b := fixture()
	var chaff := enemy(b, "E01", b.position + Vector2(80, 0))
	var heavy := enemy(b, "E09", b.position + Vector2(70, 76))
	var boss := enemy(b, "B12", b.position + Vector2(110, -80))
	var elite := enemy(b, "card_elite", b.position + Vector2(340, 0))
	boss.initialized = true
	expect(chaff.max_poise == 0 and heavy.max_poise > 0 and elite.max_poise > heavy.max_poise and boss.mass == INF,
		"rank supplies mass and poise only to eligible enemies")
	b.current().cooldowns.erase("JIA_basic")
	var hits := advance(b, 8)
	expect(events_for(hits, "knockback", "JIA_basic").size() > 0 and chaff.position.x > b.position.x + 87,
		"normal foreground sweep produces noticeable light displacement")
	var chaff_start: Vector2 = chaff.position
	var heavy_start: Vector2 = heavy.position
	var boss_start: Vector2 = boss.position
	b.request_skill(0)
	hits = advance(b, 12)
	expect(events_for(hits, "damage_dealt", "jia_sweep").size() == 3, "JIA J sweeps across the mob and both resistant targets")
	expect(chaff.position.distance_to(chaff_start) > 58 and heavy.position.distance_to(heavy_start) < 40 and boss.position == boss_start,
		"ordinary sweep displacement exceeds heavy displacement and bosses stay at their anchor")
	var permanent: Dictionary
	for registered in [false, true]:
		b = fixture()
		permanent = b.solid_obstacles.duplicate(true)
		var boundary := SPACE.SIZE.x if not registered else 1820.0
		b.position.x = boundary - 135.0
		if registered: b.register_solid_obstacle("test-wall", Rect2(boundary, b.position.y - 75, 15, 150))
		var target := enemy(b, "E01", Vector2(boundary - 31, b.position.y))
		b.request_skill(0)
		var events := advance(b, 18)
		var contacts := rows(events, "wall_slam")
		expect(contacts.size() == 1, "one wall impact per impulse, registered=%s" % registered)
		if contacts.is_empty(): continue
		var contact: Dictionary = contacts[0]
		expect(contact.enemy_id == target.id and contact.source == "JIA" and contact.normal == Vector2.LEFT, "wall slam confirms target, source and surface normal")
		expect(contact.obstacle_id == ("test-wall" if registered else ""), "wall slam distinguishes solid obstacle from arena bounds")
		near(contact.damage, b.current().stats.attack * 0.45, "wall slam applies separate bonus damage")
		near(contact.stun_remaining, rules.wall_stun_seconds, "wall slam emits the actual stun duration")
		expect(target.wall_stun_remaining > 0 and target.state == "wall_stun", "enemy is stopped while wall stun is active")
		advance(b, 45)
		expect(target.wall_stun_remaining <= 0 and target.state != "wall_stun", "wall stun expires")
	b.remove_solid_obstacle("test-wall")
	expect(b.solid_obstacles == permanent, "removing the temporary wall leaves all stage cover intact")

func vortex_and_expansion() -> void:
	var grouped_damage := 0
	for members in [["JIA"], ["JIA", "M04"]]:
		var b := fixture(members)
		var cluster: Array = []
		for offset in [Vector2(121, 0), Vector2(225, 105), Vector2(225, -100)]:
			cluster.append(enemy(b, "E01", b.position + offset))
		var events := advance(b, 57)
		if members.size() == 2:
			var releases := rows(events, "companion_support")
			expect(releases.size() == 1 and releases[0].companion_id == "M04" and releases[0].support_kind == "vortex"
				and releases[0].position == cluster[0].position and releases[0].radius == 185.0, "M04 autonomously resolves a cluster-centered vortex")
			expect(rows(events, "vortex_pull").size() > 4 and cluster[0].position.distance_to(cluster[1].position) < 40,
				"vortex moves separated mobs smoothly into the same footprint")
			expect(b.mechanics.exposures.has(cluster[2].id), "vortex pulse marks enemies vulnerable")
			expect(b.presentation_states().any(func(s): return s.kind == "vortex_zone" and s.position == cluster[0].position), "live vortex publishes its actual center and lifetime")
		b.request_skill(0)
		var strikes := events_for(advance(b, 1), "damage_dealt", "jia_sweep")
		expect(strikes.size() == (1 if members.size() == 1 else 3), "same JIA cleave hits one ungrouped or three grouped targets")
		grouped_damage += strikes.size()
		if members.size() == 1: continue
		# Move beyond personal AoE range. Detonation still belongs to the array.
		b.position += Vector2(-380, 0)
		b.request_switch(1)
		b.request_skill(0)
		var expand := rows(advance(b, 1), "vortex_zone")
		expect(expand.size() == 1 and expand[0].phase == "expanded" and expand[0].radius == 245,
			"foreground M04 expands his own deployed vortex")
		b.request_skill(1)
		var detonation := advance(b, 1)
		expect(events_for(detonation, "damage_dealt", "M04_bind").size() == 3 and b.mechanics.fields.is_empty(),
			"foreground detonation damages the cluster around the deployed center and consumes it")
		expect(rows(detonation, "vortex_zone").any(func(event): return event.phase == "detonated" and event.cast > 0),
			"detonation publishes its own cast, footprint and center")
	expect(grouped_damage == 4, "shared grouping has a measurable effect across the comparison")

func probe(b: RefCounted, target: RefCounted, poise: float, attack_scale: float = 0.25) -> float:
	var hit := A.make("vs1_probe", "Probe", A.Kind.NOVA, attack_scale, 270, 1.0)
	hit.poise_damage = poise
	b.current().cooldowns.erase("vs1_probe")
	var hp: float = target.hp
	expect(b._cast(hit, b.current(), true), "reference strike through the normal ability gate")
	b._resolve_hits()
	return hp - target.hp

func boss_break_and_transition() -> void:
	var b := fixture(["JIA"], "B12")
	var boss := enemy(b, "boss", b.position + Vector2(157, 0), false)
	near(boss.max_poise, rules.boss_poise.B12[0], "B12 uses its VS1 poise budget")
	probe(b, boss, 60)
	near(boss.poise, 80, "first attack drains poise without staggering")
	boss.cooldown = 0
	var telling := advance(b, 1)
	expect(boss.windup > 0 and not boss.telegraph.is_empty() and not rows(telling, "enemy_tell").is_empty(), "B12 starts a real authored warning")
	b.hazards.append({"owner_id":boss.id, "phase":"tell"})
	b.pending_patterns.append({"source_id":boss.id})
	b.projectiles.append(bullet(b.position + Vector2(-400, -150), Vector2.LEFT, 1))
	b.projectiles[0].source_id = boss.id
	b.request_skill(1)
	var broken := advance(b, 1)
	var stagger := rows(broken, "stagger_break")
	expect(stagger.size() == 1 and stagger[0].enemy_id == boss.id and stagger[0].rank == "boss" and stagger[0].position == boss.position,
		"JIA K confirms a stagger break at the interrupted boss")
	near(boss.stagger_remaining, rules.stagger_seconds, "break starts a full 2.5-second window")
	expect(boss.windup == 0 and boss.telegraph.is_empty() and b.hazards.is_empty() and b.pending_patterns.is_empty(),
		"break cancels windup, delayed warnings and unreleased salvos")
	expect(b.projectiles.size() == 1 and rows(broken, "enemy_release").is_empty(), "already released projectile remains in the world")
	var exposed: float = b.mechanics.exposures[boss.id].multiplier
	var loss := probe(b, boss, 1000)
	near(loss, b.current().stats.attack * 0.25 * (1 + exposed) * float(rules.stagger_damage_multiplier),
		"stagger applies 1.45x incoming damage on top of exposure")
	near(boss.stagger_remaining, rules.stagger_seconds, "poise damage does not extend the break")
	var paused_events := advance(b, 149)
	expect(rows(paused_events, "enemy_tell").is_empty() and rows(paused_events, "enemy_release").is_empty() and boss.poise == 0,
		"boss cannot start or finish another attack inside stagger")
	advance(b, 1)
	expect(boss.stagger_remaining == 0 and boss.poise == boss.max_poise and boss.poise_immunity_remaining > 0,
		"poise resets and enters brief immunity on stagger recovery")
	probe(b, boss, 1000)
	near(boss.poise, boss.max_poise, "post-break immunity rejects even very large poise hits")
	advance(b, 91)
	expect(boss.poise_immunity_remaining <= 0, "post-break poise immunity expires")
	probe(b, boss, 1000)
	expect(boss.stagger_remaining > 0, "boss becomes breakable again after the immunity interval")

	b = fixture(["JIA"], "B18")
	boss = b.enemies[0]
	boss.position = b.position + Vector2(150, 0)
	var authored := ENEMY.definition("B18")
	for index in 2:
		near(authored.forms[index].max_poise, rules.boss_poise.B18[index], "shared B18 form keeps VS1 poise")
	near(boss.max_poise, b.director.config.boss_poise[0], "B18 duel uses its encounter poise budget")
	probe(b, boss, 1000)
	expect(boss.stagger_remaining > 0, "B18 human form is breakable")
	boss.hp = 50
	probe(b, boss, 1000, 2)
	expect(boss.form_index == 1 and boss.phase_protected() and boss.stagger_remaining == 0, "B18 transition clears the old stagger")
	near(boss.poise, b.director.config.boss_poise[1], "B18 war form starts with fresh poise")
	var bank: float = boss.phase_damage_bank
	probe(b, boss, 1000)
	expect(boss.poise == boss.max_poise and boss.stagger_remaining == 0 and boss.phase_damage_bank > bank,
		"hits during B18 safety bank HP damage without applying poise or breaking the form")
	var duel := advance(b, 100)
	expect(rows(duel, "boss_phase").size() == 1 and b.enemies.size() == 1 and not boss.phase_protected(), "B18 remains a two-form solo fight")

func barrier_and_shield_charge() -> void:
	var b := fixture(["JIA", "M03"])
	var events := advance(b, 1)
	var placed := rows(events, "barrier")
	expect(placed.size() == 1 and placed[0].source == "M03" and placed[0].phase == "deployed", "M03 deploys a real fixed barrier from the background")
	expect(rows(events, "companion_support").any(func(event): return event.support_kind == "barrier" and event.companion_id == "M03"), "barrier deployment identifies its helper")
	if placed.is_empty(): return
	var obstacle: Dictionary = placed[0]
	var point: Vector2 = obstacle.position
	b.projectiles.append(bullet(point + Vector2(85, -36), Vector2(-6000, 0), 5))
	b.projectiles.append(bullet(point + Vector2(85, -170), Vector2(-6000, 0), 6))
	events = advance(b, 2)
	var cleared := rows(events, "projectile_cleared")
	expect(cleared.size() == 1 and cleared[0].bullet_index == 5 and cleared[0].barrier_key == obstacle.key
		and cleared[0].enemy_id == 901 and b.projectiles.size() == 1 and b.current().hp == b.current().stats.hp,
		"continuous interception stops a fast crossing bullet, leaves the outside bullet and prevents damage")
	var charger := enemy(b, "E03", point + Vector2(105, -30), false)
	charger.hp = 10000
	charger.max_hp = 10000
	charger.active_remaining = 0.5
	charger.active_total = 0.5
	charger.current_action = {"action":"charge"}
	charger.telegraph = {"origin":charger.position, "direction":Vector2.LEFT, "length":300.0, "half_width":12.0, "damage":50.0}
	events = advance(b, 18)
	expect(rows(events, "barrier_block").any(func(event): return event.enemy_id == charger.id and event.charging)
		and charger.position.x > point.x and charger.active_remaining <= 0 and b.current().hp == b.current().stats.hp,
		"barrier stops and pushes a charging mob before it reaches the fighter")
	b.position = Vector2(3030, 900)
	var heavy := enemy(b, "E09", Vector2(3148, 900))
	b.request_switch(1)
	b.request_skill(0)
	events = advance(b, 1)
	expect(rows(events, "barrier").size() == 1 and b.current().id == "M03" and b.characters.JIA.shield > 0,
		"foreground high guard deploys a wall and shields the party")
	b.request_skill(1)
	events = advance(b, 30)
	expect(events_for(events, "skill_movement", "M03_field").size() == 1 and heavy.poise == 0
		and rows(events, "stagger_break").any(func(event): return event.enemy_id == heavy.id),
		"foreground shield charge moves the fighter and breaks a heavy enemy")
	expect(events_for(events, "wall_slam", "M03_field").size() == 1, "shield charge can force a wall slam on a resistant enemy")
	events = advance(b, 370)
	expect(rows(events, "barrier").any(func(event): return event.phase == "expired") and b.defenses.barriers.is_empty(), "physical barriers expire")

func projectile_counter_and_dash() -> void:
	var b := fixture(["JIA", "F02"])
	var target := enemy(b, "E01", b.position + Vector2(150, -12))
	var start := HURTBOX.center(b.position)
	for index in 3: b.projectiles.append(bullet(start + Vector2(150, index * 10), Vector2(-900, 0), index))
	b.projectiles.append(bullet(start + Vector2(200, 30), Vector2(-120, 0), 4, false))
	b.projectiles.append({"position":start + Vector2(-200, 140), "velocity":Vector2.ZERO, "hostile":false, "life":5.0})
	var events := advance(b, 8)
	var counters := rows(events, "companion_support")
	expect(rows(events, "projectile_cleared").size() == 3 and b.projectiles.size() == 2, "short guard clears three incoming hostile bullets, skips friendly and protected projectiles")
	expect(counters.size() == 1 and counters[0].support_kind == "projectile_counter" and counters[0].companion_id == "F02"
		and counters[0].recipient == "JIA" and counters[0].direction.x > 0, "one counter slash per guard window identifies owner, fighter and incoming direction")
	expect(events_for(events, "damage_dealt", "guard_counter").size() == 1 and target.hp < target.max_hp, "counter slash deals real damage in its arc")
	var actor: RefCounted = b.current()
	near(actor.shield, actor.stats.hp * C.definition("F02").support.params.shield_ratio, "counter shield is granted on interception")
	b.mechanics.add_shield(actor, 10)
	b.mechanics.receive_hit(actor, 8.0, {})
	advance(b, 125)
	near(actor.shield, 10, "consumed counter shield expires without removing other shields")
	b.projectiles.clear()
	b.request_switch(1)
	advance(b, 1)
	# The entry attack resolves first. Use a fresh bullet to isolate the K path.
	b.projectiles.append(bullet(start + Vector2(97, 0), Vector2.ZERO, 10))
	b.request_skill(1)
	events = advance(b, 1)
	expect(b.current().id == "F02" and b.position.x > SPACE.CENTER.x + 100 and events_for(events, "projectile_cleared", "F02_riposte").size() == 1
		and events_for(events, "damage_dealt", "F02_riposte").size() == 1, "parry-dash slices the path and strikes the target")
	b.projectiles.append(bullet(HURTBOX.center(b.position) + Vector2(35, 50), Vector2.ZERO, 11))
	b.request_skill(0)
	expect(events_for(advance(b, 1), "projectile_cleared", "F02_guard").size() == 1 and b.mechanics.states.F02.windows.has("guard"),
		"manual guard clears local bullets and opens the melee counter window")

func temper_and_heavy_hammer() -> void:
	var b := fixture(["JIA", "F08"])
	var front := enemy(b, "E01", b.position + Vector2(123, 0))
	var flank := enemy(b, "E01", b.position + Vector2(158, 68))
	var events := advance(b, 1)
	expect(rows(events, "companion_support").any(func(event): return event.support_kind == "temper" and event.companion_id == "F08"), "F08 can temper a single other fighter from the background")
	b.current().cooldowns.erase("JIA_basic")
	events = advance(b, 1)
	expect(events_for(events, "damage_dealt", "JIA_basic").size() == 1 and front.hp < front.max_hp and flank.hp < flank.max_hp,
		"wide secondary sparks lift the base sweep's damage onto an out-of-reach enemy")
	expect(flank.knockback_velocity.length() > 100 and rows(events, "companion_support").any(func(event): return event.support_kind == "temper_sparks" and event.target_id == front.id),
		"ordinary direct attack throws a confirmed off-field splash with impulse")
	b.request_switch(1)
	b.request_skill(0)
	b.request_skill(1)
	events = advance(b, 1)
	expect(events_for(events, "cast", "F08_temper").size() == 1 and events_for(events, "spark_burst", "F08_break").size() == 1,
		"foreground hammer can self-temper and release a fiery burst")
	expect(events_for(events, "knockback", "F08_break").size() >= 2 and front.knockback_velocity.length() > 550,
		"foreground heavy hammer applies strong crowd impulse")

func fallen_support_owners() -> void:
	var b := fixture(["JIA", "F08"])
	var front := enemy(b, "E01", b.position + Vector2(108, 0))
	var flank := enemy(b, "E01", b.position + Vector2(157, 52))
	advance(b, 1)
	expect(b.mechanics.states.JIA.windows.has("temper"), "live F08 tempers the fighter before falling")
	b.characters.F08.dead = true
	b.characters.F08.hp = 0
	b.events.clear()
	var basic := C.basic("JIA", {})
	b.current().cooldowns.JIA_basic = 0.0
	expect(b._cast(basic, b.current(), true), "the fighter can still launch a basic attack when F08 has fallen")
	b._resolve_hits()
	expect(front.hp < front.max_hp and flank.hp == flank.max_hp and not b.mechanics.states.JIA.windows.has("temper"),
		"fresh attacks retain normal damage and retire the fallen F08's temper window")
	expect(rows(b.events, "spark_burst").is_empty() and rows(b.events, "companion_support").is_empty()
		and rows(b.events, "damage_dealt").all(func(event): return event.source != "F08"),
		"dead F08 produces no new support facts or spark damage")

	b = fixture(["JIA", "F02"])
	front = enemy(b, "E01", b.position + Vector2(105, 0))
	var center := HURTBOX.center(b.position)
	b.projectiles.append(bullet(center + Vector2(145, 0), Vector2(-9000, 0), 3))
	var events := advance(b, 1)
	expect(rows(events, "projectile_cleared").size() == 1 and b.mechanics.states.JIA.windows.projectile_guard.charges == 2,
		"live F02 intercepts once with charges remaining")
	b.characters.F02.dead = true
	b.characters.F02.hp = 0
	b.current().shield = 0
	b.events.clear()
	var hp: float = front.hp
	b.projectiles.append(bullet(center + Vector2(145, 0), Vector2(-9000, 0), 4))
	var incoming := []
	b._update_projectiles(DT, incoming)
	b._resolve_hits()
	expect(incoming.size() == 1 and not b.mechanics.states.JIA.windows.has("projectile_guard"),
		"the next bullet reaches the fighter and retires the fallen F02's guard")
	expect(front.hp == hp and b.current().shield == 0 and rows(b.events, "companion_support").is_empty()
		and rows(b.events, "projectile_cleared").is_empty(), "dead F02 contributes no new interception, counter damage, or shield")

func sustain_and_experience() -> void:
	var b := fixture(["JIA", "F03", "F07"])
	var actor: RefCounted = b.current()
	actor.hp = actor.stats.hp * 0.24
	var events := advance(b, 1)
	var rescue := rows(events, "companion_support")
	expect(rescue.any(func(event): return event.support_kind == "rescue" and event.companion_id == "F03")
		and rescue.any(func(event): return event.support_kind == "healing_wave"), "critical HP triggers rescue separately from periodic healing")
	near(actor.shield, actor.stats.hp * 0.23, "rescue grants its own capped shield")
	actor.shield = 0
	actor.hp = actor.stats.hp
	b.characters.F03.cooldowns.erase("physician_support")
	events = advance(b, 1)
	near(actor.shield, 48.0, "full-HP periodic wave converts its full healing amount to shield")
	expect(events_for(events, "ability_effect", "physician_support").any(func(event): return event.hp_delta == 0 and event.shield_delta == 48), "confirmed healing wave reports actual conversion")
	b.characters.F07.hp -= 48.0
	b.enemy_slow = 0.45
	b.enemy_slow_remaining = 2
	b.request_switch(1)
	b.request_skill(0)
	events = advance(b, 1)
	expect(rows(events, "cleanse").size() == 1 and b.enemy_slow == 0 and b.characters.F07.hp == b.characters.F07.stats.hp,
		"foreground healing joins party restoration, overheal and debuff cleanse")
	near(actor.shield, actor.stats.hp * 0.35, "overheal conversion caps each recipient at their personal limit")
	var shield: float = b.characters.F07.shield
	enemy(b, "E01", b.position + Vector2(98, 0))
	advance(b, 30)
	b.request_switch(1)
	b.request_skill(1)
	var spend := events_for(advance(b, 1), "cast", "bandit_thrust")
	expect(b.current().id == "F07" and b.characters.F07.shield < shield, "any shield-consuming kit can spend the healer's ordinary shield")
	expect(spend.size() == 1 and spend[0].shield_spent == 30.0 and spend[0].paid > 0.0,
		"the normal shield-consuming skill executes with its own shield and mana costs")

	b = fixture(["JIA", "F03", "F07"])
	b.characters.F07.dead = true
	b.characters.F07.hp = 0
	b.characters.F07.mp = 0
	b.characters.F03.hp -= 5
	b.characters.F03.mp -= 5
	actor = b.current()
	actor.hp = 30
	actor.mp = 8
	var requirement := C.xp_required(actor.level)
	b.grant_experience(requirement * 3)
	near(actor.hp, 30 + actor.stats.hp * float(rules.battle_level_up_hp_ratio), "one in-battle level restores exactly 35% of new HP max")
	near(actor.mp, 8 + actor.stats.mp * float(rules.battle_level_up_mp_ratio), "one in-battle level restores exactly 45% of new MP max")
	expect(b.characters.F07.dead and b.characters.F07.hp == 0 and b.characters.F07.mp == 0 and b.characters.F07.level == 9,
		"fallen auxiliaries get their share of XP without resource recovery")
	advance(b, 1)
	expect(b.characters.F03.hp == b.characters.F03.stats.hp and b.characters.F03.mp == b.characters.F03.stats.mp,
		"near-full resource recovery clamps at both maxima")
	b = fixture()
	actor = b.current()
	actor.hp = 10
	actor.mp = 4
	var next_stats := C.attributes("JIA", 9)
	b.grant_experience(C.xp_required(8) + C.xp_required(9))
	near(actor.hp, 10 + (next_stats.hp + actor.stats.hp) * float(rules.battle_level_up_hp_ratio), "batched XP restores once per earned HP level")
	near(actor.mp, 4 + (next_stats.mp + actor.stats.mp) * float(rules.battle_level_up_mp_ratio), "batched XP restores once per earned MP level")

func batched_owned_recovery() -> void:
	var batched := fixture(["JIA", "M05", "M06"])
	var split := fixture(["JIA", "M05", "M06"])
	for b in [batched, split]:
		for actor in b.characters.values():
			actor.hp = 12.0
			actor.mp = 3.0
		b.characters.M05.xp = 12.0
		b.characters.M06.xp = 12.0
	var first := C.xp_required(8)
	var second := C.xp_required(9)
	batched.grant_experience(3 * (first + second))
	for share in [first - 12, 12, second - 12, 12]:
		split.grant_experience(3 * share)
	for id in batched.members:
		var whole: RefCounted = batched.characters[id]
		var partial: RefCounted = split.characters[id]
		near(whole.hp, partial.hp, id + " batched HP recovery uses owned bonuses at each threshold")
		near(whole.mp, partial.mp, id + " batched MP recovery uses owned bonuses at each threshold")
		expect(whole.level == 10 and whole.xp == partial.xp and whole.stats == partial.stats,
			id + " ends with the same level, XP remainder and stats")
	expect(rows(batched.events, "level").size() == 3 and rows(batched.events, "level").all(func(event): return event.levels_gained == 2),
		"the batched grant still reports one aggregate level event per fighter")

func shared_boss_actions() -> void:
	var b := fixture(["JIA"], "B10")
	var left := enemy(b, "boss", b.position + Vector2(-110, 0), false)
	var right: RefCounted = b.director.derivative({"definition_id":"B10_R", "position":b.position + Vector2(110, 0),
		"parent_id":left.id, "hp_owner_id":left.id}, b.enemies)
	b.enemies.append(right)
	for body in [left, right]:
		body.windup = 0.4
		body.telegraph = {"shape":"circle"}
		b.hazards.append({"owner_id":body.id, "phase":"tell"})
		b.pending_patterns.append({"source_id":body.id})
	b.mechanics.resolve_hit(right, {"source":"JIA", "ability":"vs1_probe", "cast":51, "damage":15.0,
		"poise_damage":left.max_poise, "enchant":"", "direct":true, "secondary":true, "slow":0.0, "duration":0.0})
	expect(left.stagger_remaining > 0 and left.hp < left.max_hp, "B10 partner transfers health and poise damage to the shared body")
	for body in [left, right]:
		expect(body.windup == 0 and body.telegraph.is_empty(), "B10 stagger cancels windup on body " + str(body.id))
	expect(b.hazards.is_empty() and b.pending_patterns.is_empty(), "B10 cannot release a queued attack from either body during stagger")

	b = fixture(["JIA"], "B17")
	var boss := enemy(b, "boss", b.position + Vector2(140, 0), false)
	var old_position: Vector2 = boss.position
	var wall_x: float = boss.position.x + boss.radius + 1.0
	b.register_solid_obstacle("phase_wall", Rect2(wall_x, boss.position.y - 100.0, 30.0, 200.0))
	var helpers := []
	for id in ["M03_WAR", "M04_WAR"]:
		var child: RefCounted = b.director.derivative({"definition_id":id, "position":boss.position, "parent_id":boss.id}, b.enemies)
		b.enemies.append(child)
		helpers.append(child)
	var survivor := enemy(b, "E01", b.position + Vector2(-190, 0))
	for body in [boss, survivor] + helpers:
		b.hazards.append({"owner_id":body.id, "phase":"active"})
		b.pending_patterns.append({"source_id":body.id})
		b.projectiles.append({"source_id":body.id, "hostile":true})
	b.projectiles.append({"source_id":boss.id, "hostile":false})
	boss.receive_damage(boss.hp)
	b._collect_form_events()
	expect(boss.form_index == 1 and boss.position != old_position and boss.position.x + boss.radius <= wall_x,
		"B17 grows into a clear position beside solid cover")
	for child in helpers:
		expect(child.dead and child.death_reason == "source_cancel", "retire old B17 assistant " + child.definition_id)
	expect(b.hazards.size() == 1 and b.hazards[0].owner_id == survivor.id, "B17 transition removes only the old formation's hazards")
	expect(b.pending_patterns.size() == 1 and b.pending_patterns[0].source_id == survivor.id, "B17 transition retires the formation's queued salvos")
	expect(b.projectiles.size() == 2 and b.projectiles[0].source_id == survivor.id and not b.projectiles[1].hostile,
		"B17 transition keeps independent enemy shots and the player's shots")

func run() -> void:
	rules = JSON.parse_string(FileAccess.get_file_as_string(RULES))
	expect(rules.core_characters.size() == 6 and C.IDS.size() - rules.core_characters.size() == 32, "VS1 selects six of 38 playable kits")
	knockback_and_wall_slam()
	vortex_and_expansion()
	boss_break_and_transition()
	shared_boss_actions()
	barrier_and_shield_charge()
	projectile_counter_and_dash()
	temper_and_heavy_hammer()
	fallen_support_owners()
	sustain_and_experience()
	batched_owned_recovery()
	print("CHRONICLE_VS1_COMBAT_SMOKE %s checks=%d failures=%d" % ["FAIL" if failures else "PASS", checks, failures])
	quit(0 if failures == 0 else 1)
