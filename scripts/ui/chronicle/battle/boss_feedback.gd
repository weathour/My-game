extends Node
## Presentation clock and camera cues. BattleSession never waits for these beats.
const FONT := preload("res://scripts/ui/shared/ui_theme.gd")
const SKILL_EFFECTS := preload("res://scripts/ui/chronicle/presentation/boss_skill_effects.gd")
const INTRO_DURATION := 1.02
const FINISH_DURATION := .35
const PHASE_GAP := .40
const ENEMIES := preload("res://scripts/content/enemy_catalog.gd")
static var INTRO := _introductions()

static func _introductions() -> Dictionary:
	var profiles := {}
	for id: String in ENEMIES.boss_ids():
		var title: String = ENEMIES.DEFINITIONS[id].name
		if id == "B10": title = title.get_slice("·", 0)
		elif id == "B12": title = "瘟灯鬼巷 · 瘟灯阵主"
		elif id == "B18": title = "白门楼 · 温侯 吕布"
		elif ENEMIES.BOSS_FORMS.FORM_DEFINITIONS.has(id):
			title = ENEMIES.BOSS_FORMS.FORM_DEFINITIONS[id][0].name
		profiles[id] = {"title":title, "accent":SKILL_EFFECTS.LIVERY[id],
			"cue":"intro_alley" if id in ["B05", "B07", "B08", "B11", "B12", "B14"] else "intro_court"}
	return profiles

var clock := 0.0
var marks: Array[Dictionary] = []
var skill_effects := SKILL_EFFECTS.new()
var victory_remaining := 0.0
var phase_remaining := 0.0
var intro_remaining := 0.0
var intro_title := ""
var intro_accent := Color("f6d99c")
var intro_boss_id := -1
var intro_lanes: Array[Rect2] = []
var phase_cue: Dictionary = {}
var war_form := false
var paused := false

func begin_intro(profile: Dictionary, enemy_id: int) -> bool:
	if profile.is_empty() or not intro_title.is_empty() or war_form or victory_remaining > 0: return false
	intro_title = str(profile.title)
	intro_accent = profile.get("accent", Color("f6d99c"))
	intro_boss_id = enemy_id
	intro_remaining = INTRO_DURATION
	return true

static func is_war_transition(event: Dictionary) -> bool:
	return event.get("definition_id", "") == "B18" and int(event.get("form_index", 0)) == 1 and float(event.get("transition_remaining", 0)) > 0

static func major_recovery(enemy: RefCounted) -> bool:
	return enemy.state == "recovery" and enemy.cooldown > 0 and bool(enemy.current_action.get("major", false))

func consume(events: Array, poses: Dictionary = {}) -> void:
	for event in events:
		var kind := str(event.get("kind", ""))
		skill_effects.consume(event, clock, poses.get(int(event.get("enemy_id", -1)), {}))
		var point: Vector2 = event.get("position", Vector2.ZERO)
		var duration := .24
		var geometry: Dictionary = event.get("geometry", {})
		match kind:
			"enemy_tell":
				if event.get("rank", "") != "boss" or not event.get("major", false): continue
				duration = .24
			"boss_phase":
				duration = .68
				intro_remaining = 0
				if is_war_transition(event):
					war_form = true
					duration = .95
					phase_cue = {"at":clock + PHASE_GAP, "event":event.duplicate(true)}
				phase_remaining = duration
			"boss_defeated":
				marks.clear()
				intro_remaining = 0
				phase_cue.clear()
				duration = FINISH_DURATION
				victory_remaining = duration
			_: continue
		marks.append({"kind":kind, "point":point, "geometry":geometry, "start":clock, "duration":duration,
			"enemy_id":int(event.get("enemy_id", -1)), "serial":int(event.get("action_serial", -1))})
		while marks.size() > 8: marks.pop_front()

func advance(delta: float, is_paused: bool, outcome: String) -> Dictionary:
	paused = is_paused
	if paused: return {}
	if outcome == "failed": clear(); return {}
	clock += maxf(0, delta)
	skill_effects.advance(clock)
	intro_remaining = maxf(0, intro_remaining - delta)
	victory_remaining = maxf(0, victory_remaining - delta)
	phase_remaining = maxf(0, phase_remaining - delta)
	for i in range(marks.size() - 1, -1, -1):
		if clock - marks[i].start >= marks[i].duration: marks.remove_at(i)
	if not phase_cue.is_empty() and clock >= float(phase_cue.at) - .00001:
		var due: Dictionary = phase_cue.event
		phase_cue.clear()
		return due
	return {}

func clear() -> void:
	marks.clear()
	skill_effects.clear()
	phase_cue.clear()
	intro_remaining = 0
	intro_title = ""
	intro_boss_id = -1
	victory_remaining = 0
	phase_remaining = 0
	war_form = false

func intro_weight() -> float:
	return sin(PI * intro_remaining / INTRO_DURATION) if intro_remaining > 0 else 0.0

func finisher_age() -> float:
	return clampf(FINISH_DURATION - victory_remaining, 0, FINISH_DURATION)

func draw(painter: Node2D, origin: Vector2, scale: float, reduced_motion: bool, reduced_flash: bool, battle: RefCounted) -> void:
	painter.draw_set_transform(origin, 0, Vector2.ONE * scale)
	intro_lanes.clear()
	if intro_remaining > 0:
		for g: Dictionary in battle.telegraphs:
			if g.get("owner_id", -1) != intro_boss_id or not SKILL_EFFECTS.THREATS.visible(g): continue
			var bounds := SKILL_EFFECTS.THREATS.outline_bounds(g)
			intro_lanes.append(Rect2(origin + bounds.position * scale, bounds.size * scale).grow(4))
	for mark in marks:
		var age := clampf((clock - mark.start) / mark.duration, 0, 1)
		var alpha := (1 - age) * (.42 if reduced_flash else .82)
		var color := Color("f4c681") if mark.kind != "boss_phase" or not war_form else Color("f59369")
		color.a = alpha
		if mark.kind == "enemy_tell":
			var source: RefCounted = null
			for enemy in battle.enemies:
				if enemy.id == mark.enemy_id and enemy.action_serial == mark.serial and enemy.windup > 0:
					source = enemy
					break
			if source == null: continue
			var foot: Vector2 = source.position
			painter.draw_arc(foot, source.radius + 11, 0, TAU, 32, Color("8d362f", alpha), 7, true)
			painter.draw_arc(foot, source.radius + 11, 0, TAU, 32, color, 2.8, true)
		else:
			var extent := 190.0 if mark.kind == "boss_phase" and war_form else 122.0
			var radius := extent * .62 if reduced_motion else lerpf(36, extent, 1 - pow(1 - age, 3))
			for quarter in 4:
				var start := quarter * PI * .5 + .12
				painter.draw_arc(mark.point, radius, start, start + 1.1, 20, color, 2.5, true)

func intro_plate(screen: Vector2, safe_top: float, protected: Rect2) -> Rect2:
	var scale := clampf(screen.x / 1280.0, .66, 1.25)
	var font_size := roundi(28 * scale)
	var width := FONT.get_heading_font().get_string_size(intro_title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 92 * scale
	var plate := Rect2((screen.x - width) * .5, safe_top + 12 * scale, width, 52 * scale)
	# Prefer the centre. Pick a clear flank when a lock or charging lane
	# already covers the title. The right edge is reserved for the minimap.
	var best := plate
	var best_cost := INF
	for x in [plate.position.x, 30 * scale, maxf(30 * scale, screen.x - 184 - width)]:
		plate.position.x = x
		var cost := plate.intersection(protected).get_area() * 3.0
		for lane in intro_lanes: cost += plate.intersection(lane).get_area()
		if cost < best_cost:
			best = plate
			best_cost = cost
		if cost <= 0.0: break
	return best

func draw_intro(painter: Node2D, screen: Vector2, safe_top: float, reduced_motion: bool, protected: Rect2) -> void:
	if intro_remaining <= 0: return
	var fade := minf(clampf((INTRO_DURATION - intro_remaining) / .12, 0, 1), clampf(intro_remaining / .18, 0, 1))
	var scale := clampf(screen.x / 1280.0, .66, 1.25)
	var letterbox := (9.0 if reduced_motion else 7.0 + 5.0 * intro_weight()) * scale
	painter.draw_set_transform(Vector2.ZERO)
	painter.draw_rect(Rect2(0, safe_top - 7 * scale, screen.x, letterbox), Color("0d0a0b", fade * .70))
	painter.draw_rect(Rect2(0, screen.y - letterbox, screen.x, letterbox), Color("0d0a0b", fade * .70))
	var font := FONT.get_heading_font()
	var font_size := roundi(28 * scale)
	var plate := intro_plate(screen, safe_top, protected)
	var bevel := 13 * scale
	painter.draw_colored_polygon(PackedVector2Array([plate.position + Vector2(bevel, 0), Vector2(plate.end.x - bevel, plate.position.y),
		Vector2(plate.end.x, plate.get_center().y), plate.end - Vector2(bevel, 0), Vector2(plate.position.x + bevel, plate.end.y),
		Vector2(plate.position.x, plate.get_center().y)]), Color("20130f", fade * .93))
	for y in [plate.position.y, plate.end.y]:
		painter.draw_line(Vector2(plate.position.x + bevel, y), Vector2(plate.end.x - bevel, y), Color("dcba76", fade * .82), 1.5, true)
	for side in [-1.0, 1.0]:
		var axis := Vector2(float(side), 0)
		var at := plate.get_center() + axis * (plate.size.x * .5 - 25 * scale)
		var cut := 8.0 * scale
		var crest := PackedVector2Array([at - axis * cut, at + Vector2.UP * cut,
			at + axis * cut, at + Vector2.DOWN * cut, at - axis * cut])
		painter.draw_polyline(crest, Color(intro_accent, fade), 1.6 * scale, true)
		painter.draw_rect(Rect2(at - Vector2.ONE * 2 * scale, Vector2.ONE * 4 * scale), Color("ffdf9d", fade))
	painter.draw_string(font, Vector2(plate.position.x + 46 * scale, plate.get_center().y + font_size * .36),
		intro_title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("f6d99c", fade))
