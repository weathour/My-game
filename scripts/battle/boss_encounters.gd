extends RefCounted
## Authored signature geometry and the hazards left behind by confirmed releases.
const SPACE := preload("res://scripts/battle/battle_space.gd")
const GEOMETRY := preload("res://scripts/battle/enemy_geometry.gd")
const HURTBOX := preload("res://scripts/battle/player_hurtbox.gd")
const PATTERNS := preload("res://scripts/battle/projectile_patterns.gd")
const FISSURE_ARM_LENGTH := 625.0

static func collaborator_spawn(enemy: RefCounted, geometry: Dictionary) -> Dictionary:
	var profile: Dictionary = enemy.params.collaborator_profiles[geometry.collaborator]
	return {"definition_id":geometry.collaborator, "position":enemy.position + Vector2(80, -50), "parent_id":enemy.id,
		"lifetime":geometry.collaboration_lifetime, "visual_id":profile.visual_ids[enemy.form_index],
		"body_height":profile.body_heights[enemy.form_index]}

static func warning(enemy: RefCounted, action: Dictionary, actor: Vector2, bounds: Rect2,
		solids: Dictionary, props: RefCounted, previous: Dictionary = {}) -> Dictionary:
	if action.action == "collaboration":
		var partners: Array = enemy.params.collaborators
		action.collaborator = partners[int(enemy.params.get("collaboration_index", 0)) % partners.size()]
		action.shape = enemy.params.collaborator_profiles[action.collaborator].shape
	var g := GEOMETRY.descriptor(enemy, action, actor, bounds)
	var beat := int(action.get("beat", 0))
	g.beat = beat
	if action.action in ["slam", "charge"] and action.get("major", false) \
			and enemy.params.has("major_breaks_pillars_from_form"):
		g.breaks_pillars = enemy.form_index >= int(enemy.params.major_breaks_pillars_from_form)
	g.vfx = str(action.get("vfx", ""))
	g.warning_lead = float(action.get("warning_lead", g.total))
	if action.has("secondary_pattern") or (action.action == "fan" and action.id != "soul_wisp"):
		PATTERNS.preview_volley(g, action, solids)
	match str(action.id):
		"eave_rows", "ferry_wake":
			if beat == 0:
				_parallel_rows(g, bounds, 110.0 if action.id == "eave_rows" else 149.0)
			else:
				# The centre cut always falls between the two locked wakes.
				g.origin = previous.origin
				g.direction = previous.direction
				g.length = GEOMETRY.bounded_ray_length(g.origin, g.direction, action.length, 0, bounds)
		"flag_charge", "sluice_rush", "merlon_rush":
			if beat > 0: _charge_aftermath(g, previous, bounds)
		"seal_stamp", "lock_left", "lock_right":
			g.origin = HURTBOX.center(actor)
			g.parts = []
			if action.id == "lock_left":
				for offset in [-116, 116]:
					_bar(g, g.origin + Vector2(offset, 0), Vector2.DOWN, g.length * .5, bounds)
			else:
				_bar(g, g.origin, Vector2.RIGHT, g.length * .5, bounds)
				if action.id == "seal_stamp":
					_bar(g, g.origin, Vector2.DOWN, g.length * .5, bounds)
		"forge_hammer":
			if beat > 0:
				g.origin = previous.origin
				g.parts = []
				for index in 6:
					var spot := Vector2(g.origin) + Vector2(previous.direction).rotated(index * TAU / 6) * 249.0
					if bounds.has_point(spot): g.parts.append({"shape":"disc", "origin":spot, "radius":g.radius})
		"umbrella_eyes":
			_umbrella_pots(g, bounds)
		"hunter_aim":
			var tip: Vector2 = g.origin + g.direction * g.length
			var contact := SPACE.obstacle_contact(g.origin, tip, action.hit_radius, solids, true)
			if not contact.is_empty(): g.length *= contact.fraction
		"beast_leap":
			if beat > 0: _parallel_rows(g, bounds, 112.0)
		"rider_return", "leopard_return":
			if beat > 0:
				g.direction = -Vector2(previous.direction)
				g.length = GEOMETRY.bounded_ray_length(g.origin, g.direction,
					Vector2(previous.origin).distance_to(g.origin), enemy.radius, bounds)
		"tiger_trample":
			g.parts = []
			for i in 3:
				_bar(g, g.origin, Vector2(g.direction).rotated(i * PI / 3), g.length, bounds)
		"human_formation", "war_formation":
			var profile: Dictionary = enemy.params.collaborator_profiles[action.collaborator]
			g.collaborator = action.collaborator
			g.collaborator_role = profile.role
			g.collaboration_lifetime = float(g.total) + float(g.recovery)
			g.impact_delay = float(action.impact_delay) if g.shape == "marker" else 0.0
			if g.shape == "marker":
				g.vfx = "ground_slam"
			elif enemy.form_index > 0 and profile.has("war_row_spacing"):
				g.shape = "union"
				g.vfx = "formation"
				_parallel_rows(g, bounds, float(profile.war_row_spacing), true)
		"plague_lanterns":
			var sites: Array = props.plague_sites(enemy, actor, bounds, solids) if props != null else []
			g.sites = sites
			g.parts = []
			for point: Vector2 in sites: g.parts.append({"shape":"marker", "origin":point, "radius":34.0})
		"lantern_wall":
			g.hit_on_release = false # Contact is sampled along the moving walls.
			g.parts = _wall_rows(actor, bounds, enemy.plague_lanterns)
		"soul_wisp":
			g.origin = enemy.position + Vector2(0, -64)
			g.direction = Vector2(g.origin).direction_to(HURTBOX.center(actor))
		"stele_sweep", "halberd_triple":
			var advance := float(action.get("advance", 0.0))
			if advance > 0:
				var end: Vector2 = enemy.position + Vector2(g.direction).rotated(-float(action.get("aim_offset", 0))) * advance
				var contact := SPACE.motion_contact(enemy.position, end, enemy.radius, solids, bounds)
				if not contact.is_empty(): end = Vector2(contact.position).move_toward(enemy.position, SPACE.CONTACT_GAP)
				_advance_at_end(g, enemy.position, end, float(action.advance_time))
		"halberd_anchor":
			if beat == 0:
				g.origin = SPACE.open_point(g.origin, enemy.radius + 10.0, solids, bounds)
				g.throw_from = enemy.position - Vector2(0, enemy.body_height * .81)
				g.planted_time = float(action.followups[0].windup)
			else:
				g.trace_advance = true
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
				# Prefer the open flank at a wall. Clamping a blocked flank
				# onto the first ray would turn the pincer into a second rush.
				var behind := HURTBOX.center(actor) - Vector2(g.direction) * 185.0
				var inset: Vector2 = Vector2.ONE * (enemy.radius + 8.0)
				var first := SPACE.clamp_point(behind + side * 260.0, inset, bounds)
				var opposite := SPACE.clamp_point(behind - side * 260.0, inset, bounds)
				var separation := absf((first - HURTBOX.center(actor)).dot(side))
				g.phantom_origin = opposite if absf((opposite - HURTBOX.center(actor)).dot(side)) > separation + 1.0 else first
			else:
				g.phantom = true
				g.origin = previous.phantom_origin
				g.direction = Vector2(g.origin).direction_to(HURTBOX.center(actor))
				if Vector2(g.direction).is_zero_approx(): g.direction = -Vector2(previous.direction)
				g.length = GEOMETRY.bounded_ray_length(g.origin, g.direction, float(action.length), enemy.radius, bounds)
		"sky_halberd_array":
			if beat == 0: _sky_drop_warnings(g, action, actor, bounds)
			else:
				g.origin = previous.array_center
				g.parts = []
				for point: Vector2 in previous.sites: g.parts.append({"shape":"disc", "origin":point, "radius":g.radius})
				g.warning_lead = float(action.charge_time)
	return g

# All multi-part attacks share a single contact check. Clip the ray itself
# instead of clamping its endpoints independently and rotating the warning.
static func _bar(g: Dictionary, point: Vector2, heading: Vector2, reach: float, bounds: Rect2) -> void:
	if not bounds.has_point(point): return
	var back := GEOMETRY.bounded_ray_length(point, -heading, reach, 0, bounds)
	var forward := GEOMETRY.bounded_ray_length(point, heading, reach, 0, bounds)
	g.parts.append({"shape":"line", "origin":point - heading * back, "direction":heading,
		"length":back + forward, "half_width":g.half_width})

static func _parallel_rows(g: Dictionary, bounds: Rect2, spacing: float, include_center := false) -> void:
	var side := Vector2(g.direction).orthogonal()
	g.parts = []
	for index in [-1, 0, 1]:
		if index == 0 and not include_center: continue
		var start: Vector2 = g.origin + side * spacing * float(index)
		# A side row may enter the arena even if its near end is outside.
		var end: Vector2 = start + g.direction * g.length
		if not bounds.has_point(start):
			var entry := SPACE.box_entry(start, end, bounds)
			if entry.is_empty(): continue
			start = start.lerp(end, entry.fraction)
		g.parts.append({"shape":"line", "origin":start, "direction":g.direction,
			"length":GEOMETRY.bounded_ray_length(start, g.direction, start.distance_to(end), 0, bounds),
			"half_width":g.half_width})

	# If both flanks fall outside the same corner, narrow the formation
	# once. Keep a full 36-unit centre lane, even for the widest row.
	var minimum := float(g.half_width) + 18.0
	if g.parts.is_empty() and spacing > minimum:
		_parallel_rows(g, bounds, minimum, include_center)

static func _charge_aftermath(g: Dictionary, previous: Dictionary, bounds: Rect2) -> void:
	var heading := -Vector2(previous.direction)
	var distance := Vector2(g.origin).distance_to(previous.origin)
	g.direction = heading
	g.parts = []
	match str(g.move_id):
		"flag_charge":
			for angle in [-.58, 0.0, .58]:
				var ray := heading.rotated(angle)
				g.parts.append({"shape":"line", "origin":g.origin, "direction":ray,
					"length":GEOMETRY.bounded_ray_length(g.origin, ray, g.length, 0, bounds), "half_width":g.half_width})
		"sluice_rush":
			var bite: Vector2 = g.origin + heading * minf(distance * .5, g.length * .5)
			for angle in [-.43, .43]:
				_bar(g, bite, heading.rotated(angle), g.length * .5, bounds)
		"merlon_rush":
			# Cover can shorten a rush. Do not plant bricks beyond the stop.
			var count := clampi(floori(distance / 221.0), 1, 5)
			for i in count:
				var spot := Vector2(g.origin).lerp(previous.origin, (i + .5) / count)
				g.parts.append({"shape":"disc", "origin":spot, "radius":g.radius})

static func _umbrella_pots(g: Dictionary, bounds: Rect2) -> void:
	var side := Vector2(g.direction).orthogonal()
	var template := g.duplicate()
	g.extra_markers = []
	for i in [-1, 1, -2, 2]:
		var spot: Vector2 = g.origin + side * (i * 222.0) + Vector2(g.direction) * (i * i * 52.0)
		if not bounds.has_point(spot): continue
		var marker := template.duplicate()
		marker.origin = spot
		marker.kind = "pot_marker"
		marker.remaining = float(g.total) + absi(i) * .36
		marker.total = marker.remaining
		marker.warning_lead = marker.remaining
		g.extra_markers.append(marker)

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
		next.windup = geometry.planted_time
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
				"remaining":g.planted_time, "total":g.planted_time, "until":.35, "interval":.41})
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
	return {"owner_id":g.owner_id, "action_id":g.action_id, "move_id":g.move_id, "vfx":g.get("vfx", ""),
		"sound_definition_id":g.sound_definition_id, "sound_form_index":g.sound_form_index,
		"sound_major":g.sound_major, "visual_id":g.visual_id, "action_serial":g.action_serial}

static func _advance_at_end(g: Dictionary, start: Vector2, finish: Vector2, time: float) -> void:
	g.origin = finish
	g.advance_from = start
	g.advance_time = time

static func _wall_rows(actor: Vector2, bounds: Rect2, lamps: int = 2) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var target := HURTBOX.center(actor)
	var sweep := 1.0 if target.x >= bounds.get_center().x else -1.0
	var x := clampf(target.x - sweep * 342.0, bounds.position.x + 320.0, bounds.end.x - 320.0)
	var top := bounds.position.y + 27.0
	var bottom := bounds.end.y - 85.0
	var width := 30.0
	# Cutting each tether also widens both lanes on the next cast. Existing
	# moving rows retain their committed geometry when a lamp breaks mid-sweep.
	var opening := 79.0 + 12.0 * clampi(2 - lamps, 0, 2)
	var inset := maxf(219.0, opening + 92.0 + width + 1.0)
	var middle := clampf(target.y, top + inset, bottom - inset)
	for index in 2:
		var center := Vector2(x - sweep * index * 282.0, middle + (-92.0 if index == 0 else 92.0))
		var low := center.y - opening
		var high := center.y + opening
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
