extends RefCounted
## Shared immutable atlases. The battle view owns draw lists, materials and time.
const MOTIFS := preload("res://scripts/ui/chronicle/presentation/combat_pixel_motifs.gd")
const ROOT := "res://assets/vfx/chronicle/"
const MANIFEST := ROOT + "manifest.json"
const WARLORD := "slash_warlord_arc"
const IAIJUTSU := "slash_iaijutsu_silver"
const THRUST := "thrust_spear_lance"
const FORGE := "smash_molten_forge"
const BAGUA := "seal_bagua_vortex"
const BASTION := "ward_iron_bastion"
const LOTUS := "lotus_jade_heal"
const FROST := "burst_frost_shatter"
const THUNDER := "burst_thunderbolt"
const MIASMA := "burst_venom_miasma"
const COMET := "projectile_arcane_comet"
const HIT := "impact_slash_burst"
const SHATTER := "impact_poise_shatter"
const DODGE := "dodge_perfect_flash"
const OIL := "explosion_oil_jar"
const PLAGUE_LANTERN := "boss_plague_lantern"
const GHOST_FLAME := "boss_ghost_flame_pillar"
const SOUL_WISP := "boss_soul_wisp"
const OCCULT_SHATTER := "boss_occult_shatter"
const LUBU_ARC := "boss_lubu_halberd_arc"
const SKY_HALBERD := "boss_sky_halberd"
const LAVA_FISSURE := "boss_lava_fissure"
const SKY_DETONATION := "boss_sky_detonation"
const WARLORD_CHARGE := "boss_warlord_charge"
const HOSTILE_ORB := "enemy_hostile_orb"
const ENERGY_LINK := "energy_link"
const ARENA_LIGHT := "arena_light"

enum Playback { CONTACT, START, LOOP, HOLD }
enum Pass { BASE, ADD, ENERGY, FLAME, RIM }
const SHADERS := {
	Pass.ENERGY: preload("res://assets/shaders/vfx/pixel_energy_flow.gdshader"),
	Pass.FLAME: preload("res://assets/shaders/vfx/ember_flame.gdshader"),
	Pass.RIM: preload("res://assets/shaders/vfx/shockwave_rim.gdshader"),
}
const RIMS := {FORGE:Color("ffad52"), BASTION:Color("c3eaa4"), SHATTER:Color("ffd692"),
	DODGE:Color("fff0b4"), OIL:Color("ff9e54"), THUNDER:Color("c4b4ff"),
	SKY_DETONATION:Color("ff9259"), WARLORD_CHARGE:Color("ff5549"), HOSTILE_ORB:Color("ff9c64")}
const FLAMES := [FORGE, OIL, PLAGUE_LANTERN, GHOST_FLAME, LAVA_FISSURE]
const MAX_STAMPS := 240

static var _sheets: Dictionary = {}
var materials: Dictionary = {}
var ground: Array[Dictionary] = []
var foreground: Array[Dictionary] = []
var vfx_time := 0.0
var reduced_motion := false
var reduced_flash := false
var _white: Texture2D
var _link_texture: Texture2D

class Layer:
	extends Node2D
	var stamps: Array[Dictionary]
	var pass_kind: int
	var rim_texture: Texture2D

	func _draw() -> void:
		for stamp in stamps:
			if pass_kind == Pass.RIM:
				if stamp.rim.a <= 0.0: continue
				draw_set_transform(stamp.point)
				draw_texture_rect(rim_texture, stamp.rim_rect, false, stamp.rim)
			elif pass_kind == Pass.BASE:
				if stamp.add: continue
				if stamp.has("line"):
					draw_set_transform(Vector2.ZERO)
					draw_polyline(stamp.line, Color("210f1e", stamp.tint.a), stamp.width * .52, true)
					draw_polyline(stamp.line, stamp.tint, stamp.width * .21, true)
				else:
					_draw_sheet(stamp, stamp.tint)
			elif pass_kind == Pass.ADD:
				if not stamp.add: continue
				_draw_sheet(stamp, Color(stamp.tint, stamp.glow * 0.65))
			elif pass_kind == stamp.shader_pass:
				_draw_sheet(stamp, Color(stamp.tint, stamp.glow))

	func _draw_sheet(stamp: Dictionary, tint: Color) -> void:
		if stamp.has("polygon"):
			draw_set_transform(Vector2.ZERO)
			draw_colored_polygon(stamp.polygon, tint, stamp.uv, stamp.texture)
			return
		draw_set_transform(stamp.point, stamp.angle)
		draw_texture_rect_region(stamp.texture, stamp.rect, stamp.region, tint)

static func sheets() -> Dictionary:
	if not _sheets.is_empty(): return _sheets
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not parsed is Dictionary or not parsed.get("sheets") is Dictionary:
		push_error("Chronicle VFX manifest could not be loaded")
		return _sheets
	for id in parsed.sheets:
		var data: Dictionary = parsed.sheets[id]
		var texture := load(ROOT + str(data.file)) as Texture2D
		var cell := Vector2(data.cell_size[0], data.cell_size[1])
		var count := int(data.frame_count)
		if texture == null or texture.get_size() != Vector2(cell.x * count, cell.y):
			push_error("Invalid Chronicle VFX sheet: " + str(id))
			continue
		var entry := {"texture":texture, "cell":cell, "frames":count, "contact":int(data.contact_frame),
			"pivot":Vector2(data.pivot[0], data.pivot[1]), "add":data.default_blend_mode == "add"}
		entry.make_read_only()
		_sheets[id] = entry
	_sheets.make_read_only()
	return _sheets

func make_base(layer_name: String, stamps: Array[Dictionary]) -> Node2D:
	return _layer(layer_name, stamps, Pass.BASE)

func make_glow(layer_name: String, stamps: Array[Dictionary]) -> Node2D:
	var layer := _layer(layer_name, stamps, Pass.ADD)
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	additive.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	layer.material = additive
	if materials.is_empty():
		for kind in SHADERS:
			var shader_material := ShaderMaterial.new()
			shader_material.shader = SHADERS[kind]
			materials[kind] = shader_material
		var white := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
		white.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(white)
	for kind in SHADERS:
		var child := _layer(str(Pass.keys()[kind]).to_snake_case(), stamps, kind)
		child.material = materials[kind]
		child.rim_texture = _white
		layer.add_child(child)
	return layer

func _layer(layer_name: String, stamps: Array[Dictionary], kind: Pass) -> Layer:
	var layer := Layer.new()
	layer.name = layer_name
	layer.stamps = stamps
	layer.pass_kind = kind
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return layer

func begin_frame(clock: float, low_motion: bool, low_flash: bool) -> void:
	ground.clear()
	foreground.clear()
	vfx_time = clock
	reduced_motion = low_motion
	reduced_flash = low_flash
	for shader_material: ShaderMaterial in materials.values():
		shader_material.set_shader_parameter("vfx_time", vfx_time)
		shader_material.set_shader_parameter("motion_enabled", not low_motion)
		shader_material.set_shader_parameter("pulse_enabled", not low_motion and not low_flash)

static func frame_index(sheet: Dictionary, progress: float, low_motion: bool, playback: Playback = Playback.CONTACT) -> int:
	if low_motion or playback == Playback.HOLD: return sheet.contact
	var first: int = sheet.contact if playback == Playback.CONTACT else 0
	var age := fposmod(progress, 1.0) if playback == Playback.LOOP else clampf(progress, 0, 1)
	return mini(sheet.frames - 1, first + floori(age * (sheet.frames - first)))

func sprite(id: String, point: Vector2, extent: Vector2, angle: float, progress: float, opacity: float,
		on_ground: bool = false, tint: Color = Color.WHITE, playback: Playback = Playback.CONTACT,
		clip: Rect2 = Rect2()) -> void:
	var stamps := ground if on_ground else foreground
	if stamps.size() >= MAX_STAMPS or opacity <= 0.0: return
	var sheet: Dictionary = sheets().get(id, {})
	if sheet.is_empty(): return
	var cell: Vector2 = sheet.cell
	var index := frame_index(sheet, progress, reduced_motion, playback)
	var glow := _glow_strength(opacity)
	var rim := Color.TRANSPARENT
	if RIMS.has(id) and playback == Playback.CONTACT and not clip.has_area():
		var rim_tint: Color = RIMS[id]
		# The rim quad carries per-stamp lifetime in red. G/B carry its color.
		rim = Color(clampf(progress, 0, 1), rim_tint.g, rim_tint.b, glow * .56)
	var diameter := Vector2(extent.x * 1.05, extent.y * (.72 if on_ground else 1.05))
	if id == SKY_DETONATION: diameter = Vector2(extent.x * 1.46, extent.x * .89)
	var stamp := {"id":id, "point":point, "angle":angle, "frame":index, "texture":sheet.texture,
		"rect":Rect2(-Vector2(sheet.pivot) * (extent / cell), extent),
		"region":Rect2(Vector2(cell.x * index, 0), cell),
		"tint":Color(tint, opacity * (.72 if reduced_flash else 1.0)), "add":sheet.add,
		"glow":glow, "rim":rim, "rim_rect":Rect2(-diameter * .5, diameter),
		"shader_pass":Pass.FLAME if id in FLAMES else Pass.ENERGY}
	if not clip.has_area() or _clip_stamp(stamp, clip): stamps.append(stamp)

# Tiny silhouette inlays carry no additive pass. Their narrow dark edges survive
# against an illuminated sheet, and a dense scene reserves slots for larger cues.
func motif(id: String, point: Vector2, pixel_scale: float, turn: float, tint: Color, opacity: float,
		on_ground := false) -> void:
	var stamps := ground if on_ground else foreground
	if opacity <= .02 or stamps.size() >= MAX_STAMPS / 2: return
	var tex := MOTIFS.texture(id)
	var size := tex.get_size() * pixel_scale
	stamps.append({"id":"motif_" + id, "point":point, "angle":turn, "frame":0, "texture":tex,
		"rect":Rect2(-size * .5, size), "region":Rect2(Vector2.ZERO, tex.get_size()),
		"tint":Color(tint, opacity * (.80 if reduced_flash else 1.0)), "add":false, "glow":0.0,
		"shader_pass":Pass.BASE, "rim":Color.TRANSPARENT})

func _glow_strength(opacity: float) -> float:
	return clampf(opacity, 0, 1) * (.11 if reduced_flash else .22 if reduced_motion else .40)

static func _clip_stamp(stamp: Dictionary, clip: Rect2) -> bool:
	var rect: Rect2 = stamp.rect
	var pose := Transform2D(stamp.angle, stamp.point)
	var quad := PackedVector2Array([pose * rect.position, pose * Vector2(rect.end.x, rect.position.y),
		pose * rect.end, pose * Vector2(rect.position.x, rect.end.y)])
	var bounds := Rect2(quad[0], Vector2.ZERO).expand(quad[1]).expand(quad[2]).expand(quad[3])
	if clip.encloses(bounds): return true
	if not clip.intersects(bounds): return false
	var clipped := Geometry2D.intersect_polygons(quad, PackedVector2Array([clip.position,
		Vector2(clip.end.x, clip.position.y), clip.end, Vector2(clip.position.x, clip.end.y)]))
	if clipped.is_empty(): return false
	var region: Rect2 = stamp.region
	var atlas_size: Vector2 = stamp.texture.get_size()
	var inverse := pose.affine_inverse()
	var uv := PackedVector2Array()
	for point in clipped[0]:
		var ratio := ((inverse * point - rect.position) / rect.size).clamp(Vector2.ZERO, Vector2.ONE)
		uv.append((region.position + ratio * region.size) / atlas_size)
	stamp.polygon = clipped[0]
	stamp.uv = uv
	return true

func link(points: PackedVector2Array, width: float, tint: Color, opacity: float, on_ground: bool) -> void:
	var stamps := ground if on_ground else foreground
	if stamps.size() >= MAX_STAMPS or points.size() < 2 or opacity <= 0.0: return
	var side := points[0].direction_to(points[-1]).orthogonal() * width * .5
	if side.is_zero_approx(): return
	if _link_texture == null: _link_texture = _make_link_texture()
	var polygon := PackedVector2Array()
	var uv := PackedVector2Array()
	var last := points.size() - 1
	for index in points.size():
		polygon.append(points[index] - side)
		uv.append(Vector2(float(index) / last, 0))
	for index in range(last, -1, -1):
		polygon.append(points[index] + side)
		uv.append(Vector2(float(index) / last, 1))
	stamps.append({"id":ENERGY_LINK, "line":points, "width":width, "texture":_link_texture,
		"polygon":polygon, "uv":uv, "tint":Color(tint, opacity * (.67 if reduced_flash else 1.0)),
		"add":false, "shader_pass":Pass.ENERGY, "glow":_glow_strength(opacity), "rim":Color.TRANSPARENT})

static func _make_link_texture() -> ImageTexture:
	var strip := Image.create_empty(96, 10, false, Image.FORMAT_RGBA8)
	for x in range(2, strip.get_width() - 2):
		var flicker := .66 if (x * 17 % 31) < 11 else 1.0
		for y in range(2, 8):
			var intensity := .93 if y in [4, 5] else .59 if y in [3, 6] else .35
			strip.set_pixel(x, y, Color(intensity * flicker, intensity * flicker, intensity * flicker, 1.0))
	return ImageTexture.create_from_image(strip)

func light(texture: Texture2D, point: Vector2, extent: Vector2, color: Color) -> void:
	if ground.size() >= MAX_STAMPS: return
	ground.append({"id":ARENA_LIGHT, "point":point, "angle":0.0, "texture":texture,
		"rect":Rect2(-extent * .5, extent), "region":Rect2(Vector2.ZERO, texture.get_size()),
		"tint":color, "add":true, "shader_pass":Pass.ADD, "rim":Color.TRANSPARENT,
		"glow":color.a * (.32 if reduced_flash else .78 if reduced_motion else 1.0)})
