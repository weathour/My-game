extends RefCounted
## Raster decoration only. Threat geometry, damage and lifetimes remain simulation-owned.
const ROOT := "res://assets/enemies/baimen/fx/"
const JIA := preload("res://scripts/ui/chronicle/presentation/jia_effects.gd")
const GEOMETRY_VIEW := preload("res://scripts/ui/chronicle/presentation/enemy_threat_view.gd")
const SETTINGS := preload("res://scripts/shared/settings.gd")
const EFFECT_IDS := ["bone_bolt", "lantern_pulse", "pot_miasma", "coffin_smoke", "lightning", "command_seal", "heal_seal", "charge_dust"]
const BULLET_RIM_DARK := Color("21121c")
const BULLET_RIM_LIGHT := Color("fff0da")
var clips: Dictionary = {}
var transients: Array[Dictionary] = []
var seen: Dictionary = {}
var jia: RefCounted

func _init() -> void:
	jia = JIA.new()
	for id in EFFECT_IDS:
		var metadata_path: String = ROOT + str(id) + "/manifest.json"
		if not FileAccess.file_exists(metadata_path): continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(metadata_path))
		if not data is Dictionary: continue
		var path: String = ROOT + str(id) + "/effect.png"
		if not ResourceLoader.exists(path): continue
		var sheet: Texture2D = load(path)
		var size_data: Array = data.get("frame_size", [128,128])
		var textures: Array[Texture2D] = []
		for index in int(data.get("frames", 4)):
			var frame := AtlasTexture.new()
			frame.atlas = sheet
			frame.region = Rect2(index * float(size_data[0]), 0, float(size_data[0]), float(size_data[1]))
			textures.append(frame)
		clips[id] = {"textures":textures, "fps":float(data.get("fps", 10)), "anchor":data.get("anchor_px", [size_data[0] * .5, size_data[1] * .5]), "frame_size":Vector2(size_data[0],size_data[1])}

func consume(events: Array, battle: RefCounted) -> void:
	if not battle.outcome.is_empty(): clear(); return
	for event in events:
		if event.kind == "enemy_remove":
			var source_id := int(event.id)
			for i in range(transients.size() - 1, -1, -1):
				if int(transients[i].get("source_id", 0)) == source_id: transients.remove_at(i)
		if event.kind == "boss_phase":
			var boss_id := int(event.id)
			for enemy in battle.enemies:
				if enemy.id == boss_id: _add("coffin_smoke", {"origin":enemy.position, "radius":maxf(enemy.radius * 1.8, enemy.body_height * .46)}, battle.director.elapsed, .5, boss_id)
		if event.kind not in ["enemy_release", "enemy_hazard_release"] or not event.has("geometry"): continue
		var action := str(event.geometry.get("action_id", "swipe"))
		if str(event.get("definition_id", "")).begins_with("B") and action not in ["heal", "command", "summon"]: continue
		if event.geometry.get("move_id", "") == "plague_lanterns": continue
		var key := "%s:%d:%d" % [str(event.kind), int(event.id), int(event.action_serial)]
		if seen.has(key): continue
		seen[key] = true
		var g: Dictionary = event.geometry.duplicate(true)
		if action == "collaboration" and str(event.get("definition_id","")) == "B17": continue
		var style := str({"shot":"lantern_pulse", "fan":"lantern_pulse", "charge":"charge_dust", "pot":"pot_miasma", "heal":"heal_seal", "command":"command_seal", "summon":"coffin_smoke", "anchor":"lantern_pulse", "pulse":"lantern_pulse", "collaboration":"command_seal", "marker":"lightning", "hook":"thrust", "slam":"sweep", "swipe":"slash"}.get(action, "slash"))
		if event.kind == "enemy_hazard_release" and str(g.get("shape", "")) == "marker": style = "lightning"
		if action in ["shot", "fan"] and event.kind != "enemy_hazard_release": g["radius"] = 25.0; g["shape"] = "disc"
		_add(style, g, battle.director.elapsed, .38, int(event.id))
		if action in ["heal", "command"]:
			for enemy in battle.enemies:
				if enemy.id in g.get("beneficiaries", []): _add(style, {"origin":enemy.position, "radius":enemy.radius + 15}, battle.director.elapsed, .5, int(event.id))

func _add(style: String, geometry: Dictionary, clock: float, duration: float, source_id: int) -> void:
	# Decorative saturation is bounded independently of actual damage objects.
	if transients.size() >= 64: transients.pop_front()
	transients.append({"style":style, "geometry":geometry, "start":clock, "duration":duration, "source_id":source_id})

func clear() -> void:
	transients.clear()
	seen.clear()

func sync(battle: RefCounted) -> void:
	if not battle.outcome.is_empty(): clear(); return
	for index in range(transients.size() - 1, -1, -1):
		if battle.director.elapsed - transients[index].start >= transients[index].duration: transients.remove_at(index)

func texture(style: String, age: float, loop: bool = false) -> Texture2D:
	if style in ["slash", "sweep", "thrust"]:
		var frames: Array = jia.frames[style]
		return frames[mini(3, int(maxf(0, age) * 12))]
	if not clips.has(style): return null
	var clip: Dictionary = clips[style]
	var index := int(maxf(0, age) * clip.fps)
	return clip.textures[index % clip.textures.size() if loop else mini(index, clip.textures.size() - 1)]

func draw_projectiles(painter: Node2D, battle: RefCounted, screen_origin: Vector2, world_scale: float, visible_world: Rect2) -> void:
	var stroke := .85 / maxf(.25, world_scale)
	var transform_scale := Vector2.ONE * world_scale
	var low_motion := SETTINGS.comfort_enabled("reduced_motion")
	var low_flash := SETTINGS.comfort_enabled("reduced_flash")
	var bone := texture("bone_bolt", battle.director.elapsed, true)
	var bone_rect := Rect2()
	var bone_extent := 0.0
	if bone != null:
		var size := Vector2(30, 15)
		var anchor_data: Array = clips.bone_bolt.anchor
		var ratio: Vector2 = Vector2(anchor_data[0],anchor_data[1]) / clips.bone_bolt.frame_size
		bone_rect = Rect2(-ratio * size, size)
		bone_extent = bone_rect.position.abs().max(bone_rect.end.abs()).length()
	# Enclose the rotated art, exact collision core, outlines and needle trail.
	# Visibility never affects the projectile list or hit detection.
	var core_view := visible_world.grow(stroke * 2.2 + 1.0 / world_scale)
	for projectile in battle.projectiles:
		if not projectile.get("hostile", false): continue
		var radius := float(projectile.get("hit_radius", 5.0))
		var style := str(projectile.get("bullet_style", "bone"))
		var extent := maxf(radius, bone_extent) if style == "bone" else radius + 8.0 if style == "needle" else radius
		if style == "soul_wisp": extent = 48.0
		var point: Vector2 = projectile.position
		if not core_view.grow(extent).has_point(point): continue
		var color := Color(str(projectile.get("bullet_color", "ff947d" if style == "bone" else "ffd271" if style == "needle" else "ff72b1")))
		var direction: Vector2 = projectile.velocity.normalized()
		painter.draw_set_transform(screen_origin + point * world_scale, direction.angle(), transform_scale)
		if style == "bone" and bone != null:
			painter.draw_texture_rect(bone, bone_rect, false, Color(1, 1, 1, .36))
		elif style == "needle":
			painter.draw_line(Vector2(-radius - 8, 0), Vector2(-radius, 0), Color(color, .42), stroke * 1.4, true)
		elif style == "soul_wisp":
			_draw_wisp(painter, radius, 0.0 if low_motion else float(battle.director.elapsed) * 9.0 + int(projectile.bullet_index) * 2.0,
				.58 if low_flash else 1.0)
		painter.draw_circle(Vector2.ZERO, radius + stroke * 2.2, BULLET_RIM_DARK)
		painter.draw_circle(Vector2.ZERO, radius + stroke, BULLET_RIM_LIGHT)
		painter.draw_circle(Vector2.ZERO, radius, color)

func draw(painter: Node2D, battle: RefCounted, visible_world: Rect2) -> void:
	if not battle.outcome.is_empty(): return
	var opacity := .5 if SETTINGS.comfort_enabled("reduced_flash") else 1.0
	var elapsed: float = battle.director.elapsed
	for hazard in battle.hazards:
		if not str(hazard.get("vfx", "")).is_empty(): continue
		var style := "pot_miasma" if str(hazard.get("kind", "")) == "pot" else "lightning" if str(hazard.get("shape", "")) == "marker" else "lantern_pulse"
		if str(hazard.get("phase", "")) == "tell": continue
		_draw_geometry(painter, style, hazard, elapsed, .18 * opacity, visible_world, true)
	for enemy in battle.enemies:
		if enemy.definition_id == "D05" or (enemy.parent_id > 0 and enemy.definition_id == "D01" and enemy.age < .4):
			_draw_geometry(painter, "coffin_smoke", {"origin":enemy.position, "radius":enemy.radius + 20}, enemy.age, .65 * opacity, visible_world, true)
		if enemy.state == "active" and enemy.attack == "charge" and enemy.rank != "boss":
			_draw_geometry(painter, "charge_dust", {"origin":enemy.position - enemy.aim * 28, "radius":45, "direction":enemy.aim}, elapsed, .6 * opacity, visible_world, true)
	for entry in transients:
		_draw_geometry(painter, entry.style, entry.geometry, elapsed - entry.start, .32 * opacity, visible_world)

func _draw_wisp(painter: CanvasItem, radius: float, beat: float, alpha: float) -> void:
	for index in 2:
		var side := -1.0 if index == 0 else 1.0
		var bend := sin(beat + index * 2.6) * 8.0
		var trail := PackedVector2Array([Vector2(radius, 0), Vector2(-9, side * 16), Vector2(-42, bend + side * 6),
			Vector2(-24, -bend * .5), Vector2(-10, side * 3)])
		painter.draw_colored_polygon(trail, Color("7bd8b4" if index == 0 else "9f58cf", alpha * .59))
		painter.draw_line(Vector2(-24, bend + side * 5), Vector2(-11, side * 3), Color("d3bbf4", alpha * .63), 2.0, true)
	painter.draw_arc(Vector2.ZERO, radius + 4, -.6, TAU - 1.6, 22, Color("72569b", alpha * .84), 2.7, true)

func _draw_geometry(painter: Node2D, style: String, g: Dictionary, age: float, alpha: float, visible_world: Rect2, loop: bool = false) -> void:
	var image := texture(style, age, loop)
	if image == null: return
	# Large attack fields get their readable boundary from the descriptor renderer.
	# Raster smoke and slashes add identity without washing out the field.
	if float(g.get("radius", 40)) > 200 or float(g.get("length", 0)) > 400: alpha *= .55
	var point: Vector2 = g.get("origin", Vector2.ZERO)
	var radius := float(g.get("radius", 40))
	var direction: Vector2 = g.get("direction", Vector2.RIGHT)
	var dimension := Vector2.ONE * radius * 2
	# A charge's range is its length, never the radius of a giant dust rectangle.
	# Release decoration follows the same capsule as its warning and collision.
	if (style in ["slash", "sweep", "thrust", "pot_miasma", "lantern_pulse"] or (style == "charge_dust" and g.get("shape", "") == "line")) and g.has("shape"):
		if not visible_world.intersects(GEOMETRY_VIEW.outline_bounds(g)): return
		var polygon := GEOMETRY_VIEW.outline(g)
		var bounds := Rect2(polygon[0], Vector2.ZERO)
		for p in polygon: bounds = bounds.expand(p)
		var uv := PackedVector2Array()
		for p in polygon: uv.append((p - bounds.position) / bounds.size.max(Vector2.ONE))
		painter.draw_colored_polygon(polygon, Color(1,1,1,alpha), uv, image)
		return
	if style == "lightning": dimension = Vector2(radius * 1.4, radius * 2.4)
	if style == "charge_dust": dimension = Vector2(radius * 2, radius)
	var anchor_ratio := Vector2(.5, .75)
	if clips.has(style):
		var anchor_data: Array = clips[style].anchor
		anchor_ratio = Vector2(anchor_data[0],anchor_data[1]) / clips[style].frame_size
	var rect := Rect2(point - dimension * anchor_ratio, dimension)
	if style == "charge_dust":
		var quad := PackedVector2Array()
		for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]: quad.append(point + ((corner - anchor_ratio) * dimension).rotated(direction.angle()))
		var bounds := Rect2(quad[0], Vector2.ZERO).expand(quad[1]).expand(quad[2]).expand(quad[3])
		if visible_world.intersects(bounds): painter.draw_colored_polygon(quad, Color(1,1,1,alpha), PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]), image)
	elif visible_world.intersects(rect): painter.draw_texture_rect(image, rect, false, Color(1,1,1,alpha))
