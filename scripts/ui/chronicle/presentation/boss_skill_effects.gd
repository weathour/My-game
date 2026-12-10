extends RefCounted
## Battle-clock effects. Footprints and collision are supplied by the simulation.
const THREATS := preload("res://scripts/ui/chronicle/presentation/enemy_threat_view.gd")
const VFX := preload("res://scripts/ui/chronicle/presentation/chronicle_vfx_library.gd")
const INK := Color("21151f")
const CRIMSON := Color("ff5d54")
const GOLD := Color("ffc382")
const JADE := Color("71e4af")
const MINT := Color("d5ffcf")
const TRAIL_SPACING := 33.0
const ART_MARGIN := 140.0

var marks: Array[Dictionary] = []
var traces: Array[Dictionary] = []
var trail_cursors: Dictionary = {}

func consume(event: Dictionary, clock: float, pose: Dictionary = {}) -> void:
	var kind := str(event.kind)
	var owner := int(event.get("enemy_id", -1))
	match kind:
		"boss_motion":
			var start: Vector2 = event.origin
			var finish: Vector2 = event.position
			var direction := start.direction_to(finish)
			var serial := int(event.action_serial)
			var cursor: Dictionary = trail_cursors.get(owner, {})
			var carry := float(cursor.carry) if int(cursor.get("serial", -1)) == serial else 0.0
			var distance := start.distance_to(finish)
			var along := TRAIL_SPACING - carry
			while along <= distance:
				traces.append({"point":start + direction * along, "direction":direction, "born":clock,
					"pose":pose, "owner":owner, "phantom":event.phantom})
				along += TRAIL_SPACING
			trail_cursors[owner] = {"serial":serial, "carry":fposmod(carry + distance, TRAIL_SPACING)}
			while traces.size() > 32: traces.pop_front()
		"boss_impact", "lantern_backlash":
			var g: Dictionary = event.get("geometry", {})
			var style := style_for(g) if kind == "boss_impact" else "backlash"
			# Moving walls and fissures carry their release on the live footprint.
			if style.is_empty() or style in ["lantern_wall", "cross_fissure"]: return
			var duration := float({"cleave":.52, "overhead":.70, "halberd_anchor":.52, "sky_halberd":.48,
				"ground_slam":.63, "sky_detonation":.88, "halberd_recall":.62, "charge_end":.52,
				"backlash":.84}.get(style, .46))
			marks.append({"style":style, "geometry":g, "point":event.position, "origin":event.get("origin", event.position),
				"owner":owner, "born":clock, "duration":duration, "seed":int(event.get("action_serial", 0))})
			while marks.size() > 24: marks.pop_front()
		"stagger_break":
			for index in range(traces.size() - 1, -1, -1):
				if traces[index].owner == owner: traces.remove_at(index)
		"boss_phase", "boss_defeated":
			for index in range(marks.size() - 1, -1, -1):
				if marks[index].owner == owner: marks.remove_at(index)
			for index in range(traces.size() - 1, -1, -1):
				if traces[index].owner == owner: traces.remove_at(index)
			trail_cursors.erase(owner)

static func style_for(g: Dictionary) -> String:
	if g.is_empty(): return ""
	if not str(g.get("vfx", "")).is_empty(): return str(g.vfx)
	if g.get("action_id", "") == "collaboration": return ""
	if g.get("projectile_only", false): return "salvo"
	match str(g.get("shape", "disc")):
		"sector", "fan": return "cleave"
		"line": return "overhead"
		"marker": return "ground_slam"
		_: return "shock"

func advance(clock: float) -> void:
	for index in range(marks.size() - 1, -1, -1):
		if clock - marks[index].born >= marks[index].duration: marks.remove_at(index)
	for index in range(traces.size() - 1, -1, -1):
		if clock - traces[index].born >= .29: traces.remove_at(index)

func clear() -> void:
	marks.clear()
	traces.clear()
	trail_cursors.clear()

func collect(vfx: VFX, battle: RefCounted, view: Rect2, props: Array[Dictionary]) -> void:
	_collect_releases(vfx, view)
	for trace in traces:
		if not view.grow(130).has_point(trace.point): continue
		var age := clampf((vfx.vfx_time - float(trace.born)) / .29, 0, 1)
		vfx.sprite(VFX.WARLORD_CHARGE, trace.point, Vector2(149, 75), Vector2(trace.direction).angle(), age,
			(1.0 - age) * (.40 if trace.phantom else .31), true, Color.WHITE, VFX.Playback.START)
	if not battle.outcome.is_empty(): return
	for g: Dictionary in battle.hazards:
		if g.get("phase", "") != "active": continue
		match str(g.get("kind", "")):
			"plague_tether":
				if view.intersects(THREATS.outline_bounds(g)):
					_lightning(vfx, g.origin, g.anchor, 14.0, int(g.owner_id), MINT,
						.49 if float(g.arming) > 0.0 else .93, true)
			"lantern_wall":
				for part: Dictionary in g.parts:
					_lane(vfx, part, view, true, int(g.row) * .34, .96)
			"ground_fissure":
				var court: Rect2 = g.court_floor
				var clip := court.intersection(view)
				if clip.has_area():
					var fade := clampf(float(g.remaining) / .48, .22, 1)
					_lane(vfx, g, clip, false, int(g.action_serial) * .19, fade, clip)
			"planted_halberd", "sky_halberd":
				_collect_planted(vfx, g, view)
	for prop in props:
		if prop.kind == "plague_lantern" and view.grow(115.0).has_point(prop.a):
			vfx.sprite(VFX.PLAGUE_LANTERN, prop.a, Vector2(63, 108), 0.0,
				vfx.vfx_time * .82 + float(prop.a.x) * .01, 1.0, false, Color.WHITE, VFX.Playback.LOOP)
	for g: Dictionary in battle.telegraphs:
		_collect_tell(vfx, g, view)

func _lane(vfx: VFX, g: Dictionary, view: Rect2, wall: bool, phase: float, opacity: float, clip := Rect2()) -> void:
	if not view.intersects(THREATS.outline_bounds(g)): return
	var start: Vector2 = g.origin
	var direction: Vector2 = g.direction
	var length := float(g.length) - 4.0
	var width := 2.0 * (float(g.half_width) - 2.0)
	if length <= 0.0 or width <= 0.0: return
	var tiles := ceili(length / (90.0 if wall else 158.0))
	var step_length := length / tiles
	var heading := direction.angle() - (PI * .5 if wall else 0.0)
	var sheet := VFX.GHOST_FLAME if wall else VFX.LAVA_FISSURE
	var overlap := 6.0 if wall else 19.0
	# Even the quad and its shader stay inside the straight section of the
	# capsule. The rounded caps facing each safe gap are left to the warning.
	for index in tiles:
		var left := maxf(0.0, index * step_length - overlap)
		var right := minf(length, (index + 1) * step_length + overlap)
		var point := start + direction * (2.0 + (left + right) * .5)
		var span := right - left
		if not view.grow(span * .5 + width).has_point(point): continue
		var extent := Vector2(width, span) if wall else Vector2(span, width)
		vfx.sprite(sheet, point, extent, heading, vfx.vfx_time * (1.15 if wall else .94) + phase + index * .38,
			opacity, true, Color.WHITE, VFX.Playback.LOOP, clip)

func _collect_planted(vfx: VFX, g: Dictionary, view: Rect2) -> void:
	var at: Vector2 = g.origin
	if not view.grow(310.0).has_point(at): return
	var sky: bool = g.kind == "sky_halberd"
	var size := 1.08 if sky else .89
	var site := int(g.get("marker_index", 0))
	var power := 1.0 - clampf(float(g.remaining) / float(g.total), 0, 1)
	vfx.sprite(VFX.SKY_HALBERD, at, Vector2(153, 326) * size, 0.0, vfx.vfx_time * .79 + site * .28,
		1.0, false, Color.WHITE, VFX.Playback.LOOP)
	for ray in (2 if vfx.reduced_motion else 4):
		var heading := Vector2.from_angle(ray * TAU / 4.0 + site * .43 + .33)
		var foot := at + heading * ((46.0 + 66.0 * power) * size)
		var root := at - Vector2(13, 76 + 12 * ray) * size
		_lightning(vfx, root, foot, 10.0, ray + site * 11, GOLD.lerp(CRIMSON, .56), .35 + power * .53, true)

func _collect_tell(vfx: VFX, g: Dictionary, view: Rect2) -> void:
	var phantom := _phantom_point(g)
	if view.grow(185).has_point(phantom):
		_lightning(vfx, phantom - Vector2(0, 14), phantom - Vector2(16, 177), 15.0, 17, CRIMSON, .53, false)
	if g.get("phase", "") != "tell": return
	var style := str(g.get("vfx", ""))
	if style in ["sky_halberd", "halberd_anchor"] and float(g.remaining) <= .32 and view.grow(400).has_point(g.origin):
		var descent := clampf(float(g.remaining) / .32, 0, 1)
		var at: Vector2 = g.origin - Vector2(0, 118.0 if vfx.reduced_motion else 435.0 * pow(descent, 1.59))
		if g.has("throw_from") and not vfx.reduced_motion:
			var flight := 1.0 - descent
			var start: Vector2 = g.throw_from
			at = start.lerp(g.origin, flight) - Vector2(0, sin(PI * flight) * 137.0)
			var tail := start.lerp(g.origin, maxf(0, flight - .21))
			_lightning(vfx, tail, at - Vector2(0, 26), 12.0, 11, CRIMSON, .58, false)
		vfx.sprite(VFX.SKY_HALBERD, at, Vector2(153, 326) * (1.08 if style == "sky_halberd" else .89),
			0.0, 0.0, .91, false, Color.WHITE, VFX.Playback.HOLD)
	elif style == "soul_wisp" and view.grow(115).has_point(g.origin):
		for index in 3:
			var at: Vector2 = g.origin + Vector2((index - 1) * 39, -22 - 8 * (index % 2))
			vfx.sprite(VFX.SOUL_WISP, at, Vector2(58, 31), Vector2(g.direction).angle(),
				vfx.vfx_time + index * .33, .68, false, Color.WHITE, VFX.Playback.LOOP)

func _collect_releases(vfx: VFX, view: Rect2) -> void:
	for mark in marks:
		var g: Dictionary = mark.geometry
		var age := clampf((vfx.vfx_time - float(mark.born)) / float(mark.duration), 0, 1)
		var fade := pow(1.0 - age, .77)
		var at: Vector2 = mark.point
		var direction: Vector2 = g.get("direction", Vector2.RIGHT)
		if mark.style == "backlash":
			_backlash(vfx, mark.origin, at, view, age, fade, mark.seed)
			continue
		if not view.grow(ART_MARGIN).has_point(at) and not view.intersects(THREATS.outline_bounds(g).grow(ART_MARGIN)):
			continue
		var radius := float(g.get("radius", 90))
		match str(mark.style):
			"cleave", "halberd_recall":
				var turn := -.10 if vfx.reduced_motion else lerpf(-.17, .10, age)
				var heading := direction.rotated(turn)
				var recall: bool = mark.style == "halberd_recall"
				_cleave(vfx, at, heading, radius, age, fade, recall)
				if recall: _cleave(vfx, at, -heading, radius, age, fade * .82, true)
			"overhead":
				var finish: Vector2 = g.origin + direction * float(g.length)
				_lightning(vfx, at, finish, minf(30.0, float(g.get("half_width", 20)) * 1.12), mark.seed,
					CRIMSON, fade * .72, true)
				_detonate(vfx, at.lerp(finish, .76), 108.0, age, fade)
			"halberd_anchor", "sky_halberd", "ground_slam":
				_detonate(vfx, at, minf(radius, 155.0), age, fade * (.72 if mark.style == "sky_halberd" else .91))
			"charge_end":
				vfx.sprite(VFX.WARLORD_CHARGE, at, Vector2(232, 114), direction.angle(), age, fade, true)
			"sky_detonation":
				for part: Dictionary in g.parts:
					if view.grow(317).has_point(part.origin):
						_detonate(vfx, part.origin, part.radius, age, fade)
			"plague_lantern":
				for site: Vector2 in g.sites:
					if view.grow(108).has_point(site):
						vfx.sprite(VFX.OCCULT_SHATTER, site - Vector2(0, 19), Vector2(126, 102), 0, age, fade * .64, true)
			"soul_wisp":
				vfx.sprite(VFX.SOUL_WISP, at, Vector2(94, 50), direction.angle(), age, fade * .84)
			_:
				var size := clampf(radius * 1.06, 48, 185) if mark.style != "salvo" else 56.0
				vfx.sprite(VFX.HOSTILE_ORB, at, Vector2(size, size * .85), direction.angle(), age, fade * .79, true)

func _cleave(vfx: VFX, at: Vector2, heading: Vector2, radius: float, age: float, fade: float, recall: bool) -> void:
	var extent := Vector2(radius * .89, radius * (1.48 if recall else 1.72))
	vfx.sprite(VFX.LUBU_ARC, at + heading * radius * .57, extent, heading.angle(), age, fade, true)

func _detonate(vfx: VFX, at: Vector2, radius: float, age: float, fade: float) -> void:
	vfx.sprite(VFX.SKY_DETONATION, at, Vector2(radius * 1.64, radius * 2.30), 0.0, age, fade)

func _backlash(vfx: VFX, start: Vector2, finish: Vector2, view: Rect2, age: float, fade: float, seed: int) -> void:
	if not view.intersects(Rect2(start, Vector2.ZERO).expand(finish).grow(140)): return
	var travel := 1.0 if vfx.reduced_motion else clampf(age * 3.6, .06, 1)
	var point := start.lerp(finish, travel)
	_lightning(vfx, start, point, 24.0, seed, MINT, fade, false)
	vfx.sprite(VFX.OCCULT_SHATTER, start - Vector2(0, 36), Vector2(186, 172), 0, age, fade)
	vfx.sprite(VFX.OCCULT_SHATTER, point - Vector2(0, 30), Vector2(132, 120), 0, age, fade * .68)

static func _lightning(vfx: VFX, from: Vector2, to: Vector2, span: float, seed: int, tint: Color,
		opacity: float, on_ground: bool) -> void:
	var distance := from.distance_to(to)
	if distance < 1.0: return
	var side := from.direction_to(to).orthogonal()
	var tick := 0.0 if vfx.reduced_motion else floorf(vfx.vfx_time * 14.0)
	var count := clampi(ceili(distance / 19.0), 3, 28)
	var points := PackedVector2Array([from])
	for index in range(1, count):
		var offset := sin(index * 2.31 + tick * 1.13 + seed) * span * .32
		points.append(from.lerp(to, float(index) / count) + side * offset)
	points.append(to)
	vfx.link(points, span, tint, opacity, on_ground)

func draw_echoes(painter: CanvasItem, view: Rect2, vfx: VFX) -> void:
	if vfx.reduced_motion: return
	for trace in traces:
		if not view.grow(190).has_point(trace.point): continue
		var alpha := clampf(1.0 - (vfx.vfx_time - float(trace.born)) / .29, 0, 1)
		_echo(painter, trace.point, trace.pose, alpha * (.56 if trace.phantom else .43) * (.68 if vfx.reduced_flash else 1.0))

func draw_guides(painter: CanvasItem, battle: RefCounted, view: Rect2, poses: Dictionary, props: Array[Dictionary]) -> void:
	for g: Dictionary in battle.hazards:
		if g.get("kind", "") == "lantern_wall" and g.get("phase", "") == "active":
			_wall_gap(painter, g, view)
	for g: Dictionary in battle.telegraphs:
		if g.get("vfx", "") == "lantern_wall" and g.get("phase", "") == "tell":
			for row: Dictionary in g.parts: _wall_gap(painter, row, view)
		var at := _phantom_point(g)
		if view.grow(190).has_point(at):
			_echo(painter, at, poses.get(g.owner_id, {}), .70)
	for prop in props:
		if prop.kind != "plague_lantern" or not view.grow(34).has_point(prop.a): continue
		var at: Vector2 = prop.a
		painter.draw_arc(at, float(prop.radius), 0, TAU, 32, Color(JADE, .82), 1.7, true)
		var health := Rect2(at + Vector2(-24, 12), Vector2(48, 5))
		painter.draw_rect(health.grow(1.5), INK)
		painter.draw_rect(health, Color("355143"))
		health.size.x *= float(prop.health_ratio)
		painter.draw_rect(health, JADE)

static func _phantom_point(g: Dictionary) -> Vector2:
	if g.has("phantom_origin"): return g.phantom_origin
	if not g.get("phantom", false): return Vector2.INF
	if g.phase == "active": return g.origin + g.direction * g.length * (1.0 - float(g.remaining) / float(g.total))
	return g.origin

static func _echo(painter: CanvasItem, at: Vector2, pose: Dictionary, alpha: float) -> void:
	if pose.is_empty(): return
	var shadow: Rect2 = pose.rect
	shadow.position += at
	painter.draw_texture_rect_region(pose.texture, shadow, pose.region, Color(.92, .20, .29, alpha))

static func _wall_gap(painter: CanvasItem, row: Dictionary, view: Rect2) -> void:
	var center: Vector2 = row.origin
	var sign_x := float(row.sweep)
	for edge in [float(row.gap_low) + 10.0, float(row.gap_high) - 10.0]:
		var at := Vector2(center.x, edge)
		if not view.grow(35).has_point(at): continue
		for step in 2:
			var point := at + Vector2(sign_x * (step * 20 - 7), 0)
			var arrow := PackedVector2Array([point + Vector2(-sign_x * 10, -9),
				point + Vector2(sign_x * 3, 0), point + Vector2(-sign_x * 10, 9)])
			painter.draw_polyline(arrow, Color(INK, .89), 4.6, true)
			painter.draw_polyline(arrow, Color(MINT, .86 - step * .23), 2.1, true)
