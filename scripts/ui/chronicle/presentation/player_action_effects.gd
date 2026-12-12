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
	var tint := Color.WHITE.lerp(Color(entry.profile._palette_color), .48)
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
			var ranged := str(entry.profile.weapon) in ["bow", "crossbow"]
			var lanes := clampi(int(entry.get("ammo_spent", 0)), 1, 4) if ranged else 1
			var lift := 63.0 if manual or third_hit or empowered else 45.0
			var along := minf(27.0, reach * .17)
			for lane in lanes:
				var spread := (float(lane) - (lanes - 1) * .5) * 12.0
				var start := point + AIR + direction.orthogonal() * spread
				var offset := along + lane * 5.0
				vfx.sprite(sheet, start + direction * offset, Vector2((reach - offset) * 1.21, 20.0 if ranged else lift),
					direction.angle(), age, alpha * (.54 if ranged else .96), false, tint)
				if ranged:
					vfx.motif(entry.profile._motif, start + direction * (reach - 17 - lane * 11),
						1.75, direction.angle(), tint, alpha)
			if entry.source == "JIA" and manual:
				blade(vfx, VFX.WARLORD, point, direction, reach * .40, Vector2(95, 116), .22, age, alpha * .62, Color.WHITE)
		VFX.FORGE:
			var extent := clampf(radius, 58, 205) if ring else clampf(reach * .60, 67, 103)
			var center := point if ring else point + direction * (extent * .59 if str(entry.kind) == "slash" else 18.0)
			vfx.sprite(sheet, center, Vector2(extent * 2.05, extent * 1.48), 0, age, alpha, true, tint)
		VFX.BAGUA:
			var extent := clampf(radius, 44, 290)
			vfx.sprite(sheet, point, Vector2(extent * 2.32, extent * 1.87), 0, age, alpha * .49, true, tint)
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

	# A handful of source-specific flecks ride the actual delivery. Secondary
	# hits and automatic follow-ups never start another full flourish.
	if entry.get("secondary", false) or not (manual or third_hit or empowered): return
	var motif: String = entry.profile._motif
	if motif in ["arrow", "bolt"]: return
	var palette: Color = entry.profile._palette_color
	var flourish := alpha * (1.0 - age * .6)
	if ring or sheet in [VFX.BAGUA, VFX.LOTUS, VFX.BASTION]:
		var span := clampf(radius * .64, 42, 139)
		for i in 3:
			var a := direction.angle() + TAU * i / 3.0 + motion_age * .46
			var offset := Vector2.from_angle(a) * Vector2(span, span * .66)
			var anchor := point + offset - Vector2(0, 12 + 27 * motion_age)
			vfx.motif(motif, anchor, 1.52, a if motif in ["fang", "spark", "ice"] else 0.0,
				palette, flourish * .94, true)
	elif sheet in [VFX.THRUST, VFX.WARLORD, VFX.IAIJUTSU, VFX.FORGE]:
		for side in [-1.0, 1.0]:
			var tangent := direction.orthogonal() * float(side)
			var anchor := point + AIR + direction * reach * (.61 + motion_age * .21) + tangent * (23 + 29 * motion_age)
			vfx.motif(motif, anchor, 1.34, direction.angle() + float(side) * .4 if motif != "shield" else 0.0,
				palette, flourish)
	else:
		vfx.motif(motif, point + AIR + direction * 35 - Vector2(0, 18.0 + 25.0 * motion_age), 1.65, 0, palette, flourish)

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
		"thrust", "arrow":
			var arrow := kind == "arrow"
			var reach := maxf(20.0, radius - 23.0)
			vfx.sprite(VFX.THRUST, point + AIR + direction * 23.0, Vector2(reach * 1.21, 28 if arrow else 70),
				direction.angle(), age, alpha * (.65 if arrow else .94))
			if arrow:
				vfx.motif("arrow", point + AIR + direction * (radius - 19), 2.1, direction.angle(), Color("ffe4a5"), alpha)
		"frost", "curse":
			var frost := kind == "frost"
			var size := radius * 2.0
			vfx.sprite(VFX.FROST if frost else VFX.MIASMA, point, Vector2(size, size * .81), 0, age, alpha * .78, true)
			for index in 4:
				var angle := index * TAU / 4 + .35
				var at := point + Vector2.from_angle(angle) * radius * .71
				vfx.motif("ice" if frost else "seal", at, 1.75, angle if frost else 0.0,
					Color("b2faff") if frost else Color("efaeff"), alpha, true)
		"pull":
			var phase := .40 if vfx.reduced_motion else clampf(age * 1.34, 0, 1)
			var reach := radius * lerpf(.82, .31, phase)
			for index in 4:
				var outward := direction.rotated(TAU * index / 4.0 + phase * .35)
				var at := point + outward * reach + Vector2(0, -15)
				vfx.sprite(VFX.IAIJUTSU, at, Vector2(radius * .61, radius * .31),
					(-outward).angle(), age, alpha * .71, true, Color("ffcd9b"))
				vfx.motif("fang", at, 1.6, (-outward).angle(), Color("ffd394"), alpha, true)
		"supply":
			vfx.sprite(VFX.BAGUA, point, Vector2(162, 123), 0, age, alpha * .52, true, Color("9feaff"))
			var rise := 0.0 if vfx.reduced_motion else age * 35.0
			vfx.motif("coin", point + Vector2(29, -43 - rise), 2.0, 0, Color("ffdd91"), alpha)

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
