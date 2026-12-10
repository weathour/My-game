extends SceneTree
## Runs actual boss admission, collision and feedback. Captures are opt-in.
const BATTLE := preload("res://scripts/battle/battle_session.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const GEOMETRY := preload("res://scripts/battle/enemy_geometry.gd")
const HURTBOX := preload("res://scripts/battle/player_hurtbox.gd")
const RESOLVER := preload("res://scripts/battle/combat_resolver.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")
const ENEMIES := preload("res://scripts/battle/enemy_system.gd")
const SIGNATURES := preload("res://scripts/battle/boss_encounters.gd")
const SETTINGS := preload("res://scripts/shared/settings.gd")
const THREATS := preload("res://scripts/ui/chronicle/presentation/enemy_threat_view.gd")
const THEME := preload("res://scripts/ui/chronicle/common/chronicle_theme.gd")
const VIEW := preload("res://scripts/ui/chronicle/battle/battle_view.gd")
const VFX := preload("res://scripts/ui/chronicle/presentation/chronicle_vfx_library.gd")
const DT := 1.0 / 60.0
const CORE_OFFSET := Vector2(0, 36)
var checks := 0
var failures := 0
var captures := 0
var capture_dir := ""
var viewport: SubViewport
var view: Control

func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture_dir = arg.trim_prefix("--capture=")
	call_deferred("run")

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func near(value: float, expected: float, message: String, tolerance: float = .001) -> void:
	expect(absf(value - expected) <= tolerance, "%s (%.4f vs %.4f)" % [message, value, expected])

func request(stage: String, members: Array = ["JIA"]) -> Dictionary:
	var records := {}
	for id: String in members: records[id] = C.record(id, 14)
	return {"attempt_id":"white-gate-vs3b-" + stage, "members":members, "characters":records,
		"equipment":{"weapon":"plain_blade"}, "stage":C.stage(stage), "seed":1723,
		"node":{"id":stage, "name":"瘟灯鬼巷" if stage == "B12" else "白门楼独战吕布"}}

func isolate(b: RefCounted) -> RefCounted:
	if b.director.config.boss_definition == "B12":
		b.director.elapsed = b.director.config.boss_time
		b.enemies.append_array(b.director.tick(0, 0, b.position))
	var boss: RefCounted = b.enemies[0]
	boss.cooldown = 3000
	for id: String in b.members:
		var member: RefCounted = b.characters[id]
		member.cooldowns[C.basic(id, b.equipment).id] = 3000
		for ability: Resource in C.definition(id).automatic: member.cooldowns[ability.id] = 3000
		var support: Resource = C.definition(id).support
		if support != null: member.cooldowns[support.id] = 3000
	return boss

func tick(b: RefCounted, frames: int = 1, movement: Vector2 = Vector2.ZERO) -> Array:
	var events := []
	for _i in frames:
		b.tick(DT, movement)
		events.append_array(b.events)
		if is_instance_valid(view) and view.battle == b:
			view.hud.consume_events(b.events)
			view.canvas.consume_events(b.events)
			view.canvas.advance_presentation(DT)
			view.canvas.refresh(not movement.is_zero_approx())
			view.refresh()
	return events

func facts(events: Array, kind: String) -> Array:
	return events.filter(func(event): return event.kind == kind)

func active_hazards(b: RefCounted, kind: String) -> Array:
	return b.hazards.filter(func(g): return g.get("kind", "") == kind and g.phase == "active")

func tell(b: RefCounted, boss: RefCounted, index: int) -> Dictionary:
	boss.cooldown = 0
	boss.attack_index = index
	var events := facts(tick(b), "enemy_tell")
	expect(events.size() == 1 and boss.windup > 0, "signature admission " + str(boss.actions[index].id))
	return boss.telegraph.duplicate(true)

func release(b: RefCounted, boss: RefCounted) -> Array:
	return tick(b, ceili(boss.windup / DT - .000001))

func war_form(b: RefCounted, boss: RefCounted) -> Array:
	boss.receive_damage(boss.hp)
	var events := tick(b)
	expect(boss.form_index == 1 and facts(events, "boss_phase").size() == 1
		and b.solid_obstacles.is_empty() and b.props.rubble.size() == 4, "war form replaces the human actions and shatters all four pillars once")
	boss.cooldown = 3000
	tick(b, 102)
	return events

func place(b: RefCounted, boss: RefCounted, point: Vector2, foot: Vector2) -> void:
	boss.position = point
	b.position = foot

func verify_plague() -> void:
	var b := BATTLE.new(request("B12"))
	var boss := isolate(b)
	place(b, boss, Vector2(1190, 427), Vector2(1300, 640))
	var plan := tell(b, boss, 0)
	expect(plan.sites.size() == 2 and boss.plague_lanterns == 0, "ritual warns both sites before the objects exist")
	var footprints: Dictionary = b.solid_obstacles.merged(b.props.spawn_footprints())
	release(b, boss)
	boss.cooldown = 3000
	var lanterns: Array = b.props.items.filter(func(prop): return prop.kind == "plague_lantern")
	expect(lanterns.size() == 2 and boss.plague_lanterns == 2 and b.enemies.size() == 1,
		"ritual summons two real destructible props without enemy or spawn-budget entries")
	if lanterns.size() != 2: return
	for prop in lanterns:
		expect(b.arena_bounds.grow(-prop.radius).has_point(prop.position)
			and SPACE.obstacle_contact(prop.position, prop.position, prop.radius, footprints, true).is_empty(),
			"lantern fits the alley without touching live jars or permanent cover")
	expect(lanterns[0].position.distance_to(lanterns[1].position) > 2 * lanterns[0].radius, "lantern sites are separate")
	var damage := {"damage":100.0, "slow":0.0, "duration":0.0}
	var hp: float = boss.hp
	RESOLVER.hit_enemy(boss, damage)
	near(hp - boss.hp, 56.0, "two lanterns cut damage by 44 percent")
	var tether: Dictionary = active_hazards(b, "plague_tether")[0]
	var core: Vector2 = tether.origin + tether.direction * float(tether.length) * .53
	var across: Vector2 = tether.direction.orthogonal()
	b.position = core + CORE_OFFSET
	var actor: RefCounted = b.current()
	hp = actor.hp
	tick(b, 20)
	near(actor.hp, hp, "fresh tether telegraphs before arming")
	var ticks := tick(b, 11)
	expect(facts(ticks, "damage_taken").any(func(event): return event.move_id == "plague_lanterns"), "standing in an armed tether deals a hazard tick")
	b.position = core + CORE_OFFSET - across * 58.0
	tick(b, 51)
	hp = actor.hp
	b.request_dash()
	var dodge := facts(tick(b, 10, across), "perfect_dodge")
	expect(dodge.size() == 1 and dodge[0].threat_kind == "area", "dashing across the exact tether capsule triggers Perfect Dodge")
	near(actor.hp, hp, "tether does no damage inside dash")
	tick(b, 10)
	b.position = boss.position + Vector2(15, 300)
	tell(b, boss, 2)
	release(b, boss)
	var wisps: Array = b.projectiles.filter(func(p): return p.move_id == "soul_wisp")
	expect(wisps.size() == 3 and float(wisps[0].homing_remaining) > 1.45, "two live lanterns extend all three wisps' tracking time")
	if wisps.size() != 3: return
	wisps[2].position = boss.position + Vector2(970, 330)
	var lantern = lanterns[0]
	b.position = lantern.position + Vector2(0, 59)
	var second_hp: float = lanterns[1].hp
	lantern.hp = 1
	hp = boss.hp
	var poise: float = boss.poise
	b.request_skill(0)
	var events := tick(b)
	var backlash := facts(events, "lantern_backlash")
	expect(backlash.size() == 1 and backlash[0].prop_id == lantern.key and backlash[0].wisps_cleared == 2,
		"active J attack severs one tether and clears nearby wisps only")
	if backlash.is_empty(): return
	near(hp - boss.hp, boss.max_hp * .09, "backlash bypasses the other lantern's reduction")
	near(poise - boss.poise, boss.max_poise * .35, "backlash shreds 35 percent of maximum poise")
	expect(lanterns[1].hp == second_hp and boss.plague_lanterns == 1 and active_hazards(b, "plague_tether").size() == 1
		and b.projectiles.size() == 1, "one live lantern, tether and distant wisp survive")
	hp = boss.hp
	RESOLVER.hit_enemy(boss, damage)
	near(hp - boss.hp, 78.0, "last lantern cuts damage by 22 percent")
	tell(b, boss, 0)
	release(b, boss)
	expect(boss.plague_lanterns == 2 and active_hazards(b, "plague_tether").size() == 2, "later ritual replenishes only the missing lantern")

func verify_lantern_cleanup() -> void:
	for terminal: String in ["victory", "failed"]:
		var b := BATTLE.new(request("B12"))
		var boss := isolate(b)
		place(b, boss, Vector2(1190, 427), Vector2(1300, 640))
		tell(b, boss, 0)
		release(b, boss)
		expect(boss.plague_lanterns == 2 and active_hazards(b, "plague_tether").size() == 2, terminal + " starts with live lanterns")
		if terminal == "victory":
			boss.receive_damage(boss.hp, true)
		else:
			b.current().hp = 1.0
			b.projectiles.append({"hostile":true, "position":HURTBOX.center(b.position), "velocity":Vector2.ZERO,
				"life":1.0, "damage":1000.0})
		tick(b)
		expect(b.outcome == terminal and boss.plague_lanterns == 0, terminal + " resets the owner's lantern count")
		expect(b.hazards.is_empty() and b.props.items.all(func(prop): return prop.owner_id != boss.id),
			terminal + " removes the lantern props and tethers")

func verify_wall() -> void:
	var b := BATTLE.new(request("B12"))
	var boss := isolate(b)
	place(b, boss, Vector2(1080, 522), Vector2(1330, 600))
	var warning := tell(b, boss, 1)
	expect(warning.parts.size() == 2 and warning.parts[0].gap_high - warning.parts[0].gap_low > 140
		and warning.parts[1].origin.distance_to(warning.parts[0].origin) > 280
		and warning.parts[0].gap_low != warning.parts[1].gap_low, "two offset but threadable safe gaps are locked")
	release(b, boss)
	var walls := active_hazards(b, "lantern_wall")
	expect(walls.size() == 2, "two rows move after the warning")
	var row: Dictionary = walls[0]
	var safe: Vector2 = row.origin + CORE_OFFSET + Vector2(50, 0)
	var danger: Vector2 = safe - Vector2(0, 155)
	expect(not GEOMETRY.contains_actor(row, safe - Vector2(50, 0)) and GEOMETRY.contains_actor(row, danger - Vector2(50, 0)),
		"row gap contains no collision and its flame strip does")
	b.position = safe
	var hp: float = b.current().hp
	var x: float = row.origin.x
	tick(b, 12)
	near(row.origin.x - x, 302.0 * 12.0 * DT, "wall sweeps horizontally at its authored speed")
	near(b.current().hp, hp, "walking through the gap needs no dash")
	b.position = Vector2(row.origin.x + 74, danger.y)
	b.request_dash()
	var events := tick(b, 8, Vector2.LEFT)
	expect(facts(events, "perfect_dodge").size() == 1, "Space pierces a moving strip using relative swept contact")
	near(b.current().hp, hp, "wall dash does no damage")

func verify_wisps() -> void:
	for member in ["JIA", "F02", "M03"]:
		var party := ["JIA"] if member == "JIA" else ["JIA", member]
		var b := BATTLE.new(request("B12", party))
		var boss := isolate(b)
		b.active = party.size() - 1
		place(b, boss, Vector2(1200, 530), Vector2(1510, 502))
		tell(b, boss, 2)
		release(b, boss)
		expect(b.projectiles.size() == 3, member + " sees the authored three-wisp launch")
		if b.projectiles.size() != 3: continue
		var wisp: Dictionary = b.projectiles[0]
		var old_heading := Vector2(wisp.velocity)
		tick(b, 18, Vector2.DOWN)
		expect(absf(old_heading.angle_to(wisp.velocity)) > .09 and absf(old_heading.length() - Vector2(wisp.velocity).length()) < .01,
			member + " can see the wisp turn without speed jumps")
		var core := HURTBOX.center(b.position)
		wisp.position = core + Vector2(-95, 0)
		wisp.velocity = Vector2(208, 0)
		b.facing = Vector2.LEFT
		var actor: RefCounted = b.current()
		var hp: float = actor.hp
		if member == "JIA":
			b.request_dash()
			expect(facts(tick(b, 9, Vector2.LEFT), "perfect_dodge").any(func(event): return event.threat_kind == "projectile"),
				"homing projectile is Perfect-Dodgeable")
			near(actor.hp, hp, "wisp cannot damage during the dash")
			var distant: Dictionary = b.projectiles.back()
			distant.position = Vector2(2550, 1120)
			distant.homing_remaining = .03
			distant.life = .14
			tick(b, 3)
			var heading: Vector2 = distant.velocity
			tick(b, 3)
			expect(heading == distant.velocity and is_zero_approx(distant.homing_remaining), "tracking ends before the projectile dissipates")
			tick(b, 6)
			expect(distant not in b.projectiles, "wisp dissipates at the end of its life")
		else:
			b.request_skill(0)
			var events := facts(tick(b, 22), "projectile_cleared")
			var intercepted := events.any(func(event):
				var against_barrier: bool = not event.barrier_key.is_empty()
				return event.source == member and event.move_id == "soul_wisp" and against_barrier == (member == "M03"))
			expect(intercepted, member + " intercepts a real wisp with its own defense")
			near(actor.hp, hp, member + " intercept occurs before actor contact")

func verify_triple() -> void:
	var b := BATTLE.new(request("B18"))
	var boss := isolate(b)
	place(b, boss, Vector2(860, 666), Vector2(1040, 702))
	var opening := tell(b, boss, 0)
	var strikes: Array = []
	var previous: Vector2 = boss.position
	for beat in 3:
		expect(boss.telegraph.beat == beat and boss.telegraph.move_id == "halberd_triple", "each triple beat has a committed tell")
		var locked: Dictionary = boss.telegraph.duplicate(true)
		if beat < 2:
			tick(b, ceili(boss.windup / DT - .000001) - 1)
			var hp: float = b.current().hp
			b.request_dash()
			var events := tick(b, 1, Vector2.RIGHT)
			expect(facts(events, "perfect_dodge").size() == 1, "beat %d admits a full Space Perfect Dodge" % beat)
			near(b.current().hp, hp, "cleave is pierced cleanly")
			strikes.append_array(facts(events, "boss_impact"))
			if beat == 0: b.position = Vector2(1070, 703)
		else:
			expect(locked.shape == "line" and locked.vfx == "overhead" and boss.position.distance_to(previous) > 45,
				"advancing right sweep leads into a straight fissure strike")
			b.position = Vector2(locked.origin) + Vector2(locked.direction).orthogonal() * 124 + CORE_OFFSET
			var hp: float = b.current().hp
			strikes.append_array(facts(release(b, boss), "boss_impact"))
			near(b.current().hp, hp, "outside the locked overhead strip is safe")
	expect(strikes.size() == 3 and strikes[0].geometry.origin == opening.origin
		and strikes[1].geometry.origin != opening.origin and boss.state == "recovery" and boss.cooldown >= 1.65,
		"left, advancing right, overhead, then an authored punish window")

func verify_anchor_and_charge() -> void:
	var b := BATTLE.new(request("B18"))
	var boss := isolate(b)
	place(b, boss, Vector2(872, 659), Vector2(1082, 744))
	var fall := tell(b, boss, 1)
	b.position += Vector2(0, 206)
	release(b, boss)
	var planted := active_hazards(b, "planted_halberd")
	expect(planted.size() == 1 and planted[0].origin == fall.origin and is_equal_approx(planted[0].remaining, 1.8),
		"halberd remains at the locked landing point for 1.8 seconds")
	var recall: Dictionary = boss.telegraph.duplicate(true)
	expect(recall.vfx == "halberd_recall" and recall.origin == fall.origin and not THREATS.visible(recall),
		"the recall opens its own warning over the planted weapon")
	var from: Vector2 = boss.position
	b.position = fall.origin + Vector2(0, 115)
	expect(facts(tick(b, 22), "damage_taken").any(func(event): return event.move_id == "halberd_anchor"), "planted ring pulses at its shown radius")
	b.position = fall.origin + Vector2(0, 290)
	var moments := release(b, boss)
	expect(boss.position == fall.origin and from != boss.position and facts(moments, "boss_motion").size() > 1
		and facts(moments, "boss_impact").any(func(event): return event.geometry.vfx == "halberd_recall")
		and active_hazards(b, "planted_halberd").is_empty() and boss.cooldown >= 1.72,
		"recall travels to the plant, sweeps, removes the ring and recovers")
	place(b, boss, Vector2(1590, 1190), Vector2(1780, 1325))
	var line := tell(b, boss, 2)
	var end: Vector2 = line.origin + line.direction * line.length
	expect(b.arena_bounds.grow(-boss.radius + .01).has_point(end) and line.length < 965,
		"charge corridor terminates on the bounded ray")
	b.position = line.origin + Vector2(line.direction).orthogonal() * 109 + CORE_OFFSET
	var hp: float = b.current().hp
	release(b, boss)
	var charge := tick(b, ceili(boss.active_remaining / DT) + 1)
	near(b.current().hp, hp, "off-corridor position takes no charge damage")
	expect(boss.position.is_equal_approx(end) and facts(charge, "boss_motion").size() >= 3
		and facts(charge, "boss_impact").any(func(event): return event.position.is_equal_approx(end)),
		"charge stays on the called path and lands its shockwave at the true endpoint")

func verify_war_form() -> void:
	var b := BATTLE.new(request("B18"))
	var boss := isolate(b)
	war_form(b, boss)
	place(b, boss, Vector2(738, 733), Vector2(1000, 798))
	var cross := tell(b, boss, 0)
	expect(cross.parts.size() == 2 and GEOMETRY.contains_actor(cross, b.position), "cross tell comprises both burning footprints")
	var court := SPACE.courtyard_floor(b.arena_bounds)
	for part: Dictionary in cross.parts:
		expect(court.encloses(THREATS.outline_bounds(part).grow(7.0)), "warning capsule and stroke fit inside the ramparts")
	var corner: Vector2 = b.arena_bounds.position + SPACE.PLAYER_MARGIN
	var edge := SIGNATURES.warning(boss, boss.actions[0], corner, b.arena_bounds, b.solid_obstacles, b.props)
	expect(edge.parts.all(func(part): return court.encloses(THREATS.outline_bounds(part).grow(7.0))),
		"a corner cast clips the entire warning capsule inside the wall art")
	expect(ENEMIES._has_exit(cross, [], [], b.position, b.current().stats.move, [], b.arena_bounds), "cross has a reachable walking exit")
	b.position = Vector2(cross.origin) + Vector2(0, 132) + CORE_OFFSET
	var hp: float = b.current().hp
	release(b, boss)
	near(b.current().hp, hp, "off-cross position stays safe through release")
	var flames := active_hazards(b, "ground_fissure")
	expect(flames.size() == 2 and is_equal_approx(flames[0].remaining, 3.5), "both strips burn for 3.5 seconds")
	for index in flames.size():
		expect(THREATS.outline_bounds(flames[index]) == THREATS.outline_bounds(cross.parts[index]),
			"burning capsule stays within the warned court footprint")
	boss.cooldown = 3000
	tick(b, 25)
	var end: Vector2 = cross.origin + cross.parts[0].direction * 265.0
	b.position = end + CORE_OFFSET + Vector2(0, 64)
	b.request_dash()
	expect(facts(tick(b, 11, Vector2.UP), "perfect_dodge").size() == 1, "crossing a burning fissure can score an absolute dodge")
	tick(b, 180)
	expect(active_hazards(b, "ground_fissure").is_empty(), "both fissures expire without damage after their lifetime")
	place(b, boss, Vector2(719, 589), Vector2(1100, 755))
	var first := tell(b, boss, 1)
	release(b, boss)
	var real := tick(b, ceili(boss.active_remaining / DT - .000001))
	expect(facts(real, "boss_motion").size() > 0 and boss.telegraph.get("phantom", false)
		and boss.telegraph.origin == first.phantom_origin
		and absf(Vector2(first.direction).angle_to(boss.telegraph.direction)) > .24,
		"phantom is offset at the first tell before an independently angled second lunge")
	var real_end: Vector2 = boss.position
	var ghost_line: Dictionary = boss.telegraph.duplicate(true)
	b.position = ghost_line.origin + ghost_line.direction * 192 + CORE_OFFSET
	release(b, boss)
	var second := tick(b, ceili(boss.active_remaining / DT) + 1)
	expect(facts(second, "boss_motion").any(func(e): return e.phantom) and boss.position == real_end
		and facts(second, "damage_taken").any(func(e): return e.move_id == "phantom_pincer"),
		"phantom contact uses the second swept lane while the real boss remains at his endpoint")

func verify_sky() -> void:
	var b := BATTLE.new(request("B18"))
	var boss := isolate(b)
	war_form(b, boss)
	place(b, boss, Vector2(704, 682), Vector2(976, 782))
	var opening := tell(b, boss, 2)
	expect(opening.sites.size() == 5 and b.telegraphs.size() == 5, "five distinct planted sites have their own honest landing circles")
	for site: Vector2 in opening.sites:
		expect(b.arena_bounds.grow(-float(opening.radius)).has_point(site), "sky landing footprint fits bounds")
	b.position += Vector2(0, 205)
	var strikes := facts(release(b, boss), "boss_impact")
	expect(strikes.size() == 1 and active_hazards(b, "sky_halberd").size() == 1 and not THREATS.visible(boss.telegraph),
		"first plant precedes the other four and the detonation charge")
	var next := tick(b, 56)
	var delayed := facts(next, "enemy_hazard_release")
	expect(delayed.size() == 4 and active_hazards(b, "sky_halberd").size() == 5 and THREATS.visible(boss.telegraph),
		"remaining four weapons fall in sequence before the charge goes live")
	var index := 1
	for event in delayed:
		expect(event.geometry.marker_index == index, "sequential plant order")
		index += 1
	near(boss.windup, 1.4, "final warning charges for about 1.4 seconds", DT * 1.2)
	var detonation: Dictionary = boss.telegraph.duplicate(true)
	expect(detonation.parts.size() == 5 and ENEMIES._has_exit(detonation, [], [], b.position,
		b.current().stats.move, [], b.arena_bounds), "simultaneous detonation preserves a reachable safe pocket")
	b.position = opening.sites[0] + CORE_OFFSET
	tick(b, ceili(boss.windup / DT - .000001) - 1)
	var hp: float = b.current().hp
	b.request_dash()
	var events := tick(b, 1, Vector2.DOWN)
	var impacts := facts(events, "boss_impact")
	expect(impacts.size() == 1 and impacts[0].geometry.vfx == "sky_detonation"
		and facts(events, "perfect_dodge").size() == 1 and boss.cooldown >= 2.68
		and active_hazards(b, "sky_halberd").is_empty(), "one simultaneous blast and one dodge lead into exhaustion")
	near(b.current().hp, hp, "all five simultaneous blast circles respect one dash")
	tick(b, 12)
	place(b, boss, Vector2(795, 659), Vector2(1028, 758))
	tell(b, boss, 2)
	release(b, boss)
	boss.poise = 1
	b.position = boss.position + Vector2(67, 0)
	b.request_skill(0)
	var interrupted := tick(b)
	expect(facts(interrupted, "stagger_break").size() == 1 and b.telegraphs.is_empty() and b.hazards.is_empty(),
		"breaking war-form poise cancels every held weapon, delayed drop and blast")

func verify_transition_cancel() -> void:
	var b := BATTLE.new(request("B18"))
	var boss := isolate(b)
	place(b, boss, Vector2(790, 595), Vector2(1090, 690))
	tell(b, boss, 1)
	b.position += Vector2(0, 232)
	release(b, boss)
	var hp: float = b.current().hp
	war_form(b, boss)
	expect(b.hazards.is_empty() and b.telegraphs.is_empty() and boss.windup == 0, "transition removes the planted human halberd and cancels recall")
	near(b.current().hp, hp, "former form's planted attack cannot damage the player after transition")

func mount(stage: String, dimensions: Vector2i) -> RefCounted:
	viewport = SubViewport.new()
	viewport.size = dimensions
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	view = VIEW.new()
	view.theme = THEME.make_theme()
	var definitions := {}
	for person: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/chronicle/characters.json")):
		definitions[person.id] = person
	view.setup(request(stage, ["JIA", "M03", "F02"]), definitions)
	viewport.add_child(view)
	view.set_physics_process(false)
	view.canvas.combat_feedback.trace_enabled = true
	var boss := isolate(view.battle)
	await process_frame
	return boss

func capture(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var picture := viewport.get_texture().get_image()
	expect(picture != null and picture.get_size() == viewport.size, label + " rendered at the requested native size")
	if picture == null: return
	var hit: Dictionary = view.canvas.controlled_hurtbox()
	var point: Vector2i = Vector2i(view.canvas.origin + hit.center * view.canvas.world_scale)
	if Rect2i(Vector2i.ZERO, viewport.size).has_point(point):
		var pixel := picture.get_pixelv(point)
		expect(pixel.r > .72 and pixel.g < .45 and pixel.b < .49, label + " shows the red hurtbox above the effect")
	else: expect(false, label + " keeps the controlled actor onscreen")
	if not capture_dir.is_empty():
		var path := capture_dir.path_join("%s-%dx%d.png" % [label, viewport.size.x, viewport.size.y])
		expect(picture.save_png(path) == OK, "save " + path)
		captures += 1
		print("VS3B_CAPTURE ", path)

func cue(name: String) -> bool:
	return view.canvas.combat_feedback.trace_records.any(func(row): return row.get("cue", "") == name)

func expect_cross_visible(parts: Array, label: String) -> void:
	var scale: float = view.canvas.world_scale
	var visible := Rect2(-view.canvas.origin / scale, Vector2(viewport.size) / scale).grow(-3.0 / scale)
	expect(parts.size() == 2 and parts.all(func(part): return visible.encloses(THREATS.outline_bounds(part))),
		label + " fits both outlined capsules in the native viewport")

func stamps(id: String, on_ground: bool = false) -> Array:
	var vfx: RefCounted = view.canvas.vfx
	var rows: Array = vfx.ground if on_ground else vfx.foreground
	return rows.filter(func(stamp): return stamp.id == id)

func expect_lane_art(id: String, parts: Array, label: String, clip := Rect2()) -> void:
	var art := stamps(id, true)
	expect(not art.is_empty(), label + " submits the authored strip to the ground layers")
	var inside := true
	for stamp in art:
		var rect: Rect2 = stamp.rect
		var pose := Transform2D(stamp.angle, stamp.point)
		var corners := PackedVector2Array([pose * rect.position, pose * Vector2(rect.end.x, rect.position.y),
			pose * rect.end, pose * Vector2(rect.position.x, rect.end.y)])
		if stamp.has("polygon"): corners = stamp.polygon
		inside = inside and stamp.shader_pass == VFX.Pass.FLAME and stamp.rim.a == 0.0
		inside = inside and parts.any(func(part):
			for point in corners:
				if not GEOMETRY.contains(part, point): return false
				if clip.has_area() and not clip.grow(.01).has_point(point): return false
			return true)
	expect(inside, label + " keeps every base and shader vertex inside one capsule and the supplied clip")

func verify_rendered_plague(b: RefCounted, boss: RefCounted) -> void:
	tell(b, boss, 2)
	expect(stamps(VFX.SOUL_WISP).size() == 3, "soul wisp tell renders three jade spirit sprites")
	release(b, boss)
	var wisps: Array = b.projectiles.filter(func(projectile): return projectile.get("bullet_style") == "soul_wisp")
	var art := stamps(VFX.SOUL_WISP)
	expect(wisps.size() == 3 and wisps.all(func(projectile):
		return art.any(func(stamp): return stamp.point == projectile.position and stamp.shader_pass == VFX.Pass.ENERGY)),
		"live wisp sprites follow the three actual hostile projectile positions")
	var lanterns: Array = b.props.items.filter(func(prop): return prop.kind == "plague_lantern")
	if lanterns.is_empty(): return
	var lantern: RefCounted = lanterns[0]
	lantern.hp = 1
	b.position = lantern.position + Vector2(0, 59)
	b.request_skill(0)
	var events := tick(b)
	expect(facts(events, "lantern_backlash").size() == 1 and not stamps(VFX.OCCULT_SHATTER).is_empty()
		and not stamps(VFX.ENERGY_LINK).is_empty() and stamps(VFX.PLAGUE_LANTERN).size() == 1,
		"destroyed lantern gives way to authored shatter art and an energy-flow backlash")

func unmount() -> void:
	var mixer: Node = view.canvas.combat_feedback.audio
	var buses: Array = mixer._bus_names.duplicate()
	viewport.queue_free()
	# A process frame can arrive before the queued deletion has run.
	await viewport.tree_exited
	await process_frame
	expect(not is_instance_valid(mixer) and buses.all(func(bus): return AudioServer.get_bus_index(bus) == -1),
		"battle teardown frees the mixer node and every bus it owned")
	view = null

func render_bosses(dimensions: Vector2i) -> void:
	var bus_count := AudioServer.bus_count
	var boss := await mount("B12", dimensions)
	var b: RefCounted = view.battle
	place(b, boss, Vector2(1275, 430), Vector2(1275, 635))
	tick(b, 67)
	tell(b, boss, 0)
	release(b, boss)
	tick(b, 34)
	expect(active_hazards(b, "plague_tether").size() == 2 and cue("occult_ritual"), "ritual draws both live tethers and plays its resonance")
	expect(stamps(VFX.PLAGUE_LANTERN).size() == 2 and stamps(VFX.ENERGY_LINK, true).size() == 2
		and not stamps(VFX.ARENA_LIGHT, true).is_empty(), "ritual binds both sculpted lanterns, additive tethers and alley lights")
	await capture("b12-plague-lanterns")
	tell(b, boss, 1)
	release(b, boss)
	tick(b, 47)
	var walls := active_hazards(b, "lantern_wall")
	expect(walls.size() == 2 and cue("occult_wall"), "both offset wall rows are live with their own audio")
	var wall_parts := []
	for row in walls:
		wall_parts.append_array(row.parts)
		for part: Dictionary in row.parts:
			var band := THREATS.outline_bounds(part)
			expect(band.end.y <= float(row.gap_low) + .001 or band.position.y >= float(row.gap_high) - .001,
				"wall capsule leaves the entire corridor open")
	expect_lane_art(VFX.GHOST_FLAME, wall_parts, "B12 ghost fire")
	await capture("b12-lantern-wall")
	verify_rendered_plague(b, boss)
	await unmount()
	expect(AudioServer.bus_count == bus_count, "quitting the alley frees every combat voice bus")

	boss = await mount("B18", dimensions)
	b = view.battle
	place(b, boss, Vector2(769, 630), Vector2(1035, 758))
	tick(b, 67)
	tell(b, boss, 0)
	release(b, boss)
	tick(b, 5)
	expect(not stamps(VFX.LUBU_ARC, true).is_empty(), "halberd triple uses the authored cleave below actors")
	await capture("b18-halberd-triple")
	release(b, boss)
	b.position += Vector2(0, 99)
	release(b, boss)
	place(b, boss, Vector2(785, 633), Vector2(989, 759))
	tell(b, boss, 1)
	b.position += Vector2(0, 184)
	tick(b, ceili((boss.windup - .18) / DT))
	await process_frame
	await RenderingServer.frame_post_draw
	release(b, boss)
	tick(b, 9)
	expect(not stamps(VFX.SKY_HALBERD).is_empty() and not stamps(VFX.SKY_DETONATION).is_empty(),
		"anchor plants the sculpted halberd and releases a pixel lightning pillar")
	await capture("b18-halberd-anchor")
	war_form(b, boss)
	place(b, boss, Vector2(769, 621), Vector2(1001, 759))
	var cross := tell(b, boss, 0)
	tick(b, 22)
	expect_cross_visible(cross.parts, "cross warning")
	await capture("b18-cross-warning")
	b.position += Vector2(0, 127)
	release(b, boss)
	tick(b, 13)
	var fissures := active_hazards(b, "ground_fissure")
	expect_cross_visible(fissures, "burning cross")
	var scale: float = view.canvas.world_scale
	var world_view := Rect2(-view.canvas.origin / scale, Vector2(viewport.size) / scale)
	expect_lane_art(VFX.LAVA_FISSURE, fissures, "B18 obsidian fissure", Rect2(cross.court_floor).intersection(world_view))
	await capture("b18-cross-fissure")
	boss.cooldown = 3000
	tick(b, 221)
	place(b, boss, Vector2(753, 614), Vector2(1020, 772))
	var real := tell(b, boss, 1)
	b.position += Vector2(real.direction).orthogonal() * 108
	release(b, boss)
	tick(b, 9)
	expect(view.canvas.boss_feedback.skill_effects.traces.any(func(trace): return not trace.phantom and not trace.pose.is_empty()),
		"real lunge leaves sprite afterimages on its own path")
	expect(not stamps(VFX.WARLORD_CHARGE, true).is_empty(), "lunge wakes use the authored crimson shock-cone")
	await process_frame
	await RenderingServer.frame_post_draw
	tick(b, ceili(boss.active_remaining / DT) + 1)
	var phantom: Dictionary = boss.telegraph.duplicate(true)
	b.position = phantom.origin + phantom.direction * 204.0 + Vector2(phantom.direction).orthogonal() * 106.0 + CORE_OFFSET
	release(b, boss)
	tick(b, 9)
	expect(view.canvas.boss_feedback.skill_effects.traces.any(func(trace): return trace.phantom and not trace.pose.is_empty()),
		"phantom lunge moves its own silhouette without dragging the boss sprite")
	expect(not stamps(VFX.WARLORD_CHARGE, true).is_empty(), "the phantom leaves the same readable shock-cone accents")
	await process_frame
	await RenderingServer.frame_post_draw
	tick(b, ceili(boss.active_remaining / DT) + 1)
	place(b, boss, Vector2(712, 691), Vector2(1030, 812))
	tell(b, boss, 2)
	b.position += Vector2(0, 160)
	release(b, boss)
	tick(b, 62)
	expect(cue("sky_charge") and active_hazards(b, "sky_halberd").size() == 5, "all five planted halberds appear while the charge sounds")
	expect(stamps(VFX.SKY_HALBERD).size() == 5 and stamps(VFX.ENERGY_LINK, true).size() >= 10
		and not stamps(VFX.ARENA_LIGHT, true).is_empty(), "five halberd sprites charge with additive lightning and courtyard lighting")
	await capture("b18-sky-halberd-array")
	var audio: Node = view.canvas.combat_feedback.audio
	var paused_at: float = view.canvas.boss_feedback.clock
	var charge_left: float = boss.windup
	var ground_before: Array = view.canvas.vfx.ground.duplicate(true)
	var foreground_before: Array = view.canvas.vfx.foreground.duplicate(true)
	b.events.clear()
	b.set_paused(true)
	tick(b, 10)
	var voices_paused: bool = audio.voices.all(func(voice): return not voice.playing or voice.stream_paused)
	expect(view.canvas.boss_feedback.clock == paused_at and audio.paused and boss.windup == charge_left
		and voices_paused, "pause freezes effect particles, active charge, and every combat voice")
	expect(view.canvas.vfx.vfx_time == paused_at and view.canvas.vfx.ground == ground_before
		and view.canvas.vfx.foreground == foreground_before, "pause freezes authored boss frames, links and arena lights")
	SETTINGS.save_audio_muted(true)
	SETTINGS.save_comfort("reduced_motion", true)
	SETTINGS.save_comfort("reduced_flash", true)
	view.canvas.refresh(false)
	expect(stamps(VFX.SKY_HALBERD).all(func(stamp): return stamp.frame == VFX.sheets()[VFX.SKY_HALBERD].contact)
		and stamps(VFX.ARENA_LIGHT, true).all(func(stamp): return stamp.glow < .08),
		"comfort holds planted halberds at contact and softens courtyard halos during pause")
	b.set_paused(false)
	release(b, boss)
	expect(audio.records.all(func(record): return record.is_empty()) and view.canvas.camera.shake == Vector2.ZERO
		and view.canvas.impacts.reduced_motion and view.canvas.impacts.reduced_flash
		and view.canvas.boss_feedback.skill_effects.marks.any(func(mark): return mark.style == "sky_detonation"),
		"muted low-motion low-flash mode retains visual contact with zero active audio or shake")
	var pillars := stamps(VFX.SKY_DETONATION)
	var contact: int = VFX.sheets()[VFX.SKY_DETONATION].contact
	expect(pillars.size() == 5 and pillars.all(func(stamp):
		return stamp.frame == contact and stamp.glow <= .11 and stamp.rim.a > 0.0),
		"all five detonation pillars and their shader rims still show in comfort mode")
	await process_frame
	await RenderingServer.frame_post_draw
	SETTINGS.save_audio_muted(false)
	SETTINGS.save_comfort("reduced_motion", false)
	SETTINGS.save_comfort("reduced_flash", false)
	expect(audio.counters.missing == 0 and audio.counters.missing_bindings == 0, "boss releases and landings resolve all audio bindings")
	await unmount()
	expect(AudioServer.bus_count == bus_count, "quitting during recovery returns the mixer to its original bus count")

func run() -> void:
	verify_plague()
	verify_lantern_cleanup()
	verify_wall()
	verify_wisps()
	verify_triple()
	verify_anchor_and_charge()
	verify_war_form()
	verify_sky()
	verify_transition_cancel()
	if DisplayServer.get_name() != "headless":
		if not capture_dir.is_empty(): expect(DirAccess.make_dir_recursive_absolute(capture_dir) == OK, "prepare capture directory")
		for dimensions in [Vector2i(1280, 720), Vector2i(960, 540)]: await render_bosses(dimensions)
	else:
		expect(capture_dir.is_empty(), "native screenshots need a rendering device")
	print("CHRONICLE_VS3_BOSS_SMOKE ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures, " captures=", captures)
	quit(0 if failures == 0 else 1)
