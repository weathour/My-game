extends SceneTree
## Real casts feed both HUD layouts; no fabricated status dictionaries or screen mocks.
const VIEW := preload("res://scripts/ui/chronicle/battle/battle_view.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const SETTINGS := preload("res://scripts/shared/settings.gd")
const THEME := preload("res://scripts/ui/chronicle/common/chronicle_theme.gd")
var checks := 0
var failures := 0
var viewport: SubViewport
var view: Control
var definitions := {}
var capture_dir := ""
var focus_capture := false
var focus_metrics: Array = []

func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture_dir = arg.trim_prefix("--capture=")
		if arg == "--focus-capture": focus_capture = true
	call_deferred("run")

func expect(value: bool, message: String) -> void:
	checks += 1
	if not value: failures += 1; push_error(message)

func frames(count: int = 8) -> void:
	for i in count: await process_frame

func capture(name: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(capture_dir)
	viewport.get_texture().get_image().save_png(capture_dir.path_join(name + ".png"))

func fixture(ids: Array, armor: String = "cloth_armor") -> RefCounted:
	if is_instance_valid(view):
		view.queue_free()
		await frames()
	var records := {}
	for id in ids: records[id] = C.record(id, 10)
	var stage: Dictionary = C.stage("B01")
	stage.boss_time = 10000.0
	stage.boss_kills = 10000
	stage.spawn_interval = 10000.0
	view = VIEW.new()
	view.theme = THEME.make_theme()
	view.setup({"attempt_id":"mechanic-hud", "members":ids, "characters":records, "equipment":{"weapon":"plain_blade","armor":armor,"accessory":"ember_seal"},"stage":stage,"seed":927,"node":{"id":"B01","name":"人物机制显示检查"}}, definitions)
	viewport.add_child(view)
	view.set_physics_process(false)
	await frames()
	var b: RefCounted = view.battle
	b.director.spawn_remaining = 10000.0
	var enemy: RefCounted = b.director.spawn("E01", b.position + Vector2(90, 0))
	enemy.hp = 100000
	enemy.max_hp = 100000
	enemy.cooldown = 10000
	enemy.speed = 0
	b.enemies.append(enemy)
	for actor in b.characters.values():
		actor.stats.regen = 0
		actor.cooldowns[str(C.basic(actor.id, b.equipment).id)] = 10000
		for skill in C.definition(actor.id).automatic: actor.cooldowns[str(skill.id)] = 10000
		var support: Resource = C.definition(actor.id).support
		if support != null: actor.cooldowns[str(support.id)] = 10000
	return b

func paid(b: RefCounted, id: String, index: int = 0) -> void:
	b.active = b.members.find(id)
	expect(b._cast(C.definition(id).manual[index], b.characters[id], true, true), "real paid cast " + id)
	b._resolve_hits()

func refresh() -> void:
	# Finish portrait placement deterministically; the animation itself is checked elsewhere.
	if view.hud.layout_key == SETTINGS.HUD_LAYOUT_SIMPLE: view.hud.presentation.active_layout = -1
	view.canvas.refresh(false)
	view.refresh()
	await frames()

func status(id: String) -> Label:
	if view.hud.layout_key == SETTINGS.HUD_LAYOUT_SIMPLE and view.battle.current().id == id:
		return view.hud.presentation.mechanic_text
	return view.hud.presentation.find_child("member_mechanic_" + id, true, false) as Label

func check_layout(dimensions: Vector2i) -> void:
	var bounds := Rect2(Vector2.ZERO, Vector2(dimensions))
	var labels: Array = view.hud.presentation.find_children("member_mechanic_*", "Label", true, false)
	labels.append_array(view.hud.presentation.find_children("member_support_*", "Label", true, false))
	if view.hud.layout_key == SETTINGS.HUD_LAYOUT_SIMPLE: labels.append(view.hud.presentation.mechanic_text)
	for words: Label in labels:
		if words.is_visible_in_tree():
			var minimum: Vector2 = words.get_minimum_size()
			var full_rect: Rect2 = words.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, Vector2(maxf(words.size.x, minimum.x), minimum.y))
			expect(words.size.y + .1 >= minimum.y and bounds.encloses(full_rect), "complete font-derived state height fits " + words.name + str(dimensions))
			expect(full_rect.end.y <= dimensions.y - 12, "state retains twelve-pixel bottom margin " + words.name + str(dimensions))
			if str(words.name).begins_with("member_support_"):
				if view.hud.layout_key == SETTINGS.HUD_LAYOUT_SIMPLE:
					var offset := (words.size.x - minimum.x) * .5
					var ink: Rect2 = words.get_global_transform_with_canvas() * Rect2(Vector2(offset, 0), minimum)
					var plate: Control = view.hud.presentation.band.get_child(0)
					expect(ink.end.x + 4 <= plate.get_global_rect().position.x, "compact support text leaves the main plate clear " + words.name)
				else:
					expect(minimum.x + 2 <= 105, "team support text fits inside the standby action slot " + words.name)
			if words.text.count("\n") > 0:
				var font: Font = words.get_theme_font("font")
				var required: float = font.get_height(words.get_theme_font_size("font_size")) * words.get_line_count() + words.get_theme_constant("line_spacing") * (words.get_line_count() - 1)
				expect(minimum.y + 1 >= required, "multiline rect includes every font line")
	expect(view.canvas.size == Vector2(dimensions), "status HUD leaves battlefield viewport intact")

func layouts(name: String, required: Dictionary, support: Dictionary = {}) -> void:
	for key in [SETTINGS.HUD_LAYOUT_SIMPLE, SETTINGS.HUD_LAYOUT_TEAM_BAND]:
		view.hud.set_layout(key)
		for dimensions in [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
			viewport.size = dimensions
			await frames()
			await refresh()
			check_layout(dimensions)
			for id in required:
				var words: Label = status(id)
				expect(words != null and words.visible and words.text.contains(required[id]), "actual state displayed " + name + "/" + id)
			for id in support:
				var words := view.hud.presentation.find_child("member_support_" + id, true, false) as Label
				var expected: String = support[id][key] if support[id] is Dictionary else support[id]
				expect(words != null and words.is_visible_in_tree() and words.text.replace("\n", " ") == expected, "actual support displayed " + name + "/" + id)
			if focus_capture:
				if name == "offfield-windows" and key == SETTINGS.HUD_LAYOUT_SIMPLE and dimensions.x in [960, 1280]:
					var words: Label = status("F02")
					focus_metrics.append({"viewport":str(dimensions), "control_height":words.size.y, "font_minimum_height":words.get_minimum_size().y, "line_count":words.get_line_count(), "global_rect":str(words.get_global_rect()), "bottom_margin":dimensions.y - words.get_global_rect().end.y})
					await capture(name + "-" + key + "-" + str(dimensions.x))
				if name.begins_with("actual-") and dimensions.x in [960, 1280]:
					await capture(name + "-" + key + "-" + str(dimensions.x))
			elif dimensions.x == 1280 or name in ["echo-arrows", "refund-relay", "guard-temper-shield"]:
				await capture(name + "-" + key + "-" + str(dimensions.x))
		var snapshot := {}
		for id in view.battle.members: snapshot[id] = view.battle.mechanic_status(id)
		view.toggle_pause()
		view.battle.tick(100, Vector2.ONE)
		await refresh()
		for id in view.battle.members: expect(snapshot[id] == view.battle.mechanic_status(id), "pause freezes resource projection " + id)
		view.toggle_pause()
		await refresh()

func check_actual_support() -> void:
	var b: RefCounted = await fixture(["JIA", "F03", "N13"])
	var heal := str(C.definition("F03").support.id)
	var mana := str(C.definition("N13").support.id)
	var jia: RefCounted = b.characters.JIA
	b.characters.F03.cooldowns.erase(heal)
	b.characters.N13.cooldowns.erase(mana)
	view._physics_process(1.0 / 60)
	expect(jia.shield == 51 and view.hud.support_text.F03.inline == "支援累计 加盾 51"
		and view.hud.support_text.N13.inline.is_empty(), "full-health healing contributes shield while full MP contributes no support")
	jia.hp -= 37
	jia.mp -= 10
	b.characters.F03.cooldowns.erase(heal)
	b.characters.N13.cooldowns.erase(mana)
	view._physics_process(1.0 / 60)
	view._physics_process(1.0 / 60)
	expect(jia.hp == jia.stats.hp and jia.mp == jia.stats.mp, "support caps at the actual missing resources")
	var healing_totals := {SETTINGS.HUD_LAYOUT_SIMPLE:"累计 回血37 加盾65", SETTINGS.HUD_LAYOUT_TEAM_BAND:"支援累计 回血37 加盾65"}
	await layouts("actual-recovery", {}, {"F03":healing_totals, "N13":"支援累计 回魔 10"})
	jia.hp -= 20
	b.active = 1
	b.request_skill(0)
	view._physics_process(1.0 / 60)
	expect(jia.hp == jia.stats.hp and view.hud.support_text.F03.inline == healing_totals[SETTINGS.HUD_LAYOUT_SIMPLE], "foreground heal and shield do not count as backline support")
	b = await fixture(["JIA", "N07", "N04"])
	var enemy: RefCounted = b.enemies[0]
	var bow: Resource = C.definition("N07").support
	b.characters.N07.cooldowns.erase(str(bow.id))
	var previous: float = enemy.hp
	expect(b._cast(bow, b.characters.N07, false), "backline projectile launched")
	b.active = 1
	view._physics_process(.3)
	var bow_loss := roundi(previous - float(enemy.hp))
	expect(bow_loss > 0 and view.hud.support_text.N07.inline == "支援累计 伤害 %d" % bow_loss, "projectile retains its support source after switching")
	b.active = 0
	b.characters.N04.cooldowns.erase(str(C.definition("N04").support.id))
	previous = enemy.hp
	view._physics_process(1.0 / 60)
	var spear_loss := roundi(previous - float(enemy.hp))
	expect(spear_loss > 0, "support thrust hit its target")
	await layouts("actual-damage", {}, {"N07":"支援累计 伤害 %d" % bow_loss, "N04":"支援累计 伤害 %d" % spear_loss})
	b = await fixture(["JIA", "F04", "F10"])
	jia = b.current()
	jia.shield = jia.stats.hp * .35 - 3
	var ward: Resource = C.definition("F10").support
	b.characters.F10.cooldowns.erase(str(ward.id))
	var silver: Resource = C.definition("F04").support
	b.characters.F04.cooldowns.erase(str(silver.id))
	b.request_skill(0)
	view._physics_process(2.1)
	view._physics_process(2.1)
	var blocked := {}
	b.mechanics.receive_hit(jia, 20, b.equipment, blocked)
	expect(float(blocked.shield_absorbed) > 3 and view.hud.support_text.F10.inline == "支援累计 加盾 3", "shield total is the amount actually granted, independent of absorption")
	var refund := roundi(float(C.definition("JIA").manual[0].mana_cost) * .4 / 3)
	var details := "回魔%d 伤害25" % refund
	await layouts("actual-refund-and-shield", {}, {"F04":{SETTINGS.HUD_LAYOUT_SIMPLE:"累计 " + details, SETTINGS.HUD_LAYOUT_TEAM_BAND:"支援累计 " + details}, "F10":"支援累计 加盾 3"})
	jia.stats.mp = 30000.0
	b.mechanics.refunds.append({"owner":"F04", "payer":"JIA", "cast":1, "ability":"JIA_sweep", "balance":14000.0, "portion":14000.0, "interval":1.0, "until":0.1, "life":1.0})
	b.characters.F04.stats.attack = 20000.0
	b.characters.F04.cooldowns.erase(str(silver.id))
	view._physics_process(.5)
	await layouts("actual-large-support", {}, {"F04":{SETTINGS.HUD_LAYOUT_SIMPLE:"累计 回魔1.4万 伤害1.8万", SETTINGS.HUD_LAYOUT_TEAM_BAND:"支援累计 回魔1.4万 伤害1.8万"}})

func run() -> void:
	expect(ProjectSettings.globalize_path("user://").begins_with("/tmp/"), "isolated storage")
	if failures: quit(1); return
	for person in JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/chronicle/characters.json")): definitions[person.id] = person
	var previous_layout := SETTINGS.load_hud_layout()
	SETTINGS.save_hud_layout(SETTINGS.HUD_LAYOUT_SIMPLE)
	viewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var b: RefCounted = await fixture(["JIA", "F11", "F06"])
	paid(b, "F06")
	paid(b, "F11")
	paid(b, "JIA")
	expect(b.mechanic_status("F11").value == 1 and b.mechanic_status("F06").value < 6, "real record charge and arrow use established")
	await layouts("echo-arrows", {"F11":"回响 1/2", "F06":"箭"})
	b.active = 1
	await layouts("switched-echo", {"F11":"回响 1/2", "F06":"箭"})
	b.active = 0
	b.characters.F06.dead = true
	b.characters.F06.hp = 0
	await layouts("fallen-arrows", {"F06":"停用"})
	b = await fixture(["JIA", "F04", "F10"])
	paid(b, "JIA")
	paid(b, "F10")
	b.active = 0
	b.characters.JIA.cooldowns.clear()
	var price: float = b.manual_cost(C.definition("JIA").manual[0], "JIA")
	b.characters.JIA.mp = price
	expect(price < C.definition("JIA").manual[0].mana_cost, "relay lowers real next cost")
	await layouts("refund-relay", {"F04":"待返", "F10":"接力 需换人"})
	for key in [SETTINGS.HUD_LAYOUT_SIMPLE, SETTINGS.HUD_LAYOUT_TEAM_BAND]:
		view.hud.set_layout(key)
		await refresh()
		var words: String = view.hud.presentation.skills[0].state.text if key == SETTINGS.HUD_LAYOUT_SIMPLE else view.hud.presentation.rows[0].slots[2].label.text
		expect(words.contains(String.num(price, 1)) and not words.contains("缺") and not words.contains("不足"), "HUD uses actual affordable relay price in " + key)
	b.characters.F04.dead = true
	b.characters.F04.hp = 0
	await layouts("fallen-refund", {"F04":"待返"})
	expect(not status("F04").text.contains("停用"), "issued refund is not falsely disabled with owner death")
	b = await fixture(["JIA", "F02", "F08"], "iron_armor")
	b.active = 1
	b.mechanics.receive_hit(b.characters.F02, 1, b.equipment)
	paid(b, "F02")
	b.characters.F08.cooldowns.erase(str(C.definition("F08").support.id))
	expect(b._cast(C.definition("F08").support, b.characters.F08, false), "real support tempers active guard")
	await layouts("guard-temper-shield", {"F02":"守势"})
	expect(status("F02").text.contains("淬刃") and status("F02").text.contains("盾"), "HUD keeps secondary finite window and own shield")
	b.active = 0
	await layouts("offfield-windows", {"F02":"守势"})
	expect(status("F02").text.contains("淬刃"), "off-field window remains readable after switch")
	b = await fixture(["JIA"])
	await layouts("no-resource", {})
	for key in [SETTINGS.HUD_LAYOUT_SIMPLE, SETTINGS.HUD_LAYOUT_TEAM_BAND]:
		view.hud.set_layout(key)
		await refresh()
		expect(not status("JIA").visible, "empty state has no resource text in " + key)
	await check_actual_support()
	view.queue_free()
	viewport.queue_free()
	await frames()
	SETTINGS.save_hud_layout(previous_layout)
	if focus_capture and not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
		var metrics := FileAccess.open(capture_dir.path_join("offfield-layout-metrics.json"), FileAccess.WRITE)
		metrics.store_string(JSON.stringify(focus_metrics, "  "))
	print("CHRONICLE_MECHANIC_HUD_SMOKE ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
