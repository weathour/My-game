extends "res://scripts/tests/smoke/chronicle_vs3_boss_smoke.gd"
## Exercise the real tell, hazard, body animation and both HUD layouts. Camera
## displacement is measured on a fixed world point, independently of shake.

func run() -> void:
	if DisplayServer.get_name() == "headless" or not ProjectSettings.globalize_path("user://").begins_with("/tmp/"):
		push_error("use native rendering and isolated settings")
		quit(1)
		return
	if not capture_dir.is_empty(): DirAccess.make_dir_recursive_absolute(capture_dir)
	check_chapter()
	var old_layout := SETTINGS.load_hud_layout()
	var old_motion := SETTINGS.comfort_enabled("reduced_motion")
	for layout in SETTINGS.get_hud_layout_options():
		SETTINGS.save_hud_layout(layout)
		for size in [Vector2i(960,540), Vector2i(1280,720)]:
			SETTINGS.save_comfort("reduced_motion", false)
			await check_wall(layout, size)
			for comfort in [false, true]:
				SETTINGS.save_comfort("reduced_motion", comfort)
				await check_cross(layout, size, comfort)
	await create_timer(.3).timeout
	SETTINGS.save_hud_layout(old_layout)
	SETTINGS.save_comfort("reduced_motion", old_motion)
	print("CHRONICLE_CAMERA_STABILITY_RENDER_SMOKE ", "PASS" if failures == 0 else "FAIL", " checks=",checks," failures=",failures)
	quit(0 if failures == 0 else 1)

func settle_hud() -> void:
	for frame in 4: await process_frame
	view._layout_hud()
	view.canvas.refresh(false)

func check_wall(layout: String, size: Vector2i) -> void:
	var boss := await mount("B12",size)
	var b: RefCounted = view.battle
	await settle_hud()
	place(b, boss, Vector2(1275,430), Vector2(1275,635))
	tick(b, 100)
	tell(b, boss, 1)
	var camera: RefCounted = view.canvas.camera
	var fixed: Vector2 = b.position
	var previous: Vector2 = camera.base_origin + camera.scale * fixed
	var last_scale: float = camera.scale
	var delta_scale := 0.0
	var scale_travel := 0.0
	var drift := 0.0
	var peak := 0.0
	var saw_walls := false
	var reversals := 0
	for frame in 240:
		tick(b)
		if boss.windup <= 0: boss.cooldown = 3000
		if active_hazards(b, "lantern_wall").size() == 2: saw_walls = true
		if camera.scale > last_scale + .00001: reversals += 1
		var projected: Vector2 = camera.base_origin + camera.scale * fixed
		var change := absf(camera.scale - last_scale)
		delta_scale = maxf(delta_scale, change)
		scale_travel += change
		drift += projected.distance_to(previous)
		peak = maxf(peak, projected.distance_to(previous))
		last_scale = camera.scale
		previous = projected
		if frame == 107:
			await capture(layout + "-wall")
			check_overview(viewport.get_texture().get_image())
	print("WALL_METRICS ", layout," ",size," travel=",scale_travel," scale_step=",delta_scale," screen_travel=",drift," screen_step=",peak)
	expect(saw_walls and b.position == fixed, "two real wall sweeps past a stationary actor")
	expect(reversals == 0 and delta_scale < .025 and scale_travel <= .62, "no zoom pulses between successive wall rows")
	expect(peak < 5.0, "wall and route transitions do not jerk the camera")
	check_fields()
	await unmount()

func check_cross(layout: String, size: Vector2i, comfort: bool) -> void:
	var boss := await mount("B18",size)
	var b: RefCounted = view.battle
	await settle_hud()
	war_form(b,boss)
	place(b,boss,Vector2(769,621),Vector2(1001,759))
	tick(b, 64)
	var camera: RefCounted = view.canvas.camera
	var previous: Vector2 = camera.base_origin + camera.scale * b.position
	var peak := 0.0
	var cross := tell(b,boss,0)
	var label := layout + ("-comfort" if comfort else "-default")
	for frame in 23:
		if frame > 0: tick(b)
		var projected: Vector2 = camera.base_origin + camera.scale * b.position
		peak = maxf(peak, projected.distance_to(previous))
		previous = projected
	print("CROSS_PAN ", label, " ", size, " peak=",peak)
	expect(peak < 8, "no abrupt final correction at the crossing's zoom limit")
	check_exposure(cross.parts, label)
	await capture(label + "-cross")
	b.position += Vector2(0,127)
	release(b,boss)
	tick(b,13)
	check_exposure(active_hazards(b,"ground_fissure"),label)
	await capture(label + "-burn")
	await unmount()

func check_exposure(parts: Array, label: String) -> void:
	var camera: RefCounted = view.canvas.camera
	var safe: Rect2 = camera.safe_screen.grow(-3)
	var clear := parts.size() == 2
	var projected := Rect2()
	for part: Dictionary in parts:
		var area := THREATS.outline_bounds(part)
		projected = Rect2(camera.origin + area.position * camera.scale, area.size * camera.scale)
		clear = clear and safe.encloses(projected)
		for obstacle in camera.hud_obstacles: clear = clear and not obstacle.grow(3).intersects(projected)
	print("CROSS_METRICS ", label, " ", viewport.size, " projected=",projected," safe=",safe," clear=",clear)
	expect(clear, "both full danger outlines clear HUD, portraits and stroke margin " + label)
	var body: Rect2 = view.canvas._body_rect(view.canvas.actor_visual, view.battle.position)
	expect(body.size.y * camera.scale >= 32.39, "controlled silhouette remains legible during full exposure")

func check_fields() -> void:
	var canvas: Control = view.canvas
	var area := Rect2(0, canvas.safe_top, canvas.size.x, canvas.size.y - canvas.safe_top - canvas.safe_bottom)
	var labels := ["补给", "修习", "选卡精英", "装备精英"]
	for index in labels.size():
		var edge := area.position if index % 2 == 0 else area.end
		edge.y = area.position.y + 10 if index < 2 else area.end.y - 4
		var world: Vector2 = (edge - canvas.origin) / canvas.world_scale
		var box: Rect2 = canvas.field_label_rect(world, labels[index], 14)
		expect(box.has_area() and area.encloses(box.grow(3)), "field name fits at corner " + str(index))
		expect(not box.intersects(canvas._minimap_rect().grow(4)), "field name clears the map")
		for obstacle in canvas.camera.hud_obstacles:
			expect(not box.intersects(obstacle), "field name clears portraits")
	expect(not canvas.field_label_rect(Vector2(-5000,-5000), labels[0],14).has_area(), "no floating off-screen name")

func check_chapter() -> void:
	var roster: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/chronicle/characters.json"))
	var seen := {}
	var stages := {}
	for i in roster.size():
		var stage: String = C.STAGES.ROUTE_ORDER[i % C.STAGES.ROUTE_ORDER.size()]
		var id: String = roster[i].id
		var b := BATTLE.new(request(stage, ["JIA",id] if id != "JIA" else ["JIA"]))
		b.active = b.members.find(id)
		seen[b.current().id] = true
		stages[stage] = true
		b.enemies.clear()
		var camera := VIEW.CANVAS.CAMERA.new()
		var dimensions := Vector2(960,540)
		camera.update(b, dimensions, DT, false, 72, 150)
		var fixed: Vector2 = camera.base_origin
		for bottom in [166,182,150]:
			camera.update(b, dimensions, DT, false, 72, bottom)
			expect(camera.base_origin == fixed and camera.zoom == 1.0, "status-line reflow leaves ordinary camera still " + id)
		var boss: RefCounted = b.director.spawn("boss", b.position + Vector2(175,-130))
		b.enemies.append(boss)
		camera.update(b, dimensions, DT, i % 2 == 0, 72, 150)
		expect(camera.mode == "duel" and camera.safe_screen.has_point(camera.origin + b.position * camera.scale)
			and camera.safe_screen.has_point(camera.origin + boss.position * camera.scale), "chapter duel " + stage + " / " + id)
	expect(seen.size() == 38 and stages.size() == 18, "all chapter characters and stages covered")

func check_overview(image: Image) -> void:
	var canvas: Control = view.canvas
	var rect: Rect2 = canvas._minimap_rect()
	var ratio: Vector2 = rect.size / view.battle.arena_bounds.size
	var palette := {"oil_jar":Color("ffad51"), "ghost_lantern":Color("90f4db"), "stone_lantern":Color("b2afa1")}
	var shown := {}
	for state: Dictionary in canvas.arena_states:
		if not palette.has(state.kind) or state.get("broken", false): continue
		var point := Vector2i(rect.position + state.a * ratio)
		var pixel := image.get_pixelv(point)
		var color: Color = palette[state.kind]
		if absf(pixel.r - color.r) + absf(pixel.g - color.g) + absf(pixel.b - color.b) < .06:
			shown[state.kind] = true
	expect(shown.size() == palette.size(), "overview renders distinct oil, ghost lantern and cover markers")
