extends RefCounted
## Fractional seconds at the 60 Hz reference cadence, independent of sim time.
const FRAME := 1.0 / 60.0
const RECOIL_SECONDS := .14
const IMPORTANT := ["heavy", "field_elite", "boss"]
const MAX_MARKS := 32
const POISE_GOLD := Color("f0ca80")
const POISE_BROKEN := Color("efbbff")
const ACTION_EFFECTS := preload("res://scripts/ui/chronicle/presentation/player_action_effects.gd")
const FLASH := """
shader_type canvas_item;
render_mode unshaded;
void fragment() {
	COLOR = vec4(mix(COLOR.rgb, vec3(1.0), 0.88), COLOR.a);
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
				if heavy: _mark("heavy", event, .19, frames)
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
			"prop_break":
				var kind := str(event.get("prop_kind", ""))
				_mark(kind, event, .53 if kind != "pillar" else .77, 0)
			"cover_block":
				if cover_count >= 6: continue
				cover_count += 1
				_mark("cover", event, .15, 0)

static func shake_strength(event: Dictionary) -> float:
	match str(event.get("kind", "")):
		"stagger_break": return 6.0
		"wall_slam": return 5.0
		"prop_break": return 5.0 if event.get("prop_kind", "") == "oil_jar" else 0.0
		"damage_dealt":
			if not event.get("direct", false) or event.get("secondary", false): return 0.0
			match int(event.get("manual_slot", -1)):
				1: return 5.0
				0: return 3.5
			if int(event.get("combo_step", 0)) == 3: return 2.0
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
		"pose":event.get("pose", {}),
		"important":kind in ["break", "pillar", "oil_jar", "ghost_lantern", "perfect_dodge", "intro_strike"] or event.get("rank", "") in IMPORTANT})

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

func draw(painter: CanvasItem, visible: Rect2, origin: Vector2, scale: float) -> void:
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
				var direction: Vector2 = mark.direction
				for i in 3:
					var tip := point + Vector2(0, -18 - i * 11)
					painter.draw_line(tip - direction * (32 + i * 7), tip, Color("bddeed", fade * .44 * brightness), 2, true)
			"perfect_dodge":
				ACTION_EFFECTS.dodge(painter, point, mark.direction, motion, fade * brightness)
			"intro_strike":
				ACTION_EFFECTS.intro(painter, point, mark.direction, mark.radius, mark.intro_kind, motion, fade * brightness)
			"break":
				var color := Color("ffdcb0" if reduced_flash else "eed2ff", fade * brightness)
				var radius := lerpf(44, 112, motion)
				for segment in 6:
					var angle := segment * TAU / 6
					painter.draw_arc(point, radius, angle + .08, angle + .86, 10, color, 3.2, true)
					var ray := Vector2.from_angle(angle + .42)
					painter.draw_polyline(PackedVector2Array([point + ray * (radius * .43), point + ray * radius,
						point + ray.rotated(.14) * (radius * 1.17)]), color, 2, true)
			"death":
				var height := minf(235, mark.height)
				for i in (14 if mark.important else 8):
					var ray := Vector2.from_angle(i * 2.39996 + float(mark.seed))
					var offset := Vector2(ray.x * height * (.12 + motion * .22), -height * (.16 + .68 * float(i % 7) / 7 + motion * .24))
					painter.draw_circle(point + offset, 4 + float(i % 4) * 2 + motion * 5, Color("231a21", fade * .46))
					if i % 2 == 0:
						painter.draw_circle(point + offset - Vector2(0, 8), 2 if mark.important else 1.4, Color("fa8d53", fade * brightness))
			"ghost_lantern":
				var destination: Vector2 = mark.destination
				var wisp := point.lerp(destination, clampf(motion, 0, 1)) + Vector2(0, -14 - sin(motion * PI) * 22)
				painter.draw_arc(destination, 27 + 18 * motion, 0, TAU, 36, Color("9ff5d5", fade * brightness), 2.4, true)
				painter.draw_circle(wisp, 8.5, Color("55cdb3", fade * .32))
				painter.draw_circle(wisp, 3.6, Color("c0ffdf", fade * brightness))
			"heavy":
				var center := point - Vector2(0, minf(64, mark.height * .32))
				var direction: Vector2 = mark.direction
				for i in 5:
					var ray := direction.rotated((i - 2) * .46)
					var tip := center + ray * (15 + 18 * motion)
					painter.draw_line(tip, tip + ray * (5 + i % 3 * 3), Color("ffd79c", fade * brightness), 2, true)
			"wall", "cover", "pillar", "oil_jar":
				var oil: bool = mark.kind == "oil_jar"
				var pillar: bool = mark.kind == "pillar"
				var extent := float(mark.radius) if oil else 80.0 if pillar else 43.0
				var color := Color("ffb168" if oil else "ead0a9")
				if oil:
					painter.draw_circle(point, extent * (.42 + .58 * motion), Color("dd541e", fade * .17))
					painter.draw_arc(point, extent * (.55 + .45 * motion), 0, TAU, 60, Color(color, fade * brightness), 3, true)
				for i in (15 if oil or pillar else 6):
					var ray := Vector2.from_angle(i * 2.39996 + float(mark.seed))
					var start := point + ray * extent * (.13 + motion * (.38 + .4 * float(i % 4) / 4))
					painter.draw_line(start, start + ray * (5 + i % 4 * 3), Color(color, fade * brightness), 2.5 if oil or pillar else 1.7, true)
					if pillar: painter.draw_circle(start + Vector2(0, -20), 5 + i % 6, Color("b1a291", fade * .18))

func clear() -> void:
	hits.clear()
	marks.clear()
	dash_stamp = -INF
