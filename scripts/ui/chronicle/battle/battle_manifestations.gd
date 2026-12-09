extends RefCounted
## Friendly projections read deployment and contact facts. They sit beneath danger.
const SWORD := preload("res://assets/players/baimen-women/F02/attack.png")
const HEALER := preload("res://assets/players/baimen-women/F03/cast.png")
const FORGE := preload("res://assets/players/baimen-women/F08/cast.png")
const MAX_TRACES := 24
var traces: Array[Dictionary] = []
var recent: Dictionary = {}
var clock := 0.0
var low_motion := false
var low_flash := false

func advance(delta: float, paused: bool, reduced_motion: bool, reduced_flash: bool) -> void:
	low_motion = reduced_motion
	low_flash = reduced_flash
	if paused: return
	clock += maxf(0, delta)
	for i in range(traces.size() - 1, -1, -1):
		if clock - float(traces[i].at) >= float(traces[i].life): traces.remove_at(i)
	for key in recent.keys():
		if clock > float(recent[key]): recent.erase(key)

func consume(events: Array, audio: Node, actor_pose: Dictionary, visible: Rect2) -> void:
	var metal_count := 0
	var has_intro := events.any(func(event): return event.get("kind", "") == "intro_strike")
	for event: Dictionary in events:
		var kind := str(event.get("kind", ""))
		var point: Vector2 = event.get("position", Vector2.ZERO)
		if kind != "active_switch" and visible.has_area() and not visible.grow(160).has_point(point): continue
		var source := str(event.get("source", ""))
		match kind:
			"active_switch":
				var data := event.duplicate()
				data.merge(actor_pose)
				_add("switch", data, .12)
				if not has_intro: _cue(audio, "weapon_entry", point, "player_skill", 3)
			"barrier_block", "projectile_cleared":
				if source == "M03" and (kind == "barrier_block" or not str(event.get("barrier_key", "")).is_empty()):
					if metal_count >= 5: continue
					metal_count += 1
					_add("iron_spark", event, .23)
				elif source == "F02" and event.get("off_field", false):
					if _once("parry", event):
						_add("parry", event, .40)
						_cue(audio, "parry", point, "player_skill", 4)
					elif metal_count < 5:
						metal_count += 1
						_add("parry_spark", event, .22)
			"ability_effect":
				if source != "F03" or event.get("direct", false): continue
				if (float(event.get("hp_delta", 0)) > 0 or float(event.get("shield_delta", 0)) > 0) and _once("medicine", event):
					_add("medicine", event, .45)
					_cue(audio, "medicine", point, "player_skill", 3)
			"companion_support":
				if source != "F08" or not event.get("support_kind", "") in ["temper", "temper_sparks"]: continue
				var cleave: bool = event.support_kind == "temper_sparks"
				if _once(str(event.support_kind), event):
					_add("cleave" if cleave else "forge", event, .37)
					_cue(audio, "forge", point, "player_skill", 3)

func _cue(audio: Node, cue: String, point: Vector2, category: String, priority: int) -> void:
	audio.play_cue(cue, point, {"category":category, "priority":priority, "stage":"manifestation"})

func _once(kind: String, event: Dictionary) -> bool:
	var key := kind + ":" + str(event.get("cast", 0))
	if recent.has(key): return false
	recent[key] = clock + .7
	return true

func _add(kind: String, event: Dictionary, life: float) -> void:
	var trace := event.duplicate()
	trace.merge({"variant":kind, "at":clock, "life":life}, true)
	if traces.size() >= MAX_TRACES: traces.pop_front()
	traces.append(trace)

func draw_deployments(painter: CanvasItem, states: Array[Dictionary], visible: Rect2) -> void:
	for state in states:
		if state.kind not in ["barrier", "vortex_zone"]: continue
		var point: Vector2 = state.position
		var radius: float = state.radius
		if not visible.grow(radius + 80).has_point(point): continue
		match str(state.kind):
			"barrier":
				if state.source == "M03": _wall(painter, state)
			"vortex_zone":
				if state.source == "M04": _bagua(painter, point, radius, minf(1, float(state.remaining) * 4))

func _wall(painter: CanvasItem, state: Dictionary) -> void:
	var point: Vector2 = state.position
	var forward: Vector2 = state.direction
	var flank := forward.orthogonal()
	var fade := minf(1, float(state.remaining) * 4)
	var width: float = state.half_extents.y
	var depth: float = state.half_extents.x
	var floor := PackedVector2Array([point - flank * width - forward * depth, point + flank * width - forward * depth,
		point + flank * width + forward * depth, point - flank * width + forward * depth])
	painter.draw_colored_polygon(floor, Color("4fc5b8", .22 * fade))
	floor.append(floor[0])
	painter.draw_polyline(floor, Color("9be5d2", .65 * fade), 2.2, true)
	for panel in 5:
		var half := width / 5.0
		var base := point + flank * (panel - 2) * half * 2
		# Keep panels legible edge-on while the outlined footprint stays exact.
		var face := Vector2(flank.x, flank.y * .5)
		if absf(face.x) < .28: face.x = .28
		var left := base - face * (half - 2)
		var right := base + face * (half - 2)
		var top := Vector2(0, -49 - (2 - absi(panel - 2)) * 7)
		var plate := PackedVector2Array([left + top, right + top, right - Vector2(0, 12),
			base + Vector2(0, 3), left - Vector2(0, 12)])
		painter.draw_colored_polygon(plate, Color("25393c", fade * .92))
		plate.append(plate[0])
		painter.draw_polyline(plate, Color("8db5ab", fade * .93), 3.0, true)
		painter.draw_line(left + top + Vector2(0, 6), right + top + Vector2(0, 6), Color("dcf3c1", fade * .9), 1.8, true)
		var sigil := base + top * .54
		painter.draw_circle(sigil, 8.0, Color("121f22", fade))
		painter.draw_arc(sigil, 6.5, 0, TAU, 8, Color("c5deb0", fade), 1.4, true)
		painter.draw_line(sigil + Vector2(0, -3), sigil + Vector2(0, 3), Color("e5efbe", fade), 1.5, true)

func _bagua(painter: CanvasItem, point: Vector2, radius: float, fade: float) -> void:
	var rotation := PI / 8.0 if low_motion else PI / 8.0 + clock * .28
	var octagon := PackedVector2Array()
	var inner := PackedVector2Array()
	painter.draw_circle(point, radius, Color("366aa7", fade * .09))
	for corner in 8:
		var angle := rotation + corner * TAU / 8
		var ray := Vector2.from_angle(angle)
		var across := ray.orthogonal()
		octagon.append(point + ray * radius)
		inner.append(point + ray * radius * .70)
		# Three broken or solid bars are the eight trigrams.
		for line in 3:
			var glyph := point + ray * radius * (.76 + line * .043)
			var span := radius * .067
			var color := Color("c5ccf4", fade * .72)
			if corner & (1 << line):
				painter.draw_line(glyph - across * span, glyph + across * span, color, 2.2, true)
			else:
				painter.draw_line(glyph - across * span, glyph - across * span * .24, color, 2.2, true)
				painter.draw_line(glyph + across * span * .24, glyph + across * span, color, 2.2, true)
	octagon.append(octagon[0])
	inner.append(inner[0])
	painter.draw_polyline(octagon, Color("7e9acb", fade * .62), 3, true)
	painter.draw_polyline(inner, Color("a6bde7", fade * .44), 1.6, true)
	painter.draw_arc(point, radius * .21, rotation, rotation + TAU, 30, Color("b8aafa", fade * .68), 2, true)
	for i in 14:
		var fraction := float(i) * .071 if low_motion else fposmod(float(i) * .137 - clock * .83, 1)
		var ray := Vector2.from_angle(float(i) * 2.4 + rotation)
		var outer := point + ray * radius * (.19 + .8 * fraction)
		var inner_point := outer.lerp(point, .27).lerp(outer + ray.orthogonal() * 20, .24)
		painter.draw_line(outer, inner_point, Color("a8cbff", sin(PI * fraction) * fade * .42), 2, true)

func draw_traces(painter: CanvasItem, origin: Vector2, scale: float) -> void:
	var energy := .61 if low_flash else .95
	for trace in traces:
		var t := clampf((clock - float(trace.at)) / float(trace.life), 0, 1)
		var fade := 1.0 - t
		var motion := .34 if low_motion else t
		var point: Vector2 = trace.position
		var direction: Vector2 = trace.get("direction", Vector2.RIGHT)
		painter.draw_set_transform(origin, 0, Vector2.ONE * scale)
		match trace.variant:
			"switch":
				if not trace.has("texture"): continue
				var offset: Vector2 = trace.offset
				var fit: Vector2 = trace.fit
				var texture: Texture2D = trace.texture
				var extent := texture.get_size()
				for silhouette in (1 if low_motion else 2):
					var drift := Vector2.ZERO if low_motion else direction * (9 + silhouette * 17) * motion
					painter.draw_set_transform(origin + (point + offset - drift) * scale, 0, fit * scale)
					painter.draw_texture_rect(texture, Rect2(-extent * .5 + Vector2(trace.sprite_offset), extent),
						false, Color("c7e8f4", fade * energy * (.45 - silhouette * .18)))
			"parry":
				var side := -direction if direction != Vector2.ZERO else Vector2.RIGHT
				_silhouette(painter, SWORD, point - side * 24 + Vector2(0, 20), side, Color("b5d2f6", fade * .59), origin, scale)
				var angle := side.angle() + PI * .5
				painter.draw_arc(point, 31 + 26 * motion, angle - 1.14, angle + 1.28, 22, Color("e7edfb", fade * energy), 3.7, true)
				_sparks(painter, point, side, fade * energy, motion, Color("c8f2fc"), 8)
			"parry_spark", "iron_spark":
				_sparks(painter, point, direction, fade * energy, motion, Color("fae1ad" if trace.variant == "iron_spark" else "c8f2fc"), 6)
			"medicine":
				_silhouette(painter, HEALER, point + Vector2(-67, 13), Vector2.RIGHT, Color("99ebcf", fade * .63), origin, scale)
				var radius := 30 + 82 * motion
				painter.draw_circle(point, radius, Color("66d4b1", fade * .093))
				painter.draw_arc(point, radius, 0, TAU, 48, Color("9fe9cf", fade * energy), 2.7, true)
				painter.draw_arc(point, 34, .12, TAU - .12, 48, Color("cbf9ec", fade * .82), 3.3, true)
				for i in 4:
					var tip := point + Vector2.from_angle(.25 + i * TAU / 4) * radius
					painter.draw_circle(tip, 3, Color("c1f1da", fade * energy))
			"forge", "cleave":
				var pivot: Vector2 = trace.get("origin", point)
				var side := direction if direction != Vector2.ZERO else Vector2.RIGHT
				if trace.variant == "forge":
					_silhouette(painter, FORGE, point - side * 31 + Vector2(0, 12), side, Color("ffc18c", fade * .52), origin, scale)
					pivot = point
				var radius := clampf(pivot.distance_to(point), 42, 145)
				if trace.variant == "cleave":
					painter.draw_arc(pivot, radius, side.angle() - .88, side.angle() + .88, 28, Color("db551f", fade * energy), 6, true)
					painter.draw_arc(pivot, radius - 2.2, side.angle() - .56, side.angle() + .71, 24, Color("ffd299", fade * energy), 2.2, true)
				for i in (7 if trace.variant == "cleave" else 2):
					var ray := side.rotated((i - 3) * .23)
					var contact := pivot + ray * radius if trace.variant == "cleave" else point
					_sparks(painter, contact + Vector2(0, -10), ray, fade * energy, motion, Color("ffb05e"), 4)

func _silhouette(painter: CanvasItem, sheet: Texture2D, point: Vector2, direction: Vector2, color: Color, origin: Vector2, scale: float) -> void:
	# Existing authored action contact frame, anchored as the live character is.
	var cell := Vector2(sheet.get_width() / 4.0, sheet.get_height())
	var source := Rect2(Vector2(cell.x * 2.0, 0), cell)
	var destination := Rect2(Vector2(-cell.x * .45, -cell.y * .82), cell * .9)
	painter.draw_set_transform(origin + point * scale, 0, Vector2(-1 if direction.x < 0 else 1, 1) * scale)
	painter.draw_texture_rect_region(sheet, destination, source, color)
	painter.draw_set_transform(origin, 0, Vector2.ONE * scale)

func _sparks(painter: CanvasItem, point: Vector2, direction: Vector2, fade: float, motion: float, color: Color, count: int) -> void:
	for i in count:
		var ray := Vector2.from_angle(i * 2.39996 + direction.angle())
		var front := point + ray * (8 + 32 * motion * float(2 + i % 4) / 5)
		painter.draw_line(front, front + ray * (3 + i % 4 * 2), Color(color, fade), 1.6, true)

func clear() -> void:
	traces.clear()
	recent.clear()
