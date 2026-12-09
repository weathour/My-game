extends Control
signal skill_hovered(anchor: Control)
signal skill_unhovered(anchor: Control)
const JIA_APPEARANCE := preload("res://scripts/content/jia_appearance.gd")
## Reuses the shipped HUD widgets; reads the new session without importing Player.
const ROW := preload("res://scripts/ui/shared/team_role_status_row.gd")
const PORTRAIT := preload("res://scripts/ui/shared/switch_portrait_display.gd")
const ICON := preload("res://scripts/ui/shared/skill_cooldown_icon.gd")
const ART := preload("res://scripts/ui/chronicle/presentation/battle_art.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const T := preload("res://scripts/ui/chronicle/common/chronicle_theme.gd")
const MECHANIC := preload("res://scripts/ui/chronicle/battle/battle_mechanic_status.gd")
const INFO := preload("res://scripts/content/skill_information.gd")
var jia_appearance := JIA_APPEARANCE.COMMON
var battle: RefCounted
var definitions: Dictionary
var support_text: Dictionary
var band: Control
var rows: Array = []
var experience: ProgressBar
var experience_label: Label
var switch_label: Label
var dash_label: Label
var dodge_feedback_until := 0.0
var band_height := 170.0
const WIDTH := 1008.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	band = Control.new()
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(band)
	for i in 3:
		var row := ROW.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		band.add_child(row)
		var portrait := PORTRAIT.new()
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(portrait)
		var empty := T.label("辅助空位", 15, Color("c2b79d"))
		band.add_child(empty)
		var mechanic := T.label("", 12, T.GOLD)
		row.add_child(mechanic)
		var support := T.label("", 11, T.LIGHT)
		support.position = Vector2(530, 1)
		support.add_theme_constant_override("line_spacing", -2)
		support.add_theme_color_override("font_outline_color", Color("30171d"))
		support.add_theme_constant_override("outline_size", 2)
		row.add_child(support)
		var slots: Array = []
		for j in 4:
			var icon := ICON.new()
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(icon)
			var glyph := T.label("", 15, Color("fff0c9"))
			icon.add_child(glyph)
			glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			var text := T.label("", 13, Color("e9dec3"))
			row.add_child(text)
			var hit: Control
			if j >= 2:
				hit = Control.new()
				hit.name = "manual_skill_hit_%d_%d" % [i, j - 2]
				hit.mouse_filter = Control.MOUSE_FILTER_PASS
				hit.set_meta("skill_slot", j - 2)
				hit.mouse_entered.connect(func(): skill_hovered.emit(hit))
				hit.mouse_exited.connect(func(): skill_unhovered.emit(hit))
				row.add_child(hit)
			slots.append({"icon":icon, "glyph":glyph, "label":text, "hit":hit})
		rows.append({"row":row, "portrait":portrait, "slots":slots, "empty":empty, "mechanic":mechanic, "support":support})
	experience = T.bar(band, 0, 100, Color("b6a16a"))
	experience.position = Vector2(0, 134)
	experience.size = Vector2(700, 8)
	experience_label = T.label("", 12, Color("dfd8c1"))
	experience_label.position = Vector2(8, 144)
	band.add_child(experience_label)
	switch_label = T.label("", 13, Color("d9ccae"))
	switch_label.position = Vector2(715, 132)
	band.add_child(switch_label)
	dash_label = T.label("", 13, T.LIGHT)
	dash_label.name = "dash_status"
	dash_label.add_theme_color_override("font_outline_color", Color("152019"))
	dash_label.add_theme_constant_override("outline_size", 3)
	band.add_child(dash_label)
	resized.connect(_layout)
	_layout()
	refresh()

func _layout() -> void:
	if band == null: return
	var factor := minf(1.0, maxf(0.1, (size.x - 24) / WIDTH))
	band.scale = Vector2.ONE * factor
	band.position = Vector2((size.x - WIDTH * factor) * 0.5, 3)
	custom_minimum_size.y = band_height * factor

func refresh() -> void:
	if band == null: return
	# Stable party slots: no duplicate portrait when only one or two members exist.
	var y := 0.0
	for i in 3:
		var entry: Dictionary = rows[i]
		var row: Control = entry.row
		var present: bool = i < battle.members.size()
		row.visible = present
		entry.empty.visible = not present
		var active: bool = present and i == battle.active
		# Only rows with actual mechanism state need the extra reading line.
		var id: String = battle.members[i] if present else ""
		var model: Dictionary = MECHANIC.build(battle, id, definitions) if present else {"text":"", "active":false}
		var has_status: bool = not str(model.text).is_empty()
		var base_height := 52.0 if active else 35.0
		row.position = Vector2(8 if active else 0, y)
		row.size = Vector2(WIDTH - (8 if active else 0), base_height + (16 if has_status else 0))
		entry.empty.position = Vector2(24, y + 8)
		y += row.size.y + 4
		var mechanic_name := "member_mechanic_" + id
		if str(entry.mechanic.name) != mechanic_name: entry.mechanic.name = mechanic_name
		entry.mechanic.text = model.text
		entry.mechanic.visible = has_status
		entry.mechanic.position = Vector2(365, base_height - 2)
		var support_name := "member_support_" + id
		if str(entry.support.name) != support_name: entry.support.name = support_name
		entry.support.text = support_text.get(id, {}).get("stacked", "")
		entry.support.visible = not active and not entry.support.text.is_empty()
		var status_color: Color = T.GOLD if model.active else T.MUTED
		if entry.mechanic.get_theme_color("font_color") != status_color:
			entry.mechanic.add_theme_color_override("font_color", status_color)
		if not present: continue
		var actor: RefCounted = battle.characters[id]
		var state := "阵亡 · 等待泉水" if actor.dead else "前台" if active else "后台支援"
		if not active and not actor.dead and C.definition(id).support == null: state = "后台待命"
		row.set_status({"role_id":id, "role_name":definitions[id].name, "current_health":actor.hp, "max_health":actor.stats.hp,
			"current_mana":actor.mp, "max_mana":actor.stats.mp}, "当前" if active else _switch_key(i), "%s · Lv.%d" % [state, actor.level], active)
		row.modulate = Color("a29b98") if actor.dead else Color.WHITE
		var portrait: Control = entry.portrait
		portrait.size = Vector2.ONE * (78 if active else 61)
		portrait.position = Vector2(117 if active else 96.5, base_height * .5) - portrait.size * .5
		portrait.set_role_scene(id, ART.portrait(id, jia_appearance))
		portrait.modulate = ART.tint(id)
		portrait.set_state(battle.switch_cooldown / .5, active)
		var definition := C.definition(id)
		var routine: Array = definition.get("automatic", [])
		var skills: Array = [C.basic(id, battle.equipment), routine[0] if active and not routine.is_empty() else definition.get("support") if not active else null]
		var manuals: Array = definition.manual
		for j in 2: skills.append(manuals[j] if j < manuals.size() else null)
		# Reuse the standby basic-attack space when support has landed.
		entry.slots[0].label.visible = not entry.support.visible
		if entry.support.visible:
			entry.slots[0].icon.hide()
		else:
			_skill(entry.slots[0], skills[0], actor, active, 0, base_height)
		for j in range(1, 4): _skill(entry.slots[j], skills[j], actor, active, j, base_height)
	experience.position.y = y
	experience_label.position.y = y + 10
	switch_label.position.y = y + 10
	dash_label.position = Vector2(435, y + 10)
	MECHANIC.refresh_dash(dash_label, battle, dodge_feedback_until)
	var next_height := maxf(170, y + 36)
	if not is_equal_approx(next_height, band_height):
		band_height = next_height
		_layout()
	var actor: RefCounted = battle.current()
	experience.max_value = C.xp_required(actor.level)
	experience.value = actor.xp
	experience_label.text = "%s 经验 %.1f / %d" % [definitions[actor.id].name, actor.xp, experience.max_value]
	switch_label.text = "切换冷却 %.1fs" % battle.switch_cooldown if battle.switch_cooldown > 0 else "Q / E 切换 · J / K 关键技能"

func _switch_key(index: int) -> String:
	if battle.characters[battle.members[index]].dead: return "阵亡"
	var alive: Array = []
	for i in battle.members.size():
		if not battle.characters[battle.members[i]].dead: alive.append(i)
	if alive.size() == 2: return "Q / E"
	return "E" if posmod(index - battle.active, battle.members.size()) == 1 else "Q"

func _skill(slot: Dictionary, skill: Resource, actor: RefCounted, active: bool, index: int, height: float) -> void:
	var icon: Control = slot.icon
	var side := 36.0 if active else 28.0
	icon.size = Vector2.ONE * side
	icon.position = Vector2([530, 635, 746, 873][index], (height - side) * .5)
	var label: Label = slot.label
	label.position = icon.position + Vector2(side + 4, 0)
	if is_instance_valid(slot.hit):
		slot.hit.position = icon.position - Vector2(2, 2)
		slot.hit.size = Vector2(124, side + 4)
		if slot.hit.get_meta("skill_character_id", "") != actor.id:
			slot.hit.set_meta("skill_character_id", actor.id)
	var font_size := 12 if active else 11
	if label.get_theme_font_size("font_size") != font_size:
		label.add_theme_font_size_override("font_size", font_size)
	if label.get_theme_constant("line_spacing") != -2:
		label.add_theme_constant_override("line_spacing", -2)
	if skill == null:
		icon.visible = index >= 2
		if index >= 2:
			icon.set_auto_mode(false)
			icon.set_state(false, Color("514938"), 0)
			slot.glyph.text = "J" if index == 2 else "K"
			label.text = INFO.ui("not_equipped")
		else: label.text = ""
		return
	icon.visible = true
	var unlocked: bool = actor.level >= skill.unlock_level and not actor.dead
	var remaining: float = actor.cooldowns.get(skill.id, 0.0)
	var manual := index >= 2
	var cost: float = battle.manual_cost(skill, actor.id) if manual else 0.0
	var enough: bool = actor.mp >= cost
	var color := Color("514938") if manual else Color("294a45")
	icon.set_state(unlocked, color, remaining / (1.0 / actor.stats.speed if index == 0 else maxf(.01, skill.cooldown)))
	icon.set_auto_mode(not manual and unlocked and (active or index == 1))
	icon.process_mode = Node.PROCESS_MODE_DISABLED if battle.paused else Node.PROCESS_MODE_INHERIT
	slot.glyph.text = ("J" if index == 2 else "K") if manual and active else "备" if manual else "援" if index == 1 and not active else "自"
	slot.glyph.modulate = Color.WHITE if unlocked and enough else Color("a49d93")
	var detail := "Lv.%d" % skill.unlock_level if not unlocked else "%.1fs" % remaining if remaining > 0 else "%s魔法" % MECHANIC.number(cost) if manual else "自动"
	if manual and unlocked and not enough: detail = "魔法不足"
	if not active and index == 0: detail = "前台普攻"
	if actor.dead: detail = "阵亡"
	label.text = "%s\n%s" % [skill.title, detail]
