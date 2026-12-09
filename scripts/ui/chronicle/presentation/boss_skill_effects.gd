extends RefCounted
## Battle-clock effects. Footprints and collision are supplied by the simulation.
const THREATS := preload("res://scripts/ui/chronicle/presentation/enemy_threat_view.gd")
const INK := Color("290d19")
const BLOOD := Color("841633")
const CRIMSON := Color("ed404b")
const BRASS := Color("c98c55")
const GOLD := Color("ffe0a0")
const JADE := Color("71e4af")
const MINT := Color("d5ffcf")
const VIOLET := Color("9c63d2")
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
			if style.is_empty(): return
			var duration := float({"cleave":1.48, "overhead":2.5, "halberd_anchor":2.5, "sky_halberd":2.5,
				"ground_slam":2.1, "sky_detonation":1.12, "cross_fissure":.48, "halberd_recall":1.48,
				"charge_end":.78, "backlash":.84, "plague_lantern":.82, "lantern_wall":.57}.get(style, .55))
			marks.append({"style":style, "geometry":g, "point":event.position, "origin":event.get("origin", event.position),
				"owner":owner, "born":clock, "duration":duration, "seed":int(event.get("action_serial", 0)) + int(g.get("marker_index", 0))})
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

func draw_ground(p: CanvasItem, battle: RefCounted, view: Rect2, clock: float, low_motion: bool, low_flash: bool) -> void:
	var opacity := .62 if low_flash else 1.0
	var tick := 0.0 if low_motion else clock
	for mark in marks:
		var alpha := pow(_remaining(mark, clock), .72)
		var at: Vector2 = mark.point
		var g: Dictionary = mark.geometry
		match str(mark.style):
			"cleave", "halberd_recall":
				if view.intersects(THREATS.outline_bounds(g).grow(24)):
					_crescent(p, g, 0.0, alpha * .84, true, low_motion)
			"overhead":
				if view.intersects(THREATS.outline_bounds(g).grow(24)):
					_vein(p, g.origin, g.origin + g.direction * g.length, 24.0, mark.seed, tick, alpha * opacity)
			"halberd_anchor", "sky_halberd", "ground_slam":
				if view.grow(220.0).has_point(at): _broken_stone(p, at, minf(165, float(g.get("radius", 92)) * 1.24), mark.seed, tick, alpha * opacity)
	for hazard: Dictionary in battle.hazards:
		if hazard.get("phase", "") != "active": continue
		var g := hazard
		if g.get("kind", "") == "ground_fissure" and view.intersects(THREATS.outline_bounds(g).grow(20)):
			var alpha := clampf(float(g.remaining) / .56, .22, 1.0) * opacity
			var court: Rect2 = g.court_floor
			_vein(p, g.origin, g.origin + g.direction * g.length, 33.0, int(g.action_serial), tick, alpha, court.grow(-6.0))
			var length: float = g.length
			for index in int(length / 68.0):
				var at: Vector2 = g.origin + g.direction * ((index + .5) * 68.0)
				if view.grow(80.0).has_point(at):
					_flame(p, at, .46 + .22 * _seed(index), tick, index, CRIMSON, GOLD, alpha * .67, at.y - court.position.y)
	for trace in traces:
		if not view.grow(70).has_point(trace.point): continue
		var alpha := clampf(1.0 - (clock - trace.born) / .29, 0, 1) * opacity
		var at: Vector2 = trace.point
		_dust(p, at, trace.direction, .45 if low_motion else (clock - trace.born) / .29, alpha * .65)
		if not low_motion:
			_echo(p, at, trace.pose, alpha * (.56 if trace.phantom else .43))

func draw_live(p: CanvasItem, battle: RefCounted, view: Rect2, clock: float, low_motion: bool, low_flash: bool,
		poses: Dictionary, solids: Array) -> void:
	if not battle.outcome.is_empty(): return
	var tick := 0.0 if low_motion else clock
	var opacity := .58 if low_flash else 1.0
	for g: Dictionary in battle.hazards:
		if g.get("phase", "") != "active": continue
		match str(g.get("kind", "")):
			"plague_tether":
				if view.intersects(THREATS.outline_bounds(g).grow(35)):
					var arming := float(g.get("arming", 0.0))
					_lightning(p, g.origin, g.anchor, tick, int(g.owner_id), JADE, MINT, (.43 if arming > 0 else .93) * opacity, 12.0)
			"lantern_wall":
				for part: Dictionary in g.parts:
					if view.grow(135.0).intersects(THREATS.outline_bounds(part)):
						for index in ceili(float(part.length) / 84.0) + 1:
							var at: Vector2 = part.origin + Vector2.DOWN * minf(index * 84.0, float(part.length))
							if view.grow(112.0).has_point(at):
								var rise := at.y - float(g.gap_high) if at.y > float(g.gap_high) else INF
								_flame(p, at, 1.08, tick, index + int(g.row) * 13, JADE, VIOLET, opacity, rise)
				_wall_gap(p, g, opacity)
			"planted_halberd", "sky_halberd":
				if not view.grow(334).has_point(g.origin): continue
				var sky: bool = g.kind == "sky_halberd"
				var at: Vector2 = g.origin
				_halberd(p, at, 1.16 if sky else .89, 1.0)
				var power := 1.0 - clampf(float(g.remaining) / float(g.total), 0.0, 1.0)
				for ray in (4 if low_motion else 6):
					var direction := Vector2.from_angle(ray * TAU / 6 + .38)
					var foot := at + direction * (46.0 + 75.0 * power)
					_lightning(p, at - Vector2(46, 151), foot, tick, ray + int(g.action_serial),
						CRIMSON, GOLD, (.28 + .54 * power) * opacity, 11.0)
	for prop: Dictionary in solids:
		if prop.kind == "plague_lantern" and view.grow(116).has_point(prop.a):
			_lantern(p, prop, tick, opacity)
	for g: Dictionary in battle.telegraphs:
		if g.has("phantom_origin") and view.grow(190).has_point(g.phantom_origin):
			_phantom_tell(p, g.phantom_origin, poses.get(g.owner_id, {}), tick, opacity)
		elif g.get("phantom", false):
			var at: Vector2 = g.origin
			if g.phase == "active": at += g.direction * g.length * (1.0 - float(g.remaining) / float(g.total))
			if view.grow(190).has_point(at): _phantom_tell(p, at, poses.get(g.owner_id, {}), tick, opacity)
		if g.get("phase", "") != "tell": continue
		var style := str(g.get("vfx", ""))
		if style in ["sky_halberd", "halberd_anchor"] and float(g.remaining) <= .32 and view.grow(400).has_point(g.origin):
			var descent := clampf(float(g.remaining) / .32, 0, 1)
			var height := 132.0 if low_motion else 470.0 * pow(descent, 1.59)
			var at: Vector2 = g.origin - Vector2(0, height)
			if g.has("throw_from") and not low_motion:
				var flight := 1.0 - descent
				var start: Vector2 = g.throw_from
				at = start.lerp(g.origin, flight) - Vector2(0, sin(PI * flight) * 137.0)
				var behind := maxf(0.0, flight - .22)
				var tail := start.lerp(g.origin, behind) - Vector2(0, sin(PI * behind) * 137.0)
				_streak(p, tail - Vector2(0, 42), at - Vector2(0, 42), 28.0, opacity * .61)
			else:
				_column(p, g.origin, height + 180.0, 47.0, CRIMSON, opacity * .54)
			_halberd(p, at, 1.16 if style == "sky_halberd" else .89, opacity * .89)
		elif style == "lantern_wall":
			for row: Dictionary in g.parts: _wall_gap(p, row, opacity * .82)
		elif style == "soul_wisp":
			for index in 3:
				var at: Vector2 = g.origin + Vector2((index - 1) * 39, -22 - 8 * (index % 2))
				_flame(p, at, .42, tick, index, JADE, VIOLET, opacity * .82)

func draw_releases(p: CanvasItem, view: Rect2, clock: float, low_motion: bool, low_flash: bool) -> void:
	var opacity := .59 if low_flash else 1.0
	for mark in marks:
		var g: Dictionary = mark.geometry
		var age := maxf(0.0, clock - float(mark.born))
		var at: Vector2 = mark.point
		var fade := pow(clampf(1.0 - age / .44, 0, 1), .66) * opacity
		var direction: Vector2 = g.get("direction", Vector2.RIGHT)
		if mark.style == "backlash":
			if age < .84 and view.intersects(Rect2(at, Vector2.ZERO).expand(mark.origin).grow(150)):
				_backlash(p, mark.origin, at, age, clock, int(mark.seed), opacity, low_motion)
			continue
		if fade <= 0.0: continue
		if not view.grow(ART_MARGIN).has_point(at) and (g.is_empty() or not view.intersects(THREATS.outline_bounds(g).grow(ART_MARGIN))):
			continue
		match str(mark.style):
			"cleave", "halberd_recall":
				if mark.style == "halberd_recall": _shock(p, at, float(g.radius) * .73, age, fade * .83, low_motion)
				_crescent(p, g, age, fade, false, low_motion)
				var rim: float = g.get("radius", 90)
				_sparks(p, at + direction * rim * .77, direction, age, fade, mark.seed, 18, GOLD, low_motion)
			"overhead":
				var finish: Vector2 = at + direction * float(g.length)
				_streak(p, at, finish, 66.0, fade)
				_column(p, at.lerp(finish, .73), 173, 63, CRIMSON, fade)
				_sparks(p, at.lerp(finish, .56), direction, age, fade, mark.seed, 19, BRASS, low_motion)
			"halberd_anchor", "sky_halberd", "ground_slam":
				var radius := minf(162.0, float(g.radius))
				_shock(p, at, radius, age, fade, low_motion)
				var height := 320.0 if mark.style == "sky_halberd" else 240.0
				_column(p, at, height * _rise(age, low_motion), radius * .68, CRIMSON, fade)
				_sparks(p, at, Vector2.UP, age, fade, mark.seed, 24, GOLD, low_motion, true)
			"charge_end":
				_shock(p, at, 133.0, age, fade, low_motion)
				_dust(p, at, direction, .38 if low_motion else age / .44, fade)
				_sparks(p, at, direction, age, fade, mark.seed, 21, BRASS, low_motion, true)
			"cross_fissure":
				var court: Rect2 = g.court_floor
				var spark_bounds := court.grow(-6.0)
				for part: Dictionary in g.parts:
					_streak(p, part.origin, part.origin + part.direction * part.length, float(part.half_width) * 1.45,
						fade * maxf(0.0, 1.0 - age / .30))
					_sparks(p, at, part.direction, age, fade, mark.seed, 17, GOLD, low_motion, false, spark_bounds)
				var column_width := minf(116.0, minf(at.x - court.position.x, court.end.x - at.x))
				_column(p, at, minf(250 * _rise(age, low_motion), at.y - court.position.y), column_width, CRIMSON, fade)
			"sky_detonation":
				for part: Dictionary in g.parts:
					if not view.grow(310).has_point(part.origin): continue
					_shock(p, part.origin, float(part.radius), age, fade, low_motion)
					_column(p, part.origin, 332.0 * _rise(age, low_motion), 88.0, CRIMSON, fade)
					_sparks(p, part.origin, Vector2.UP, age, fade, mark.seed, 14, GOLD, low_motion, true)
			"plague_lantern":
				for site: Vector2 in g.sites:
					_miasma(p, site, age, fade, mark.seed, low_motion)
			"lantern_wall":
				for row: Dictionary in g.parts:
					for part: Dictionary in row.parts:
						var band := Vector2(-INF, row.gap_low) if part.origin.y < row.gap_low else Vector2(row.gap_high, INF)
						_miasma(p, part.origin + Vector2.DOWN * float(part.length) * .5, age, fade, mark.seed, low_motion, band)
			"soul_wisp": _miasma(p, at, age, fade, mark.seed, low_motion)
			"salvo": _sparks(p, at, direction, age, fade, mark.seed, 10, GOLD, low_motion)
			_: _shock(p, at, minf(310.0, float(g.get("radius", 110))), age, fade, low_motion)

static func _remaining(mark: Dictionary, clock: float) -> float:
	return clampf(1.0 - (clock - float(mark.born)) / float(mark.duration), 0.0, 1.0)

static func _rise(age: float, low_motion: bool) -> float:
	return .78 if low_motion else lerpf(.21, 1.0, 1.0 - pow(clampf(1.0 - age / .30, 0, 1), 2))

static func _seed(value: int) -> float:
	return fposmod(sin(float(value + 71) * 12.9898) * 43758.5453, 1.0)

static func _crescent(p: CanvasItem, g: Dictionary, age: float, alpha: float, scorch: bool, low_motion: bool) -> void:
	var at: Vector2 = g.origin
	var radius: float = g.get("radius", 95)
	var sweep := float(g.get("spread", 2.1)) if g.shape in ["sector", "fan"] else TAU - .28
	var angle: float = Vector2(g.get("direction", Vector2.RIGHT)).angle()
	if g.shape == "disc": angle -= .8
	var swing := 0.0 if scorch or low_motion else (1.0 - minf(1.0, age * 8.0)) * .17 * (-1 if int(g.get("beat", 0)) == 1 else 1)
	var heading := angle - sweep * .5 + swing
	if scorch:
		_blade_band(p, at, radius * .88, heading, sweep, 19.0, Color(INK, .85 * alpha), .96)
		_blade_band(p, at, radius * .89, heading, sweep, 5.0, Color(BLOOD, .72 * alpha))
		return
	_blade_band(p, at, radius * .99, heading, sweep, radius * .26, Color(INK, .88 * alpha), .86)
	_blade_band(p, at + Vector2(0, -9), radius, heading, sweep, radius * .19, Color(BLOOD, alpha), .91)
	_blade_band(p, at + Vector2(0, -14), radius * .975, heading + .06, sweep - .12, radius * .105, Color(CRIMSON, .95 * alpha))
	_blade_band(p, at + Vector2(0, -16), radius * .984, heading + .14, sweep - .21, radius * .047, Color(BRASS, .91 * alpha))
	_blade_band(p, at + Vector2(0, -17), radius, heading + .22, sweep - .35, minf(8.5, radius * .032), Color(GOLD, alpha))
	_blade_band(p, at + Vector2(0, 12), radius * .76, heading + .17, sweep * .83, 10.0, Color(CRIMSON, .63 * alpha), .83)

static func _blade_band(p: CanvasItem, at: Vector2, radius: float, start: float, span: float, depth: float,
		color: Color, curvature: float = .97) -> void:
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for index in 37:
		var t := index / 36.0
		var taper := pow(sin(PI * t), .72)
		var direction := Vector2.from_angle(start + span * t)
		var arc := radius * lerpf(curvature, 1.0, taper)
		outer.append(at + direction * (arc + depth * taper * .09))
		inner.append(at + direction * maxf(.35, arc - depth * taper - .9))
	inner.reverse()
	outer.append_array(inner)
	p.draw_colored_polygon(outer, color)

static func _streak(p: CanvasItem, start: Vector2, finish: Vector2, width: float, alpha: float) -> void:
	var side := start.direction_to(finish).orthogonal() * width
	if side.is_zero_approx(): return
	var mid := start.lerp(finish, .48)
	p.draw_colored_polygon(PackedVector2Array([start, mid - side * .6, finish, mid + side * .43]), Color(INK, alpha))
	var lift := Vector2(0, -11)
	p.draw_colored_polygon(PackedVector2Array([start + lift, mid + lift - side * .43, finish + lift,
		mid + lift + side * .23]), Color(CRIMSON, alpha * .9))
	lift -= side * .2
	p.draw_colored_polygon(PackedVector2Array([start + lift, mid + lift - side * .065, finish + lift,
		mid + lift + side * .03]), Color(GOLD, alpha * .86))

static func _shock(p: CanvasItem, at: Vector2, size: float, age: float, alpha: float, low_motion: bool) -> void:
	var progress := .75 if low_motion else 1.0 - pow(maxf(0.0, 1.0 - age / .48), 2.7)
	var radius := lerpf(13, size, progress)
	for index in 6:
		var angle := index * TAU / 6.0 + .12
		_blade_band(p, at, radius, angle, .98, 25 * (1.0 - progress * .66), Color(BLOOD, alpha * .89))
		_blade_band(p, at, radius + 3.5, angle + .03, .9, 7.2, Color(GOLD, alpha * .84))
		_blade_band(p, at, radius * .72, angle - .19, .88, 13.0, Color(CRIMSON, alpha * .66))

static func _vein(p: CanvasItem, start: Vector2, finish: Vector2, width: float, seed: int, tick: float, alpha: float,
		clip: Rect2 = Rect2()) -> void:
	var length := start.distance_to(finish)
	if length < .5: return
	var direction := start.direction_to(finish)
	var side := direction.orthogonal()
	var count := clampi(ceili(length / 59.0), 3, 40)
	var last := start
	for index in range(1, count + 1):
		var noise := _seed(seed + index * 15) - .5
		var end := start.lerp(finish, float(index) / count)
		if index < count: end += side * noise * width * .66
		var bite := .60 + .58 * absf(noise * 2)
		p.draw_colored_polygon(PackedVector2Array([last - side * width * .34, end - side * width * .48 * bite,
			end + side * width * .41 * bite, last + side * width * .29]), Color(INK, alpha * .94))
		p.draw_line(last, end, Color(BLOOD, alpha), 8.0 * bite, true)
		var heat := .70 + .19 * sin(tick * 6.0 + index * 1.2)
		p.draw_line(last, end, Color(CRIMSON, alpha * heat), 3.1 * bite, true)
		if index % 3 == 1:
			var split := last + direction * 24.0 + side * signf(noise) * width * 1.33
			if clip.has_area(): split = split.clamp(clip.position, clip.end)
			p.draw_polyline(PackedVector2Array([last, last.lerp(split, .57) - direction * 11, split]), Color(INK, alpha * .84), 4.4, true)
			p.draw_line(last, last.lerp(end, .53), Color(GOLD, alpha * heat), 1.45, true)
		last = end

static func _broken_stone(p: CanvasItem, at: Vector2, radius: float, seed: int, clock: float, alpha: float) -> void:
	for index in 7:
		var direction := Vector2.from_angle(index * TAU / 7 + _seed(seed + index) * .31)
		_vein(p, at + direction * 4.0, at + direction * radius * (.58 + _seed(index * 19) * .42),
			17.0, seed + index * 33, clock, alpha)
	_diamond(p, at, Vector2(21, 8), Color(INK, alpha))

static func _column(p: CanvasItem, at: Vector2, height: float, width: float, color: Color, alpha: float) -> void:
	var body := PackedVector2Array([at + Vector2(-width, -2), at + Vector2(-width * .46, -height * .66),
		at + Vector2(width * .115, -height), at + Vector2(width * .71, -height * .54), at + Vector2(width, -3)])
	p.draw_polygon(body, PackedColorArray([Color(color, alpha * .42), Color(color, alpha * .24), Color(color, 0),
		Color(color, alpha * .18), Color(color, alpha * .48)]))
	p.draw_colored_polygon(PackedVector2Array([at + Vector2(-width * .26, 0), at + Vector2(3, -height * .79),
		at + Vector2(width * .31, -height * .16), at + Vector2(width * .45, 0)]), Color(color, alpha * .41))

static func _halberd(p: CanvasItem, at: Vector2, size: float, alpha: float) -> void:
	# The spear tip bites the stone. The broad lateral moon blade identifies
	# the weapon even at the compact battle zoom.
	var head := at + Vector2(-51, -183) * size
	var shaft_end := at + Vector2(-80, -293) * size
	p.draw_line(at, shaft_end, Color(INK, alpha), 21.0 * size, true)
	p.draw_line(at + Vector2(-1, -20) * size, shaft_end, Color(BRASS, alpha), 10.0 * size, true)
	p.draw_line(at + Vector2(-5, -22) * size, shaft_end - Vector2(3, 0) * size, Color(GOLD, alpha * .86), 3.0 * size, true)
	var blade := PackedVector2Array()
	for q in [Vector2(-11, -52), Vector2(-67, -47), Vector2(-110, -74), Vector2(-101, -37), Vector2(-72, -14),
			Vector2(-45, -6), Vector2(-72, 23), Vector2(-98, 23), Vector2(-69, 44), Vector2(-26, 30), Vector2(5, 11)]:
		blade.append(head + q * size)
	p.draw_colored_polygon(blade, Color(INK, alpha))
	var edge := PackedVector2Array()
	for index in range(1, 10): edge.append(blade[index])
	p.draw_polyline(edge, Color(BRASS, alpha), 6.5 * size, true)
	p.draw_colored_polygon(PackedVector2Array([blade[2], blade[4], blade[6], blade[8], head + Vector2(-38, 16) * size,
		head + Vector2(-52, -26) * size]), Color(CRIMSON, alpha * .92))
	p.draw_polyline(PackedVector2Array([blade[2], blade[4], blade[6], blade[8]]), Color(GOLD, alpha * .91), 2.0 * size, true)
	_diamond(p, head + Vector2(-6, -26) * size, Vector2(12, 18) * size, Color(GOLD, alpha))
	_diamond(p, shaft_end, Vector2(14, 24) * size, Color(BRASS, alpha))
	p.draw_colored_polygon(PackedVector2Array([head + Vector2(8, 10) * size, head + Vector2(71, 33) * size,
		head + Vector2(46, 38) * size, head + Vector2(56, 60) * size, head + Vector2(17, 36) * size]), Color(BLOOD, alpha * .83))

static func _sparks(p: CanvasItem, at: Vector2, direction: Vector2, age: float, alpha: float, seed: int, count: int,
		color: Color, low_motion: bool, rubble: bool = false, clip: Rect2 = Rect2()) -> void:
	for index in (mini(7, count) if low_motion else count):
		var spread := (_seed(seed * 13 + index) - .5) * (TAU if rubble else 2.9)
		var heading := direction.rotated(spread)
		var force := 45.0 + _seed(seed + index * 43) * 185.0
		var t := .14 if low_motion else age
		var point := at + heading * (14.0 + t * force) + Vector2(0, -t * 122.0 + t * t * 210.0)
		var length := 4.0 + _seed(87 + index * 14) * 17.0
		if rubble and index % 3 == 0:
			_diamond(p, point + Vector2(0, 22) * t, Vector2(length * .39, length * .26), Color(INK, alpha))
		else:
			var tail := point - heading * length
			if clip.has_area() and not (clip.has_point(point) and clip.has_point(tail)): continue
			p.draw_line(point, tail, Color(color if index % 4 < 2 else CRIMSON, alpha * .88), 1.4 + index % 3, true)

static func _dust(p: CanvasItem, at: Vector2, direction: Vector2, progress: float, alpha: float) -> void:
	var side := direction.orthogonal()
	for index in 5:
		var offset := side * ((index - 2) * (12.0 + progress * 5.0))
		var streak := direction * (34.0 + index * 15.0) * (1.0 + progress * .72)
		var point := at + offset - direction * (progress * 39)
		p.draw_colored_polygon(PackedVector2Array([point, point - streak + side * 8,
			point - streak * .66 - side * 5]), Color(BRASS if index % 2 == 0 else BLOOD, alpha * .74))
		_diamond(p, point - streak * .58, Vector2(7 + index, 4), Color(INK, alpha))

static func _echo(p: CanvasItem, at: Vector2, pose: Dictionary, alpha: float) -> void:
	if pose.is_empty(): return
	var shadow: Rect2 = pose.rect
	shadow.position += at
	p.draw_texture_rect_region(pose.texture, shadow, pose.region, Color(.85, .12, .23, alpha))

static func _phantom_tell(p: CanvasItem, at: Vector2, pose: Dictionary, tick: float, alpha: float) -> void:
	p.draw_circle(at, 48, Color(INK, alpha * .68))
	_echo(p, at + Vector2(3, -3), pose, alpha * .91)
	_column(p, at, 188, 65, BLOOD, alpha * .51)
	_lightning(p, at - Vector2(5, 30), at - Vector2(22, 200), tick, 17, CRIMSON, CRIMSON, alpha * .43, 15.0)

static func _lightning(p: CanvasItem, a: Vector2, b: Vector2, tick: float, seed: int,
		color: Color, core: Color, alpha: float, width: float) -> void:
	var span := a.distance_to(b)
	if span < 1.0: return
	var side := a.direction_to(b).orthogonal()
	var count := clampi(ceili(span / 24.0), 4, 27)
	var points := PackedVector2Array([a])
	for index in range(1, count):
		var offset := sin(float(index) * 2.18 + tick * 9 + seed) * width * .42
		points.append(a.lerp(b, float(index) / count) + side * offset)
	points.append(b)
	p.draw_polyline(points, Color(INK, alpha * .75), width * .82, true)
	p.draw_polyline(points, Color(color, alpha * .78), width * .47, true)
	p.draw_polyline(points, Color(core, alpha), maxf(1.5, width * .15), true)
	for index in range(2, points.size() - 2, 4):
		var split := points[index] + side * sin(index * 1.95 + tick * 7) * width * 1.55
		p.draw_polyline(PackedVector2Array([points[index - 1], points[index].lerp(split, .66), split]), Color(color, alpha * .45), 1.7, true)

static func _wall_gap(p: CanvasItem, row: Dictionary, alpha: float) -> void:
	var center: Vector2 = row.origin
	var sign_x := float(row.sweep)
	for edge in [float(row.gap_low) + 10.0, float(row.gap_high) - 10.0]:
		var at := Vector2(center.x, edge)
		for step in 2:
			var point := at + Vector2(sign_x * (step * 20 - 7), 0)
			p.draw_polyline(PackedVector2Array([point + Vector2(-sign_x * 10, -9), point + Vector2(sign_x * 3, 0),
				point + Vector2(-sign_x * 10, 9)]), Color(MINT, alpha * (.81 - step * .26)), 2.1, true)

static func _flame(p: CanvasItem, at: Vector2, size: float, clock: float, seed: int, color: Color, edge: Color, alpha: float,
		max_rise: float = INF) -> void:
	var spark_lift := 8.0
	var spark_radius := 6.0
	var height := 84.0 + 8.0 * sin(clock * 3 + seed)
	size = minf(size, (max_rise - spark_lift) / (height + spark_radius))
	if size <= 0.0: return
	height *= size
	var twist := sin(clock * 5.1 + seed * 1.7) * 12 * size
	var bend := sin(clock * 3.2 - seed * .7) * 16 * size
	_diamond(p, at, Vector2(37, 12) * size, Color(INK, alpha * .6))
	var waist := at + Vector2(twist, -height * .30)
	var curl := at + Vector2(bend, -height * .65)
	var tongue := PackedVector2Array([at - Vector2(19, 0) * size, waist - Vector2(25, 0) * size,
		curl - Vector2(9, 0) * size, at + Vector2(bend + twist * .58, -height),
		curl + Vector2(12, 0) * size, waist + Vector2(19, 0) * size, at + Vector2(17, 0) * size])
	p.draw_polygon(tongue, PackedColorArray([Color(color, alpha * .8), Color(edge, alpha * .55), Color(color, alpha * .54),
		Color(edge, alpha * .09), Color(edge, alpha * .78), Color(color, alpha * .69), Color(color, alpha * .85)]))
	p.draw_colored_polygon(PackedVector2Array([at - Vector2(9, 0) * size, waist - Vector2(9, 0) * size,
		curl, waist + Vector2(6, 0) * size, at + Vector2(8, 0) * size]), Color(color, alpha * .91))
	for i in 3:
		var phase := fposmod(_seed(seed + i * 16) + clock * (.54 + i * .06), 1.0)
		var spark := at + Vector2(sin(phase * 9 + i) * 24 * size, -phase * height - spark_lift)
		_diamond(p, spark, Vector2(3.4, spark_radius) * size, Color(edge if i == 0 else color, (1.0 - phase) * alpha))

static func _lantern(p: CanvasItem, prop: Dictionary, tick: float, alpha: float) -> void:
	var at: Vector2 = prop.a
	var center := at - Vector2(0, 48)
	_flame(p, center + Vector2(0, 7), .91, tick, int(at.x), JADE, VIOLET, alpha * .79)
	p.draw_circle(at, 29, Color(INK, .83))
	p.draw_arc(at, 27, -.1, TAU - .1, 32, Color(JADE, .78), 1.7, true)
	p.draw_line(at, center, Color("292024"), 10, true)
	p.draw_line(at - Vector2(0, 7), center, Color(BRASS), 3.3, true)
	var cage := PackedVector2Array([center + Vector2(-26, -19), center + Vector2(-20, -39), center + Vector2(20, -39),
		center + Vector2(26, -19), center + Vector2(20, 12), center + Vector2(-20, 12)])
	p.draw_colored_polygon(cage, Color("153827", .95))
	p.draw_colored_polygon(PackedVector2Array([center + Vector2(-18, -23), center + Vector2(-11, -31),
		center + Vector2(11, -31), center + Vector2(18, -23), center + Vector2(11, 6), center + Vector2(-11, 6)]), Color(JADE, .72))
	_diamond(p, center + Vector2(0, -15), Vector2(7, 16), Color(MINT, .94))
	cage.append(cage[0])
	p.draw_polyline(cage, Color("9d7552"), 3.7, true)
	for x in [-14.0, 14.0]:
		p.draw_line(center + Vector2(x * .73, -38), center + Vector2(x, 11), Color("4d4938"), 3.1, true)
	var health := Rect2(at + Vector2(-24, 12), Vector2(48, 5))
	p.draw_rect(health.grow(1.5), Color(INK))
	p.draw_rect(health, Color("355143"))
	health.size.x *= float(prop.health_ratio)
	p.draw_rect(health, Color(JADE))

static func _miasma(p: CanvasItem, at: Vector2, age: float, alpha: float, seed: int, low_motion: bool,
		band: Vector2 = Vector2(-INF, INF)) -> void:
	var t := .16 if low_motion else age
	for index in (5 if low_motion else 12):
		var angle := _seed(index + seed * 7) * TAU
		var point := at + Vector2.from_angle(angle) * (17 + t * (64 + _seed(index * 32) * 167)) - Vector2(0, 130 * t)
		var size := (12.0 + index % 5 * 3.0) * (.8 + t)
		if point.y - size * 1.47 < band.x or point.y + size * 1.47 > band.y: continue
		_diamond(p, point, Vector2(size, size * 1.47), Color(VIOLET if index % 3 == 1 else JADE, alpha * .29))
		_diamond(p, point, Vector2(size * .24, size * .47), Color(MINT, alpha * .78))

static func _backlash(p: CanvasItem, origin: Vector2, finish: Vector2, age: float, tick: float, seed: int,
		alpha: float, low_motion: bool) -> void:
	var fade := maxf(0.0, 1.0 - age / .84) * alpha
	var progress := 1.0 if low_motion else clampf(age / .28, 0, 1)
	var point := origin.lerp(finish, progress)
	_lightning(p, origin, point, 0.0 if low_motion else tick, seed, JADE, MINT, fade, 24.0)
	_miasma(p, origin, age, fade, seed, low_motion)
	_miasma(p, point, age, fade * 1.18, seed + 9, low_motion)
	_diamond(p, point, Vector2(19, 34) * fade, Color(MINT, fade))

static func _diamond(p: CanvasItem, at: Vector2, radius: Vector2, color: Color) -> void:
	if radius.x <= .01 or radius.y <= .01 or color.a <= .01: return
	p.draw_colored_polygon(PackedVector2Array([at - Vector2(radius.x, 0), at - Vector2(0, radius.y),
		at + Vector2(radius.x, 0), at + Vector2(0, radius.y)]), color)
