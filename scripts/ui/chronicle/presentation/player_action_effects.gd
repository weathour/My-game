extends RefCounted
## World-space player effects, drawn below hostile warnings and the hurtbox.
const SILVER := Color("ecfbff")
const GOLD := Color("ffd68c")
const STEEL := Color("82bed7")

static func crescent(painter: CanvasItem, center: Vector2, angle: float, radius: float, spread: float, width: float, color: Color, alpha: float) -> void:
	var edge := PackedVector2Array()
	var inside := PackedVector2Array()
	for i in 25:
		var t := float(i) / 24
		var ray := Vector2.from_angle(angle + lerpf(-spread, spread, t))
		var taper := pow(maxf(.01, sin(PI * t)), .8)
		edge.append(center + ray * radius)
		inside.append(center + ray * (radius - width * taper))
	var band := edge.duplicate()
	inside.reverse()
	band.append_array(inside)
	painter.draw_colored_polygon(band, Color(color, alpha * .57))
	painter.draw_polyline(edge, Color(SILVER.lerp(color, .36), alpha), clampf(width * .20, 1.5, 4.8), true)
	painter.draw_polyline(inside, Color(color, alpha * .56), 1.5, true)

static func thrust(painter: CanvasItem, center: Vector2, angle: float, reach: float, width: float, color: Color, alpha: float) -> void:
	var ray := Vector2.from_angle(angle)
	var flank := ray.orthogonal() * width
	var tip := center + ray * reach
	var points := PackedVector2Array([center, center + ray * reach * .38 - flank, tip, center + ray * reach * .38 + flank])
	painter.draw_colored_polygon(points, Color(color, alpha * .42))
	points.append(center)
	painter.draw_polyline(points, Color(color, alpha * .79), 2.5, true)
	painter.draw_line(center + ray * reach * .13, tip, Color(SILVER, alpha * .93), 2.6, true)

static func fractures(painter: CanvasItem, center: Vector2, angle: float, radius: float, color: Color, alpha: float) -> void:
	for i in 5:
		var ray := Vector2.from_angle(angle + (i - 2) * .53)
		var first := center + ray * radius * .10
		var bend := center + ray.rotated(.12) * radius * (.40 + .06 * (i % 3))
		var tip := center + ray * radius * (.79 + .09 * (i % 3))
		var crack := PackedVector2Array([first, bend, tip])
		painter.draw_polyline(crack, Color("221818", alpha * .88), 5.5, true)
		painter.draw_polyline(crack, Color(color, alpha * .67), 1.8, true)

static func sparks(painter: CanvasItem, center: Vector2, angle: float, age: float, alpha: float, color: Color, count: int, reach: float = 44) -> void:
	for i in count:
		var spread := (float(i % 7) - 3.0) * .29 + (i / 7.0) * .09
		var ray := Vector2.from_angle(angle + spread)
		var tip := center + ray * (7 + age * reach * (.46 + float(i % 5) * .14))
		var tail := tip - ray * (5 + (i % 4) * 3)
		painter.draw_line(tail, tip, Color(color, alpha * .88), 1.5 + float(i % 3) * .55, true)
		if i % 3 == 0: painter.draw_circle(tip, 1.8, Color(SILVER, alpha))

static func dodge(painter: CanvasItem, point: Vector2, direction: Vector2, age: float, alpha: float) -> void:
	var center := point + Vector2(0, -32)
	var radius := lerpf(20, 63, age)
	var angle := direction.angle()
	for i in 4:
		var a := angle + i * TAU / 4
		painter.draw_arc(center, radius, a + .14, a + 1.24, 16, Color(GOLD, alpha), 3.6, true)
		painter.draw_arc(center, radius - 4, a + .22, a + 1.15, 16, Color(SILVER, alpha * .91), 2.0, true)
		var ray := Vector2.from_angle(a)
		painter.draw_line(center + ray * (radius - 7), center + ray * (radius + 7), Color(SILVER, alpha), 1.8, true)

static func intro(painter: CanvasItem, point: Vector2, direction: Vector2, radius: float, kind: String, age: float, alpha: float) -> void:
	var angle := direction.angle()
	var radius_now := radius * (.65 + .35 * age)
	match kind:
		"crescent":
			var air := point + Vector2(0, -32 - 22 * (1 - age))
			crescent(painter, air, angle - .24 + .42 * age, radius_now, 1.26, 24, GOLD, alpha)
			crescent(painter, air + Vector2(0, 9), angle + .24, radius_now * .83, .92, 9, STEEL, alpha * .68)
		"forge":
			fractures(painter, point, angle, radius_now, Color("ff8d50"), alpha)
			for i in 5:
				sparks(painter, point, i * TAU / 5, age, alpha, Color("ffaf58"), 5, radius * .8)
			painter.draw_arc(point, radius_now * .92, 0, TAU, 48, Color("ffc782", alpha * .55), 3.8, true)
		"bagua":
			var octagon := PackedVector2Array()
			var edge := radius * (1.0 - age * .23)
			for i in 8:
				var ray := Vector2.from_angle((i + .5) * TAU / 8)
				octagon.append(point + ray * edge)
				var across := ray.orthogonal()
				for line in 3:
					var mark := point + ray * edge * (.74 + .06 * line)
					var ink := Color("c7bdff", alpha * .86)
					if i & (1 << line):
						painter.draw_line(mark - across * 10, mark + across * 10, ink, 2, true)
					else:
						painter.draw_line(mark - across * 10, mark - across * 3, ink, 2, true)
						painter.draw_line(mark + across * 3, mark + across * 10, ink, 2, true)
				var arrow := point + ray * edge * (.60 - age * .32)
				painter.draw_polyline(PackedVector2Array([arrow + ray * 9 - across * 6, arrow, arrow + ray * 9 + across * 6]), Color("a5d5ff", alpha), 2, true)
			octagon.append(octagon[0])
			painter.draw_polyline(octagon, Color("a2b4fb", alpha), 3.2, true)
		"shield":
			for i in 6:
				var a := angle + i * TAU / 6
				var left := point + Vector2.from_angle(a - .40) * radius_now
				var right := point + Vector2.from_angle(a + .40) * radius_now
				var face := point + Vector2.from_angle(a) * radius_now * .89
				painter.draw_polyline(PackedVector2Array([left, face, right]), Color("bce3ca", alpha), 5.0, true)
			painter.draw_arc(point, radius_now * .63, 0, TAU, 32, Color(STEEL, alpha * .54), 2, true)
		"draw_slash":
			for side in [-1, 1]:
				var tip := point + Vector2(0, -33) - direction * radius_now * .46
				thrust(painter, tip, angle + side * .44, radius_now * 1.2, 11, STEEL if side == 1 else SILVER, alpha)
			crescent(painter, point + Vector2(0, -28), angle + .65, radius_now * .92, 1.17, 11, STEEL, alpha * .70)
		"medicine":
			for i in 2:
				painter.draw_arc(point, radius_now * (.65 + i * .31), 0, TAU, 48, Color("8ce8bb", alpha * (.62 - i * .16)), 3.0, true)
			for i in 7:
				var ray := Vector2.from_angle(i * TAU / 7)
				var leaf := point + ray * radius_now * .65 + Vector2(0, -10 - age * 29)
				painter.draw_line(leaf + Vector2(-6, 0), leaf + Vector2(6, 0), Color("bcffd1", alpha), 2, true)
				painter.draw_line(leaf + Vector2(0, -6), leaf + Vector2(0, 6), Color("bcffd1", alpha), 2, true)
