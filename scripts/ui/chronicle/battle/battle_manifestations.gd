extends RefCounted
## Friendly projections read deployment and contact facts. They sit beneath danger.
const VFX := preload("res://scripts/ui/chronicle/presentation/chronicle_vfx_library.gd")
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

func collect(vfx: RefCounted, states: Array, visible: Rect2) -> void:
	for state: Dictionary in states:
		if str(state.kind) not in ["barrier", "vortex_zone"]: continue
		var point: Vector2 = state.position
		var radius: float = state.radius
		if not visible.grow(radius + 80).has_point(point): continue
		var fade := minf(1.0, float(state.remaining) * 4.0)
		if state.kind == "barrier":
			var flank: Vector2 = Vector2(state.direction).orthogonal()
			for panel in 3:
				var anchor := point + flank * radius * (panel - 1) * .61 + Vector2(0, -25)
				vfx.sprite(VFX.BASTION, anchor, Vector2(radius * .67, 93), 0, 0, .66 * fade, true,
					Color.WHITE, VFX.Playback.HOLD)
		else:
			vfx.sprite(VFX.BAGUA, point, Vector2(radius * 2.32, radius * 1.87), 0, 0, .27 * fade, true,
				Color.WHITE, VFX.Playback.HOLD)
	for trace in traces:
		var age := _age(trace)
		var alpha := minf(1.0, (1.0 - age) * 2.0)
		var point: Vector2 = trace.position
		var direction: Vector2 = trace.get("direction", Vector2.RIGHT)
		match str(trace.variant):
			"parry":
				vfx.sprite(VFX.IAIJUTSU, point + Vector2(0, -10), Vector2(137, 91), (-direction).angle(), age, alpha)
			"parry_spark":
				vfx.sprite(VFX.IAIJUTSU, point, Vector2(52, 36), direction.angle(), age, alpha)
			"iron_spark":
				vfx.sprite(VFX.HIT, point, Vector2(61, 49), direction.angle(), age, alpha, false, Color("d9eabb"))
			"medicine":
				vfx.sprite(VFX.LOTUS, point, Vector2(170, 150), 0, age, alpha, true)
			"forge", "cleave":
				var extent := clampf(float(trace.get("radius", 80)), 60, 160)
				vfx.sprite(VFX.FORGE, point, Vector2(extent * 1.7, extent * 1.39), 0, age, alpha * .86, true)

func _age(trace: Dictionary) -> float:
	return clampf((clock - float(trace.at)) / float(trace.life), 0, 1)

func draw_traces(painter: CanvasItem, origin: Vector2, scale: float) -> void:
	var energy := .61 if low_flash else .95
	for trace in traces:
		var age := _age(trace)
		var fade := 1.0 - age
		var point: Vector2 = trace.position
		var direction: Vector2 = trace.get("direction", Vector2.RIGHT)
		match str(trace.variant):
			"switch":
				if not trace.has("texture"): continue
				var offset: Vector2 = trace.offset
				var fit: Vector2 = trace.fit
				var texture: Texture2D = trace.texture
				var extent := texture.get_size()
				for silhouette in (1 if low_motion else 2):
					var drift := Vector2.ZERO if low_motion else direction * (9 + silhouette * 17) * age
					painter.draw_set_transform(origin + (point + offset - drift) * scale, 0, fit * scale)
					painter.draw_texture_rect(texture, Rect2(-extent * .5 + Vector2(trace.sprite_offset), extent),
						false, Color("c7e8f4", fade * energy * (.45 - silhouette * .18)))
			"parry":
				var side := -direction if not direction.is_zero_approx() else Vector2.RIGHT
				_silhouette(painter, SWORD, point - side * 24 + Vector2(0, 20), side, Color("b5d2f6", fade * .59), origin, scale)
			"medicine":
				_silhouette(painter, HEALER, point + Vector2(-67, 13), Vector2.RIGHT, Color("99ebcf", fade * .63), origin, scale)
			"forge":
				var side := direction if not direction.is_zero_approx() else Vector2.RIGHT
				_silhouette(painter, FORGE, point - side * 31 + Vector2(0, 12), side, Color("ffc18c", fade * .52), origin, scale)

func _silhouette(painter: CanvasItem, sheet: Texture2D, point: Vector2, direction: Vector2, color: Color, origin: Vector2, scale: float) -> void:
	# Existing authored action contact frame, anchored as the live character is.
	var cell := Vector2(sheet.get_width() / 4.0, sheet.get_height())
	var source := Rect2(Vector2(cell.x * 2.0, 0), cell)
	var destination := Rect2(Vector2(-cell.x * .45, -cell.y * .82), cell * .9)
	painter.draw_set_transform(origin + point * scale, 0, Vector2(-1 if direction.x < 0 else 1, 1) * scale)
	painter.draw_texture_rect_region(sheet, destination, source, color)
	painter.draw_set_transform(origin, 0, Vector2.ONE * scale)

func clear() -> void:
	traces.clear()
	recent.clear()
