extends RefCounted
## View-only framing. The simulation's geometry supplies both danger and escape tests.
const SPACE := preload("res://scripts/battle/battle_space.gd")
const HURTBOX := preload("res://scripts/battle/player_hurtbox.gd")
const GEOMETRY := preload("res://scripts/battle/enemy_geometry.gd")
const THREATS := preload("res://scripts/ui/chronicle/presentation/enemy_threat_view.gd")
const IMPACTS := preload("res://scripts/ui/chronicle/battle/battle_impacts.gd")
const MIN_ZOOM := .60
const MIN_CROSS_SCALE := .22
const MAX_ZOOM := 1.0
const ZOOM_HOLD := 1.8
const WIDEN_RATE := 1.25
const RETURN_RATE := .16
const MAX_OWNER_HOPS := 8
const IMPACT_DURATION := .13
const SHAKE_INTERVAL := .50
const MAX_SHAKE := 2.6
const MAX_RUMBLE := 1.8
const TRAUMA_DECAY := 4.0
const BOSS_TRAUMA := {
	"lantern_wall":0.0, "sky_halberd":.05, "sky_detonation":.38, "charge_end":.18, "overhead":.22,
}
var center := Vector2.ZERO
var zoom := 1.0
var scale := 1.0
var origin := Vector2.ZERO
var base_origin := Vector2.ZERO
var bounds := Rect2()
var safe_screen := Rect2()
var requested_bounds := Rect2()
var focus_bounds := Rect2()
var safe_route := PackedVector2Array()
var escape_valid := false
var escape_needed := false
var initialized := false
var clock := 0.0
var trauma := 0.0
var shake := Vector2.ZERO
var impact_direction := Vector2.ZERO
var impact_pixels := 0.0
var impact_clock := 0.0
var shake_cooldown_until := -INF
var accepted_strength := 0.0
var mode := "follow"
var terminal_point := Vector2.ZERO
var terminal_remaining := 0.0
var held_zoom := 1.0
var hold_until := 0.0
var comfort_zoom := 1.0
var comfort_boss_id := -1
var intro_push := 0.0
var arena_bounds := SPACE.BOUNDS
var route_solids: Dictionary = {}
var hud_obstacles: Array[Rect2] = []
var visual_bounds: Dictionary = {}
var framed_dimensions := Vector2.ZERO
var framed_safe_screen := Rect2()
var follow_anchor := Vector2.ZERO
var framed_hud_obstacles: Array[Rect2] = []
var _escape_inputs_valid := false
var _escape_player := Vector2.ZERO
var _escape_speed := 0.0
var _escape_frame_hint := Vector2.ZERO
var _escape_dangers: Array[Dictionary] = []
var _escape_active: Array[Dictionary] = []
var _escape_result: Dictionary = {}
var _escape_arena := Rect2()
var _escape_solid_hash := 0

func reset() -> void:
	initialized = false
	zoom = MAX_ZOOM
	trauma = 0.0
	shake = Vector2.ZERO
	impact_pixels = 0.0
	impact_clock = 0.0
	shake_cooldown_until = -INF
	accepted_strength = 0.0
	safe_route.clear()
	escape_valid = false
	escape_needed = false
	mode = "follow"
	terminal_remaining = 0.0
	intro_push = 0.0
	held_zoom = 1.0
	hold_until = 0.0
	comfort_zoom = 1.0
	comfort_boss_id = -1
	framed_dimensions = Vector2.ZERO
	framed_safe_screen = Rect2()
	framed_hud_obstacles.clear()
	_escape_inputs_valid = false
	_escape_dangers.clear()
	_escape_active.clear()
	_escape_result.clear()

func consume(events: Array, reduced_motion: bool = false) -> void:
	var strongest := 0.0
	var direction := Vector2.ZERO
	var pixels_for_peak := 0.0
	var trauma_for_peak := 0.0
	for event in events:
		var pixels := IMPACTS.shake_strength(event)
		var beat_trauma := 0.0
		var aim: Vector2 = event.get("direction", Vector2.UP)
		match str(event.get("kind", "")):
			"boss_impact":
				# Sustained firing must not shake the view while threading bullet gaps.
				var geometry: Dictionary = event.get("geometry", {})
				if THREATS.is_area_impact(geometry):
					beat_trauma = float(BOSS_TRAUMA.get(geometry.get("vfx", ""), .16))
					pixels = 1.0 if beat_trauma >= .26 else 0.0
					aim = geometry.get("direction", aim)
			"boss_phase":
				beat_trauma = .34
				pixels = 1.0
			"boss_defeated":
				beat_trauma = .42
				pixels = 1.1
				terminal_point = event.get("position", Vector2.ZERO)
				terminal_remaining = .48
		var strength := pixels + _rumble(beat_trauma)
		if strength > strongest:
			strongest = strength
			direction = aim
			pixels_for_peak = pixels
			trauma_for_peak = beat_trauma
	if reduced_motion or strongest <= 0.0: return
	if (impact_clock == INF or clock < shake_cooldown_until) and strongest <= accepted_strength: return
	accepted_strength = strongest
	impact_direction = Vector2.UP if direction.is_zero_approx() else direction.normalized()
	impact_pixels = pixels_for_peak
	trauma = trauma_for_peak
	# Start the impulse and its cooldown on the first projection that can show it.
	impact_clock = INF

static func _rumble(amount: float) -> float:
	return minf(MAX_RUMBLE, amount * 4.25)

func update(battle: RefCounted, dimensions: Vector2, delta: float, reduced_motion: bool, top: float = 82.0, bottom: float = 150.0) -> void:
	if dimensions.x <= 1 or dimensions.y <= 1: return
	var base_scale := minf(dimensions.x / 1280.0, dimensions.y / 720.0)
	var next_safe_screen := Rect2(Vector2(32 * base_scale, top), Vector2(dimensions.x - 64 * base_scale, maxf(160 * base_scale, dimensions.y - top - bottom)))
	var layout_changed := dimensions != framed_dimensions or next_safe_screen != framed_safe_screen or hud_obstacles != framed_hud_obstacles
	if reduced_motion:
		impact_pixels = 0.0
		impact_clock = 0.0
		trauma = 0.0
		accepted_strength = 0.0
		shake_cooldown_until = -INF
		shake = Vector2.ZERO
		origin = base_origin
	if battle.paused and initialized and not layout_changed: return
	arena_bounds = battle.arena_bounds
	route_solids = battle.solid_obstacles
	var paused_reframe: bool = battle.paused
	# A paused resize is a projection update, never a presentation-time tick.
	var step_delta := 0.0 if paused_reframe else maxf(0, delta)
	clock += step_delta
	if not paused_reframe:
		if impact_clock == INF:
			impact_clock = clock
			shake_cooldown_until = clock + SHAKE_INTERVAL
		else:
			trauma = maxf(0, trauma - step_delta * TRAUMA_DECAY)
	terminal_remaining = maxf(0, terminal_remaining - step_delta)
	# Preserve the approved 32.4px body floor (72 world px * .45 screen scale).
	# Larger windows may widen further without making the controlled body smaller.
	var minimum_zoom := minf(MIN_ZOOM, .45 / base_scale)
	safe_screen = next_safe_screen
	var player: Vector2 = battle.position
	var primary := Rect2(player + Vector2(-52, -108), Vector2(104, 146))
	# Follow padding is negotiable; the controlled body, shield foot ring and
	# escape endpoint are not. A slightly taller HUD must not discard a fitting
	# complete boss merely because the pleasant follow box is a fraction too tall.
	var foot_extent := 27.0 if battle.current().shield > 0 else 24.0
	var essential := Rect2(player + Vector2(-52, -108), Vector2(104, 108 + foot_extent))
	var boss: RefCounted
	var living_sources: Dictionary = {}
	for enemy in battle.enemies:
		if not enemy.dead and enemy.rank in ["field_elite", "boss", "proxy"]: living_sources[enemy.id] = enemy
		if enemy.rank == "boss" and not enemy.dead and enemy.targetable and enemy.hp_owner_id == enemy.id:
			if boss == null or enemy.position.distance_squared_to(player) < boss.position.distance_squared_to(player): boss = enemy
	var relevant: Array[Dictionary] = []
	var active: Array[Dictionary] = []
	var cross := Rect2()
	var sweeping_wall := false
	for hazard in battle.hazards:
		if float(hazard.get("damage", 1)) <= 0: continue
		if str(hazard.get("phase", "")) != "tell": active.append(hazard)
	for descriptor in battle.telegraphs:
		if float(descriptor.get("damage", 1)) <= 0 or THREATS.warning_policy(descriptor) != "area" or not THREATS.visible(descriptor): continue
		if framing_owner(descriptor, living_sources) == 0: continue
		if descriptor.get("move_id", "") == "lantern_wall": sweeping_wall = true
		if descriptor.get("move_id", "") == "cross_fissure":
			cross = THREATS.outline_bounds(descriptor)
		if GEOMETRY.contains_actor(descriptor, player, 100): relevant.append(descriptor)
	for hazard in active:
		if framing_owner(hazard, living_sources) == 0: continue
		if hazard.get("kind", "") == "lantern_wall": sweeping_wall = true
		if hazard.get("kind", "") == "ground_fissure":
			var strip := THREATS.outline_bounds(hazard)
			cross = cross.merge(strip) if cross.has_area() else strip
		if GEOMETRY.contains_actor(hazard, player, 100): relevant.append(hazard)
	safe_route.clear()
	escape_valid = false
	escape_needed = false
	if not relevant.is_empty():
		var speed: float = battle.current().movement_speed(battle.enemy_slow)
		var route := _cached_escape(player, relevant, active, speed, boss.position if boss != null else player - Vector2(0, 100))
		escape_valid = route.valid
		escape_needed = route.needed
		if escape_valid:
			safe_route.append(player)
			safe_route.append(route.point)
			primary = primary.merge(Rect2(route.point - Vector2.ONE * 24, Vector2.ONE * 48))
			essential = essential.merge(Rect2(route.point - Vector2.ONE * 24, Vector2.ONE * 48))
	requested_bounds = primary
	if terminal_remaining > 0: requested_bounds = requested_bounds.merge(Rect2(terminal_point - Vector2(70, 120), Vector2(140, 160)))
	mode = "follow" if boss == null else "duel"
	if boss != null:
		var body: Rect2 = visual_bounds.get(boss.id, Rect2(boss.position + Vector2(-boss.radius - 24, -boss.body_height), Vector2((boss.radius + 24) * 2, boss.body_height + boss.radius))).grow(12)
		requested_bounds = requested_bounds.merge(body)
	for descriptor in relevant:
		for outline: PackedVector2Array in THREATS.outlines(descriptor):
			for point in outline: requested_bounds = requested_bounds.expand(SPACE.clamp_point(point, Vector2.ZERO, arena_bounds))
	if terminal_remaining > 0: mode = "victory"
	if not relevant.is_empty(): mode = "warning"
	# A full arena attack may exceed the readable zoom floor. Keep the controlled
	# body and reachable escape first, then fit as much attack/boss context as possible.
	focus_bounds = requested_bounds
	var capacity := safe_screen.size / (base_scale * minimum_zoom)
	if focus_bounds.size.x > capacity.x or focus_bounds.size.y > capacity.y:
		var limited_center := primary.get_center()
		if boss != null: limited_center = limited_center.lerp(boss.position, .22)
		focus_bounds = Rect2(limited_center - capacity * .5, capacity)
		var required := primary
		if boss != null:
			var real_body: Rect2 = visual_bounds.get(boss.id, Rect2(boss.position + Vector2(-boss.radius - 20, -boss.body_height), Vector2((boss.radius + 20) * 2, boss.body_height + boss.radius)))
			var with_body := primary.merge(real_body)
			var essential_body := essential.merge(real_body)
			var with_boss := primary.expand(boss.position + Vector2(0, -30)).expand(boss.position + Vector2(0, 16))
			if with_body.size.x <= capacity.x and with_body.size.y <= capacity.y: required = with_body
			elif essential_body.size.x <= capacity.x and essential_body.size.y <= capacity.y: required = essential_body
			elif with_boss.size.x <= capacity.x and with_boss.size.y <= capacity.y: required = with_boss
			elif primary.expand(boss.position).size.x <= capacity.x and primary.expand(boss.position).size.y <= capacity.y: required = primary.expand(boss.position)
		focus_bounds = _contain(focus_bounds, required)
	var wanted_zoom := clampf(minf(safe_screen.size.x / maxf(1, focus_bounds.size.x), safe_screen.size.y / maxf(1, focus_bounds.size.y)) / base_scale, minimum_zoom, MAX_ZOOM)
	# The two advancing walls are one sweep. Open the view during the
	# lead-in, before either edge reaches the player, and hold it through
	# the gap between rows. Escape queries still use only nearby dangers.
	if sweeping_wall: wanted_zoom = minimum_zoom
	# The cross spans more than the compact HUD-free height even at the
	# ordinary zoom floor. Fit both stroked capsules, including their burn
	# phase. The canvas preserves the actual 32.4px actor independently.
	var cross_screen := safe_screen
	if cross.has_area():
		for obstacle in hud_obstacles:
			cross_screen.end.y = minf(cross_screen.end.y, obstacle.position.y)
		cross_screen = cross_screen.grow(-5.0 - MAX_SHAKE * base_scale)
		# In a compact window the boss may stand beyond the far tips at the
		# transition. Include his actual silhouette if the whole scene fits
		# without shrinking the court excessively. Never sacrifice a fissure for a distant pose.
		if boss != null and visual_bounds.has(boss.id):
			var combined := cross.merge(visual_bounds[boss.id])
			var fit := cross_screen.size / combined.size
			if minf(fit.x, fit.y) >= MIN_CROSS_SCALE:
				cross = combined
		var cross_fit := minf(cross_screen.size.x / cross.size.x, cross_screen.size.y / cross.size.y) / base_scale
		wanted_zoom = minf(wanted_zoom, maxf(MIN_CROSS_SCALE / base_scale, cross_fit))
	var ceremony := intro_push if boss != null and not reduced_motion and relevant.is_empty() and not cross.has_area() and not sweeping_wall else 0.0
	wanted_zoom = minf(MAX_ZOOM, wanted_zoom * (1.0 + ceremony * .065))
	if boss != null and bool(boss.current_action.get("major", false)) and boss.windup > 0:
		wanted_zoom = minf(wanted_zoom, .91)
		mode = "warning"
	# Hard visibility is distinct from the pleasant follow target. A charge may
	# move faster than smoothing, and a world-edge clamp may hide a tall helmet.
	var hard_bounds := primary
	if boss != null:
		var real_body: Rect2 = visual_bounds.get(boss.id, Rect2(boss.position + Vector2(-boss.radius, -boss.body_height), Vector2(boss.radius * 2, boss.body_height)))
		var whole := primary.merge(real_body)
		var fit := minf(safe_screen.size.x / maxf(1, whole.size.x), safe_screen.size.y / maxf(1, whole.size.y)) / base_scale
		if fit < minimum_zoom:
			whole = essential.merge(real_body)
			fit = minf(safe_screen.size.x / maxf(1, whole.size.x), safe_screen.size.y / maxf(1, whole.size.y)) / base_scale
		if fit >= minimum_zoom:
			hard_bounds = whole
			wanted_zoom = minf(wanted_zoom, fit)
		else:
			var anchor_bounds := primary.expand(boss.position)
			var anchor_fit := minf(safe_screen.size.x / maxf(1, anchor_bounds.size.x), safe_screen.size.y / maxf(1, anchor_bounds.size.y)) / base_scale
			if anchor_fit >= minimum_zoom: hard_bounds = anchor_bounds; wanted_zoom = minf(wanted_zoom, anchor_fit)
	# Comfort mode adapts to this window and body/attack footprint, then only widens
	# when necessary during the same duel. It never pulses back after each release.
	if reduced_motion and boss != null:
		if paused_reframe and layout_changed: comfort_boss_id = -1
		if comfort_boss_id != boss.id: comfort_boss_id = boss.id; comfort_zoom = wanted_zoom
		comfort_zoom = minf(comfort_zoom, wanted_zoom)
		wanted_zoom = comfort_zoom
	elif boss == null or not reduced_motion:
		comfort_boss_id = -1
		comfort_zoom = 1.0
	# A warning that flickers at the edge of the actor's reach must not
	# alternate the zoom every few frames. Hold the widest recent request,
	# then return gently. A new layout starts a fresh framing decision.
	if not initialized or paused_reframe or dimensions != framed_dimensions or wanted_zoom <= held_zoom:
		held_zoom = wanted_zoom
		hold_until = clock + ZOOM_HOLD
	elif clock >= hold_until:
		held_zoom = wanted_zoom
	wanted_zoom = minf(wanted_zoom, held_zoom)
	# The tracked point is independent of which arm, wall or escape candidate
	# is nearest this tick. Those determine visibility, never the pan target.
	var previous_center := center
	var previous_scale := scale
	var smooth := initialized and not paused_reframe and dimensions == framed_dimensions
	# Temporary shield and support rows change the clearance rectangle,
	# but must not move a stationary player in an otherwise clear view.
	if not smooth: follow_anchor = safe_screen.get_center()
	var wanted_center := player + Vector2(0, -20)
	if boss != null:
		var boss_center: Vector2 = boss.position - Vector2(0, boss.body_height * .4)
		wanted_center = wanted_center.lerp(boss_center, .33 + ceremony * .08)
	elif terminal_remaining > 0:
		wanted_center = wanted_center.lerp(terminal_point, .33)
	# For ordinary elite and boss warnings, nudge only when a fitting
	# footprint would otherwise be clipped. Never chase its midpoint.
	if not relevant.is_empty() and not sweeping_wall and not cross.has_area():
		var room := safe_screen.size / (base_scale * wanted_zoom)
		if room.x >= requested_bounds.size.x and room.y >= requested_bounds.size.y:
			var target_frame := Rect2(wanted_center - (follow_anchor - safe_screen.position) / (base_scale * wanted_zoom), room)
			wanted_center += _contain(target_frame, requested_bounds).position - target_frame.position
	if not smooth:
		center = wanted_center
		zoom = wanted_zoom
		initialized = true
	else:
		var rate := .30 if sweeping_wall else WIDEN_RATE
		if cross.has_area(): rate = clampf((zoom - wanted_zoom) * 6.0 + .34, .40, 1.85)
		zoom = move_toward(zoom, wanted_zoom, step_delta * (rate if wanted_zoom < zoom else RETURN_RATE))
		center = center.lerp(wanted_center, 1 - exp(-step_delta * 6.0))
	var hard_fit := minf(safe_screen.size.x / maxf(1, hard_bounds.size.x), safe_screen.size.y / maxf(1, hard_bounds.size.y)) / base_scale
	zoom = minf(zoom, maxf(minimum_zoom, hard_fit))
	# Match the precision of Node2D.scale exactly, without 1/128 zoom steps.
	scale = Vector2(base_scale * zoom, 0).x
	# Guarantee the controlled body/escape and fitting boss silhouette stay clear of HUD even while smoothing.
	var projected := follow_anchor - center * scale
	projected.x = clampf(projected.x, safe_screen.position.x - hard_bounds.position.x * scale, safe_screen.end.x - hard_bounds.end.x * scale) if hard_bounds.size.x * scale <= safe_screen.size.x else projected.x
	projected.y = clampf(projected.y, safe_screen.position.y - hard_bounds.position.y * scale, safe_screen.end.y - hard_bounds.end.y * scale) if hard_bounds.size.y * scale <= safe_screen.size.y else projected.y
	var free_space := dimensions - arena_bounds.size * scale
	var world_origin := free_space.max(Vector2.ZERO) * .5 - arena_bounds.position * scale
	# Give surplus gutter to the HUD before exposing blank space at the
	# opposite edge of a short arena (especially during B12 wall sweeps).
	world_origin.y -= clampf(dimensions.y * .5 - safe_screen.get_center().y, 0.0, maxf(0, free_space.y * .5))
	base_origin = projected.clamp(world_origin + free_space.min(Vector2.ZERO), world_origin)
	if smooth and boss != null:
		# A shrinking map can pin one edge and then the other in a single
		# frame. Limit that correction in screen space around the tracked
		# actor; the hard visibility constraints below still win.
		var prior := follow_anchor - previous_center * previous_scale + player * (previous_scale - scale)
		base_origin = prior.move_toward(base_origin, (165.0 if sweeping_wall else 320.0) * step_delta)
	if cross.has_area():
		# Once zoomed out, the court can be shorter than the window. The
		# map-edge clamp must not center its lower arms behind the HUD.
		var lo := cross_screen.position - cross.position * scale
		var hi := cross_screen.end - cross.end * scale
		for axis in 2:
			var target := clampf(base_origin[axis], lo[axis], hi[axis]) if lo[axis] <= hi[axis] else (lo[axis] + hi[axis]) * .5
			if smooth:
				var anchor := cross.get_center()[axis]
				var prior := follow_anchor[axis] - previous_center[axis] * previous_scale + anchor * (previous_scale - scale)
				target = move_toward(prior, target, 270 * step_delta)
			base_origin[axis] = target
	# Near the physical boundary, allow only the gutter needed to expose the
	# controlled body. A map clamp must not push the actor underneath the HUD.
	base_origin.x = clampf(base_origin.x, safe_screen.position.x - hard_bounds.position.x * scale, safe_screen.end.x - hard_bounds.end.x * scale) if hard_bounds.size.x * scale <= safe_screen.size.x else base_origin.x
	base_origin.y = clampf(base_origin.y, safe_screen.position.y - hard_bounds.position.y * scale, safe_screen.end.y - hard_bounds.end.y * scale) if hard_bounds.size.y * scale <= safe_screen.size.y else base_origin.y
	# The bottom HUD is not a full-width rectangle. Its actual plate and portrait
	# silhouettes reserve their own space without wasting the whole lower band.
	for obstacle in hud_obstacles:
		var body := Rect2(base_origin + (player + Vector2(-20, -82)) * scale, Vector2(40, 106) * scale)
		if body.intersects(obstacle):
			var candidates: Array[Vector2] = [base_origin - Vector2(0, body.end.y - obstacle.position.y + 6), base_origin - Vector2(body.end.x - obstacle.position.x + 6, 0), base_origin + Vector2(obstacle.end.x - body.position.x + 6, 0)]
			var resolved := false
			for candidate in candidates:
				if safe_screen.encloses(Rect2(candidate + hard_bounds.position * scale, hard_bounds.size * scale)):
					base_origin = candidate; resolved = true; break
			if not resolved: base_origin = candidates[0]
	# Keep the continuous integrator separate from pixel snapping. Feeding rounded
	# pixels back into smoothing strands the camera several world units off target.
	center = (follow_anchor - base_origin) / scale
	# Round inward when a helmet or exit touches a HUD edge. In a slot
	# narrower than one pixel with no integral origin, preserve the fit.
	var lower := safe_screen.position - hard_bounds.position * scale
	var upper := safe_screen.end - hard_bounds.end * scale
	for axis in 2:
		var snapped := roundf(base_origin[axis])
		if base_origin[axis] >= lower[axis] and base_origin[axis] <= upper[axis]:
			if ceilf(lower[axis]) > floorf(upper[axis]): continue
			snapped = clampf(snapped, ceilf(lower[axis]), floorf(upper[axis]))
		base_origin[axis] = snapped
	bounds = Rect2(-base_origin / scale, dimensions / scale)
	if not paused_reframe and not reduced_motion:
		var age := clampf((clock - impact_clock) / IMPACT_DURATION, 0, 1)
		var impulse := impact_pixels * pow(1.0 - age, 2)
		shake = impact_direction * minf(MAX_SHAKE, impulse + _rumble(trauma)) * base_scale
	shake = shake.limit_length(MAX_SHAKE * base_scale)
	origin = base_origin + shake
	framed_dimensions = dimensions
	framed_safe_screen = safe_screen
	framed_hud_obstacles = hud_obstacles.duplicate()

## Only elite/Boss danger drives framing. Ordinary summons remain ordinary;
## a parent link is meaningful here only for an actual proxy body.
## All active hazards are still passed separately to the escape path veto.
static func framing_owner(descriptor: Dictionary, living_sources: Dictionary) -> int:
	var owner_id := int(descriptor.get("owner_id", 0))
	var source: RefCounted = living_sources.get(owner_id)
	if owner_id <= 0 or source == null or source.dead: return 0
	if source.rank in ["field_elite", "boss"]: return owner_id
	if source.rank != "proxy": return 0
	var visited: Dictionary = {}
	for _hop in MAX_OWNER_HOPS:
		if owner_id <= 0 or visited.has(owner_id): return 0
		visited[owner_id] = true
		source = living_sources.get(owner_id)
		if source == null or source.dead: return 0
		if source.rank in ["field_elite", "boss"]: return owner_id
		if source.rank != "proxy": return 0
		var shared_id := int(source.hp_owner_id)
		if shared_id != owner_id and source.hp_owner != null and living_sources.get(shared_id) == source.hp_owner:
			owner_id = shared_id
		else:
			owner_id = int(source.parent_id)
	return 0

func _contain(rect: Rect2, required: Rect2) -> Rect2:
	var result := rect
	if required.position.x < result.position.x: result.position.x = required.position.x
	if required.end.x > result.end.x: result.position.x = required.end.x - result.size.x
	if required.position.y < result.position.y: result.position.y = required.position.y
	if required.end.y > result.end.y: result.position.y = required.end.y - result.size.y
	return result

func _cached_escape(player: Vector2, dangers: Array[Dictionary], active: Array[Dictionary], move_speed: float, frame_hint: Vector2) -> Dictionary:
	# advance_presentation and refresh both frame the same simulation state.
	# Cache only the pure route search, so pose/HUD/window changes still frame
	# immediately. Detached values detect in-place descriptor edits at any clock.
	var solid_hash := hash(route_solids)
	if _escape_inputs_valid and player == _escape_player and move_speed == _escape_speed and frame_hint == _escape_frame_hint and dangers == _escape_dangers and active == _escape_active and _escape_arena == arena_bounds and _escape_solid_hash == solid_hash:
		return _escape_result
	_escape_player = player
	_escape_speed = move_speed
	_escape_frame_hint = frame_hint
	_escape_dangers = dangers.duplicate(true)
	_escape_active = active.duplicate(true)
	_escape_arena = arena_bounds
	_escape_solid_hash = solid_hash
	_escape_result = _escape(player, dangers, active, move_speed, frame_hint)
	_escape_inputs_valid = true
	return _escape_result

func _escape(player: Vector2, dangers: Array[Dictionary], active: Array[Dictionary], move_speed: float, frame_hint: Vector2) -> Dictionary:
	var threatened := false
	var available := INF
	for danger in dangers:
		if GEOMETRY.contains_actor(danger, player, HURTBOX.RADIUS):
			threatened = true
			if str(danger.get("phase", "tell")) == "tell": available = minf(available, maxf(0, float(danger.get("remaining", .9))))
			else: available = minf(available, .9)
	if not threatened: return {"valid":false, "point":player, "needed":false}
	var reach := minf(650, maxf(0, move_speed * available))
	var best := Vector2.ZERO
	var distance := INF
	for ring in range(1, 7):
		for sample in 24:
			var point := player + Vector2.from_angle(TAU * sample / 24) * reach * ring / 6.0
			if not Rect2(arena_bounds.position + SPACE.PLAYER_MARGIN, arena_bounds.size - SPACE.PLAYER_MARGIN * 2).has_point(point): continue
			if not route_solids.is_empty() and not SPACE.obstacle_contact(player, point, SPACE.PLAYER_RADIUS, route_solids).is_empty(): continue
			var safe := true
			for danger in dangers:
				if GEOMETRY.contains_actor(danger, point, HURTBOX.RADIUS + 6.0): safe = false; break
			if not safe: continue
			for hazard in active:
				for step in range(1, 7):
					if GEOMETRY.contains_actor(hazard, player.lerp(point, step / 6.0), HURTBOX.RADIUS): safe = false; break
				if not safe: break
			# The tiny tie-break chooses an equally short safe endpoint that shares
			# space with the boss, avoiding unnecessary downward camera pressure.
			var score := player.distance_squared_to(point) + point.distance_squared_to(frame_hint) * .0001
			if safe and score < distance:
				best = point
				distance = score
	return {"valid":distance < INF, "point":best, "needed":true}

func snapshot() -> Dictionary:
	return {"mode":mode, "center":center, "zoom":zoom, "scale":scale, "origin":origin, "base_origin":base_origin, "bounds":bounds, "safe_screen":safe_screen, "focus_bounds":focus_bounds, "requested_bounds":requested_bounds, "safe_route":safe_route.duplicate(), "escape_valid":escape_valid, "escape_needed":escape_needed, "trauma":trauma, "shake":shake}
