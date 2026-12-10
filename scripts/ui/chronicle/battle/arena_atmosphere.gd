extends RefCounted
## Scene dressing; these silhouettes and lights never produce collision.
const ART := preload("res://scripts/ui/chronicle/presentation/battle_art.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")
const VFX := preload("res://scripts/ui/chronicle/presentation/chronicle_vfx_library.gd")
const INK := Color("181822")
const MORTAR := Color("493b3d")
const ASH := Color("d8a792")
var stage := ""
var arena := Rect2()
var decals: Array[Dictionary] = []
var ember_seeds: Array[Vector2] = []
var court_pennants: Array[Vector2] = []
var pool: GradientTexture2D
var vignette: GradientTexture2D
var stone: Texture2D

func setup(id: String, bounds: Rect2) -> void:
	stage = id
	arena = bounds
	if stage not in ["B12", "B18"]: return
	stone = ART.map_texture(stage)
	if stage == "B18":
		for x in [arena.size.x * .16, arena.size.x * .84]:
			for y in [373.0, arena.size.y - 292.0]: court_pennants.append(Vector2(x, y))
	var random := RandomNumberGenerator.new()
	random.seed = 5812 if stage == "B12" else 5818
	for index in 76:
		var point := Vector2(random.randf(), random.randf()) * arena.size
		decals.append({"point":point, "size":Vector2(random.randf_range(28, 129), random.randf_range(8, 37)),
			"strength":random.randf_range(.11, .32), "turn":random.randf_range(-.22, .22), "variant":index % 5})
	for index in 68: ember_seeds.append(Vector2(random.randf(), random.randf()))
	pool = _gradient(PackedColorArray([Color.WHITE, Color(1, 1, 1, .3), Color(1, 1, 1, 0)]), PackedFloat32Array([0, .42, 1]), Vector2(1, .5))
	vignette = _gradient(PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, .08), Color(.035, .015, .02, .58)]),
		PackedFloat32Array([0, .49, 1]), Vector2(1, .96))

func _gradient(colors: PackedColorArray, offsets: PackedFloat32Array, edge: Vector2) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = offsets
	gradient.colors = colors
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5, .5)
	texture.fill_to = edge
	return texture

func collect_glow(vfx: VFX, view: Rect2, states: Array[Dictionary], war_depth: float) -> void:
	if pool == null: return
	if stage == "B12":
		for side in 2:
			var inset := 1.0 if side == 0 else -1.0
			for index in 10:
				var foot := _eave_lantern_base(side, index) + Vector2(0, inset * 116)
				if not view.grow(170).has_point(foot): continue
				var bulb := _eave_bulb(side, index, vfx.vfx_time, vfx.reduced_motion)
				var pulse := _light_pulse(vfx, index + side * 1.9)
				vfx.light(pool, foot, Vector2(304, 216), Color("f49050", .28 * pulse))
				vfx.light(pool, bulb, Vector2(88, 94), Color("ff6835", .24 * pulse))
		for state in states:
			if state.get("broken", false) or not view.grow(87).has_point(state.a): continue
			if state.kind == "ghost_lantern":
				vfx.light(pool, state.a - Vector2(0, 18), Vector2(117, 89),
					Color("a7dfac", .22 * _light_pulse(vfx, float(state.a.x) * .02)))
			elif state.kind == "oil_jar":
				vfx.light(pool, state.a - Vector2(0, 27), Vector2(91, 63), Color("ee9652", .13))
	else:
		for point in court_pennants:
			if not view.grow(195).has_point(point): continue
			var torch := _torch_base(point)
			var pulse := _light_pulse(vfx, point.x * .031 + point.y * .021)
			vfx.light(pool, point - Vector2(0, 74), Vector2(154, 195), Color("e68753", .13 * pulse))
			vfx.light(pool, torch - Vector2(0, 13), Vector2(192, 118), Color("ff9c51", .24 * pulse))
		for state in states:
			if state.kind != "pillar" or not state.get("broken", false) or not view.grow(88).has_point(state.a): continue
			var ember: Vector2 = state.a + Vector2(3, -8)
			var pulse := _light_pulse(vfx, ember.x * .037)
			vfx.light(pool, ember, Vector2(163, 98), Color("fd6136", (.14 + war_depth * .07) * pulse))
			vfx.light(pool, ember + Vector2(-11, 6), Vector2(39, 27), Color("ff9e4f", .19 * pulse))

static func _light_pulse(vfx: VFX, phase: float) -> float:
	if vfx.reduced_motion or vfx.reduced_flash: return 1.0
	return 1.0 + sin(vfx.vfx_time * 2.45 + phase) * .11

func draw(painter: CanvasItem, origin: Vector2, scale: float, screen: Vector2, states: Array[Dictionary],
		clock: float, low_motion: bool, low_flash: bool, war_depth: float) -> void:
	if pool == null: return
	var visible := Rect2(-origin / scale, screen / scale)
	var alley := stage == "B12"
	painter.draw_set_transform(origin, 0, Vector2.ONE * scale)
	painter.draw_rect(arena, Color("332238", .20) if alley else Color("2b2531", .16 + war_depth * .14))
	if not alley and war_depth > 0:
		painter.draw_rect(arena, Color("5a1d2d", war_depth * .26))
	_decals(painter, visible, alley)
	if alley:
		_eaves(painter, visible, clock, low_motion)
	else:
		_ramparts(painter, visible, clock, low_motion, low_flash, war_depth)
	for state in states:
		if not visible.grow(float(state.radius) + 160).has_point(state.a): continue
		match str(state.kind):
			"cart": _cart(painter, state)
			"stone_lantern": _stone_lantern(painter, state.a, state.radius)
			"pillar":
				if state.get("broken", false): _rubble(painter, state)
				else: _pillar(painter, state.a, state.radius)
			"oil_jar", "ghost_lantern":
				if state.get("broken", false): _rubble(painter, state)
				elif state.kind == "oil_jar": _jar(painter, state.a)
				else: _ghost_lamp(painter, state.a, state.radius)
	_embers(painter, visible, clock, low_motion, war_depth)
	painter.draw_set_transform(Vector2.ZERO)
	painter.draw_texture_rect(vignette, Rect2(Vector2.ZERO, screen), false, Color(1, 1, 1, .76))
	painter.draw_set_transform(origin, 0, Vector2.ONE * scale)

func _decals(painter: CanvasItem, visible: Rect2, alley: bool) -> void:
	for decal in decals:
		var point: Vector2 = decal.point
		if not visible.grow(142).has_point(point): continue
		var extent: Vector2 = decal.size
		var y := Vector2(0, extent.y)
		var ray := Vector2(extent.x, 0).rotated(decal.turn)
		var strength: float = decal.strength
		if decal.variant < 2:
			painter.draw_texture_rect(pool, Rect2(point - extent, extent * 2), false, Color("2a1825" if alley else "261f20", strength))
		elif decal.variant == 2:
			var stain := PackedVector2Array([point - ray * .83, point - ray * .34 - y * .45, point + ray * .76 - y * .27,
				point + ray, point + ray * .28 + y * .54, point - ray * .54 + y * .32])
			painter.draw_colored_polygon(stain, Color("68584e" if alley else "6c594b", strength * .67))
		else:
			var points := PackedVector2Array([point - ray * .57, point - ray * .23 + y * .24, point + ray * .23 - y * .22, point + ray * .61])
			painter.draw_polyline(points, Color("2c2430", strength * .88), 2.4, true)
			painter.draw_polyline(points, Color("b1a086", strength * .34), .75, true)
	if alley:
		for rail in 2:
			var y := arena.get_center().y + (rail * 2 - 1) * 119.0
			if absf(y - visible.get_center().y) > visible.size.y * .5 + 18: continue
			for i in 16:
				var x := i * arena.size.x / 16
				var lean := sin(i * 3.77) * 9
				var start := Vector2(x, y + lean)
				if not visible.grow(180).has_point(start): continue
				painter.draw_line(start, start + Vector2(126 + lean, -lean * .6), Color("161524", .14), 10.0, true)
				painter.draw_line(start + Vector2(0, 4), start + Vector2(115, 4 - lean * .6), Color("95755a", .12), 1.4, true)

func _eaves(painter: CanvasItem, visible: Rect2, clock: float, low_motion: bool) -> void:
	for side in [0, 1]:
		var y := _eave_y(side)
		if absf(y - visible.get_center().y) > visible.size.y * .5 + 244: continue
		var inset := 1.0 if side == 0 else -1.0
		painter.draw_rect(Rect2(0, y - 27, arena.size.x, 54), Color("292329"))
		for column in range(maxi(0, int(visible.position.x / 63) - 1), mini(43, int(visible.end.x / 63) + 3)):
			var x := column * 63.0
			for row in 3:
				var brick := Rect2(x + (row % 2) * 27, y + row * 16 - 28, 61, 14)
				painter.draw_rect(brick, Color("574044" if (column + row) % 5 == 0 else "423437"))
				painter.draw_line(brick.position, Vector2(brick.end.x, brick.position.y), Color("7c5d51", .45), 1)
			var tip := Vector2(x, y + inset * 19)
			var roof := PackedVector2Array([tip + Vector2(-4, inset * 7), tip + Vector2(64, inset * 7),
				tip + Vector2(70, -inset * 23), tip + Vector2(4, -inset * 27)])
			painter.draw_colored_polygon(roof, INK)
			painter.draw_polyline(PackedVector2Array([tip + Vector2(3, -inset * 25), tip, tip + Vector2(65, inset * 5)]),
				Color("6b4d49", .7), 1.9, true)
		for index in 10:
			var post := _eave_lantern_base(side, index)
			var bulb := _eave_bulb(side, index, clock, low_motion)
			if not visible.grow(93).has_point(bulb): continue
			painter.draw_line(post + Vector2(0, inset * 14), bulb - Vector2(0, 17), Color("b28f63"), 2.0, true)
			painter.draw_circle(bulb + Vector2(1, 1), 17.5, Color("652c28"))
			painter.draw_circle(bulb, 15.5, Color("bf3b2c"))
			painter.draw_circle(bulb + Vector2(-2, -1), 10.5, Color("e45e37"))
			painter.draw_arc(bulb, 12.3, -1.2, 1.2, 18, Color("f8a160"), 1.25, true)
			painter.draw_rect(Rect2(bulb + Vector2(-9, -17), Vector2(18, 4)), Color("69463a"))
			painter.draw_rect(Rect2(bulb + Vector2(-8, 13), Vector2(16, 4)), Color("69463a"))
			painter.draw_line(bulb + Vector2(0, 16), bulb + Vector2((post.x - bulb.x) * .43, 26), Color("d37956"), 1.3, true)

func _eave_y(side: int) -> float:
	return 33.0 if side == 0 else arena.size.y - 28.0

func _eave_lantern_base(side: int, index: int) -> Vector2:
	return Vector2(133.0 + index * 256.0 + sin(index * 91.7 + side) * 32, _eave_y(side))

func _eave_bulb(side: int, index: int, clock: float, low_motion: bool) -> Vector2:
	var sway := 0.0 if low_motion else sin(clock * 1.64 + index * 1.87 + side) * 5
	return _eave_lantern_base(side, index) + Vector2(sway, 59.0 if side == 0 else -59.0)

func _ramparts(painter: CanvasItem, visible: Rect2, clock: float, low_motion: bool, low_flash: bool, war_depth: float) -> void:
	var width := arena.size.x
	var height := arena.size.y
	var court := SPACE.courtyard_floor(arena)
	painter.draw_rect(Rect2(0, 0, width, court.position.y), Color("29242d"))
	painter.draw_rect(Rect2(0, court.end.y, width, height - court.end.y), Color("2e262c"))
	painter.draw_rect(Rect2(0, 0, court.position.x, height), Color("342c30"))
	painter.draw_rect(Rect2(court.end.x, 0, width - court.end.x, height), Color("342c30"))
	# Staked pennants around the inner court stay visible from the duel floor.
	for point in court_pennants:
		if not visible.grow(145).has_point(point): continue
		var sway := 0.0 if low_motion else sin(clock * 1.54 + point.x) * (4.0 + war_depth * 3.0)
		_banner(painter, point, sway, war_depth)
		_torch(painter, _torch_base(point), 0.0 if low_motion or low_flash else sin(clock * 3.2 + point.x) * 1.8, low_flash)
	for edge: float in [0.0, height - 35]:
		if absf(edge - visible.get_center().y) > visible.size.y * .5 + 193: continue
		var north := edge == 0
		for i in 27:
			var x := float(i) * 72
			if x < visible.position.x - 74 or x > visible.end.x + 74: continue
			var crown := 26 + (i * 71 % 23)
			var front := edge + (34 if north else 22)
			var stone := PackedVector2Array([Vector2(x, edge + 3), Vector2(x + 66, edge + 1 + i % 9),
				Vector2(x + 62, front + crown * .47), Vector2(x + 8, front + crown * .28)])
			painter.draw_colored_polygon(stone, Color("504341" if i % 3 == 0 else "423b43"))
			painter.draw_line(stone[3], stone[2], Color("817065", .64), 2, true)
			painter.draw_line(stone[1], stone[2], Color("161823", .8), 2.4, true)
		for index in 5:
			var base := Vector2(width * (.105 + .195 * index) + (24 if north else -25), edge + (115 if north else -74))
			if not visible.grow(176).has_point(base): continue
			var sway := 0.0 if low_motion else sin(clock * 1.51 + index * 4.02) * (4 + war_depth * 2)
			_banner(painter, base, sway, war_depth)
	if war_depth > 0:
		for point in [Vector2(width * .12, height * .18), Vector2(width * .83, height * .23), Vector2(width * .51, height * .88)]:
			_glow(painter, point, Vector2(520, 380), Color("c82c20", .27 * war_depth))

func _torch_base(pennant: Vector2) -> Vector2:
	return pennant + Vector2(-46.0 if pennant.x < arena.get_center().x else 46.0, -12.0)

static func _torch(painter: CanvasItem, point: Vector2, sway: float, low_flash: bool) -> void:
	painter.draw_line(point + Vector2(0, 9), point - Vector2(0, 15), INK, 6, true)
	painter.draw_rect(Rect2(point - Vector2(9, 17), Vector2(18, 6)), Color("513330"))
	var flame := PackedVector2Array([point + Vector2(-6, -17), point + Vector2(-4, -24),
		point + Vector2(1 + sway, -33), point + Vector2(6, -24), point + Vector2(6, -17)])
	painter.draw_colored_polygon(flame, Color("c95b37" if low_flash else "e77242"))
	painter.draw_circle(point - Vector2(0, 19), 2.8, Color("ed9858" if low_flash else "f7b574"))

func _banner(painter: CanvasItem, point: Vector2, sway: float, war_depth: float) -> void:
	var peak := point + Vector2(0, -143)
	_glow(painter, point, Vector2(125, 61), Color("1b1420", .69))
	painter.draw_line(point, peak, Color("211a1e"), 8, true)
	painter.draw_line(point - Vector2(2, 0), peak - Vector2(2, 0), Color("9c7754"), 2, true)
	painter.draw_circle(peak, 5, Color("b08956"))
	var rail := peak + Vector2(-28, 12)
	painter.draw_line(rail, rail + Vector2(65, 0), Color("a37f58"), 4.2, true)
	var cloth := PackedVector2Array([rail + Vector2(2, 3), rail + Vector2(59, 3), rail + Vector2(59 + sway, 71),
		rail + Vector2(44 + sway, 67), rail + Vector2(35 + sway, 99), rail + Vector2(22 + sway, 74),
		rail + Vector2(6 + sway, 86)])
	painter.draw_colored_polygon(cloth, Color("5a2c31").lerp(Color("7c3033"), war_depth))
	painter.draw_line(cloth[0], cloth[6], Color("b38b59", .63), 2.1, true)
	painter.draw_line(cloth[1], cloth[2], Color("221a26"), 2.6, true)
	var crest := rail + Vector2(30 + sway * .3, 31)
	painter.draw_arc(crest, 11, 0, TAU, 8, Color("cb9b60", .65), 1.9, true)
	painter.draw_line(crest - Vector2(0, 13), crest + Vector2(0, 18), Color("e3b978", .66), 1.7, true)
	for i in 8:
		var thread := rail + Vector2(14 + i * 5.2 + sway * .3, 6)
		painter.draw_line(thread, thread + Vector2(sway * .45, 44 + 6 * sin(i * 2.3)), Color("d2896a", .16), 1.0, true)
	painter.draw_polyline(PackedVector2Array([cloth[3], cloth[3] + Vector2(-6, -12), cloth[3] + Vector2(-2, -25)]),
		Color("271d24", .86), 2, true)

func _cart(painter: CanvasItem, state: Dictionary) -> void:
	var a: Vector2 = state.a
	var b: Vector2 = state.b
	var r: float = state.radius
	_glow(painter, a.lerp(b, .5), Vector2(a.distance_to(b) + r * 2.9, r * 1.65), Color("130f17", .80))
	var p := a + Vector2(-r * .61, -r * .36)
	var q := b + Vector2(r * .63, -r * .36)
	var edge := Vector2(0, r * .62)
	painter.draw_colored_polygon(PackedVector2Array([p - Vector2(0, 17), q - Vector2(0, 17), q + edge, p + edge]), Color("2a2126"))
	for plank in 5:
		var depth := Vector2(0, plank * 7 - 11)
		painter.draw_line(p + depth, q + depth, Color("745046" if plank % 2 == 0 else "5f433b"), 6.5, true)
		painter.draw_line(p + depth - Vector2(0, 3), q + depth - Vector2(0, 3), Color("bc8a60", .45), 1.0, true)
	for wheel: Vector2 in [a, b]:
		var axle := wheel + Vector2(0, r * .35)
		painter.draw_circle(axle, r * .52, Color("221a23"))
		painter.draw_arc(axle, r * .43, 0, TAU, 26, Color("987456"), 2.6, true)
		for spoke in 6:
			painter.draw_line(axle, axle + Vector2.from_angle(spoke * TAU / 6) * r * .39, Color("6d5549"), 2.1, true)
		painter.draw_circle(axle, 3.4, Color("ba8f61"))

func _stone_lantern(painter: CanvasItem, point: Vector2, radius: float) -> void:
	_glow(painter, point + Vector2(2, 3), Vector2(radius * 2.9, radius * 1.8), Color("19141c", .84))
	var base := Rect2(point - Vector2(radius * .72, 14), Vector2(radius * 1.44, 24))
	painter.draw_rect(base, Color("38343c"))
	painter.draw_line(base.position, Vector2(base.end.x, base.position.y), Color("a18e7f"), 2.7, true)
	painter.draw_rect(Rect2(point - Vector2(13, 55), Vector2(26, 46)), Color("685d5c"))
	var candle := point - Vector2(0, 58)
	painter.draw_rect(Rect2(candle - Vector2(20, 15), Vector2(40, 28)), Color("29232d"))
	_glow(painter, candle, Vector2(73, 66), Color("e6884b", .25))
	painter.draw_rect(Rect2(candle - Vector2(8, 8), Vector2(16, 16)), Color("d4864c"))
	painter.draw_colored_polygon(PackedVector2Array([candle + Vector2(-35, -13), candle + Vector2(-15, -32),
		candle + Vector2(13, -33), candle + Vector2(35, -12)]), Color("776361"))
	painter.draw_line(candle + Vector2(-34, -12), candle + Vector2(35, -12), Color("ba9880"), 2.4, true)

func _pillar(painter: CanvasItem, point: Vector2, radius: float) -> void:
	_glow(painter, point + Vector2(23, 8), Vector2(radius * 3.25, radius * 1.58), Color("18151d", .88))
	var y := Vector2(0, -146)
	var left := Vector2(-radius * .68, 0)
	var right := -left
	painter.draw_colored_polygon(PackedVector2Array([point + left * 1.37, point + right * 1.37, point + Vector2(radius * .65, 16),
		point + Vector2(-radius * .65, 16)]), Color("5e524c"))
	_stone_face(painter, PackedVector2Array([point + left + y, point + right + y, point + right, point + left]), Color("948887"))
	_stone_face(painter, PackedVector2Array([point + left + y, point + y + Vector2(-11, 4), point + Vector2(-9, 4), point + left]), Color("d5c5b3"))
	_stone_face(painter, PackedVector2Array([point + right + y, point + y + Vector2(19, 6), point + Vector2(21, 1), point + right]), Color("645760"))
	for band in [6, 44, 110, 142]:
		var lip := point + Vector2(0, -band)
		painter.draw_line(lip + left * 1.16, lip + right * 1.16, Color("2f2932"), 8, true)
		painter.draw_line(lip + left * 1.13 - Vector2(0, 3), lip + right * 1.13 - Vector2(0, 3), Color("a88c73"), 2.1, true)
	painter.draw_colored_polygon(PackedVector2Array([point + y + left * 1.16, point + y + Vector2(-18, -15),
		point + y + Vector2(30, -12), point + y + right * 1.17, point + y + Vector2(15, 8)]), Color("a09383"))
	var crack := point + Vector2(-18, -126)
	painter.draw_polyline(PackedVector2Array([crack, crack + Vector2(21, 23), crack + Vector2(16, 50),
		crack + Vector2(36, 57), crack + Vector2(28, 100)]), Color("302730"), 2.8, true)
	painter.draw_line(crack + Vector2(15, 51), crack + Vector2(-4, 67), Color("44373d"), 1.9, true)

func _stone_face(painter: CanvasItem, points: PackedVector2Array, tint: Color) -> void:
	if stone == null:
		painter.draw_colored_polygon(points, tint.darkened(.36))
		return
	var uv := PackedVector2Array()
	var origin := points[0]
	for point in points: uv.append(Vector2(.19, .32) + (point - origin) / Vector2(823, 536))
	painter.draw_polygon(points, PackedColorArray([tint]), uv, stone)

func _rubble(painter: CanvasItem, state: Dictionary) -> void:
	var point: Vector2 = state.a
	var seed := float(str(state.id).hash() % 271)
	var radius: float = state.radius
	_glow(painter, point, Vector2(radius * 2.6, radius * 1.5), Color("20151d", .61))
	for i in (9 if state.kind == "pillar" else 4):
		var offset := Vector2.from_angle(seed + i * 2.39996) * radius * (.16 + .10 * i)
		offset.y *= .52
		var chip := point + offset
		var size := radius * (.15 + float(i % 3) * .07)
		var shape := PackedVector2Array([chip + Vector2(-size, 0), chip + Vector2(-size * .31, -size * .7),
			chip + Vector2(size * .56, -size * .54), chip + Vector2(size, size * .23), chip + Vector2(-size * .31, size * .42)])
		painter.draw_colored_polygon(shape, Color("74665f" if state.kind == "pillar" else "5c3c39"))
		painter.draw_line(shape[0], shape[1], Color("a58d77"), 1.4, true)
		painter.draw_line(shape[3], shape[4], Color("2d232b"), 1.6, true)

func _jar(painter: CanvasItem, point: Vector2) -> void:
	_glow(painter, point, Vector2(77, 46), Color("141017", .79))
	painter.draw_circle(point - Vector2(0, 15), 20, Color("9a5040"))
	painter.draw_circle(point + Vector2(5, -14), 15, Color("623442"))
	painter.draw_arc(point - Vector2(0, 15), 16, 2.7, 4.2, 20, Color("f5ae77", .75), 2.2, true)
	painter.draw_rect(Rect2(point - Vector2(13, 40), Vector2(26, 9)), Color("d49761"))
	painter.draw_line(point + Vector2(-17, -13), point + Vector2(17, -13), Color("d3936a", .87), 3.1, true)
	painter.draw_circle(point + Vector2(2, -18), 4.0, Color("18151d"))

func _ghost_lamp(painter: CanvasItem, point: Vector2, radius: float) -> void:
	_glow(painter, point - Vector2(0, 19), Vector2(108, 75), Color("4ecca6", .38))
	painter.draw_line(point, point - Vector2(0, 50), Color("4d4940"), 5.0, true)
	var flame := point - Vector2(0, 25)
	var shape := PackedVector2Array([flame + Vector2(-radius * .75, 0), flame + Vector2(0, -18),
		flame + Vector2(radius * .75, 0), flame + Vector2(0, 16)])
	painter.draw_colored_polygon(shape, Color("266761"))
	shape.append(shape[0])
	painter.draw_polyline(shape, Color("b1e1bb"), 2.1, true)
	painter.draw_circle(flame, 5, Color("e5f8c5"))

func _embers(painter: CanvasItem, visible: Rect2, clock: float, low_motion: bool, war_depth: float) -> void:
	var drift := 0.0 if low_motion else clock
	for i in ember_seeds.size():
		var seed := ember_seeds[i]
		var point := Vector2(fposmod(seed.x * arena.size.x + drift * (6.0 + i % 6), arena.size.x),
			fposmod(seed.y * arena.size.y - drift * (7.0 + i % 4), arena.size.y))
		if not visible.has_point(point): continue
		var ember := i % 4 == 0 or war_depth > .3 and i % 3 != 0
		var color := Color("ef7858" if war_depth > .3 else "e39766") if ember else ASH
		var alpha := .18 + seed.x * .28 + (.21 * war_depth if ember else 0.0)
		painter.draw_circle(point, .95 + 1.6 * seed.y, Color(color, alpha))
		if ember and war_depth > 0:
			painter.draw_line(point, point + Vector2(-2.5, 4), Color(color, alpha * .5), 1.25, true)

func _glow(painter: CanvasItem, point: Vector2, size: Vector2, color: Color) -> void:
	painter.draw_texture_rect(pool, Rect2(point - size * .5, size), false, color)
