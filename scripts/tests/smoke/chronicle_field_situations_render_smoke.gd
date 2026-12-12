extends "res://scripts/tests/smoke/chronicle_field_situations_smoke.gd"
## Native field samples. Capture is optional and never needed to pass.
const VIEW := preload("res://scripts/ui/chronicle/battle/battle_view.gd")
const THEME := preload("res://scripts/ui/chronicle/common/chronicle_theme.gd")
const SETTINGS := preload("res://scripts/shared/settings.gd")
var shots := ""
var viewport: SubViewport
var actors := {}
var labels := {}
var frames := 0

func run() -> void:
	expect(DisplayServer.get_name() != "headless" and ProjectSettings.globalize_path("user://").begins_with("/tmp/"),
		"native isolated field renderer")
	if failures: quit(1); return
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			shots = arg.trim_prefix("--capture=")
			DirAccess.make_dir_recursive_absolute(shots)
	for person: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/chronicle/characters.json")):
		actors[person.id] = person
	for node: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/chronicle/route.json")):
		labels[node.id] = node.name
	var old_motion := SETTINGS.comfort_enabled("reduced_motion")
	SETTINGS.save_comfort("reduced_motion", false)
	viewport = SubViewport.new()
	viewport.size = Vector2i(960,540)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	for id: String in STAGES.ROUTE_ORDER:
		var routes: Array = CONTENT.stage(id).situation.get("branches", {}).keys()
		if routes.is_empty(): routes = [""]
		for route: String in routes: await sample(id, route)
	SETTINGS.save_comfort("reduced_motion", true)
	viewport.size = Vector2i(1280,720)
	for pair in [["B03","B04"],["B11","B08"],["B15","B14"],["B17",""],["B18",""]]:
		await sample(pair[0], pair[1])
	SETTINGS.save_comfort("reduced_motion", old_motion)
	viewport.queue_free()
	await process_frame
	await process_frame
	await create_timer(.3).timeout
	expect(frames >= 35, "full stage list plus branch and transition samples")
	print("CHRONICLE_FIELD_SITUATIONS_RENDER_SMOKE ", "PASS" if not failures else "FAIL", " checks=", checks,
		" failures=", failures, " frames=", frames)
	quit(0 if not failures else 1)

func sample(id: String, route: String) -> void:
	var view := VIEW.new()
	view.theme = THEME.make_theme()
	var req := request(id, [route] if route else [], ["JIA"] if id == "B01" else ["JIA","F11","M02"] if id == "B18" else ["JIA","F11","N16"])
	req.node.name = labels[id]
	view.setup(req, actors)
	viewport.add_child(view)
	view.set_physics_process(false)
	await process_frame
	var b: RefCounted = view.battle
	var name := "%s-%s-%d" % [id,route,viewport.size.x]
	await sample_frame(view, name, 17)
	if id == "B12":
		b.director.elapsed = b.director.config.boss_time
		view._physics_process(STEP)
		b.props.summon_plague_lanterns(b.enemies[0], [Vector2(1180,510), Vector2(1430,620)], b.hazards)
		for i in 2:
			b.events.clear()
			var prop: RefCounted = b.props.items.filter(func(item): return item.kind == "plague_lantern" and item.hp > 0).back()
			b.props.hit_prop(b, prop, {"source":"JIA","ability":"jia_sweep","cast":i,"damage":200.0,"direct":true})
			b.situation.advance(b)
			await sample_frame(view, name + "-dark-" + str(i+1), 15)
			expect(view.canvas.atmosphere.dark_rows == i+1, "street lamps follow destroyed lanterns")
	if route or id in ["B06","B17","B18"]:
		if id == "B06": b.director.kills = 15
		if id == "B17": b.director.elapsed = b.director.config.boss_time
		if id == "B18": b.enemies[0].receive_damage(b.enemies[0].hp)
		await sample_frame(view, name + "-after", 96)
		if id == "B18":
			var camera: RefCounted = view.canvas.camera
			var body: Rect2 = camera.visual_bounds[b.enemies[0].id]
			var screen := Rect2(camera.origin + body.position * camera.scale, body.size * camera.scale)
			expect(screen.position.y >= view.canvas.safe_top, name + " full second form below title bar " + str(screen))
		if id == "B17":
			for enemy in b.enemies:
				if enemy.rank == "boss": enemy.receive_damage(enemy.hp)
			await sample_frame(view, name + "-last", 18)
	view._present_messages([{"kind":"message","text":"test-message"}])
	view.refresh()
	expect(view.feedback.text == "test-message" and not view.timing.text.contains(view.battle.situation.caption), name + " combat feedback takes priority")
	view.queue_free()
	await process_frame

func sample_frame(view: Control, name: String, count: int) -> void:
	for step in count: view._physics_process(STEP)
	await process_frame
	await RenderingServer.frame_post_draw
	var picture := viewport.get_texture().get_image()
	expect(picture != null and picture.get_size() == viewport.size, "native view size " + name)
	if not shots.is_empty() and picture: picture.save_png(shots.path_join(name + ".png"))
	var font: Font = view.timing.get_theme_font("font")
	var width: float = font.get_string_size(view.timing.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	expect(view.timing.get_global_rect().end.y < view.canvas.safe_top, "cue outside the battle area " + name)
	expect(view.timing.get_line_count() == 1 and width <= view.timing.size.x, "one-line cue " + name)
	if view.message_time <= 0:
		expect(view.timing.text.ends_with(view.battle.situation.caption), "caption reflects the current scene " + name)
	frames += 1
