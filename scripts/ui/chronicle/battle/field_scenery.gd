extends RefCounted
## Scenery lives under threat paint and combatants. Its clock is the attempt clock.
const ART := preload("res://scripts/ui/chronicle/battle/chapter_scenery.gd")
const REINFORCEMENT := preload("res://assets/players/chronicle-cast/F01/move.png")
const BREAKTHROUGH := preload("res://assets/players/chronicle-cast/F01/attack.png")
const INK := Color("221b24")
const WOOD := Color("987252")
const LINEN := Color("ddcba5")
const TIDE := Color("6eabad")
# Existing common-unit sheets depict the bearers, cook and people of the street.
const PEOPLE := [
	preload("res://assets/players/chronicle-cast/N16/move.png"),
	preload("res://assets/players/chronicle-cast/N17/move.png"),
	preload("res://assets/players/chronicle-cast/N18/move.png"),
	preload("res://assets/players/chronicle-cast/N14/move.png")
]

static func draw(p: Control, battle: RefCounted, visible: Rect2, low_motion: bool) -> void:
	var field: RefCounted = battle.situation
	if field.scene.is_empty(): return
	var elapsed: float = battle.director.elapsed
	var age: float = maxf(0, elapsed - field.changed_at)
	var phase: int = field.phase
	var motion := 0.0 if low_motion else elapsed
	var center: Vector2 = battle.arena_bounds.get_center()
	if not field.breach.is_empty():
		var at: Vector2 = field.breach.a.lerp(field.breach.b, .5)
		if visible.grow(140).has_point(at): _debris(p, at, field.breach.kind, age, low_motion)
	match str(field.scene):
		"road", "convoy", "stockade", "armory", "wall", "siege", "cavalry", "barricades":
			for cover: Dictionary in battle.solid_obstacles.values():
				if not visible.grow(140).has_point(cover.a): continue
				var glyph := ""
				match str(field.scene):
					"road":
						if cover.kind != "stele": continue
						glyph = "驿"
					"convoy":
						if cover.kind != "cart": continue
						glyph = "粮"
					"stockade": glyph = "寨"
					"armory": glyph = "库"
					"wall": glyph = "东"
					"barricades":
						if not str(cover.id).begins_with("store_"): continue
						glyph = "守"
					_: glyph = "曹"
				var anchor: Vector2 = cover.b + Vector2(13,-10)
				_flag(p, anchor, glyph, motion, glyph == "曹")
				if field.scene == "cavalry" and cover.kind == "battlement":
					_flag(p, cover.a + Vector2(-5, -18), "骑", motion, true)
			if field.scene == "barricades": _traffic(p, center + Vector2(-180, -156), elapsed, low_motion)
		"ram":
			if phase == 0:
				var amount := .7 if low_motion else clampf(elapsed / field.opening_at, 0, 1)
				var spot: Vector2 = field.opening_target - Vector2(217 - 212 * amount * amount, 0)
				_cart(p, spot)
			elif age < .33 and not low_motion:
				# Broken timber and tyre marks lead to the parked cart.
				p.draw_line(Vector2(1012,808), Vector2(1080,692), Color("4a3427", .6), 6)
			_flag(p, Vector2(1160,676), "粮", motion)
		"side_gate":
			for x in [1210,1510]: _flag(p, Vector2(x, 412), "寨", motion)
		"street", "evacuate":
			var departure := age if phase > 0 or field.scene == "evacuate" else 0.0
			_traffic(p, center + Vector2(138,-136), departure, low_motion)
		"lanes":
			for i in 9:
				var point := center + Vector2(-225 + i * 56, -226 + sin(i * .43) * 23)
				if i > 0:
					var before := center + Vector2(-225 + (i-1) * 56, -226 + sin((i-1) * .43) * 23)
					p.draw_line(before, point, Color("342332"), 2)
				if i % 3 != 1: continue
				var lit := int(motion * 1.2) % 3 == int(i / 3.0)
				p.draw_line(point, point + Vector2(0,9), WOOD, 2)
				p.draw_rect(Rect2(point+Vector2(-12,8), Vector2(24,28)), INK)
				p.draw_rect(Rect2(point+Vector2(-10,9), Vector2(20,24)), Color("ce8657" if lit else "704340"))
				if lit: p.draw_line(point+Vector2(0,11), point+Vector2(0,31), LINEN, 3)
		"shrine":
			_traffic(p, Vector2(1300,992), age if phase else 0.0, low_motion)
		"seal":
			_stamp(p, center + Vector2(0, -150 + 6 * sin(motion * 1.8)), "印", phase > 0)
		"locks":
			for side in [-1,1]:
				_stamp(p, center + Vector2(side * 210, -115), "封", phase > 0)
		"sluice", "ford", "ferry":
			var start := center + (Vector2(-205,80) if field.scene == "ferry" else Vector2(210, -126))
			_channel(p, start)
			var sailing := age if field.scene == "sluice" else elapsed
			if field.scene == "sluice" and phase == 0: sailing = 0.0
			_boat(p, start, sailing, low_motion)
		"river_flank", "gate_flank":
			for cover: Dictionary in battle.solid_obstacles.values():
				if cover.kind == "palisade" and visible.grow(140).has_point(cover.b):
					_flag(p, cover.b + Vector2(13,-10), "曹", motion, true)
			var west: bool = field.scene == "river_flank"
			_relief(p, field.opening_target, west, elapsed, field.opening_at, low_motion)
		"plague":
			if phase == 2: _traffic(p, _edge(field.focus, battle.arena_bounds), age, low_motion)
		"litters":
			var origin := _edge(field.focus, battle.arena_bounds)
			for i in range(phase, 3):
				var t := clampf(age / 4.6, 0, 1) if i == phase else 0.0
				if t >= 1: continue
				var travel := 0.0 if low_motion else smoothstep(0, 1, t) * 740
				var base := origin + Vector2(128.0 * (i - phase) - travel, (i - phase) * 23)
				_litter(p, base, motion if t > 0 else 0.0)

static func _edge(anchor: Vector2, bounds: Rect2) -> Vector2:
	var side := -1 if anchor.y > 192 else 1
	return Vector2(clampf(anchor.x - 155, 148, bounds.end.x - 364), anchor.y + side * 110)

static func _cart(p: CanvasItem, point: Vector2) -> void:
	p.draw_texture_rect_region(ART.ATLAS, Rect2(point - Vector2(83, 96), Vector2(166,119)),
		ART.REGIONS.cart, Color("e1d9d3"))

static func _debris(p: CanvasItem, at: Vector2, kind: String, age: float, still: bool) -> void:
	var fraction := 1.0 if still else clampf(age / .36, 0, 1)
	for i in 12:
		var radial := Vector2.from_angle(i * 2.4)
		var tip := at + radial * (36 + i * 4) * fraction - Vector2(0, 150 * fraction * (1-fraction))
		var end := tip + radial.rotated(.36) * (13 + i % 4 * 5)
		p.draw_line(tip, end, INK, 6, true)
		p.draw_line(tip, end, Color("776e69") if kind == "stele" else WOOD, 3, true)

static func _traffic(p: CanvasItem, start: Vector2, seconds: float, still: bool) -> void:
	if seconds > 6.2: return
	for i in 5:
		var time := maxf(0, seconds - i * .28)
		var step := time if not still else 0.0
		if time >= 5: continue
		var foot := start + Vector2(i * 29.0 - step * 174, (i % 2) * 14.0)
		_person(p, foot, i, step)

static func _person(p: CanvasItem, at: Vector2, index: int, time: float, seated := false) -> void:
	var frame := int(time * 10) % 4
	var u := 122.0
	var size := Vector2(-u, u * (.89 if seated else 1.0))
	var dest := Rect2(at - Vector2(u*.5, u*176.0/192.0), size)
	p.draw_texture_rect_region(PEOPLE[index % PEOPLE.size()], dest, Rect2(192*frame,0,192,192),
		Color(.73,.75,.75,.84))

static func _litter(p: CanvasItem, at: Vector2, time: float) -> void:
	for signum in [-1,1]: _person(p, at + Vector2(44 * signum,0), 2, time)
	var beam := at - Vector2(0, 20 + absf(sin(time*11)))
	p.draw_line(beam-Vector2(56,1),beam+Vector2(56,1),INK,5,true)
	p.draw_line(beam-Vector2(56,2),beam+Vector2(56,0),WOOD,2,true)
	p.draw_circle(beam + Vector2(-28,-5), 7, INK)
	p.draw_circle(beam + Vector2(-26,-5), 4, Color("c69c7e"))
	p.draw_colored_polygon(PackedVector2Array([beam+Vector2(-21,-10),beam+Vector2(23,-7),
		beam+Vector2(34,0),beam+Vector2(-24,0)]), LINEN)
	p.draw_line(beam-Vector2(6,9),beam-Vector2(6,0),Color("85473e"),4)

static func _channel(p: CanvasItem, start: Vector2) -> void:
	# Shallow flooded track through the street. No false outlines of solid ground.
	for i in 5:
		var spread := 8.0 * i
		p.draw_rect(Rect2(Vector2(0, start.y - 23 - spread), Vector2(start.x + 121 + spread, 68 + spread * 2)),
			Color("24454b", .15))
	for index in 42:
		var point := start + Vector2(108 - (index * 127) % 1320, (index * 23) % 68 - 17)
		p.draw_line(point, point + Vector2(9 + index % 17,0), Color(TIDE,.37), 1.3)

static func _boat(p: CanvasItem, start: Vector2, age: float, still: bool) -> void:
	if age >= 6.8: return
	var bow := start - Vector2(age * 155 if not still else 0.0, 0)
	for index in 10:
		var a := bow + Vector2(15*index - 65, 19 + (index % 3) * 5)
		p.draw_line(a, a + Vector2(30,0), Color(TIDE, .52), 2.0)
	for seat in 3: _person(p, bow + Vector2(seat*34 - 33,19), seat, 0, true)
	p.draw_colored_polygon(PackedVector2Array([bow+Vector2(-91,-6),bow+Vector2(-55,1),
		bow+Vector2(56,1),bow+Vector2(92,-6),bow+Vector2(61,18),bow+Vector2(-60,18)]), INK)
	p.draw_line(bow + Vector2(-77,1), bow + Vector2(78,1), WOOD, 4)
	p.draw_line(bow + Vector2(-66,8), bow + Vector2(69,8), Color("6c4f3e"), 3)
	p.draw_line(bow + Vector2(42,-26), bow + Vector2(100,22), LINEN, 3)
	p.draw_line(bow + Vector2(85,10), bow + Vector2(103,24), WOOD, 6)

static func _relief(p: Control, gate: Vector2, from_left: bool, elapsed: float, impact: float, still: bool) -> void:
	var sign_x := 1.0 if from_left else -1.0
	if elapsed >= impact: _flag(p, gate + Vector2(sign_x*64,-38), "吕", 0.0 if still else elapsed)
	var age := elapsed - impact
	if age > 1.85: return
	var t := clampf(1.0 + age / .9, 0, 1)
	var foot := gate + Vector2(sign_x * (-165 + 121 * t), 8)
	if still: foot = gate - Vector2(sign_x * 44, -8)
	var attacking := age >= -.12
	var index := clampi(int((age+.12) * 10), 0, 3) if attacking else int(elapsed * 10) % 4
	if still: index = 1
	var fade := clampf((1.85-age)/.8, 0, 1)
	p.draw_texture_rect_region(BREAKTHROUGH if attacking else REINFORCEMENT,
		Rect2(foot-Vector2(90,165), Vector2(180 * sign_x,180)), Rect2(192 * index,0,192,192), Color(.92,.9,.91,fade))

static func _flag(p: Control, foot: Vector2, glyph: String, time: float, dark := false) -> void:
	var head := foot - Vector2(0, 99)
	var wave := sin(time * 2.6 + foot.x) * 3.1
	p.draw_line(foot,head,INK,5,true)
	p.draw_line(foot-Vector2(1,0),head-Vector2(1,0),WOOD,2,true)
	p.draw_line(head-Vector2(17,0),head+Vector2(17,0),WOOD,3,true)
	var dye := Color("3b4358") if dark else Color("713b36")
	p.draw_colored_polygon(PackedVector2Array([head+Vector2(-15,2),head+Vector2(15,2),
		head+Vector2(15+wave,60),head+Vector2(wave,48),head+Vector2(-15+wave,60)]), dye)
	p.draw_line(head+Vector2(-13,4),head+Vector2(13,4), Color("b89a64"), 2)
	p.draw_string(p.get_theme_font("font"),head+Vector2(-10,32),glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,20,LINEN)

static func _stamp(p: Control, at: Vector2, glyph: String, opened: bool) -> void:
	var tint := Color("8e453c",.26 if opened else .88)
	p.draw_rect(Rect2(at-Vector2(22,22),Vector2(44,44)),tint)
	p.draw_rect(Rect2(at-Vector2(19,19),Vector2(38,38)),Color(LINEN,tint.a),false,2)
	p.draw_string(p.get_theme_font("font"),at+Vector2(-14,10),glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,28,Color(LINEN,tint.a))
	if opened: p.draw_line(at-Vector2(10,24),at+Vector2(10,24),INK,3)
