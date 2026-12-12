extends RefCounted
## Fractional seconds at the 60 Hz reference cadence, independent of sim time.
const FRAME := 1.0 / 60.0
const RECOIL_SECONDS := .14
const IMPORTANT := ["heavy", "field_elite", "boss"]
const MAX_MARKS := 32
const POISE_GOLD := Color("f0ca80")
const POISE_BROKEN := Color("efbbff")
const VFX := preload("res://scripts/ui/chronicle/presentation/chronicle_vfx_library.gd")
const ACTION_EFFECTS := preload("res://scripts/ui/chronicle/presentation/player_action_effects.gd")
const FLASH := """
shader_type canvas_item;
render_mode unshaded;
void fragment() {
	// A warm glint catches exposed planes. Preserve the ink and facial features.
	float light = dot(COLOR.rgb, vec3(0.26, 0.62, 0.12));
	float edge = min(texture(TEXTURE, UV - vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a,
		texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a);
	float weight = max(0.68 * (1.0 - edge), 0.14 + 0.47 * smoothstep(0.04, 0.65, light));
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.91, 0.74), weight);
}
"""
var clock := 0.0
var hits: Dictionary = {}
var marks: Array[Dictionary] = []
var flash_material: ShaderMaterial
var reduced_motion := false
var reduced_flash := false
var dash_stamp := -INF

func advance(delta: float, paused: bool, low_motion: bool, low_flash: bool) -> void:
	reduced_motion = low_motion
	reduced_flash = low_flash
	if paused: return
	clock += maxf(0, delta)
	for target in hits.keys():
		var hit: Dictionary = hits[target]
		if clock > maxf(hit.frozen_until, maxf(hit.flash_until, hit.recoil_at + RECOIL_SECONDS)): hits.erase(target)
	for index in range(marks.size() - 1, -1, -1):
		if clock - float(marks[index].start) >= float(marks[index].life): marks.remove_at(index)

func consume(events: Array, visible_world: Rect2, audio: Node, pose: Dictionary = {}) -> void:
	var cover_count := 0
	for event: Dictionary in events:
		var point: Vector2 = event.get("position", Vector2.ZERO)
		if visible_world.has_area() and not visible_world.grow(170).has_point(point) and event.get("rank", "") != "boss": continue
		match str(event.get("kind", "")):
			"dash_start":
				dash_stamp = -INF
			"dash_travel":
				if reduced_motion or clock - dash_stamp < .028: continue
				dash_stamp = clock
				var trace := event.duplicate()
				trace.position = event.origin
				if pose.get("id", "") == event.id: trace.pose = pose
				_mark("dash", trace, .13, 0)
			"perfect_dodge":
				_mark("perfect_dodge", event, .28, 0)
			"intro_strike":
				_mark("intro_strike", event, .32, 0)
			"damage_dealt":
				if event.get("periodic", false) or event.get("secondary", false) or event.get("ability", "") == "curse_dot": continue
				var heavy: bool = event.get("manual", false) and event.get("direct", false) and event.get("rank", "") in IMPORTANT
				var frames := 5 if heavy and event.get("rank") == "boss" else 4 if heavy else 0
				_contact(event, frames, 3 if heavy else 2)
			"wall_slam":
				_contact(event, 4, 3)
				_mark("wall", event, .29, 4)
			"stagger_break":
				var frames := 8 if event.get("rank", "") == "boss" else 7
				_contact(event, frames, 3)
				_mark("break", event, .41, frames)
				audio.play_cue("poise_shatter", point, {"category":"boss" if event.get("rank", "") == "boss" else "player_skill",
					"stage":"stagger", "priority":5 if event.get("rank", "") == "boss" else 3})
			"kill":
				if bool(event.get("living", true)): _mark("death", event, .35 if event.get("rank", "") == "boss" else .31, 0)
			"boss_defeated":
				_contact(event, 7, 3)
				_mark("finish", event, .35, 0)
			"prop_break":
				var kind := str(event.get("prop_kind", ""))
				_mark(kind, event, .53 if kind != "pillar" else .77, 0)
			"cover_block":
				if cover_count >= 6: continue
				cover_count += 1
				_mark("cover", event, .15, 0)

static func shake_strength(event: Dictionary) -> float:
	match str(event.get("kind", "")):
		"stagger_break": return 2.4
		"wall_slam": return 1.1
		"prop_break": return 1.8 if event.get("prop_kind", "") == "oil_jar" else 0.0
		"damage_dealt":
			if not event.get("direct", false) or event.get("secondary", false): return 0.0
			if int(event.get("combo_step", 0)) == 3: return 0.0
			if int(event.get("manual_slot", -1)) == 1: return 1.6
	return 0.0

func _contact(event: Dictionary, freeze_frames: int, flash_frames: int) -> void:
	var target := int(event.get("target_id", event.get("enemy_id", 0)))
	var hit: Dictionary = hits.get(target, {"frozen_until":0.0, "flash_until":0.0, "recoil_at":0.0, "frames":0, "direction":Vector2.ZERO})
	var direction: Vector2 = event.get("direction", Vector2.ZERO)
	if clock > float(hit.frozen_until): hit.frames = 0
	hit.frozen_until = maxf(hit.frozen_until, clock + freeze_frames * FRAME) if freeze_frames > 0 else hit.frozen_until
	hit.flash_until = maxf(hit.flash_until, clock + flash_frames * FRAME)
	hit.recoil_at = clock
	if freeze_frames > 0: hit.frames = maxi(int(hit.frames), freeze_frames)
	if direction != Vector2.ZERO: hit.direction = direction.normalized()
	hits[target] = hit

func _mark(kind: String, event: Dictionary, life: float, hold_frames: int) -> void:
	if marks.size() >= MAX_MARKS:
		var oldest := -1
		for i in marks.size():
			if not marks[i].important:
				oldest = i
				break
		if oldest == -1:
			if kind not in ["perfect_dodge", "intro_strike"]: return
			oldest = 0
		marks.remove_at(oldest)
	marks.append({"kind":kind, "point":event.position, "start":clock, "life":life, "hold":hold_frames * FRAME,
		"radius":float(event.get("radius", 36.0)), "height":float(event.get("body_height", 80.0)),
		"direction":event.get("direction", Vector2.UP), "destination":event.get("destination", event.position),
		"seed":int(event.get("enemy_id", event.get("presentation_id", 0))), "intro_kind":event.get("intro_kind", ""),
		"pose":event.get("pose", {}), "mp_delta":float(event.get("mp_delta", 0)),
		"important":kind in ["break", "finish", "pillar", "oil_jar", "ghost_lantern", "perfect_dodge", "intro_strike"] or event.get("rank", "") in IMPORTANT})

func pose_frozen(enemy_id: int) -> bool:
	return not reduced_motion and hits.has(enemy_id) and float(hits[enemy_id].frozen_until) >= clock - .00001 and int(hits[enemy_id].frames) > 0

func flash_for(enemy_id: int) -> Material:
	if reduced_flash or not hits.has(enemy_id) or float(hits[enemy_id].flash_until) < clock - .00001: return null
	if flash_material == null:
		var shader := Shader.new()
		shader.code = FLASH
		flash_material = ShaderMaterial.new()
		flash_material.shader = shader
	return flash_material

func apply_pose(node: Node2D, entry: Dictionary, enemy: RefCounted) -> void:
	var id: int = enemy.id
	var hit: Dictionary = hits.get(id, {})
	var strength := 0.0
	if not reduced_motion and not hit.is_empty() and enemy.state not in ["tell", "active"]:
		strength = clampf(1.0 - (clock - float(hit.recoil_at)) / RECOIL_SECONDS, 0, 1)
	var direction: Vector2 = hit.get("direction", Vector2.ZERO)
	entry.anchor.position = enemy.position + direction * (4.5 * strength)
	entry.anchor.scale = Vector2(1.0 + (.12 * absf(direction.x) - .043) * strength, 1.0 - .065 * strength)
	var sprite = node.get("sprite")
	if sprite is Sprite2D:
		var flash := flash_for(id)
		sprite.material = flash if flash != null else entry.get("material")

static func poise(enemy: RefCounted, clock_time: float, low_flash: bool, low_motion: bool) -> Dictionary:
	var broken: bool = enemy.stagger_remaining > 0
	var ratio: float = float(enemy.stagger_remaining) / enemy.STAGGER_DURATION if broken else float(enemy.poise) / maxf(1, enemy.max_poise)
	var color := POISE_BROKEN if broken else POISE_GOLD
	if broken and not low_flash and not low_motion: color = color.lerp(Color("faf0ff"), .28 + .25 * sin(clock_time * 19))
	if not broken and enemy.poise_immunity_remaining > 0: color = Color("b2a684")
	return {"ratio":clampf(ratio, 0, 1), "color":color, "broken":broken}

func collect(vfx: RefCounted, visible: Rect2) -> void:
	for mark in marks:
		var point: Vector2 = mark.point
		if not visible.grow(maxf(185, mark.radius)).has_point(point): continue
		var age := clampf((clock - float(mark.start)) / float(mark.life), 0, 1)
		var fade := minf(1.0, (1.0 - age) * 2.0)
		var direction: Vector2 = mark.direction
		var air := point - Vector2(0, clampf(mark.height * .45, 29, 91))
		match mark.kind:
			"dash":
				if not reduced_motion:
					vfx.sprite(VFX.THRUST, point + Vector2(0, -25) - direction * 40, Vector2(102, 41),
						direction.angle(), age, fade * .25)
			"perfect_dodge":
				vfx.sprite(VFX.DODGE, point + Vector2(0, -32), Vector2(132, 139), direction.angle(), age, fade)
			"intro_strike":
				ACTION_EFFECTS.intro(vfx, point, direction, mark.radius, mark.intro_kind, age, fade)
			"break", "finish":
				var extent := clampf(mark.height * .79, 127, 210)
				var held_age := maxf(0, clock - float(mark.start) - float(mark.hold)) / maxf(.01, float(mark.life) - float(mark.hold))
				vfx.sprite(VFX.SHATTER, air, Vector2.ONE * extent, 0, held_age, fade)
			"wall", "cover":
				vfx.sprite(VFX.HIT, air if mark.kind == "wall" else point, Vector2(67, 52),
					direction.angle(), age, fade * .83)
				var shard := Vector2(13, -7) if direction.is_zero_approx() else direction.normalized() * 15
				for side in [-1.0, 1.0]:
					var travel := shard.rotated(float(side) * .64)
					var offset := travel * (.96 if reduced_motion else .57 + age * 1.68)
					vfx.motif("spark", point + offset, 1.0, travel.angle(), Color("d6ddf2"), fade * .87)
			"ghost_lantern":
				vfx.sprite(VFX.OCCULT_SHATTER, point - Vector2(0, 18), Vector2(83, 73), 0, age, fade * .85, true)
				if mark.mp_delta > 0:
					var flight := .68 if reduced_motion else age
					var at := point.lerp(mark.destination, flight) - Vector2(0, 14 + sin(flight * PI) * 22)
					vfx.motif("seal", at, 1.35, 0, Color("a5ffe8"), fade)
			"pillar":
				vfx.sprite(VFX.SHATTER, point - Vector2(0, 18), Vector2(138, 99), 0, age, fade * .58, true, Color("c7b09f"))
			"oil_jar":
				var radius: float = mark.radius
				vfx.sprite(VFX.OIL, point, Vector2(radius * 1.72, radius * 1.52), 0, age, fade)
				vfx.sprite(VFX.FORGE, point, Vector2(radius * 2.0, radius * 1.28), 0, age, fade * .67, true)

func draw(painter: CanvasItem, visible: Rect2, origin: Vector2, scale: float) -> void:
	painter.draw_set_transform(origin, 0, Vector2.ONE * scale)
	for mark in marks:
		var point: Vector2 = mark.point
		if not visible.grow(maxf(165, mark.radius)).has_point(point): continue
		var age := clampf((clock - float(mark.start)) / float(mark.life), 0, 1)
		var fade := 1.0 - age
		var motion := 0.44 if reduced_motion else maxf(0.0, clock - float(mark.start) - float(mark.hold)) / maxf(.01, float(mark.life) - float(mark.hold))
		var brightness := .62 if reduced_flash else 1.0
		match mark.kind:
			"dash":
				if reduced_motion: continue
				var pose: Dictionary = mark.pose
				if not pose.is_empty():
					var texture: Texture2D = pose.texture
					var dimensions := texture.get_size()
					painter.draw_set_transform(origin + (point + Vector2(pose.offset)) * scale, 0, Vector2(pose.fit) * scale)
					painter.draw_texture_rect(texture, Rect2(Vector2(pose.sprite_offset) - dimensions * .5, dimensions), false,
						Color("a8d4ec", fade * .25 * brightness))
					painter.draw_set_transform(origin, 0, Vector2.ONE * scale)
			"death":
				var height := minf(235, mark.height)
				for i in (14 if mark.important else 8):
					var ray := Vector2.from_angle(i * 2.39996 + float(mark.seed))
					var offset := Vector2(ray.x * height * (.12 + motion * .22), -height * (.16 + .68 * float(i % 7) / 7 + motion * .24))
					painter.draw_circle(point + offset, 4 + float(i % 4) * 2 + motion * 5, Color("231a21", fade * .46))
					if i % 2 == 0:
						painter.draw_circle(point + offset - Vector2(0, 8), 2 if mark.important else 1.4, Color("fa8d53", fade * brightness))
			"ghost_lantern":
				if mark.mp_delta <= 0: continue
				var destination: Vector2 = mark.destination
				var wisp := point.lerp(destination, clampf(motion, 0, 1)) + Vector2(0, -14 - sin(motion * PI) * 22)
				painter.draw_arc(destination, 27 + 18 * motion, 0, TAU, 36, Color("9ff5d5", fade * brightness), 2.4, true)
				painter.draw_circle(wisp, 8.5, Color("55cdb3", fade * .32))
				painter.draw_circle(wisp, 3.6, Color("c0ffdf", fade * brightness))
			"pillar":
				for i in 15:
					var ray := Vector2.from_angle(i * 2.39996 + float(mark.seed))
					var start := point + ray * 80 * (.13 + motion * (.38 + .4 * float(i % 4) / 4))
					painter.draw_line(start, start + ray * (5 + i % 4 * 3), Color("ead0a9", fade * brightness), 2.5, true)
					painter.draw_circle(start + Vector2(0, -20), 5 + i % 6, Color("b1a291", fade * .18))

func clear() -> void:
	hits.clear()
	marks.clear()
	dash_stamp = -INF
