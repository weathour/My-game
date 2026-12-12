extends SceneTree
## Exercise the playable scene with each authored stage. Cover is collision data,
## never inferred from a backdrop. Compare the same camera with and without it.
const C := preload("res://scripts/content/combat_catalog.gd")
const VIEW := preload("res://scripts/ui/chronicle/battle/battle_view.gd")
const THEME := preload("res://scripts/ui/chronicle/common/chronicle_theme.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")
var viewport: SubViewport
var people := {}
var nodes := {}
var checks := 0
var failures := 0
var capture := ""
var layouts := {}
var kinds := {}
var checked_art := {}

func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture = arg.trim_prefix("--capture=")
	call_deferred("run")

func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func image() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()

func inspect_layout(b: RefCounted, id: String) -> void:
	var solids: Dictionary = b.solid_obstacles
	var keys := []
	var objects: Dictionary = b.props.spawn_footprints()
	expect(solids.size() >= 3 and b.director.configuration_error.is_empty(), id + " valid terrain")
	for obstacle in solids.values():
		kinds[obstacle.kind] = true
		keys.append([obstacle.kind, obstacle.a, obstacle.b])
		var center: Vector2 = (obstacle.a + obstacle.b) * .5
		var origin := center + Vector2(0, 110)
		var hit := SPACE.obstacle_contact(origin, center - Vector2(0, 110), 5.0, solids, true)
		expect(hit.get("obstacle_id") == obstacle.id, id + " swept shot stopped by " + obstacle.id)
		var actor := SPACE.slide(origin, center, SPACE.PLAYER_RADIUS, solids, b.arena_bounds, SPACE.PLAYER_MARGIN)
		expect(actor.distance_to(center) >= obstacle.radius + SPACE.PLAYER_RADIUS - .01, id + " solid stops movement")
		expect(SPACE.obstacle_contact(obstacle.a, obstacle.b, obstacle.radius + 60, objects, true).is_empty(),
			id + " no prop hides inside cover")
	var layout := str(keys)
	expect(not layouts.has(layout), id + " distinct cover placement")
	layouts[layout] = true
	if id == "B18":
		expect(objects.is_empty() and not b.director.config.fields_enabled, "duel has no incidental rewards")
		return
	var props: Array = b.props.items.map(func(item): return item.kind)
	expect("oil_jar" in props and "ghost_lantern" in props, id + " both kinds of opportunity")
	for point: Vector2 in b.director.field_positions:
		expect(SPACE.obstacle_contact(point, point, 38.0, solids, true).is_empty(), id + " unobstructed field")
		if id != "B12":
			expect(SPACE.obstacle_contact(b.position, point, SPACE.PLAYER_RADIUS, solids, true).is_empty(),
				id + " open diagonal route to field")

func check_art(view: Control, id: String) -> void:
	var canvas: Control = view.canvas
	var b: RefCounted = view.battle
	for solid in b.solid_obstacles.values():
		if checked_art.has(solid.kind): continue
		var center: Vector2 = solid.a.lerp(solid.b, .5)
		b.position = center + Vector2(158, 0)
		canvas.camera.reset()
		canvas.refresh(false)
		var full := await image()
		var foot: Vector2 = canvas.origin + center * canvas.world_scale
		var states: Array[Dictionary] = canvas.arena_states.duplicate()
		canvas.arena_states.clear()
		canvas.queue_redraw()
		var flat := await image()
		canvas.arena_states = states
		canvas.queue_redraw()
		var sample := Rect2i(Vector2i(foot)-Vector2i(42, 50), Vector2i(84, 66)).intersection(Rect2i(Vector2i.ZERO, viewport.size))
		var changes := 0
		for y in range(sample.position.y, sample.end.y, 2):
			for x in range(sample.position.x, sample.end.x, 2):
				if full.get_pixel(x,y) != flat.get_pixel(x,y): changes += 1
		expect(changes > 60, id + " rendered silhouette for " + solid.kind + " (" + str(changes) + ")")
		checked_art[solid.kind] = true

func sample(id: String) -> void:
	var view := VIEW.new()
	var stage := C.stage(id)
	view.theme = THEME.make_theme()
	view.setup({"attempt_id":"terrain-" + id, "members":["JIA"], "characters":{"JIA":C.record("JIA", 10)},
		"equipment":{}, "stage":stage, "seed":stage.seed, "node":nodes[id]}, people)
	viewport.add_child(view)
	view.set_physics_process(false)
	var b: RefCounted = view.battle
	inspect_layout(b, id)
	await process_frame
	for frame in 45: view._physics_process(1.0/60)
	for size in [Vector2i(960,540), Vector2i(1280,720)]:
		viewport.size = size
		await process_frame
		view.canvas.camera.reset()
		view.refresh()
		view.canvas.refresh(false)
		var scene := await image()
		expect(scene.get_size() == size and view.canvas.atmosphere.pool != null, id + " scene ready")
		expect(view.canvas.arena_states.size() == b.solid_obstacles.size() + b.props.items.size(), id + " props and solids match")
		if not capture.is_empty():
			expect(scene.save_png(capture.path_join("%s-%d.png" % [id,size.x])) == OK, "save " + id)
	await check_art(view, id)
	view.queue_free()
	await process_frame

func run() -> void:
	if DisplayServer.get_name() == "headless" or not ProjectSettings.globalize_path("user://").begins_with("/tmp/"):
		push_error("Requires native rendering and isolated preferences")
		quit(1)
		return
	if not capture.is_empty(): DirAccess.make_dir_recursive_absolute(capture)
	for row in JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/chronicle/characters.json")): people[row.id] = row
	for row in JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/chronicle/route.json")): nodes[row.id] = row
	viewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	for id in C.STAGES.ROUTE_ORDER: await sample(id)
	expect(layouts.size() == 18 and checked_art.size() == kinds.size() and kinds.size() >= 8, "every setting has drawn cover")
	viewport.queue_free()
	await create_timer(.15).timeout
	print("CHRONICLE_CHAPTER_GROUND_RENDER_SMOKE ", "PASS" if failures == 0 else "FAIL",
		" checks=", checks, " layouts=",layouts.size(), " silhouettes=",checked_art.size(), " failures=", failures)
	quit(0 if failures == 0 else 1)
