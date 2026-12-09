extends Control
signal skill_hovered(anchor: Control)
signal skill_unhovered(anchor: Control)
signal layout_changed
const JIA_APPEARANCE := preload("res://scripts/content/jia_appearance.gd")
## Both presentations observe the same battle; changing layout never changes it.
const SETTINGS := preload("res://scripts/shared/settings.gd")
const SIMPLE := preload("res://scripts/ui/chronicle/battle/battle_hud_simple.gd")
const TEAM := preload("res://scripts/ui/chronicle/battle/battle_hud_team.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const SUPPORT_LABELS := ["回血", "回魔", "加盾", "伤害"]
var jia_appearance := JIA_APPEARANCE.COMMON
var battle: RefCounted
var definitions: Dictionary
var presentation: Control
var layout_key := ""
var support_text := {}
var _support_abilities := {}
var _support_totals := {}
var dodge_feedback_until := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id in battle.members:
		var ability: Resource = C.definition(id).support
		if ability == null: continue
		_support_abilities[id] = str(ability.id)
		support_text[id] = {"inline":"", "stacked":""}
	set_layout(SETTINGS.load_hud_layout())

func set_layout(value: String) -> void:
	var next := SETTINGS.normalize_hud_layout(value)
	if next == layout_key and is_instance_valid(presentation): return
	layout_key = next
	if is_instance_valid(presentation):
		remove_child(presentation)
		presentation.queue_free()
	presentation = TEAM.new() if next == SETTINGS.HUD_LAYOUT_TEAM_BAND else SIMPLE.new()
	presentation.battle = battle
	presentation.definitions = definitions
	presentation.support_text = support_text
	presentation.jia_appearance = jia_appearance
	presentation.skill_hovered.connect(func(anchor: Control): skill_hovered.emit(anchor))
	presentation.skill_unhovered.connect(func(anchor: Control): skill_unhovered.emit(anchor))
	add_child(presentation)
	presentation.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	presentation.minimum_size_changed.connect(_sync_height)
	_sync_height()
	layout_changed.emit()

func _sync_height() -> void:
	custom_minimum_size.y = presentation.custom_minimum_size.y

func refresh() -> void:
	if is_instance_valid(presentation):
		presentation.dodge_feedback_until = dodge_feedback_until
		presentation.refresh()

func consume_events(events: Array) -> void:
	for event: Dictionary in events:
		if event.kind == "perfect_dodge": dodge_feedback_until = battle.director.elapsed + .8
	consume_support_events(events)

func consume_support_events(events: Array) -> void:
	if _support_abilities.is_empty() or events.is_empty(): return
	var changed := {}
	for event: Dictionary in events:
		var source: String
		var amount := Vector4.ZERO
		match event.kind:
			"ability_effect", "damage_dealt":
				if event.direct: continue
				source = event.source
				# The delivery keeps cast provenance through projectiles and switches.
				if not _support_abilities.has(source) or _support_abilities[source] != event.ability: continue
				if event.kind == "ability_effect":
					amount = Vector4(event.hp_delta, event.mp_delta, event.shield_delta if event.has("shield_delta") else 0, 0)
				else:
					amount.w = event.amount
			"mechanic":
				if event.mechanic != "refund" or not _support_abilities.has(event.id): continue
				source = event.id
				amount.y = event.amount
			_:
				continue
		if amount == Vector4.ZERO: continue
		_support_totals[source] = _support_totals.get(source, Vector4.ZERO) + amount
		changed[source] = true
	for source in changed:
		var amounts: Vector4 = _support_totals[source]
		var parts: Array[String] = []
		var compact: Array[String] = []
		for index in 4:
			if amounts[index] > 0:
				var rounded := roundi(amounts[index])
				var value := str(rounded)
				if rounded >= 10000: value = String.num(float(rounded) / 10000, 1).trim_suffix(".0") + "万"
				if rounded == 0: value = "<1"
				parts.append(SUPPORT_LABELS[index] + ("" if rounded == 0 else " ") + value)
				compact.append(SUPPORT_LABELS[index] + value)
		var details: String = parts[0] if parts.size() == 1 else " ".join(compact)
		support_text[source] = {"inline":("支援累计 " if parts.size() == 1 else "累计 ") + details,
			"stacked":"支援累计\n" + details}
