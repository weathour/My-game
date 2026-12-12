extends RefCounted
## Cartographic miniatures. The same silhouette and pennants connect the
## province view and its route. Coordinates are in local map units.
const FONT := preload("res://scripts/ui/shared/ui_theme.gd")
const SOOT := Color("211e19")
const TILE := Color("343d38")
const EAVE := Color("9e9169")
const MUD := Color("877653")
const WOOD := Color("613b26")
const EDGE := Color("d8b880")
const JIA := Color("9c402e")
const LU := Color("284550")
var canvas: CanvasItem

func _init(painter: CanvasItem) -> void:
	canvas = painter

func draw(place: String, at: Vector2, scale: float, state: Dictionary) -> void:
	canvas.draw_set_transform(at, 0, scale * Vector2.ONE)
	# A low painted shadow settles the miniature onto mountain relief.
	for i in 5:
		var spread := 56.0 + 4 * i
		_poly([Vector2(-spread, -5), Vector2(12, -16 - i), Vector2(spread, -8),
			Vector2(spread - 8, 3 + i), Vector2(-24, 8 + i), Vector2(-spread, 1)], Color("14181126"))
	match place:
		"market":
			_roof(Vector2(-22, -10), 23, false)
			_roof(Vector2(15, -4), 29, true)
			_banner(Vector2(34, -6), "", WOOD, 23)
		"camp":
			if state.get("camp", false):
				_smoke(Vector2(-23, -24), false)
				_smoke(Vector2(23, -26), false)
			_roof(Vector2(-19, -17), 21, false)
			_roof(Vector2(14, -18), 20, false)
			for i in 25:
				var x := -48.0 + i * 4
				if absf(x) < 11: continue
				var y := -17.0 - float(i % 3) + absf(x) * .08
				_poly([Vector2(x - 2, 1), Vector2(x - 2, y + 4), Vector2(x, y),
					Vector2(x + 2, y + 4), Vector2(x + 2, 1)], WOOD)
				canvas.draw_line(Vector2(x - 1, y + 3), Vector2(x - 1, 0), EAVE, 1)
			_gate(Vector2.ZERO, false)
			if state.get("camp", false): _banner(Vector2(0, -26), "贾", JIA)
		"office":
			_wall()
			_roof(Vector2(0, -27), 32, true)
			_roof(Vector2(0, -13), 42, true)
			if state.get("office", false): _banner(Vector2(29, -18), "署", JIA)
		"gate":
			if state.get("siege", false) and not state.get("relief", false):
				for x in [-34, 7, 25]: _smoke(Vector2(x, -17), true)
			for column in [-1, 0, 1]:
				_tent(Vector2(column * 36, -11 if column == 0 else -3))
			if state.get("siege", false) and not state.get("peace", false):
				_banner(Vector2(-12, -20), "曹", Color("332836"), 49)
				if not state.get("relief", false):
					for x in [-46, 26]: _banner(Vector2(x, -12), "曹", Color("332836"), 37)
		"siege", "keep":
			var under_siege: bool = state.get("siege", false) and not state.get("relief", false)
			if under_siege:
				for x in [-40, -29, 30, 45]: _smoke(Vector2(x, -16), true)
			_wall()
			_gate(Vector2(-37, -10), true)
			_gate(Vector2(37, -10), true)
			_gate(Vector2.ZERO, true)
			_roof(Vector2(0, -39), 17, true)
			if state.get("alliance", false):
				_banner(Vector2(-46, -16), "贾", JIA, 52)
				_banner(Vector2(15, -31), "吕", LU, 49)
			else:
				_banner(Vector2(-9, -30), "吕", LU)
				if under_siege:
					for x in [-57, 35]: _banner(Vector2(x, 1), "曹", Color("332836"), 37)
	canvas.draw_set_transform(Vector2.ZERO)

func _poly(points: PackedVector2Array, color: Color) -> void:
	canvas.draw_colored_polygon(points, color)

func _tent(at: Vector2) -> void:
	var roof := at + Vector2(0, -28)
	var left := at + Vector2(-20, 0)
	var right := at + Vector2(21, 1)
	_poly([left, roof, right, at + Vector2(7, 4)], SOOT)
	_poly([left, roof, at + Vector2(-9, -2)], EAVE)
	_poly([roof, at + Vector2(8, 1), right], WOOD)
	_poly([roof, at + Vector2(-9, -2), at + Vector2(8, 1)], MUD)
	_poly([roof.lerp(at, .5), at + Vector2(-5, 0), at + Vector2(3, 1)], SOOT)
	canvas.draw_polyline(PackedVector2Array([left, roof, right]), EDGE, 1.3, true)
	canvas.draw_line(roof, at + Vector2(8, 2), EAVE, 1.2, true)

func _wall() -> void:
	canvas.draw_rect(Rect2(-48, -16, 96, 18), SOOT)
	canvas.draw_rect(Rect2(-46, -15, 92, 15), MUD)
	for row in 3:
		var base := -12.0 + row * 5
		canvas.draw_line(Vector2(-45, base), Vector2(45, base), Color("54452d"), 1)
		for col in 8:
			var x := -44.0 + col * 11 + (row % 2) * 5
			canvas.draw_line(Vector2(x, base), Vector2(x, base + 4), Color("645334"), 1)
	for i in 16:
		canvas.draw_rect(Rect2(-47 + i * 6, -19, 4, 5), EAVE)
		canvas.draw_rect(Rect2(-47 + i * 6, -19, 4, 1), EDGE)

func _gate(at: Vector2, stone: bool) -> void:
	canvas.draw_rect(Rect2(at + Vector2(-10, -22), Vector2(20, 23)), SOOT)
	canvas.draw_rect(Rect2(at + Vector2(-9, -21), Vector2(18, 20)), MUD if stone else WOOD)
	canvas.draw_rect(Rect2(at + Vector2(-5, -12), Vector2(10, 13)), SOOT)
	canvas.draw_arc(at + Vector2(0, -10), 5, PI, TAU, 12, EDGE, 1.2, true)
	_roof(at + Vector2(0, -23), 18, stone)

func _roof(at: Vector2, width: float, lit: bool) -> void:
	canvas.draw_rect(Rect2(at + Vector2(-width * .68, -2), Vector2(width * 1.36, 11)), WOOD)
	for i in 5:
		var x := (-.6 + .25 * i) * width
		canvas.draw_rect(Rect2(at + Vector2(x, 0), Vector2(width * .17, 6)), Color("f1be6f") if lit else TILE)
		canvas.draw_line(at + Vector2(x, 0), at + Vector2(x, 8), EDGE, 1)
	var outline := PackedVector2Array()
	for p in [Vector2(-1, -.23), Vector2(-.77, -.21), Vector2(-.53, -.49), Vector2(.53, -.49),
			Vector2(.77, -.21), Vector2(1, -.23), Vector2(.84, -.01), Vector2(0, .07), Vector2(-.84, -.01)]:
		outline.append(at + p * Vector2(width, minf(width, 27)))
	_poly(outline, TILE)
	canvas.draw_polyline(outline, SOOT, 1.7, true)
	for i in 12:
		var t := (i + .5) / 12.0
		canvas.draw_line(outline[2].lerp(outline[3], t), outline[8].lerp(outline[6], t), Color("926c4e88"), .75)
	canvas.draw_line(outline[2], outline[3], EDGE, 1.2, true)
	canvas.draw_polyline(PackedVector2Array([outline[0],outline[8],outline[7],outline[6],outline[5]]), EAVE, 1.6, true)

func _banner(at: Vector2, letter: String, color: Color, height := 44.0) -> void:
	var tip := at - Vector2(0, height)
	canvas.draw_line(at, tip - Vector2(0, 4), SOOT, 3.5, true)
	canvas.draw_line(at, tip - Vector2(0, 4), EDGE, 1.4, true)
	canvas.draw_circle(tip - Vector2(0, 4), 2.2, EDGE)
	var cloth := PackedVector2Array([tip, tip + Vector2(12, -1), tip + Vector2(25, 2),
		tip + Vector2(22, 11), tip + Vector2(25, 24), tip + Vector2(12, 21), tip + Vector2(0, 22), tip])
	_poly(cloth, color)
	canvas.draw_polyline(cloth, EDGE, 1.1, true)
	if not letter.is_empty():
		canvas.draw_string(FONT.get_heading_font(), tip + Vector2(4, 17), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("ffe5ae"))

func _smoke(at: Vector2, dark: bool) -> void:
	var tint := Color("4a313344") if dark else Color("e3d8b83c")
	for i in 13:
		var p := at + Vector2(sin(i * .73) * 3.5 + i * .5, -4 * i)
		canvas.draw_circle(p, float(3 + i) * (1.36 if dark else .62), tint)
		if dark:
			canvas.draw_circle(p + Vector2(-7, 3), 3.0 + i, Color("cc753820"))
			canvas.draw_circle(p + Vector2(-4 + i % 6, i % 5), 1.4, Color("ffab5c97"))
