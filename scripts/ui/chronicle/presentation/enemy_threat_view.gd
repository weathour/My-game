extends RefCounted
## Uses the simulation descriptor exactly. Radius never derives from body art or rank.
static func outline(g: Dictionary) -> PackedVector2Array:
	var points := PackedVector2Array()
	var center: Vector2 = g.get("origin", Vector2.ZERO)
	var direction: Vector2 = g.get("direction", Vector2.RIGHT)
	var radius := float(g.get("radius", 60))
	var angle := direction.angle()
	match str(g.get("shape", "disc")):
		"line":
			# Collision is a capsule, including round ends.
			var width := float(g.get("half_width", 18))
			var end := center + direction * float(g.get("length", 240))
			for i in 17: points.append(end + Vector2.from_angle(angle - PI / 2 + PI * i / 16) * width)
			for i in 17: points.append(center + Vector2.from_angle(angle + PI / 2 + PI * i / 16) * width)
		"sector", "fan":
			points.append(center)
			var spread := float(g.get("spread", 1.4))
			for i in 49: points.append(center + Vector2.from_angle(angle - spread * .5 + spread * i / 48) * radius)
		"ring_gap":
			var gap := float(g.get("gap_width", 1.2))
			var start := float(g.get("gap_angle", angle)) + gap * .5
			var sweep := TAU - gap
			for i in 65: points.append(center + Vector2.from_angle(start + sweep * i / 64) * radius)
			var inner := float(g.get("inner_radius", 0))
			if inner > 0:
				for i in 65: points.append(center + Vector2.from_angle(start + sweep * (64 - i) / 64) * inner)
			else: points.append(center)
		_:
			for i in 64: points.append(center + Vector2.from_angle(TAU * i / 64) * radius)
	return points

## Ordinary visible bullets describe their danger with their own cores. Only a
## deliberately aimed fast shot asks for a line; ground and melee areas stay exact.
static func warning_policy(g: Dictionary) -> String:
	var configured := str(g.get("warning_policy", ""))
	if configured in ["area", "aim", "none"]: return configured
	return "none" if str(g.get("action_id", "")) in ["shot", "fan"] else "area"

static func is_area_impact(g: Dictionary) -> bool:
	return not g.is_empty() and not bool(g.get("projectile_only", false)) and warning_policy(g) == "area" and float(g.get("damage", 1)) > 0

static func outlines(g: Dictionary) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	if g.get("shape", "") != "union":
		result.append(outline(g))
	else:
		for part: Dictionary in g.get("parts", []): result.append_array(outlines(part))
	return result

static func visible(g: Dictionary) -> bool:
	if g.get("phase", "") == "tell" and float(g.get("remaining", 0.0)) > float(g.get("warning_lead", INF)) + .00001:
		return false
	return warning_policy(g) != "none"

## Conservative bounds of the exact outline. Sectors and gaps use their full
## enclosing disc so clipped edges and off-screen origins remain visible.
static func outline_bounds(g: Dictionary) -> Rect2:
	var center: Vector2 = g.get("origin", Vector2.ZERO)
	if g.get("shape", "") == "union":
		var parts: Array = g.get("parts", [])
		var bounds := Rect2(center, Vector2.ZERO)
		if not parts.is_empty(): bounds = outline_bounds(parts[0])
		for index in range(1, parts.size()): bounds = bounds.merge(outline_bounds(parts[index]))
		return bounds
	if g.get("shape", "disc") == "line":
		var direction: Vector2 = g.get("direction", Vector2.RIGHT)
		var end := center + direction * float(g.get("length", 240))
		return Rect2(center, Vector2.ZERO).expand(end).grow(absf(float(g.get("half_width", 18))))
	var radius := absf(float(g.get("radius", 60)))
	if g.get("shape", "disc") == "ring_gap": radius = maxf(radius, float(g.get("inner_radius", 0)))
	return Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2)

static func draw(painter: CanvasItem, g: Dictionary, active: bool, world_scale: float, visible_world: Rect2) -> void:
	var policy := warning_policy(g)
	if not visible(g): return
	var phase := str(g.get("phase", "active" if active else "tell"))
	var total := minf(float(g.get("total", 1)), float(g.get("warning_lead", INF)))
	var amount := clampf(1 - float(g.get("remaining", 0)) / maxf(.001, total), 0, 1)
	var supportive: bool = str(g.get("action_id", "")) in ["heal", "command", "summon"]
	var color := Color("9dccb4") if supportive else Color("ffc075") if phase == "tell" else Color("ff7759")
	match str(g.get("kind", g.get("vfx", ""))):
		"plague_tether":
			color = Color("91eeb7", .55 if float(g.get("arming", 0)) > 0 else .92)
		"lantern_wall": color = Color("a9e5b8") if phase == "tell" else Color("b7e9b3")
		"ground_fissure": color = Color("ed705f")
		"sky_detonation": color = Color("ffd191")
	var center: Vector2 = g.get("origin", Vector2.ZERO)
	var stroke := 1.5 / maxf(.25, world_scale)
	if policy == "aim":
		if phase != "tell": return
		var direction: Vector2 = g.get("direction", Vector2.RIGHT)
		var reach := float(g.get("length", 0)) if str(g.get("shape", "")) == "line" else float(g.get("radius", 400))
		var end := center + direction * reach
		if not visible_world.intersects(Rect2(center, Vector2.ZERO).expand(end).grow(direction.length() * 11.0 + 3.0 * stroke)): return
		painter.draw_line(center, end, Color("1c1313", .75), stroke * 2.4, true)
		painter.draw_line(center, end, Color(color, .72), stroke, true)
		var tip := center + direction * minf(reach, 34.0)
		painter.draw_polyline(PackedVector2Array([tip - direction.rotated(-.55) * 11, tip, tip - direction.rotated(.55) * 11]), color, stroke, true)
		return
	var bounds := outline_bounds(g)
	if phase == "tell": bounds = bounds.merge(Rect2(center - Vector2.ONE * 9, Vector2.ONE * 18))
	if not visible_world.intersects(bounds.grow(3.0 * stroke)): return
	_draw_area(painter, g, color, stroke, phase == "tell", amount, visible_world)

static func _draw_area(painter: CanvasItem, g: Dictionary, color: Color, stroke: float, telling: bool,
		amount: float, visible_world: Rect2) -> void:
	if g.get("shape", "") == "union":
		for part: Dictionary in g.get("parts", []):
			if visible_world.intersects(outline_bounds(part).grow(stroke * 3)):
				_draw_area(painter, part, color, stroke, telling, amount, visible_world)
		return
	var center: Vector2 = g.get("origin", Vector2.ZERO)
	if g.get("shape", "") == "ring":
		var radius := float(g.radius)
		var inner := float(g.inner_radius)
		painter.draw_arc(center, (radius + inner) * .5, 0, TAU, 64, Color(color, .11), radius - inner, true)
		for edge in [inner, radius]:
			painter.draw_arc(center, edge, 0, TAU, 64, Color("20141b", .84), stroke * 2.5, true)
			painter.draw_arc(center, edge, 0, TAU, 64, color, stroke, true)
		return
	var points := outline(g)
	if points.size() < 3: return
	# Danger edges outrank decoration. Low-opacity interiors leave overlapping
	# patterns, the controlled dot and solid projectiles readable at high density.
	painter.draw_colored_polygon(points, Color(color, color.a * (.035 + .035 * amount if telling else .075)))
	var closed := points.duplicate()
	closed.append(points[0])
	painter.draw_polyline(closed, Color("21181b", .70), stroke * 2.5, true)
	painter.draw_polyline(closed, Color(color, color.a * .92), stroke, true)
	if telling and g.get("shape", "") != "line":
		painter.draw_arc(center, 9, -PI / 2, -PI / 2 + TAU * amount, 20, color, stroke, true)
