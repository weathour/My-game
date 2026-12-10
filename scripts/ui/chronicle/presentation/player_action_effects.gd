extends RefCounted
## Stages world-space art against the same release origin, aim and reach as combat.
const VFX := preload("res://scripts/ui/chronicle/presentation/chronicle_vfx_library.gd")
const AIR := Vector2(0, -32)

static func release(vfx: RefCounted, entry: Dictionary, sheet: String, age: float, alpha: float) -> void:
	var point: Vector2 = entry.get("origin", Vector2.ZERO)
	var direction: Vector2 = entry.get("direction", Vector2.RIGHT)
	var radius := maxf(24, float(entry.get("footprint_radius", entry.get("radius", 30))))
	var ring := str(entry.kind) == "ring"
	var manual := bool(entry.get("manual", false))
	var third_hit := int(entry.get("combo_step", 0)) == 3
	var empowered := bool(entry.get("empowered", false))
	var tint := Color.WHITE.lerp(Color(entry.profile._palette_color), .26)
	var motion_age := 0.0 if vfx.reduced_motion else age
	var end: Vector2 = entry.get("position_after", point)
	var reach := maxf(25, float(entry.get("reach", radius)))
	if str(entry.profile.motion) == "dash" or str(entry.get("mechanic", "")) in ["shield_charge", "parry_dash"]:
		# The cast fact supplies the actual resolved endpoint after cover checks.
		var travel := point.distance_to(end)
		if travel > 16:
			if sheet == VFX.IAIJUTSU:
				vfx.sprite(sheet, point.lerp(end, .5) + AIR, Vector2(travel * 1.24, 62), direction.angle(), age, alpha * .38)
			else:
				vfx.sprite(VFX.THRUST, point + AIR, Vector2(travel * 1.52, 62), direction.angle(), age, alpha * .52)
			point = end
	match sheet:
		VFX.WARLORD, VFX.IAIJUTSU:
			var sweep := radius if str(entry.kind) in ["slash", "ring"] else clampf(reach * .58, 72, 115)
			var angle_offset := .17 if int(entry.get("combo_step", 0)) == 2 else -.11
			var turn := (angle_offset + motion_age * .25) if sheet == VFX.WARLORD else 0.0
			var width := sweep * (1.26 if third_hit or empowered else 1.10)
			var height := sweep * (1.70 if third_hit or empowered else 1.38)
			if sheet == VFX.IAIJUTSU:
				width = sweep * (1.48 if manual or third_hit else 1.22)
				height = sweep * .83
			blade(vfx, sheet, point, direction, sweep, Vector2(width, height), turn, age, alpha, tint)
			if ring:
				blade(vfx, sheet, point, -direction, sweep, Vector2(width, height) * .95, turn, age, alpha * .77, tint)
		VFX.THRUST:
			var lanes := 1 + mini(3, int(entry.get("ammo_spent", 0))) if str(entry.profile.weapon) in ["bow", "crossbow"] else 1
			var lift := 68.0 if manual or third_hit or empowered else 50.0
			for lane in lanes:
				var spread := (float(lane) - (lanes - 1) * .5) * 11.0
				vfx.sprite(sheet, point + AIR + direction.orthogonal() * spread, Vector2(reach * 1.53, lift),
					direction.angle(), age, alpha * (1.0 - lane * .12), false, tint)
			if entry.source == "JIA" and manual:
				blade(vfx, VFX.WARLORD, point, direction, reach * .40, Vector2(95, 116), .22, age, alpha * .62, Color.WHITE)
		VFX.FORGE:
			var extent := clampf(radius, 58, 205) if ring else clampf(reach * .60, 67, 103)
			var center := point if ring else point + direction * (extent * .59 if str(entry.kind) == "slash" else 18.0)
			vfx.sprite(sheet, center, Vector2(extent * 2.05, extent * 1.48), 0, age, alpha, true, tint)
		VFX.BAGUA:
			var extent := clampf(radius, 44, 290)
			vfx.sprite(sheet, point, Vector2(extent * 2.56, extent * 2.08), 0, age, alpha * .70, true, tint)
		VFX.BASTION:
			var extent := clampf(radius * .76, 86, 160)
			var face := point + direction * (minf(reach * .40, 86) if str(entry.kind) == "slash" else 29.0)
			vfx.sprite(sheet, face + AIR, Vector2(extent * 1.15, extent), 0, age, alpha, false, tint)
		VFX.LOTUS:
			var extent := clampf(radius * .95, 112, 180)
			vfx.sprite(sheet, point, Vector2(extent, extent), 0, age, alpha, true, tint)
		VFX.FROST, VFX.MIASMA:
			var area := clampf(radius * 2.12, 72, 380) if ring else clampf(radius, 58, 108)
			var center := point if ring else point + direction * 25
			vfx.sprite(sheet, center, Vector2(area, area * (.76 if sheet == VFX.FROST else .58)), 0, age, alpha, true, tint)
		VFX.THUNDER:
			# The star has a travelling body. The full vertical strike belongs to its contact.
			var comet := str(entry.get("ability", "")) == "emma_star"
			if comet:
				vfx.sprite(VFX.COMET, point + AIR + direction * 25, Vector2(82, 75), direction.angle(), age, alpha, false, tint)
			else:
				vfx.sprite(sheet, point + direction * 34, Vector2(91, 140), 0, age, alpha, false, tint)
		_:
			var bolt_size := Vector2(86, 77) if third_hit or empowered else Vector2(69, 62)
			vfx.sprite(sheet, point + AIR + direction * (24 if str(entry.kind) == "cast" else 15), bolt_size,
				direction.angle(), age, alpha, false, tint)

static func blade(vfx: RefCounted, sheet: String, point: Vector2, direction: Vector2, reach: float,
		dimensions: Vector2, turn: float, age: float, alpha: float, tint: Color = Color.WHITE) -> void:
	vfx.sprite(sheet, point + AIR + direction * (reach * .52), dimensions,
		direction.angle() + turn, age, alpha, false, tint)

static func intro(vfx: RefCounted, point: Vector2, direction: Vector2, radius: float, kind: String, age: float, alpha: float) -> void:
	match kind:
		"crescent":
			blade(vfx, VFX.WARLORD, point, direction, radius, Vector2(radius * 1.29, radius * 1.67), -.24, age, alpha)
			blade(vfx, VFX.WARLORD, point + Vector2(0, 13), direction, radius * .82,
				Vector2(radius * 1.04, radius * 1.34), .26, age, alpha * .42)
		"forge":
			vfx.sprite(VFX.FORGE, point, Vector2(radius * 2.0, radius * 1.5), 0, age, alpha, true)
		"bagua":
			vfx.sprite(VFX.BAGUA, point, Vector2(radius * 2.52, radius * 1.97), 0, age, alpha, true)
		"shield":
			vfx.sprite(VFX.BASTION, point + AIR + direction * radius * .26, Vector2.ONE * radius * 1.36, 0, age, alpha)
		"draw_slash":
			blade(vfx, VFX.IAIJUTSU, point, direction, radius, Vector2(radius * 1.63, radius), 0, age, alpha)
		"medicine":
			vfx.sprite(VFX.LOTUS, point, Vector2(172, 148), 0, age, alpha, true)

static func contact(vfx: RefCounted, entry: Dictionary, sheet: String, age: float, alpha: float) -> void:
	var height := clampf(float(entry.get("body_height", 64)) * .45, 24, 96)
	var point: Vector2 = entry.origin
	var aim: Vector2 = entry.get("direction", Vector2.RIGHT)
	var heavy := int(entry.get("combo_step", 0)) == 3 or bool(entry.get("manual", false)) or bool(entry.get("empowered", false))
	var secondary := bool(entry.get("secondary", false))
	var extent := 32.0 if secondary else 81.0 if heavy else 51.0
	var tint := Color.WHITE.lerp(Color(entry.profile._accent_color), .32)
	if sheet == VFX.THUNDER:
		vfx.sprite(sheet, point, Vector2(87, 132), 0, age, alpha)
	elif sheet in [VFX.FROST, VFX.MIASMA, VFX.FORGE, VFX.LOTUS]:
		var low := sheet in [VFX.MIASMA, VFX.FORGE]
		var center := point if low else point - Vector2(0, height)
		vfx.sprite(sheet, center, Vector2(extent * 1.3, extent), 0, age, alpha, low, tint)
	else:
		vfx.sprite(VFX.HIT, point - Vector2(0, height), Vector2(extent, extent * .78), aim.angle(), age, alpha, false, tint)
