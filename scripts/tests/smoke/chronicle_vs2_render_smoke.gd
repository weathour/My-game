extends SceneTree
const VIEW := preload("res://scripts/ui/chronicle/battle/battle_view.gd")
const SHELL := preload("res://scenes/chronicle/chronicle_shell.tscn")
const CAMPAIGN := preload("res://scripts/campaign/campaign_service.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const SETTINGS := preload("res://scripts/shared/settings.gd")
const THEME := preload("res://scripts/ui/chronicle/common/chronicle_theme.gd")
const HURTBOX := preload("res://scripts/battle/player_hurtbox.gd")
const DT := 1.0 / 60
var checks := 0
var failures := 0
var settled := 0
var presented := 0
var captures := 0
var capture_dir := ""
var viewport: SubViewport
var view: Control
var definitions: Dictionary = {}
var confirmed: Array = []

class SaveProbe extends "res://scripts/campaign/campaign_service.gd":
	var block_save := false
	var writes := 0

	func save_slot(slot: String) -> bool:
		writes += 1
		return not block_save and super.save_slot(slot)

func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture_dir = arg.trim_prefix("--capture=")
	call_deferred("run")

func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func frame(count: int = 1) -> void:
	for tick in count: view._physics_process(DT)

func drain(node: Node) -> void:
	var players := node.find_children("*", "AudioStreamPlayer", true, false)
	for player: AudioStreamPlayer in players:
		player.stop()
		player.stream = null
	expect(players.all(func(player): return not player.playing and player.stream == null), "teardown releases all audio streams")
	node.queue_free()
	await process_frame

func mount(stage: String, members: Array) -> void:
	if is_instance_valid(view): await drain(view)
	var records := {}
	for id in members: records[id] = C.record(id, 11)
	var config := C.stage(stage)
	view = VIEW.new()
	view.theme = THEME.make_theme()
	view.setup({"attempt_id":"vs2-presentation", "members":members, "characters":records, "equipment":{},
		"stage":config, "seed":int(config.seed), "node":{"id":stage, "name":"瘟灯鬼巷" if stage == "B12" else "白门楼独战吕布"}}, definitions)
	viewport.add_child(view)
	view.set_physics_process(false)
	view.completed.connect(func(_result): settled += 1)
	view.victory_presented.connect(func(): presented += 1)
	view.canvas.presentation_events.connect(func(rows: Array): confirmed.append_array(rows))
	view.canvas.combat_feedback.trace_enabled = true
	view.battle.director.spawn_remaining = 1000
	var actor: RefCounted = view.battle.current()
	actor.cooldowns.JIA_basic = 1000
	confirmed.clear()
	settled = 0
	presented = 0
	await process_frame

func stationary(id: String, offset: Vector2) -> RefCounted:
	var b: RefCounted = view.battle
	var enemy: RefCounted = b.director.spawn(id, b.position + offset)
	b.enemies.append(enemy)
	enemy.hp = 8000
	enemy.max_hp = 8000
	enemy.cooldown = 1000
	enemy.initialized = true
	return enemy

func traces(kind: String) -> bool:
	return view.canvas.manifestations.traces.any(func(trace): return trace.variant == kind)

func cue(name: String) -> bool:
	return view.canvas.combat_feedback.audio.trace_records.any(func(record): return record.get("cue") == name)

func events(kind: String) -> Array:
	return confirmed.filter(func(event): return event.kind == kind)

func bullet(point: Vector2, velocity: Vector2) -> Dictionary:
	return {"position":point, "velocity":velocity, "hostile":true, "life":3.0, "damage":30.0, "hit_radius":5.0,
		"clearable":true, "source_id":76, "action_serial":2, "bullet_index":0}

func almost_color(image: Image, point: Vector2, color: Color) -> bool:
	for y in range(-2, 3):
		for x in range(-2, 3):
			var pixel := Vector2i(point.round()) + Vector2i(x, y)
			if pixel.x < 0 or pixel.y < 0 or pixel.x >= image.get_width() or pixel.y >= image.get_height(): continue
			var sample := image.get_pixelv(pixel)
			if absf(sample.r - color.r) + absf(sample.g - color.g) + absf(sample.b - color.b) < .11: return true
	return false

func capture(label: String, check_player: bool = true) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	expect(not image.is_empty() and image.get_size() == viewport.size, "native framebuffer " + label)
	var canvas: Control = view.canvas
	if check_player:
		var marker: Dictionary = canvas.controlled_hurtbox()
		expect(marker.visible and almost_color(image, canvas.origin + marker.center * canvas.world_scale, Color("ff294a")),
			"red hit core remains above the arena and effects " + label)
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
		expect(image.save_png(capture_dir.path_join("%s-%d.png" % [label, viewport.size.x])) == OK, "save check image " + label)
	captures += 1
	return image

func poise_clearance(expected: String) -> void:
	var label: Label = view.boss_poise_label
	var header := view.find_child("BattleHeader", true, false) as Control
	var frame_rect := header.get_global_rect()
	var label_rect := label.get_global_rect()
	var corner := minf(34.0, minf(frame_rect.size.x, frame_rect.size.y) * .40)
	var right := frame_rect.end.x - corner
	var top_corner := Rect2(right, frame_rect.position.y, corner, corner)
	var bottom_corner := Rect2(right, frame_rect.end.y - corner, corner, corner)
	var description := "%s at %s" % [expected, viewport.size]
	expect(label.is_visible_in_tree() and label.text == expected, "active boss status " + description)
	expect(frame_rect.encloses(label_rect) and right - label_rect.end.x >= 4
		and not label_rect.intersects(top_corner) and not label_rect.intersects(bottom_corner),
		"boss status has at least four pixels of clearance from both right frame corners " + description)

func alley() -> void:
	await mount("B12", ["JIA", "M04", "F08"])
	var b: RefCounted = view.battle
	b.position = Vector2(667, 331)
	var heavy := stationary("E09", Vector2(131, 1))
	heavy.position = Vector2(768, 345)
	frame(2)
	expect(b.presentation_states().any(func(state): return state.kind == "vortex_zone" and state.source == "M04"),
		"actual off-field Chen Gong cast supplies a persistent Bagua footprint")
	expect(traces("forge") and cue("forge"), "off-field Tao Xiaoman temper produces a forge silhouette and cue")
	b.current().cooldowns.JIA_basic = 0
	frame()
	expect(view.canvas.impacts.hits.has(heavy.id) and not view.canvas.impacts.pose_frozen(heavy.id),
		"basic damage flashes with zero target hitstop")
	if view.canvas.enemy_views.has(heavy.id):
		expect(view.canvas.enemy_views[heavy.id].node.sprite.material == view.canvas.impacts.flash_material, "basic hit renders the crisp sprite flash")
	b.request_skill(0)
	frame()
	expect(view.canvas.impacts.pose_frozen(heavy.id) and int(view.canvas.impacts.hits[heavy.id].frames) == 4,
		"confirmed manual impact grades the heavy at four frames")
	expect(traces("cleave"), "tempered cleave sends a separate impact arc")
	var position_before: Vector2 = b.position
	var elapsed_before: float = b.director.elapsed
	Input.action_press("battle_down")
	frame(4)
	Input.action_release("battle_down")
	expect(b.position.distance_to(position_before) > 8 and b.director.elapsed > elapsed_before + .06 and Engine.time_scale == 1.0,
		"movement and fixed-step simulation continue through local freeze")
	b.request_switch(1)
	frame()
	expect(b.current().id == "M04" and traces("switch") and cue("weapon_entry"), "actual Q/E handoff produces an afterimage and entry sound")
	await capture("alley-companions")
	view.toggle_pause()
	expect(view.overlay.find_children("*", "Label", true, false).any(func(label):
		return label.text == "战斗满88秒且击破290名敌人，或战斗达到102秒时，首领出现。"), "B12 pause shows both early conditions and the timed fallback")
	view.toggle_pause()
	b.enemies.clear()
	b.director.elapsed = b.director.config.boss_time - DT * .4
	frame(8)
	expect(b.enemies.any(func(enemy): return enemy.definition_id == "B12") and view.canvas.boss_feedback.intro_remaining > .8
		and view.canvas.boss_feedback.intro_title.contains("瘟灯阵主") and cue("intro_alley"), "B12 gates into its own intro and entrance cue")
	await capture("alley-intro")

func supports() -> void:
	await mount("B12", ["JIA", "F02", "F03"])
	var b: RefCounted = view.battle
	b.current().hp = b.current().stats.hp * .18
	var hit := HURTBOX.center(b.position)
	b.projectiles.append(bullet(hit + Vector2(153, 0), Vector2(-2800, 0)))
	frame(3)
	expect(events("projectile_cleared").any(func(event): return event.source == "F02" and event.off_field)
		and events("companion_support").any(func(event): return event.support_kind == "projectile_counter"),
		"actual off-field Reina starts an intercept and counter")
	expect(traces("parry") and cue("parry"), "Reina strike and metallic chime land at bullet interception")
	expect(events("companion_support").any(func(event): return event.support_kind == "rescue")
		and traces("medicine") and cue("medicine"), "Tian Xiu rescue and heal deliver medicine silhouette, shield ring and chime")
	await capture("alley-rescue")

func courtyard() -> void:
	await mount("B18", ["JIA", "M03"])
	var b: RefCounted = view.battle
	var boss: RefCounted = b.enemies[0]
	boss.cooldown = 1000
	frame(12)
	var canvas: Control = view.canvas
	var music: Node = canvas.combat_feedback.audio
	expect(canvas.boss_feedback.intro_remaining > .8 and canvas.boss_feedback.intro_title.contains("温侯") and cue("intro_court"),
		"B18 starts the human intro with its own cue")
	expect(canvas.camera.intro_push > .25 and Engine.time_scale == 1.0, "intro pushes only the camera")
	expect(b.presentation_states().any(func(state): return state.kind == "barrier" and state.source == "M03"),
		"Gao Shun deploys an actual visible ironclad wall")
	if not b.defenses.barriers.is_empty():
		var wall: Dictionary = b.defenses.barriers.front()
		var face: Vector2 = wall.direction
		b.projectiles.append(bullet(wall.position + face * 125, -face * 4000))
		frame(3)
		expect(traces("iron_spark") and events("projectile_cleared").any(func(event): return event.source == "M03"),
			"projectile reaches the true shield-wall footprint and throws sparks")
	await capture("courtyard-intro")
	poise_clearance("架势")
	frame(57)
	boss.position = b.position + Vector2(132, 1)
	boss.cooldown = 0
	frame()
	expect(boss.windup > 0 and canvas.boss_feedback.marks.any(func(mark): return mark.kind == "enemy_tell")
		and music.records.any(func(record): return record.get("stage") == "tell" and record.get("category") == "boss"),
		"confirmed major tell carries the highlighted windup and priority cue")
	await capture("courtyard-windup")
	for _beat in 3: frame(ceili(boss.windup / DT - .000001))
	expect(boss.state == "recovery" and view.boss_poise_label.text == "收势", "released major move opens a readable recovery window")
	boss.poise = 1
	b.request_skill(0)
	frame()
	expect(boss.stagger_remaining == 2.5 and canvas.impacts.pose_frozen(boss.id) and int(canvas.impacts.hits[boss.id].frames) == 8
		and cue("poise_shatter"), "live poise break cancels the tell and stages the full shatter beat")
	var base_scale := minf(viewport.size.x / 1280.0, viewport.size.y / 720.0)
	expect(canvas.camera.shake.length() > 0 and canvas.camera.shake.length() <= 2.6 * base_scale + .0001,
		"live poise break keeps the actual camera displacement within the VFX1 cap")
	expect(view.boss_poise_label.text == "破势 ×1.45" and view.boss_poise.value > .98
		and view.boss_poise.get_global_rect().position.y > view.boss_bar.get_global_rect().position.y,
		"boss stagger timer and multiplier sit beneath HP")
	await capture("courtyard-stagger")
	poise_clearance("破势 ×1.45")
	var old_body: Node2D = canvas.enemy_views[boss.id].node
	boss.hp = 1
	b.current().cooldowns.jia_sweep = 0
	b.request_skill(0)
	frame()
	expect(boss.form_index == 1 and b.solid_obstacles.is_empty() and canvas.boss_feedback.war_form
		and events("phase_shockwave").size() == 1 and music._music_gain < .12 and not cue("boss_demon.phase"),
		"phase enters safe shock and rubble on time while music ducks before climax")
	var new_body: Node2D = canvas.enemy_views[boss.id].node
	expect(events("damage_dealt").any(func(event): return event.enemy_id == boss.id and event.phase == 0 and event.ability == "jia_sweep")
		and new_body != old_body and not canvas.impacts.pose_frozen(boss.id) and canvas.impacts.flash_for(boss.id) == null
		and new_body.sprite.material == canvas.enemy_views[boss.id].material, "the human form's killing blow cannot flash or freeze the new war sprite")
	var frozen_clock: float = canvas.boss_feedback.clock
	var phase: float = boss.transition_remaining
	view.toggle_pause()
	frame(13)
	expect(canvas.boss_feedback.clock == frozen_clock and boss.transition_remaining == phase and music.paused,
		"pause holds scene and simulation clocks during the music gap")
	view.toggle_pause()
	frame(25)
	expect(cue("boss_demon.phase") and canvas.boss_feedback.phase_cue.is_empty(), "war form climax follows the 0.40-second gap")
	await capture("courtyard-war-form")
	frame(85)
	boss.receive_damage(boss.hp)
	frame()
	expect(b.outcome == "victory" and view.canvas.victory_presentation_pending() and settled == 1 and presented == 0 and cue("finisher") and view.boss_bar.value == 0,
		"last blow emits the confirmed outcome on the first finisher tick")
	var terminal_time: float = b.director.elapsed
	await capture("courtyard-finisher", false)
	frame(8)
	expect(settled == 1 and presented == 0 and b.director.elapsed == terminal_time, "finisher advances only on the presentation clock")
	frame(13)
	expect(settled == 1 and presented == 1 and not view.canvas.victory_presentation_pending(), "the presentation completes after about 0.35 seconds")
	frame(9)
	expect(settled == 1 and presented == 1 and Engine.time_scale == 1.0, "both victory signals emit once and leave time scale stable")

func victory_save() -> void:
	for mode in ["transition", "close_during_hold", "retry"]:
		var shell := SHELL.instantiate()
		var session := SaveProbe.new()
		session.directory = "user://vs2-victory/" + mode
		session.data.merge({"started":true, "current":"B12", "available":["B12"]}, true)
		shell.session = session
		viewport.add_child(shell)
		expect(session.save_slot("auto"), "write the isolated pre-battle checkpoint " + mode)
		shell.start_battle()
		var battle_view: Control = shell.battle_view
		battle_view.set_physics_process(false)
		var b: RefCounted = battle_view.battle
		b.current().cooldowns.JIA_basic = 1000
		b.director.elapsed = b.director.config.boss_time
		battle_view._physics_process(DT)
		var boss: RefCounted = b.enemies[0]
		boss.receive_damage(boss.hp)
		session.block_save = mode == "retry"
		battle_view._physics_process(DT)
		expect(b.outcome == "victory" and shell.page == "battle" and battle_view.canvas.victory_presentation_pending() and session.writes == 2,
			"victory attempts exactly one autosave during the finisher hold " + mode)
		var reader := CAMPAIGN.new()
		reader.directory = session.directory
		var saved := reader.read_slot("auto")
		if mode == "retry":
			expect(saved.last_result == "" and saved.pending.is_empty() and session.in_battle and battle_view.overlay == null,
				"failed write retains the pre-battle checkpoint through the finisher")
		else:
			expect(saved.last_result == b.attempt_id and saved.pending.node == "B12" and saved.log.size() == 1 and not session.in_battle,
				"a fresh CampaignService reads the confirmed clear during the finisher hold " + mode)
		if mode == "close_during_hold":
			await drain(shell)
			expect(reader.read_slot("auto") == saved and session.writes == 2, "closing during the finisher leaves the confirmed clear on disk")
			continue
		for tick in 21: battle_view._physics_process(DT)
		if mode == "retry":
			var retry := battle_view.find_child("battle_save_retry", true, false) as Button
			expect(retry != null and session.writes == 2 and shell.page == "battle", "retry is available after the hold without another automatic write")
			session.block_save = false
			if retry != null: retry.pressed.emit()
		expect(shell.page == "reward" and reader.read_slot("auto").last_result == b.attempt_id
			and session.writes == (3 if mode == "retry" else 2) and session.data.log.size() == 1,
			"reward opens after a single committed victory " + mode)
		await drain(shell)

func comfort() -> void:
	SETTINGS.save_comfort("reduced_motion", true)
	SETTINGS.save_comfort("reduced_flash", true)
	SETTINGS.save_audio_muted(true)
	await mount("B18", ["JIA", "F03"])
	var b: RefCounted = view.battle
	var boss: RefCounted = b.enemies[0]
	boss.position = b.position + Vector2(117, -14)
	boss.cooldown = 1000
	boss.poise = 1
	frame(2)
	b.request_skill(0)
	frame()
	var canvas: Control = view.canvas
	var tone: Color = canvas.poise_state(boss).color
	expect(boss.stagger_remaining > 0 and not canvas.impacts.pose_frozen(boss.id) and canvas.impacts.flash_for(boss.id) == null,
		"reduced motion and flash keep the actual break but remove visible freeze and white flash")
	expect(canvas.enemy_views[boss.id].node.sprite.material == null and canvas.camera.shake == Vector2.ZERO,
		"reduced presentation applies to the actual sprite and camera")
	frame(3)
	expect(canvas.poise_state(boss).color == tone, "comfort gauge keeps a steady stagger color")
	expect(not canvas.combat_feedback.audio.trace_records.any(func(record): return record.kind == "audio_start")
		and is_equal_approx(canvas.combat_feedback.audio._music_gain, 1.0),
		"master mute suppresses all cues and cue-driven ducking")
	await capture("courtyard-comfort")
	SETTINGS.save_audio_muted(false)
	SETTINGS.save_comfort("reduced_motion", false)
	SETTINGS.save_comfort("reduced_flash", false)

func run() -> void:
	expect(DisplayServer.get_name() != "headless" and ProjectSettings.globalize_path("user://").begins_with("/tmp/"),
		"native GL and isolated preferences")
	if failures: quit(1); return
	for person in JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/chronicle/characters.json")): definitions[person.id] = person
	SETTINGS.save_sfx_volume(.8)
	viewport = SubViewport.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	for dimensions: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540)]:
		viewport.size = dimensions
		await alley()
		await supports()
		await courtyard()
		await comfort()
	await victory_save()
	await drain(viewport)
	# The native mixer can retain a stopped stream until its next audio update.
	await create_timer(.12).timeout
	print("CHRONICLE_VS2_RENDER_SMOKE ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " captures=", captures, " failures=", failures)
	quit(0 if failures == 0 else 1)
