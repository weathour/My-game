extends SceneTree
## Real White Gate casts on a native Compatibility framebuffer with isolated settings.
const VIEW := preload("res://scripts/ui/chronicle/battle/battle_view.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const THEME := preload("res://scripts/ui/chronicle/common/chronicle_theme.gd")
const SETTINGS := preload("res://scripts/shared/settings.gd")
const HURTBOX := preload("res://scripts/battle/player_hurtbox.gd")
const CAMERA := preload("res://scripts/ui/chronicle/battle/boss_camera.gd")
const IMPACTS := preload("res://scripts/ui/chronicle/battle/battle_impacts.gd")
const VFX := preload("res://scripts/ui/chronicle/presentation/chronicle_vfx_library.gd")
const SKILL := preload("res://scripts/ui/chronicle/presentation/skill_presentation.gd")
const FEEDBACK := preload("res://scripts/ui/chronicle/battle/combat_feedback.gd")
const ENEMIES := preload("res://scripts/content/enemy_catalog.gd")
const BOSS := preload("res://scripts/ui/chronicle/battle/boss_feedback.gd")
const GEOMETRY := preload("res://scripts/battle/enemy_geometry.gd")
const DT := 1.0 / 60.0
const SIZE := Vector2i(1280, 720)
const PLAYER_RED := Color("ff294a")
var viewport: SubViewport
var view: Control
var definitions: Dictionary = {}
var nodes: Dictionary = {}
var facts: Array = []
var capture_dir := ""
var captures := 0
var checks := 0
var failures := 0

func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture_dir = arg.trim_prefix("--capture=")
	call_deferred("run")

func expect(condition: bool, label: String) -> void:
	checks += 1
	if condition: return
	failures += 1
	push_error(label)

func check_assets() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(VFX.MANIFEST))
	var required := [VFX.WARLORD, VFX.IAIJUTSU, VFX.THRUST, VFX.FORGE, VFX.BAGUA, VFX.BASTION,
		VFX.LOTUS, VFX.FROST, VFX.THUNDER, VFX.MIASMA, VFX.COMET, VFX.HIT, VFX.SHATTER, VFX.DODGE, VFX.OIL,
		VFX.PLAGUE_LANTERN, VFX.GHOST_FLAME, VFX.SOUL_WISP, VFX.OCCULT_SHATTER, VFX.LUBU_ARC, VFX.SKY_HALBERD,
		VFX.LAVA_FISSURE, VFX.SKY_DETONATION, VFX.WARLORD_CHARGE, VFX.HOSTILE_ORB]
	expect(manifest.version == 1 and manifest.transparent_padding == 4 and manifest.sheets.size() == required.size(),
		"the player and hostile atlases share four-pixel gutters")
	var sheets := VFX.sheets()
	expect(sheets.size() == required.size(), "all 25 runtime textures load")
	for id in required:
		if not sheets.has(id):
			expect(false, "missing runtime sheet " + id)
			continue
		var entry: Dictionary = sheets[id]
		var cell := Vector2i(entry.cell)
		var image: Image = entry.texture.get_image()
		expect(image.get_size() == cell * Vector2i(4, 1) and entry.frames == 4
			and image.detect_alpha() == Image.ALPHA_BIT, "four lossless alpha frames for " + id)
		expect(cell.x >= 32 and cell.y >= 32 and cell.x <= 160 and cell.y <= 160
			and Rect2i(Vector2i.ZERO, cell).has_point(Vector2i(entry.pivot)), "compact cell and valid pivot for " + id)
		var margin := int(manifest.transparent_padding)
		for index in entry.frames:
			var region := Rect2i(Vector2i(index * cell.x, 0), cell)
			var used := image.get_region(region).get_used_rect()
			expect(used.has_area() and Rect2i(Vector2i.ZERO, cell).grow(-margin).encloses(used),
				"transparent per-frame gutters for %s/%d" % [id, index])
	var profiles := SKILL.PROFILES.all_profiles()
	for ability in profiles:
		var entry: Dictionary = profiles[ability]
		expect(sheets.has(SKILL.vfx_sheet({"source":entry.source, "ability":ability})), "roster profile has art " + ability)
	for shader: Shader in VFX.SHADERS.values():
		var uniforms := shader.get_shader_uniform_list()
		expect(uniforms.any(func(parameter): return parameter.name == "vfx_time") and not shader.code.contains(" TIME"),
			"explicit battle-time uniform for " + shader.resource_path)

func mount(stage_id: String, members: Array, active := 0) -> RefCounted:
	if is_instance_valid(view):
		view.queue_free()
		await process_frame
	var records := {}
	for id in members: records[id] = C.record(id, 13)
	var stage := C.stage(stage_id)
	if stage_id == "B12":
		stage.boss_time = 10000.0
		stage.boss_kills = 10000
	view = VIEW.new()
	view.theme = THEME.make_theme()
	view.setup({"attempt_id":"vfx1-smoke", "members":members, "characters":records,
		"equipment":{"weapon":"plain_blade"}, "stage":stage, "seed":int(stage.seed),
		"node":nodes[stage_id]}, definitions)
	viewport.add_child(view)
	view.set_physics_process(false)
	view.canvas.presentation_events.connect(func(events: Array): facts.append_array(events))
	facts.clear()
	var battle: RefCounted = view.battle
	battle.active = active
	battle.director.spawn_remaining = 9999
	for id in members:
		var actor: RefCounted = battle.characters[id]
		actor.cooldowns[str(C.basic(id, battle.equipment).id)] = 9999
		var support: Resource = C.definition(id).support
		if support != null: actor.cooldowns[support.id] = 9999
	if stage_id == "B12": battle.position = Vector2(667, 330)
	for enemy in battle.enemies:
		enemy.position = battle.position + Vector2(103, -12)
		enemy.speed = 0.0
		enemy.cooldown = 9999
	view.canvas.refresh(false)
	view.canvas.boss_feedback.intro_remaining = 0.0
	await process_frame
	return battle

func target(battle: RefCounted, offset: Vector2 = Vector2(123, -11)) -> RefCounted:
	var enemy: RefCounted = battle.director.spawn("E09", battle.position + offset)
	enemy.hp = 8000.0
	enemy.max_hp = enemy.hp
	enemy.speed = 0.0
	enemy.cooldown = 9999
	enemy.initialized = true
	battle.enemies.append(enemy)
	return enemy

func step(delta: float = DT, direction: Vector2 = Vector2.ZERO) -> void:
	var battle: RefCounted = view.battle
	battle.tick(delta, direction)
	view.canvas.consume_events(battle.events)
	battle.events.clear()
	view.canvas.advance_presentation(delta)
	view.canvas.refresh(not direction.is_zero_approx())
	view.refresh()

func has_fact(kind: String, ability: String = "") -> bool:
	return facts.any(func(fact): return fact.kind == kind and (ability.is_empty() or str(fact.get("ability", "")) == ability))

func stamp(id: String, on_ground: bool = false) -> Dictionary:
	var rows: Array = view.canvas.vfx.ground if on_ground else view.canvas.vfx.foreground
	for entry in rows:
		if entry.id == id: return entry
	return {}

func image_frame() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()

func near_pixel(image: Image, point: Vector2, expected: Color, tolerance: float = .12) -> bool:
	for y in range(-2, 3):
		for x in range(-2, 3):
			var pixel := Vector2i(point.round()) + Vector2i(x, y)
			if not Rect2i(Vector2i.ZERO, image.get_size()).has_point(pixel): continue
			var color := image.get_pixelv(pixel)
			if absf(color.r - expected.r) + absf(color.g - expected.g) + absf(color.b - expected.b) < tolerance: return true
	return false

func save_capture(label: String) -> void:
	if capture_dir.is_empty(): return
	var image := await image_frame()
	var canvas: Control = view.canvas
	var hit: Dictionary = canvas.controlled_hurtbox()
	expect(image.get_size() == SIZE and hit.visible and near_pixel(image, canvas.origin + hit.center * canvas.world_scale, PLAYER_RED),
		"1280x720 framebuffer and visible red hit core in " + label)
	expect(image.save_png(capture_dir.path_join(label + "-1280x720.png")) == OK, "save capture " + label)
	captures += 1

func check_casts() -> void:
	var battle := await mount("B18", ["JIA"])
	var actor: RefCounted = battle.current()
	actor.cooldowns.JIA_basic = 0.0
	step()
	var first := stamp(VFX.WARLORD)
	expect(not first.is_empty() and has_fact("damage_dealt", "JIA_basic"), "first real Jia attack draws and connects")

	battle = await mount("B18", ["JIA"])
	actor = battle.current()
	actor.combo_step = 3
	actor.combo_remaining = 1.0
	actor.cooldowns.JIA_basic = 0.0
	step()
	var third := stamp(VFX.WARLORD)
	expect(not first.is_empty() and not third.is_empty() and third.rect.size.length() > first.rect.size.length()
		and third.glow > first.glow and has_fact("damage_dealt", "JIA_basic"), "third attack has a heavier crescent and brighter core")
	expect(view.canvas.camera.shake == Vector2.ZERO, "confirmed combo-3 has zero full-screen shake")
	await save_capture("01-jia-third-slash")

	battle = await mount("B18", ["JIA"])
	battle.request_skill(1)
	step()
	expect(has_fact("damage_dealt", "jia_break") and not stamp(VFX.THRUST).is_empty() and not stamp(VFX.WARLORD).is_empty(),
		"Jia K extends a thrust with a close crimson crescent")
	await save_capture("02-jia-k-break")

	battle = await mount("B18", ["JIA", "M04"], 1)
	battle.request_switch(1)
	step()
	expect(battle.current().id == "JIA" and has_fact("intro_strike") and not stamp(VFX.WARLORD).is_empty(),
		"confirmed incoming Jia strike emits the crescent")
	await save_capture("03-jia-intro")

	for cue in [
		["04-f08-forge", "F08", 1, "F08_break", VFX.FORGE, true],
		["05-m04-bagua", "M04", 0, "M04_field", VFX.BAGUA, true],
		["06-m03-bastion", "M03", 0, "M03_guard", VFX.BASTION, true],
		["07-f02-iaijutsu", "F02", 1, "F02_riposte", VFX.IAIJUTSU, false],
		["08-f03-lotus", "F03", 0, "physician_heal", VFX.LOTUS, true],
	]:
		battle = await mount("B12", ["JIA", cue[1]], 1)
		target(battle, Vector2(168, -8))
		battle.current().hp *= .4
		battle.request_skill(cue[2])
		step()
		expect(has_fact("ability_release", cue[3]) and not stamp(cue[4], cue[5]).is_empty(), "real cast draws " + cue[0])
		await save_capture(cue[0])

	battle = await mount("B12", ["JIA"])
	var bullet := HURTBOX.center(battle.position) + Vector2(28, 0)
	battle.projectiles.append({"position":bullet, "velocity":Vector2.ZERO, "hostile":true, "clearable":true,
		"life":2.0, "damage":24.0, "hit_radius":4.0})
	battle.request_dash()
	step(.045, Vector2.RIGHT)
	expect(has_fact("perfect_dodge") and not stamp(VFX.DODGE).is_empty(), "true swept dodge emits cross-glint")
	await save_capture("09-perfect-dodge")

	battle = await mount("B18", ["JIA"])
	battle.enemies[0].poise = 1.0
	battle.request_skill(0)
	step()
	expect(has_fact("stagger_break") and not stamp(VFX.SHATTER).is_empty(), "real poise break emits radial shatter")
	await save_capture("10-poise-shatter")

	battle = await mount("B12", ["JIA"])
	var oil: RefCounted = battle.props.items[0]
	battle.position = oil.position - Vector2(76, 0)
	view.canvas.camera.initialized = false
	target(battle, Vector2(202, 0))
	battle.request_skill(0)
	step()
	expect(has_fact("prop_break") and not stamp(VFX.OIL).is_empty() and not stamp(VFX.FORGE, true).is_empty(),
		"detonated oil jar draws flame and a separate floor scorch")
	await save_capture("11-oil-jar")

func check_projectile_combo() -> void:
	var flight: Array[Dictionary] = []
	for combo in [1, 3]:
		var battle := await mount("B12", ["JIA", "F03"], 1)
		target(battle, Vector2(160, -10))
		var actor: RefCounted = battle.current()
		actor.combo_step = combo
		actor.combo_remaining = 1.0
		actor.cooldowns.F03_basic = 0.0
		step()
		var comets: Array = view.canvas.vfx.foreground.filter(func(row): return row.id == VFX.COMET)
		expect(battle.projectiles.size() == 1 and int(battle.projectiles[0].context.combo_step) == combo
			and comets.size() >= 2, "F03 projectile carries the actual combo step to the travelling artwork")
		if not comets.is_empty(): flight.append(comets.back())
	expect(flight.size() == 2 and flight[1].rect.size.x > flight[0].rect.size.x
		and flight[1].glow > flight[0].glow, "ranged third hit also has a larger, brighter core")

func changed_pixels(before: Image, after: Image, center: Vector2, radius: int) -> int:
	var bounds := Rect2i(Vector2i(center.round()) - Vector2i.ONE * radius, Vector2i.ONE * radius * 2)
	bounds = bounds.intersection(Rect2i(Vector2i.ZERO, before.get_size()))
	var changed := 0
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			if before.get_pixel(x, y) != after.get_pixel(x, y): changed += 1
	return changed

func check_layers_and_pause() -> void:
	var battle := await mount("B12", ["JIA", "F08"], 1)
	target(battle)
	battle.request_skill(1)
	step()
	var canvas: Control = view.canvas
	var air := HURTBOX.center(battle.position)
	canvas.consume_events([{"kind":"perfect_dodge", "position":battle.position, "direction":Vector2.RIGHT}])
	var warning := air + Vector2(28, -5)
	battle.telegraphs.append({"shape":"disc", "phase":"tell", "origin":warning,
		"remaining":.30, "total":.60, "radius":24.0, "warning_policy":"area"})
	canvas.advance_presentation(.073)
	canvas.refresh(false)
	battle.set_paused(true)
	canvas.refresh(false)
	var active := await image_frame()
	var hit_pixel: Vector2 = canvas.origin + air * canvas.world_scale
	var edge_pixel: Vector2 = canvas.origin + (warning + Vector2(24, 0)) * canvas.world_scale
	expect(canvas.ground_glow.material.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD
		and canvas.foreground_glow.material.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD,
		"both named glow layers have additive CanvasItemMaterials")
	expect(canvas.z_index < canvas.ground_glow.z_index and canvas.ground_glow.z_index < canvas.actors.z_index
		and canvas.actors.z_index < canvas.foreground_glow.z_index and canvas.foreground_glow.z_index < canvas.foreground.z_index,
		"ordered atmosphere, ground glow, actors, foreground glow and danger overlays")
	expect(near_pixel(active, hit_pixel, PLAYER_RED) and near_pixel(active, edge_pixel, Color("ffc075"), .35),
		"actual red hit core and amber danger outline remain legible over glow")
	for pair in [[canvas.ground_glow, "flame"], [canvas.foreground_glow, "energy"], [canvas.foreground_glow, "rim"]]:
		var pass_layer: Node2D = pair[0].get_node(pair[1])
		pass_layer.hide()
		var without := await image_frame()
		expect(changed_pixels(active, without, hit_pixel, 220) > 2, "Compatibility shader contributes pixels " + str(pair[1]))
		pass_layer.show()
	var vfx: RefCounted = canvas.vfx
	var previous: float = vfx.vfx_time
	var old_ground: Array = vfx.ground.duplicate(true)
	var old_foreground: Array = vfx.foreground.duplicate(true)
	canvas.advance_presentation(.6)
	canvas.refresh(false)
	var paused := await image_frame()
	expect(vfx.vfx_time == previous and vfx.ground == old_ground and vfx.foreground == old_foreground
		and changed_pixels(active, paused, hit_pixel, 150) == 0, "pause holds the shader clock, every pose and the rendered pixels")

	SETTINGS.save_comfort("reduced_flash", true)
	canvas.refresh(false)
	var low_flash := await image_frame()
	expect(not stamp(VFX.DODGE).is_empty() and stamp(VFX.DODGE).glow < .12
		and stamp(VFX.DODGE).glow < old_foreground.filter(func(row): return row.id == VFX.DODGE)[0].glow,
		"reduced flash clamps additive opacity during pause")
	expect(near_pixel(low_flash, hit_pixel, PLAYER_RED) and near_pixel(low_flash, edge_pixel, Color("ffc075"), .35),
		"comfort retains both safety overlays")
	SETTINGS.save_comfort("reduced_flash", false)
	SETTINGS.save_comfort("reduced_motion", true)
	canvas.refresh(false)
	expect(vfx.vfx_time == previous and stamp(VFX.DODGE).glow <= .22
		and stamp(VFX.DODGE).frame == VFX.sheets()[VFX.DODGE].contact, "reduced motion freezes shader drift and holds a gentler authored pose")
	for material: ShaderMaterial in vfx.materials.values():
		expect(not material.get_shader_parameter("motion_enabled") and not material.get_shader_parameter("pulse_enabled")
			and is_equal_approx(material.get_shader_parameter("vfx_time"), previous), "comfort disables each shader's animation without changing its paused clock")
	SETTINGS.save_comfort("reduced_motion", false)
	battle.set_paused(false)
	step(.08)
	expect(vfx.vfx_time > previous, "resume advances the same battle-presentation clock")

func check_hostile_art_and_clipping() -> void:
	var battle := await mount("B12", ["JIA"])
	var canvas: Control = view.canvas
	var vfx: RefCounted = canvas.vfx
	var center := HURTBOX.center(battle.position)
	var shot := center + Vector2(-92, -39)
	var color := Color("ff966e")
	battle.projectiles.append({"position":shot, "velocity":Vector2(180, 45), "hit_radius":6.0,
		"hostile":true, "bullet_style":"orb", "bullet_color":color.to_html(false)})
	canvas.enemy_effects.consume([{"kind":"enemy_release", "id":73, "action_serial":1, "rank":"field_elite",
		"definition_id":"L01", "geometry":{"origin":center + Vector2(73, -64), "shape":"disc",
			"action_id":"pulse", "radius":72.0}}], battle)
	battle.set_paused(true)
	canvas.refresh(false)
	var bullet := stamp(VFX.HOSTILE_ORB)
	var release := stamp(VFX.HOSTILE_ORB, true)
	expect(not bullet.is_empty() and bullet.point == shot and bullet.shader_pass == VFX.Pass.ENERGY
		and not release.is_empty() and release.rim.a > 0.0, "hostile shot and elite release use their atlas and additive passes")
	var shot_pixel: Vector2 = canvas.origin + shot * canvas.world_scale
	var before := await image_frame()
	expect(near_pixel(before, shot_pixel, color, .04), "physical hostile core keeps its own color above the projectile glow")

	# Force a diagonal strip across a court edge so the actual UV polygon
	# renderer is exercised even when all of the native encounter fits on screen.
	var at := center + Vector2(81, 72)
	var clip := Rect2(at + Vector2(0, -68), Vector2(104, 127))
	var flame: Node2D = canvas.ground_glow.get_node("flame")
	flame.hide()
	var background := await image_frame()
	vfx.sprite(VFX.LAVA_FISSURE, at, Vector2(189, 102), .71, 0, 1, true, Color.WHITE, VFX.Playback.HOLD, clip)
	var strip := stamp(VFX.LAVA_FISSURE, true)
	expect(strip.has("polygon") and strip.polygon.size() >= 3 and strip.uv.size() == strip.polygon.size(),
		"partially visible atlas quads carry clipped vertices and matching atlas UVs")
	canvas.ground_vfx.queue_redraw()
	flame.queue_redraw()
	var base := await image_frame()
	flame.show()
	var combined := await image_frame()
	var screen_clip := Rect2(canvas.origin + clip.position * canvas.world_scale, clip.size * canvas.world_scale)
	var focal: Vector2 = canvas.origin + at * canvas.world_scale
	var base_delta := clip_delta(background, base, focal, screen_clip)
	var glow_delta := clip_delta(base, combined, focal, screen_clip)
	expect(base_delta.x > 25 and glow_delta.x > 12 and base_delta.y == 0 and glow_delta.y == 0,
		"rendered lava and ember shader both contribute pixels wholly inside the clip")

func clip_delta(before: Image, after: Image, center: Vector2, clip: Rect2) -> Vector2i:
	var bounds := Rect2i(Vector2i(center) - Vector2i.ONE * 137, Vector2i.ONE * 274)
	bounds = bounds.intersection(Rect2i(Vector2i.ZERO, before.get_size()))
	var delta := Vector2i.ZERO
	var edge := clip.grow(.75)
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			if before.get_pixel(x, y) == after.get_pixel(x, y): continue
			delta.x += 1
			if not edge.has_point(Vector2(x + .5, y + .5)): delta.y += 1
	return delta

func check_camera() -> void:
	var battle: RefCounted = view.battle
	var camera := CAMERA.new()
	var combo := {"kind":"damage_dealt", "direct":true, "combo_step":3}
	var j := {"kind":"damage_dealt", "direct":true, "manual_slot":0}
	var k := {"kind":"damage_dealt", "direct":true, "manual_slot":1, "direction":Vector2.RIGHT}
	var wall := {"kind":"wall_slam", "direction":Vector2.DOWN}
	var oil := {"kind":"prop_break", "prop_kind":"oil_jar", "direction":Vector2.RIGHT}
	var shatter := {"kind":"stagger_break", "direction":Vector2.RIGHT}
	expect(IMPACTS.shake_strength(combo) == 0 and IMPACTS.shake_strength(j) == 0
		and IMPACTS.shake_strength(k) == 1.6 and IMPACTS.shake_strength(wall) == 1.1
		and IMPACTS.shake_strength(oil) == 1.8 and IMPACTS.shake_strength(shatter) == 2.4, "exact VFX1 event weights")
	camera.consume([combo, j])
	camera.update(battle, SIZE, 0, false)
	expect(camera.shake == Vector2.ZERO and camera.shake_cooldown_until == -INF, "zero-weight events do not shake or spend the cooldown")
	camera.consume([wall, k])
	camera.update(battle, SIZE, 0, false)
	expect(camera.shake.is_equal_approx(Vector2(1.6, 0)) and camera.shake_cooldown_until - camera.clock == .50,
		"strongest same-frame event makes a single K nudge and begins the global cooldown")
	var deadline := camera.shake_cooldown_until
	camera.consume([wall, k])
	camera.update(battle, SIZE, .055, false)
	expect(camera.shake_cooldown_until == deadline and camera.shake.x > 0 and camera.shake.x < 1.6 and camera.shake.y == 0,
		"rapid equal and weaker hits cannot restart or reverse the decaying beat")
	camera.consume([oil])
	camera.update(battle, SIZE, 0, false)
	expect(camera.shake.is_equal_approx(Vector2(1.8, 0)) and camera.shake_cooldown_until > deadline,
		"strictly stronger oil impulse replaces the active K nudge")
	deadline = camera.shake_cooldown_until
	camera.update(battle, SIZE, .499, false)
	camera.consume([k, wall])
	camera.update(battle, SIZE, 0, false)
	expect(camera.shake == Vector2.ZERO and camera.shake_cooldown_until == deadline,
		"the nudge ends before the 0.50s cooldown and cannot restart at 0.499s")
	camera.update(battle, SIZE, .002, false)
	camera.consume([k])
	camera.update(battle, SIZE, 0, false)
	expect(camera.shake.is_equal_approx(Vector2(1.6, 0)) and camera.shake_cooldown_until > deadline,
		"K starts again after the full interval")
	for extent in [Vector2(960, 540), Vector2(SIZE), Vector2(1920, 1080)]:
		camera.reset()
		camera.consume([{"kind":"boss_defeated", "position":battle.position, "direction":Vector2.ONE}])
		camera.update(battle, extent, 0, false)
		var cap: float = 2.6 * minf(extent.x / 1280, extent.y / 720)
		expect(camera.trauma == .42 and camera.shake.length() <= cap + .0001
			and (camera.origin - camera.base_origin).length() <= cap + .0001, "major boss beat respects the actual projected cap at " + str(extent))
	camera.reset()
	camera.consume([{"kind":"boss_impact", "geometry":{"vfx":"lantern_wall", "damage":3}}])
	camera.update(battle, SIZE, 0, false)
	expect(camera.shake == Vector2.ZERO and camera.trauma == 0.0, "routine lantern walls do not shake")
	camera.consume([{"kind":"boss_impact", "geometry":{"vfx":"sky_halberd", "damage":3}}])
	camera.update(battle, SIZE, 0, false)
	expect(camera.trauma <= .06 and camera.shake.length() < .26, "individual sky-halberd landing gives only a faint cue")
	camera.consume([{"kind":"boss_impact", "geometry":{"vfx":"sky_detonation", "damage":3}}])
	camera.update(battle, SIZE, 0, false)
	expect(camera.trauma >= .26 and camera.trauma <= .42 and camera.shake.length() <= 2.6001,
		"major sky detonation interrupts the cooldown within the same global cap")
	camera.update(battle, SIZE, 0, true)
	camera.consume([shatter], true)
	camera.update(battle, SIZE, 0, true)
	expect(camera.shake == Vector2.ZERO and camera.trauma == 0.0 and camera.origin == camera.base_origin,
		"reduced motion immediately removes all camera displacement")

func check_contact_priority() -> void:
	var renderer := SKILL.new()
	var vfx := VFX.new()
	var entry := SKILL.decorated({"source":"JIA", "ability":C.definition("JIA").basic.id,
		"phase":"contact", "origin":Vector2.ZERO, "target_id":7})
	for override in [{"combo_step":3}, {"secondary":true}, {}, {"target_id":8}]:
		renderer._add(entry.merged(override, true), .25)
	for comfort in [false, true]:
		vfx.begin_frame(0, comfort, comfort)
		renderer.collect(vfx, RefCounted.new(), Rect2())
		expect(renderer.transients.size() == 4, "merging contact light preserves all four facts")
		expect(vfx.foreground.size() == 2 and vfx.foreground[0].id == VFX.HIT
			and vfx.foreground[0].rect.size.x == 81 and vfx.foreground[1].rect.size.x == 51,
			"same-target echoes keep the finisher, a second target gets its own impact")

func check_chapter_art() -> void:
	check_contact_priority()
	var ids := {}
	for name: String in VFX.MOTIFS.PATTERNS:
		var texture := VFX.MOTIFS.texture(name)
		var ink := texture.get_image()
		expect(ink.get_used_rect().has_area() and ink.detect_alpha() == Image.ALPHA_BIT,
			name + " motif retains sharp binary edges")
		ids[ink.get_data().hex_encode().sha256_text()] = true
	expect(ids.size() == 12, "twelve distinct hand-set silhouettes")
	var vfx := VFX.new()
	var entrance_kinds := {}
	for id: String in C.IDS:
		var skill: Resource = C.definition(id).intro
		var kind: String = skill.params.intro_kind
		entrance_kinds[kind] = true
		var profile := SKILL.PROFILES.render_profile(id, skill.id)
		expect(VFX.MOTIFS.PATTERNS.has(profile._motif), "intro resolves a source motif " + id)
		expect(FEEDBACK.INTRO_LAYERS.has(kind) and not str(FEEDBACK.INTRO_LAYERS[kind]).is_empty(),
			"intro resolves audio for " + id)
		for comfort in [false, true]:
			vfx.begin_frame(0, comfort, comfort)
			SKILL.ACTION_EFFECTS.intro(vfx, Vector2.ZERO, Vector2.RIGHT, skill.reach, kind, .3, .9)
			expect(not vfx.ground.is_empty() or not vfx.foreground.is_empty(), "visible intro " + id)
	expect(entrance_kinds.size() == 12, "all switch-entry families")
	for id: String in ENEMIES.boss_ids():
		var intro: Dictionary = BOSS.INTRO.get(id, {})
		expect(not intro.get("title", "").is_empty() and intro.cue in ["intro_alley", "intro_court"],
			id + " has an entrance title and cue")
	# A shock ring cannot draw a misleading strike in its safe centre or gap.
	var g := {"shape":"ring_gap", "radius":350.0, "inner_radius":91.0, "gap_angle":-.83, "gap_width":1.34,
		"origin":Vector2.ZERO, "vfx":"shock"}
	var fx := BOSS.SKILL_EFFECTS.new()
	fx.consume({"kind":"boss_impact", "definition_id":"B16", "position":g.origin, "geometry":g}, 0.0)
	for time in [0.0, .14, .36]:
		vfx.begin_frame(time, false, false)
		fx._collect_releases(vfx, Rect2(-500, -500, 1000, 1000))
		expect(vfx.ground.size() >= 8, "annulus submits broken arcs at " + str(time))
		for arc: Dictionary in vfx.ground:
			var inside := true
			for p: Vector2 in arc.polygon:
				inside = inside and GEOMETRY.contains(g, p, 0.0)
			expect(inside, "every blade of the shock wave keeps the gap and inner eye open")

func check_chapter_encounters() -> void:
	for stage: String in ["B02", "B05", "B10"]:
		var battle := await mount(stage, ["JIA"])
		battle.director.elapsed = battle.director.config.boss_time
		battle.enemies.append_array(battle.director.tick(0, 0, battle.position))
		var boss: RefCounted = battle.enemies[0]
		boss.position = battle.position - Vector2(186, 0)
		boss.cooldown = 0
		boss.attack_index = 0
		step()
		expect(has_fact("enemy_tell") and boss.windup > 0, stage + " prepares its real first attack")
		expect(view.canvas.boss_feedback.intro_boss_id == boss.id, stage + " announces the admitted boss")
		if stage == "B05":
			expect(boss.telegraph.get("fan_rays", []).size() > 3 and boss.telegraph.has("volley_gap_angle"),
				"locked fire fan supplies a real gap and individual rays")
		else:
			expect(boss.telegraph.get("parts", []).size() == 2, stage + " double lanes stay separate")
		for i in 21: step()
		await save_capture(stage + "-entrance")
		for i in ceili(boss.windup / DT) + 2: step()
		expect(has_fact("boss_impact"), stage + " emits an actual release")
		if stage == "B05":
			for i in 30: step()
			expect(not stamp(VFX.HOSTILE_ORB).is_empty(), "fan sends live hostile projectiles")
		else:
			var links: Array = view.canvas.vfx.ground.filter(func(row): return row.id == VFX.ENERGY_LINK)
			expect(links.size() >= 2, stage + " both lane effects survive a real release")
		await save_capture(stage + "-release")

func run() -> void:
	expect(DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_method() == "gl_compatibility",
		"native GL Compatibility framebuffer required")
	expect(ProjectSettings.globalize_path("user://").begins_with("/tmp/"), "test settings use isolated storage")
	if failures:
		quit(1)
		return
	SETTINGS.save_audio_muted(true)
	SETTINGS.save_comfort("reduced_motion", false)
	SETTINGS.save_comfort("reduced_flash", false)
	if not capture_dir.is_empty():
		expect(DirAccess.make_dir_recursive_absolute(capture_dir) == OK, "capture directory exists")
	check_assets()
	check_chapter_art()
	for node: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/chronicle/route.json")):
		nodes[node.id] = node
	for person: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/chronicle/characters.json")):
		definitions[person.id] = person
	viewport = SubViewport.new()
	viewport.size = SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	await check_casts()
	await check_projectile_combo()
	await check_layers_and_pause()
	check_camera()
	await check_hostile_art_and_clipping()
	await check_chapter_encounters()
	viewport.queue_free()
	await process_frame
	print("CHRONICLE_VFX_ART_SMOKE ", "PASS" if failures == 0 else "FAIL", " checks=", checks,
		" failures=", failures, " captures=", captures, " sheets=", VFX.sheets().size(), " camera_cap=2.6 cooldown=0.50")
	quit(0 if failures == 0 else 1)
