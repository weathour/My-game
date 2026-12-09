extends RefCounted
## Authored signature geometry and the hazards left behind by confirmed releases.
const SPACE := preload("res://scripts/battle/battle_space.gd")
const GEOMETRY := preload("res://scripts/battle/enemy_geometry.gd")
const HURTBOX := preload("res://scripts/battle/player_hurtbox.gd")
const FISSURE_ARM_LENGTH := 625.0

static func warning(enemy: RefCounted, action: Dictionary, actor: Vector2, bounds: Rect2,
		solids: Dictionary, props: RefCounted, previous: Dictionary = {}) -> Dictionary:
	var g := GEOMETRY.descriptor(enemy, action, actor, bounds)
	var beat := int(action.get("beat", 0))
	g.beat = beat
	g.vfx = str(action.get("vfx", ""))
	g.warning_lead = float(action.get("warning_lead", g.total))
	match str(action.id):
		"plague_lanterns":
			var sites: Array = props.plague_sites(enemy, actor, bounds, solids) if props != null else []
			g.sites = sites
			g.parts = []
			for point: Vector2 in sites: g.parts.append({"shape":"marker", "origin":point, "radius":34.0})
		"lantern_wall":
			g.parts = _wall_rows(actor, bounds)
		"soul_wisp":
			g.origin = enemy.position + Vector2(0, -64)
			g.direction = Vector2(g.origin).direction_to(HURTBOX.center(actor))
		"halberd_triple":
			var advance := float(action.get("advance", 0.0))
			if advance > 0:
				var end: Vector2 = enemy.position + Vector2(g.direction).rotated(-float(action.aim_offset)) * advance
				var contact := SPACE.motion_contact(enemy.position, end, enemy.radius, solids, bounds)
				if not contact.is_empty(): end = Vector2(contact.position).move_toward(enemy.position, SPACE.CONTACT_GAP)
				_advance_at_end(g, enemy.position, end, float(action.advance_time))
		"halberd_anchor":
			if beat == 0:
				g.origin = SPACE.open_point(g.origin, enemy.radius + 10.0, solids, bounds)
				g.throw_from = enemy.position - Vector2(0, enemy.body_height * .81)
			else:
				_advance_at_end(g, enemy.position, previous.origin, float(action.advance_time))
		"cross_fissure":
			g.origin = SPACE.clamp_point(HURTBOX.center(actor), Vector2.ONE * 95.0, bounds)
			var court := SPACE.courtyard_floor(bounds)
			# Leave room for the stroked outline outside the collision capsule.
			var strike_bounds := court.grow(-8.0)
			g.court_floor = court
			g.parts = []
			for angle in [-.68, .68]:
				var heading := Vector2.from_angle(angle)
				var back := GEOMETRY.bounded_ray_length(g.origin, -heading, FISSURE_ARM_LENGTH, g.half_width, strike_bounds)
				var forward := GEOMETRY.bounded_ray_length(g.origin, heading, FISSURE_ARM_LENGTH, g.half_width, strike_bounds)
				g.parts.append({"shape":"line", "origin":g.origin - heading * back, "direction":heading,
					"length":back + forward, "half_width":g.half_width})
		"phantom_pincer":
			if beat == 0:
				var side := Vector2(g.direction).orthogonal()
				var start := HURTBOX.center(actor) - Vector2(g.direction) * 185.0 + side * 260.0
				g.phantom_origin = SPACE.clamp_point(start, Vector2.ONE * (enemy.radius + 8.0), bounds)
			else:
				g.phantom = true
				g.origin = previous.phantom_origin
				g.direction = Vector2(g.origin).direction_to(HURTBOX.center(actor))
				if Vector2(g.direction).is_zero_approx(): g.direction = Vector2(g.origin).direction_to(enemy.position)
				g.length = GEOMETRY.bounded_ray_length(g.origin, g.direction, float(action.length), enemy.radius, bounds)
		"sky_halberd_array":
			if beat == 0: _sky_drop_warnings(g, action, actor, bounds)
			else:
				g.origin = previous.array_center
				g.parts = []
				for point: Vector2 in previous.sites: g.parts.append({"shape":"disc", "origin":point, "radius":g.radius})
				g.warning_lead = float(action.charge_time)
	return g

static func followup(action: Dictionary, geometry: Dictionary) -> Dictionary:
	var steps: Array = action.get("followups", [])
	var beat := int(action.get("beat", 0)) + 1
	if beat > steps.size(): return {}
	# Followups inherit the opening definition, so the third strike cannot
	# accidentally reuse the advance or shape overrides of the second.
	var opening: Dictionary = action.get("opening", action)
	var next := opening.duplicate()
	next.merge(steps[beat - 1], true)
	next.opening = opening
	next.beat = beat
	if str(next.id) == "sky_halberd_array":
		next.windup = (geometry.sites.size() - 1) * float(next.plant_interval) + float(next.charge_time)
	return next

static func lasting_hazards(enemy: RefCounted, g: Dictionary, hazards: Array, bounds: Rect2) -> void:
	match str(g.move_id):
		"lantern_wall":
			for row: Dictionary in g.parts:
				var wall := row.duplicate(true)
				wall.merge(_provenance(g), true)
				wall.kind = "lantern_wall"
				wall.phase = "active"
				wall.damage = float(g.damage) * (1.0 + .12 * enemy.plague_lanterns)
				var edge := bounds.end.x - 35.0 if wall.sweep > 0 else bounds.position.x + 35.0
				wall.velocity = Vector2(wall.sweep * 302.0, 0)
				wall.total = absf(edge - wall.origin.x) / 302.0
				wall.remaining = wall.total
				wall.until = 0.0
				wall.interval = .64
				wall.continuous = true
				hazards.append(wall)
		"halberd_anchor":
			if int(g.beat) != 0:
				remove_held(hazards, enemy.id)
				return
			var ring := _provenance(g)
			ring.merge({"kind":"planted_halberd", "phase":"active", "shape":"ring", "origin":g.origin,
				"radius":133.0, "inner_radius":47.0, "held":true, "damage":enemy.damage * .48,
				"remaining":1.8, "total":1.8, "until":.35, "interval":.41})
			hazards.append(ring)
		"cross_fissure":
			for part: Dictionary in g.parts:
				var fissure := part.duplicate()
				fissure.merge(_provenance(g), true)
				fissure.court_floor = g.court_floor
				fissure.merge({"kind":"ground_fissure", "phase":"active", "continuous":true,
					"damage":enemy.damage * .47, "remaining":3.5, "total":3.5, "until":.38, "interval":.62})
				hazards.append(fissure)
		"sky_halberd_array":
			if int(g.beat) == 0: hazards.append(planted_sky_halberd(g))
			else: remove_held(hazards, enemy.id)

static func planted_sky_halberd(g: Dictionary) -> Dictionary:
	var plant := _provenance(g)
	plant.merge({"kind":"sky_halberd", "phase":"active", "origin":g.origin, "shape":"disc",
		"radius":g.radius, "damage":0.0, "remaining":g.planted_time, "total":g.planted_time,
		"until":INF, "interval":INF, "held":true, "warning_policy":"none", "marker_index":g.marker_index})
	return plant

static func remove_held(hazards: Array, owner_id: int) -> void:
	for index in range(hazards.size() - 1, -1, -1):
		if hazards[index].owner_id == owner_id and bool(hazards[index].get("held", false)):
			hazards.remove_at(index)

static func _provenance(g: Dictionary) -> Dictionary:
	return {"owner_id":g.owner_id, "action_id":g.action_id, "move_id":g.move_id, "vfx":g.vfx,
		"sound_definition_id":g.sound_definition_id, "sound_form_index":g.sound_form_index,
		"sound_major":g.sound_major, "visual_id":g.visual_id, "action_serial":g.action_serial}

static func _advance_at_end(g: Dictionary, start: Vector2, finish: Vector2, time: float) -> void:
	g.origin = finish
	g.advance_from = start
	g.advance_time = time

static func _wall_rows(actor: Vector2, bounds: Rect2) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var target := HURTBOX.center(actor)
	var sweep := 1.0 if target.x >= bounds.get_center().x else -1.0
	var x := clampf(target.x - sweep * 342.0, bounds.position.x + 320.0, bounds.end.x - 320.0)
	var top := bounds.position.y + 27.0
	var bottom := bounds.end.y - 85.0
	var width := 30.0
	var middle := clampf(target.y, top + 219.0, bottom - 219.0)
	for index in 2:
		var center := Vector2(x - sweep * index * 282.0, middle + (-92.0 if index == 0 else 92.0))
		var low := center.y - 79.0
		var high := center.y + 79.0
		rows.append({"shape":"union", "origin":center, "gap_low":low, "gap_high":high, "sweep":sweep,
			"row":index, "parts":[
				{"shape":"line", "origin":Vector2(center.x, top), "direction":Vector2.DOWN,
					"length":low - width - top, "half_width":width},
				{"shape":"line", "origin":Vector2(center.x, high + width), "direction":Vector2.DOWN,
					"length":bottom - (high + width), "half_width":width}
			]})
	return rows

static func _sky_drop_warnings(g: Dictionary, action: Dictionary, actor: Vector2, bounds: Rect2) -> void:
	var margin := Vector2(444.0, 403.0).min(bounds.size * .48)
	var center := SPACE.clamp_point(HURTBOX.center(actor), margin, bounds)
	var offsets := [Vector2.ZERO, Vector2(-272, -144), Vector2(268, 155), Vector2(252, -162), Vector2(-255, 164)]
	var sites: Array[Vector2] = []
	var scale := minf(1.0, minf(bounds.size.x / 980.0, bounds.size.y / 845.0))
	for offset: Vector2 in offsets: sites.append(center + offset * scale)
	g.array_center = center
	g.sites = sites
	g.origin = sites[0]
	g.marker_index = 0
	g.planted_time = (sites.size() - 1) * float(action.plant_interval) + float(action.charge_time)
	var template := g.duplicate()
	g.extra_markers = []
	for index in range(1, sites.size()):
		var marker := template.duplicate()
		marker.erase("sites")
		marker.origin = sites[index]
		marker.marker_index = index
		marker.remaining = float(g.total) + index * float(action.plant_interval)
		marker.total = marker.remaining
		marker.warning_lead = marker.total
		marker.planted_time = float(g.planted_time) - index * float(action.plant_interval)
		marker.kind = "sky_plant"
		marker.held = true
		g.extra_markers.append(marker)
