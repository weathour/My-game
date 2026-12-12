extends SceneTree
## Replay each admitted move, including delayed effects, after changing only its art tag.
const CATALOG := preload("res://scripts/content/enemy_catalog.gd")
const STAGES := preload("res://scripts/content/stage_catalog.gd")
const DIRECTOR := preload("res://scripts/battle/stage_director.gd")
const PROPS := preload("res://scripts/battle/battle_props.gd")
const SYSTEM := preload("res://scripts/battle/enemy_system.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")
var checks := 0
var failures := 0
var moves := {}
var cases := 0
var releases := 0

func _init() -> void:
	call_deferred("run")

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	for id: String in CATALOG.boss_ids() + ["B10_R"]:
		var definition := CATALOG.definition(id)
		for form in maxi(1, definition.get("forms", []).size()):
			var actions: Array = definition.forms[form].attacks if definition.has("forms") else definition.attacks
			for index in actions.size():
				var action: Dictionary = actions[index]
				moves[action.id] = true
				for partner in (2 if action.action == "collaboration" else 1):
					var label := "%s/%s/%d" % [id, action.id, partner]
					var reference := replay(id, form, index, partner, "authored")
					cases += 1
					for mode in ["removed", "empty", "replaced"]:
						var actual := replay(id, form, index, partner, mode)
						expect(reference == actual, label + " changes gameplay with VFX " + mode)
	expect(moves.size() == 59 and cases == 61 and releases == 78, "every chapter move, collaborator and beat")
	check_rescheduled_seals()
	check_collaborator_profiles()
	check_partner_turns()
	check_pillar_rule()
	print("CHRONICLE_BOSS_CONTRACT_SMOKE ", "PASS" if failures == 0 else "FAIL", " checks=", checks,
		" failures=", failures, " moves=", moves.size(), " cases=", cases, " releases=", releases)
	quit(0 if failures == 0 else 1)

func fixture(id: String, form: int, index: int, partner: int) -> Dictionary:
	var director := DIRECTOR.new(STAGES.stage(id.left(3)), 1702)
	director.props = PROPS.new(director.config)
	var center: Vector2 = director.bounds.get_center()
	var boss := director.spawn("boss", center - Vector2(154, 0))
	var living := [boss]
	if id == "B10_R":
		boss.initialized = true
		boss.cooldown = 30
		boss = director.derivative({"definition_id":id, "position":boss.position,
			"parent_id":boss.id, "hp_owner_id":boss.id}, living)
		living.append(boss)
		boss.hp_owner.params.turn_body = boss.id
	if form > 0: boss._apply_form(form)
	boss.initialized = true
	boss.cooldown = 0
	boss.attack_index = index
	boss.params.collaboration_index = partner
	if boss.actions[index].action == "command":
		var follower := director.spawn("E01", boss.position + Vector2.DOWN * 80)
		follower.cooldown = 30
		living.append(follower)
	var world := {"bounds":director.bounds, "solids":director.solids, "props":director.props,
		"hazards":[], "patterns":[], "actor_speed":215.0, "config":director.config}
	return {"boss":boss, "living":living, "actor":center + Vector2(0, SPACE.ACTOR_BODY_HEIGHT * .5), "world":world}

func change_vfx(value: Variant, mode: String) -> void:
	if value is Dictionary:
		if value.has("vfx"):
			match mode:
				"removed": value.erase("vfx")
				"empty": value.vfx = ""
				"replaced": value.vfx = "unrelated_art"
		for key in value: change_vfx(value[key], mode)
	elif value is Array:
		for item in value: change_vfx(item, mode)

func tick(scene: Dictionary, dt: float, trace: Array) -> Dictionary:
	var output := SYSTEM.step(scene.living, scene.actor, dt, scene.world)
	# Rituals contain a live reference. Preserve its stable battle identity.
	for ritual: Dictionary in output.lantern_rituals: ritual.boss = ritual.boss.id
	var actors := []
	for enemy in scene.living:
		actors.append([enemy.id, enemy.position, enemy.state, enemy.windup, enemy.cooldown, enemy.active_remaining,
			enemy.command_remaining, enemy.action_serial, enemy.telegraph, enemy.params])
	trace.append([dt, output, actors, scene.world.hazards, scene.world.patterns].duplicate(true))
	return output

func replay(id: String, form: int, index: int, partner: int, mode: String) -> Array:
	var scene := fixture(id, form, index, partner)
	var boss: RefCounted = scene.boss
	var action: Dictionary = boss.actions[index]
	var label := "%s/%s/%s" % [id, action.id, mode]
	var trace := []
	change_vfx(action, mode)
	tick(scene, .01, trace)
	for beat in 1 + action.get("followups", []).size():
		expect(boss.windup > 0 and boss.telegraph.get("move_id") == action.id
			and boss.telegraph.get("beat") == beat, label + " admits beat " + str(beat))
		if boss.windup <= 0: return trace
		# Mutate the live descriptor too, including tags selected by the encounter.
		change_vfx(boss.telegraph, mode)
		change_vfx(scene.world.hazards, mode)
		scene.actor += Vector2(0, 18)
		tick(scene, .1, trace)
		var release := tick(scene, boss.windup, trace)
		var count := 0
		for event: Dictionary in release.events:
			if event.kind == "enemy_release" and event.id == boss.id: count += 1
		expect(count == 1, label + " releases beat " + str(beat))
		if mode == "authored": releases += count
		if boss.active_remaining > 0:
			tick(scene, boss.active_remaining * .5, trace)
			if boss.active_remaining > 0: tick(scene, boss.active_remaining, trace)
	# Do not admit a new attack while following the last salvo and ground effects.
	boss.cooldown = 30
	for frame in 24:
		if scene.world.hazards.is_empty() and scene.world.patterns.is_empty(): break
		tick(scene, .16, trace)
	change_vfx(trace, "removed")
	return trace

func check_rescheduled_seals() -> void:
	# Exercise a non-default interval to catch any second clock in the combat pipeline.
	for form in 2:
		var scene := fixture("B17", form, 2, 1)
		var boss: RefCounted = scene.boss
		var action: Dictionary = boss.actions[2]
		action.impact_delay = .51
		action.marker_delay = .16
		var trace := []
		tick(scene, .01, trace)
		var g: Dictionary = boss.telegraph.duplicate(true)
		expect(g.impact_delay == .51, "committed seal delay")
		action.impact_delay = .8
		boss.current_action.impact_delay = .8
		var release := tick(scene, boss.windup, trace)
		expect(not release.events.any(func(e): return e.kind == "boss_impact"), "no premature impact")
		for index in int(action.marker_count):
			var early := tick(scene, (.51 if index == 0 else .16) - .01, trace)
			expect(not early.events.any(func(e): return e.kind == "boss_impact"), "no early seal")
			var due := tick(scene, .01 + (.00001 if index == 0 else 0.0), trace)
			var hits: Array = due.events.filter(func(e): return e.kind == "boss_impact")
			expect(hits.size() == 1 and hits[0].geometry.marker_index == index
				and hits[0].action_serial == g.action_serial, "one impact at each committed seal deadline")

func check_partner_turns() -> void:
	var director := DIRECTOR.new(STAGES.stage("B10"), 1702)
	var actor: Vector2 = director.bounds.get_center()
	var left := director.spawn("boss", actor - Vector2(154, 0))
	left.definition_id = "renamed_owner"
	left.cooldown = 0
	var living := [left]
	var world := {"config":director.config, "bounds":director.bounds, "hazards":[], "patterns":[]}
	var first := SYSTEM.step(living, actor, .01, world)
	expect(first.spawns.size() == 1 and first.spawns[0].definition_id == left.params.partner_id,
		"the declared partner spawns even after renaming the owner")
	if first.spawns.is_empty(): return
	var right := director.derivative(first.spawns[0], living)
	right.definition_id = "renamed_partner"
	right.cooldown = 0
	living.append(right)
	SYSTEM.step(living, actor, left.windup, world)
	expect(left.cooldown > 0 and right.cooldown > 0 and left.params.turn_body == right.id,
		"shared recovery and handover follow the live HP link")
	left.cooldown = 0
	right.cooldown = 0
	SYSTEM.step(living, actor, .01, world)
	expect(left.windup == 0 and right.windup > 0, "only the partner may take the second turn")
	SYSTEM.step(living, actor, right.windup, world)
	expect(left.params.turn_body == left.id, "the partner returns the turn to its owner")

func check_pillar_rule() -> void:
	for mode in ["renamed", "disabled", "minor", "human"]:
		var human: bool = mode == "human"
		var scene := fixture("B18", 0 if human else 1, 2 if human else 1, 0)
		var boss: RefCounted = scene.boss
		var pillar: Dictionary = scene.world.solids.pillar_ne
		boss.position = pillar.a - Vector2(215, 0)
		scene.actor = pillar.a + Vector2(172, 36)
		if mode == "renamed": boss.definition_id = "renamed_charger"
		if mode == "disabled": boss.params.erase("major_breaks_pillars_from_form")
		if mode == "minor": boss.actions[boss.attack_index].major = false
		var trace := []
		tick(scene, .01, trace)
		var crush: bool = mode == "renamed"
		expect(boss.windup > 0 and (boss.telegraph.length > 215) == crush,
			"charge warning respects form and major ability " + mode)
		if boss.windup <= 0: continue
		# An in-flight attack must use the obstacle policy it warned about.
		boss.params.major_breaks_pillars_from_form = 10 if crush else 0
		tick(scene, boss.windup, trace)
		var stop := tick(scene, boss.active_remaining, trace)
		expect(stop.broken_pillars.has(pillar.id) == crush and (boss.position.x > pillar.a.x) == crush,
			"contact follows the committed pillar policy " + mode)

func check_collaborator_profiles() -> void:
	var scene := fixture("B17", 1, 2, 0)
	var boss: RefCounted = scene.boss
	var source: String = boss.params.collaborators[1]
	var profile: Dictionary = boss.params.collaborator_profiles[source].duplicate(true)
	profile.visual_ids[1] = "alternate_pose"
	profile.body_heights[1] = 173.0
	boss.params.collaborators[0] = "alternate_ally"
	boss.params.collaborator_profiles.alternate_ally = profile
	var output := SYSTEM.step(scene.living, scene.actor, .01, scene.world)
	expect(output.spawns.size() == 1 and output.spawns[0].definition_id == "alternate_ally"
		and output.spawns[0].visual_id == "alternate_pose" and output.spawns[0].body_height == 173.0,
		"the active form takes the apparition identity and dimensions from its profile")
	expect(boss.telegraph.shape == "marker" and boss.telegraph.collaborator_role == profile.role
		and boss.telegraph.extra_markers.size() == 4, "the selected profile determines the formation")
