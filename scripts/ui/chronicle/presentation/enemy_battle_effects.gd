extends RefCounted
## Raster decoration only. Threat geometry, damage and lifetimes remain simulation-owned.
const ROOT := "res://assets/enemies/baimen/fx/"
const JIA := preload("res://scripts/ui/chronicle/presentation/jia_effects.gd")
const GEOMETRY_VIEW := preload("res://scripts/ui/chronicle/presentation/enemy_threat_view.gd")
const SETTINGS := preload("res://scripts/shared/settings.gd")
const VFX := preload("res://scripts/ui/chronicle/presentation/chronicle_vfx_library.gd")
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
	if battle.paused: return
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
		var definition := str(event.get("definition_id", ""))
		var supportive := action in ["heal", "command", "summon"]
		if definition.begins_with("B") and not supportive: continue
		if event.geometry.get("move_id", "") == "plague_lanterns": continue
		var key := "%s:%d:%d" % [str(event.kind), int(event.id), int(event.action_serial)]
		if seen.has(key): continue
		seen[key] = battle.director.elapsed
		var g: Dictionary = event.geometry.duplicate(true)
		if action == "collaboration" and str(event.get("definition_id","")) == "B17": continue
		var style := str({"shot":"lantern_pulse", "fan":"lantern_pulse", "charge":"charge_dust", "pot":"pot_miasma", "heal":"heal_seal", "command":"command_seal", "summon":"coffin_smoke", "anchor":"lantern_pulse", "pulse":"lantern_pulse", "collaboration":"command_seal", "marker":"lightning", "hook":"thrust", "slam":"sweep", "swipe":"slash"}.get(action, "slash"))
		if event.kind == "enemy_hazard_release" and str(g.get("shape", "")) == "marker": style = "lightning"
		if action in ["shot", "fan"] and event.kind != "enemy_hazard_release":
			g["radius"] = 25.0
			g["shape"] = "disc"
		if not supportive and (action in ["shot", "fan"] or event.get("rank", "") == "field_elite" or definition.begins_with("L")):
			style = "hostile_release"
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
	for key in seen.keys():
		if battle.director.elapsed - float(seen[key]) > 5: seen.erase(key)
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

func collect(vfx: VFX, battle: RefCounted, view: Rect2) -> void:
	if not battle.outcome.is_empty(): return
	for entry in transients:
		if entry.style != "hostile_release": continue
		var g: Dictionary = entry.geometry
		var at: Vector2 = g.get("origin", Vector2.ZERO)
		var direction: Vector2 = g.get("direction", Vector2.RIGHT)
		var radius := float(g.get("radius", 40.0))
		match str(g.get("shape", "disc")):
			"line":
				at += direction * minf(float(g.get("length", 0.0)) * .34, 95.0)
				radius = float(g.get("half_width", 20.0))
			"sector", "fan":
				at += direction * minf(radius * .43, 90.0)
		if not view.grow(116.0).has_point(at): continue
		var size := clampf(radius * 1.8, 42.0, 152.0)
		var age := clampf((float(battle.director.elapsed) - float(entry.start)) / float(entry.duration), 0.0, 1.0)
		vfx.sprite(VFX.HOSTILE_ORB, at, Vector2(size, size * .82), direction.angle(), age, (1.0 - age) * .79, true)
	# Decorative tails only. Keep dense clusters dim and short. Every physical
	# core is drawn independently on the top layer, even above this stamp cap.
	var crowded: bool = battle.projectiles.size() >= 48
	for projectile in battle.projectiles:
		if vfx.foreground.size() >= VFX.MAX_STAMPS: break
		if not projectile.get("hostile", false) or projectile.get("dispelled", false): continue
		var radius := float(projectile.get("hit_radius", 5.0))
		var style := str(projectile.get("bullet_style", "bone"))
		var wisp := style == "soul_wisp"
		var width := maxf(25.0, radius * 4.8) if not wisp else 78.0
		if crowded and not wisp: width *= .82
		var point: Vector2 = projectile.position
		if not view.grow(width).has_point(point): continue
		var color := _projectile_color(projectile, style)
		var tint := Color("bc9eff") if not wisp and color.b > color.g else Color.WHITE
		var height := width * (.44 if style == "needle" else .54 if wisp else .79)
		vfx.sprite(VFX.SOUL_WISP if wisp else VFX.HOSTILE_ORB, point, Vector2(width, height),
			Vector2(projectile.velocity).angle(), vfx.vfx_time * 1.36 + int(projectile.get("bullet_index", 0)) * .19,
			.93 if wisp else .36 if crowded else .64, false, tint, VFX.Playback.LOOP)

func draw_projectiles(painter: Node2D, battle: RefCounted, world_scale: float, visible_world: Rect2) -> void:
	var stroke := .85 / maxf(.25, world_scale)
	for projectile in battle.projectiles:
		if not projectile.get("hostile", false) or projectile.get("dispelled", false): continue
		var radius := float(projectile.get("hit_radius", 5.0))
		var point: Vector2 = projectile.position
		if not visible_world.grow(radius + 3.2 * stroke).has_point(point): continue
		var style := str(projectile.get("bullet_style", "bone"))
		var color := _projectile_color(projectile, style)
		var velocity: Vector2 = projectile.velocity
		if not velocity.is_zero_approx() and style in ["needle", "soul_wisp"]:
			var tail := point - velocity.normalized() * (radius + stroke * (14.0 if style == "needle" else 9.0))
			painter.draw_line(point, tail, BULLET_RIM_DARK, stroke * 3.0, true)
			painter.draw_line(point, tail, color.lightened(.32), stroke * 1.5, true)
		painter.draw_circle(point, radius + stroke * 2.2, BULLET_RIM_DARK)
		painter.draw_circle(point, radius + stroke, BULLET_RIM_LIGHT)
		painter.draw_circle(point, radius, color)

static func _projectile_color(projectile: Dictionary, style: String) -> Color:
	return Color(str(projectile.get("bullet_color",
		"ff947d" if style == "bone" else "ffd271" if style == "needle" else "ff72b1")))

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
		if enemy.definition_id == "D03" and not enemy.dead:
			for owner in battle.enemies:
				if owner.id != enemy.parent_id or owner.dead or owner.definition_id != "L02": continue
				var line := Rect2(owner.position, Vector2.ZERO).expand(enemy.position)
				if visible_world.intersects(line.grow(3)):
					painter.draw_line(enemy.position, owner.position, Color("1a1b26", .67), 3, true)
					painter.draw_line(enemy.position, owner.position, Color("b6eee6", .87), 1.4, true)
				break
		if enemy.definition_id == "D05" and visible_world.grow(enemy.radius + 8).has_point(enemy.position):
			var fraction := clampf(enemy.age / maxf(.001, float(enemy.params.get("hatch_time", 2))), 0, 1)
			painter.draw_arc(enemy.position, enemy.radius + 5, 0, TAU, 32, Color("231620", .9), 4, true)
			painter.draw_arc(enemy.position, enemy.radius + 5, -PI * .5, -PI * .5 + fraction * TAU, 32,
				Color("f1c781").lerp(Color("ff704b"), fraction), 2.5, true)
		if enemy.definition_id == "D05" or (enemy.parent_id > 0 and enemy.definition_id == "D01" and enemy.age < .4):
			_draw_geometry(painter, "coffin_smoke", {"origin":enemy.position, "radius":enemy.radius + 20}, enemy.age, .65 * opacity, visible_world, true)
		if enemy.state == "active" and enemy.attack == "charge" and enemy.rank != "boss":
			_draw_geometry(painter, "charge_dust", {"origin":enemy.position - enemy.aim * 28, "radius":45, "direction":enemy.aim}, elapsed, .6 * opacity, visible_world, true)
	for entry in transients:
		if entry.style == "hostile_release": continue
		_draw_geometry(painter, entry.style, entry.geometry, elapsed - entry.start, .32 * opacity, visible_world)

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
