extends Button
## One card is one focusable action. Art and dynamic text remain separate.
const T := preload("res://scripts/ui/chronicle/common/chronicle_theme.gd")
const ART := preload("res://scripts/ui/chronicle/common/chronicle_portraits.gd")
const RARITY := preload("res://scripts/ui/chronicle/common/card_rarity.gd")
var character_id := ""
var character_name := ""
var subtitle := ""
var specialty := ""
static var washes := {}
var badge := ""
var selected_card := false
var selected_badge := "已选"
var compact := false
var important := false
var fallen := false
var rarity := "common"
var portrait: Texture2D
var appearance := ART.JIA_APPEARANCE.COMMON

func configure(id: String, title: String, line: String, tag: String = "", chosen: bool = false, tier: String = "common", appearance_context: String = ART.JIA_APPEARANCE.COMMON) -> void:
	character_id = id
	character_name = title
	subtitle = line
	badge = tag
	selected_card = chosen
	rarity = tier
	appearance = appearance_context
	portrait = ART.texture(id, appearance)
	tooltip_text = title + " · " + RARITY.style(rarity).label + "\n" + line
	if not specialty.is_empty(): tooltip_text += "\n" + specialty
	queue_redraw()

func _ready() -> void:
	text = ""
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for key in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(key, StyleBoxEmpty.new())
	for event in [mouse_entered, mouse_exited, focus_entered, focus_exited]: event.connect(queue_redraw)
	resized.connect(queue_redraw)

# Keep a hint of the tier's colour in the wash and caption. A single
# shared gradient per tier keeps all 38 thumbnails cheap to redraw.
static func _wash(tier: String) -> Texture2D:
	if not washes.has(tier):
		var field: Color = RARITY.style(tier).field
		var wash := GradientTexture2D.new()
		wash.gradient = Gradient.new()
		wash.gradient.colors = PackedColorArray([
			Color("d8c495").lerp(field, .22), Color("383e31").lerp(field, .38)])
		wash.fill_from = Vector2(.45, .22)
		wash.fill_to = Vector2(1.0, 1.0)
		wash.fill = GradientTexture2D.FILL_RADIAL
		washes[tier] = wash
	return washes[tier]

func _centered(font: Font, value: String, baseline: float, points: int, tone: Color) -> void:
	var width := size.x - 10
	var measured := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	if measured > width: points = maxi(10, floori(points * width / measured))
	draw_string(font, Vector2(5, baseline), value, HORIZONTAL_ALIGNMENT_CENTER, width, points, tone)

func _stamp(value: String, y: float, red: bool, ink: Color, points: int = 12) -> void:
	if value.is_empty(): return
	var font := T.FONT.get_reading_font()
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x + 12
	draw_rect(Rect2(2, y, width, points + 9), Color("873929") if red else Color("13241feb"))
	draw_string(font, Vector2(8, y + points + 2), value, HORIZONTAL_ALIGNMENT_LEFT, width - 12, points, ink)

func _draw() -> void:
	if size.x < 12 or size.y < 52: return
	var style := RARITY.style(rarity)
	var rect := Rect2(Vector2.ZERO, size)
	var reward := not specialty.is_empty()
	var large := reward and size.x > 246
	var footer := (98 if large else 73 if compact else 87) if reward else (46 if compact else 61)
	var area := Rect2(2, 2, size.x - 4, size.y - footer - 2)
	var tier_color: Color = style.edge.lerp(T.INK, .36)
	var ink := T.DARK.lerp(style.footer, .3)
	draw_rect(rect, ink)
	if portrait != null and area.size.y > 0:
		draw_texture_rect(_wash(rarity), area, false, Color("8d9086") if fallen else Color.WHITE)
		draw_texture_rect_region(portrait, area, portrait_source_rect(area.size), Color("777a72") if fallen else ART.tint(character_id))
		draw_rect(Rect2(2, area.end.y, size.x - 4, 1), tier_color.darkened(.38))
	if is_hovered(): draw_rect(rect.grow(-2), Color(1, .91, .65, .06))
	var title_size := 26 if large else (19 if reward else 17) if compact else 23
	var top := size.y - footer
	_centered(T.FONT.get_heading_font(), character_name, top + title_size + 4, title_size, T.LIGHT)
	if reward:
		var reading := T.FONT.get_reading_font()
		_centered(reading, specialty, top + (57 if large else 44 if compact else 51), 18 if large else 14 if compact else 16, T.GOLD)
		_centered(reading, subtitle, size.y - 10, 16 if large else 12 if compact else 14, Color("ffba9d") if fallen else T.INK)
		var tier := str(style.label) + (" · 重要" if important else "")
		_stamp(tier, top - 22, false, tier_color)
	else:
		_centered(T.FONT.get_reading_font(), subtitle, size.y - 8, 12 if compact else 14, tier_color)
		if size.y >= 130 and rarity != "hero": _stamp(style.label, top - 20, false, tier_color, 11)
	var tag := "阵亡" if fallen else badge
	if selected_card and not selected_badge.is_empty(): tag = selected_badge
	_stamp(tag, 6, fallen or (selected_card and not selected_badge.is_empty()), T.LIGHT, 14 if reward else 12)
	var edge := T.GOLD if selected_card else tier_color.darkened(.44)
	draw_rect(rect.grow(-1), edge, false, 2 if selected_card else 1)
	if selected_card: draw_rect(Rect2(1, size.y - 4, size.x - 2, 3), T.GOLD)
	if has_focus(): draw_rect(rect.grow(-3), T.LIGHT, false, 2)

func portrait_source_rect(area_size: Vector2) -> Rect2:
	if portrait == null or area_size.x <= 0 or area_size.y <= 0: return Rect2()
	var source: Vector2 = portrait.get_size()
	var ratio := maxf(area_size.x / source.x, area_size.y / source.y)
	var crop := area_size / ratio
	return Rect2((source - crop) * ART.card_anchor(character_id), crop)
