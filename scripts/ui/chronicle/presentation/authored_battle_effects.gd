extends RefCounted
## Adapts the authoritative release, contact, status and projectile facts to VFX.
const SKILL := preload("res://scripts/ui/chronicle/presentation/skill_presentation.gd")
const VFX := preload("res://scripts/ui/chronicle/presentation/chronicle_vfx_library.gd")
var skill := SKILL.new()

static func projectile_sheet(context: Dictionary) -> String:
	match str(context.get("ability", "")):
		"emma_ice": return VFX.FROST
		"emma_star": return VFX.COMET
	var profile := SKILL.PROFILES.render_profile(str(context.get("source", "")), str(context.get("ability", "")))
	return VFX.THRUST if str(profile.weapon) in ["bow", "crossbow"] else VFX.COMET

func sync(battle: RefCounted) -> void:
	skill.sync(battle)

func consume(events: Array, battle: RefCounted) -> void:
	skill.consume(events, battle)

func clear() -> void:
	skill.clear()

func collect(vfx: RefCounted, battle: RefCounted, visible: Rect2) -> void:
	skill.collect(vfx, battle, visible)
	var projectile_view := visible.grow(96.0)
	for projectile: Dictionary in battle.projectiles:
		if projectile.get("hostile", false): continue
		if not projectile_view.grow(float(projectile.get("hit_radius", 5))).has_point(projectile.position): continue
		collect_projectile(vfx, projectile, skill.clock)

static func collect_projectile(vfx: RefCounted, projectile: Dictionary, clock: float) -> void:
	var context: Dictionary = projectile.get("context", {})
	var profile := SKILL.PROFILES.render_profile(str(context.get("source", "")), str(context.get("ability", "")))
	var sheet := projectile_sheet(context)
	var point: Vector2 = projectile.position + Vector2(0, -32)
	var angle: float = Vector2(projectile.velocity).angle()
	var tint := Color.WHITE.lerp(Color(profile._palette_color), .40)
	var age := clock * 3.5
	var finisher := int(context.get("combo_step", 0)) == 3 or bool(context.get("empowered", false))
	var size_boost := 1.24 if finisher else 1.0
	if sheet == VFX.THRUST:
		var direction := Vector2.from_angle(angle)
		vfx.sprite(sheet, point - direction * 31, Vector2(53, 42) * size_boost, angle, 0, .96 if finisher else .84,
			false, tint, VFX.Playback.HOLD)
		vfx.sprite(VFX.COMET, point, Vector2(54, 40) * size_boost, angle, age, .44 if finisher else .31,
			false, tint, VFX.Playback.LOOP)
		return
	if sheet == VFX.FROST:
		vfx.sprite(sheet, point, Vector2(23, 23), angle, 0, .77, false, tint, VFX.Playback.HOLD)
	var size := Vector2(104, 81) if str(context.get("ability", "")) == "emma_star" else Vector2(76, 59)
	vfx.sprite(VFX.COMET, point, size * size_boost, angle, age, 1.0 if finisher else .86,
		false, tint, VFX.Playback.LOOP)
