extends SceneTree
## Isolated campaign fixtures cover the read-only brief, all four concrete
## draft shapes and the distinction between party membership and past entry.
const SHELL := preload("res://scenes/chronicle/chronicle_shell.tscn")
const DETAILS := preload("res://scripts/ui/chronicle/common/character_detail_projection.gd")
const PARTY := preload("res://scripts/ui/chronicle/pages/chronicle_party_summary.gd")
const REWARD := preload("res://scripts/ui/chronicle/pages/chronicle_reward_page.gd")
const FIRST := ["N01", "N04", "N07", "N13", "N16"]
const FINAL := ["M01", "F01", "N03", "M04", "F03", "N09", "M03"]
var viewport: SubViewport
var shell: Control
var state: RefCounted
var checks := 0
var failures := 0
var output := ""

func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): output = arg.trim_prefix("--capture=")
	call_deferred("run")

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func frames() -> void:
	for i in 6: await process_frame

func control(id: String) -> Control:
	return shell.find_child(id, true, false) as Control

func fits(id: String) -> void:
	var target := control(id)
	var bounds := Rect2(Vector2.ZERO, Vector2(viewport.size))
	expect(target != null and target.is_visible_in_tree() and bounds.encloses(target.get_global_rect()), id + " fits " + str(viewport.size))

func capture(id: String) -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(output)
	var path := output.path_join("%s-%d.png" % [id, viewport.size.x])
	expect(viewport.get_texture().get_image().save_png(path) == OK, "capture " + id)

func briefings() -> void:
	for stage in state.campaign.battle_order:
		state.data.current = stage
		state.data.available = [stage]
		var description := PARTY.briefing(state, true)
		expect(not description.terrain.is_empty() and not description.danger.is_empty(), "battle information " + stage)
		expect(description.location == state.nodes[stage].name and description.boss == state.campaign.stages[stage].boss_name, "defender " + stage)
	for stage in state.campaign.map_notes.effects:
		state.data.current = stage
		state.data.available = [stage]
		for previous in state.campaign.map_notes.effects[stage]:
			state.data.completed = [previous]
			expect(PARTY.briefing(state, true).terrain == state.campaign.map_notes.effects[stage][previous], "actual approach " + previous)
	state.data.current = "B04"
	state.data.available = ["B04", "B05"]
	expect(PARTY.briefing(state, false).is_empty(), "no assumed path before choosing a branch")

func draft(final: bool, extra: bool) -> void:
	state.reset(false)
	var ids := FINAL if final else FIRST
	var picks := (3 if final else 2) + int(extra)
	var stage := "B18" if final else "B01"
	state.data.current = stage
	state.data.available = [stage]
	if final:
		state.data.pool = FINAL.duplicate()
		for id in ["N03", "F01", "M04"]:
			state.data.owned[id] = state.new_character(id)
		state.data.owned.F01.hp = 0
		state.data.owned.F01.dead = true
		state.data.owned.N03.hp = 1
		state.data.owned.N03.mp = 2
		state.data.owned.N03.xp = 7
	state.data.pending = {"node":stage, "candidates":ids, "selected":ids.slice(0, picks), "picks":picks, "extra":extra}
	expect(state.valid(state.data), "formal draft with %d choices" % picks)
	var before: Dictionary = state.data.duplicate(true)
	shell.open_page("reward")
	await frames()
	for id in ids:
		var card := control("reward_card_" + id)
		fits(card.name)
		expect(card.specialty == DETAILS.CARD_ACTIONS[id], "distinguishing action " + id)
	if final:
		control("reward_card_F01").grab_focus()
		expect("不复活" in control("reward_card_F01").subtitle and "仍然阵亡" in control("reward_person_gain").text, "upgrade cannot revive")
		expect("回满" in control("reward_card_N03").subtitle, "alive duplicate refills")
	else:
		for label in shell.frame.find_children("*", "Label", true, false):
			expect("艾玛" not in label.text, "no recruit name before first reward")
		expect("新获得" in control("reward_card_N01").subtitle, "first acquisition")
	fits("reward_claim")
	expect(not control("reward_claim").disabled and state.data == before, "full read-only selection")
	await capture("draft-%d-pick-%d" % [ids.size(), picks])
	if final:
		var forecast := REWARD.forecast(state.data, "N03")
		expect(state.claim_reward(), "commit verified selection")
		var alive: Dictionary = state.data.owned.N03
		expect(alive.xp == 7 and alive.hp == state.resource_max("N03", "hp") and alive.mp == state.resource_max("N03", "mp"), "selected live card restores and keeps XP")
		expect(DETAILS.number(alive.hp) in forecast.effect and DETAILS.number(alive.mp) in forecast.effect, "forecast agrees with restored resources")
		expect(state.data.owned.F01.dead and state.data.owned.F01.hp == 0, "fallen remains fallen")

func key(code: Key, backward: bool = false) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		event.shift_pressed = backward
		viewport.push_input(event)
		await process_frame
	await frames()

func keyboard() -> void:
	var before: Dictionary = state.data.duplicate(true)
	control("character_N17").grab_focus()
	await key(KEY_SPACE)
	await key(KEY_TAB)
	expect(control("prep_member_1").has_focus(), "one Tab goes to the first position")
	await key(KEY_TAB, true)
	expect(control("prep_member_2").has_focus(), "reverse Tab goes to the second position")
	await key(KEY_ESCAPE)
	expect(state.data == before, "cancelling leaves the formation alone")
	control("character_F11").grab_focus()
	await key(KEY_ENTER)
	if viewport.size.y < 650:
		expect(is_instance_valid(shell.character_sheet), "compact activation opens details")
		await key(KEY_ESCAPE)
	expect(control("character_preview_name").text == state.characters.F11.name, "preview follows selected card")
	expect(control("character_F11").has_focus(), "keyboard focus follows card after reflow")
	var picker := control("prep_gear_weapon") as OptionButton
	picker.grab_focus()
	await key(KEY_ENTER)
	expect(picker.get_popup().visible, "keyboard opens weapon list")
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	expect(state.data.equipped.weapon == "long_spear", "keyboard chooses another weapon")
	expect(control("prep_gear_weapon").has_focus() and not control("prep_gear_weapon").tooltip_text.is_empty(), "weapon effect and focus survive refresh")

func formation() -> void:
	state.reset(false)
	state.data.inventory.append("long_spear")
	state.data.current = "B12"
	state.data.available = ["B12"]
	state.data.battle_story_contexts = {"B02":["JIA", "F11", "N16"]}
	state.data.party = ["F03", "F11"]
	state.data.pool.append_array(["F11", "F03", "F08"])
	for id in ["F03", "F11", "N16", "N17"]:
		state.data.owned[id] = state.new_character(id)
	state.data.owned.N16.dead = true
	state.data.owned.N16.hp = 0
	expect(DETAILS.participation(state.data, "F03").is_empty(), "newly equipped character has no invented victory")
	expect(DETAILS.participation(state.data, "N16") == ["B02"], "fallen removed from lineup retains entry")
	expect(DETAILS.participation({}, "JIA").is_empty(), "missing legacy records remain unknown")
	expect("编入" in DETAILS.status(state.data, "F03") and "候补" in DETAILS.status(state.data, "N17"), "current lineup and reserve")
	expect("可抽取" in DETAILS.status(state.data, "F08") and "尚未入池" in DETAILS.status(state.data, "M01"), "pool availability")
	shell.selected_character = "F03"
	shell.open_page("preparation")
	await frames()
	for id in ["party_briefing_terrain", "party_briefing_danger", "character_preview_support", "prep_start", "party_drag_hint"]:
		fits(id)
	await capture("formation")
	shell.inspect_character("N16", "profile")
	await frames()
	expect(state.nodes.B02.name in control("character_participation").text, "actual entry stage in profile")
	expect("阵亡" in control("character_sheet_status").text, "fallen current status")
	if not output.is_empty(): await create_timer(.20).timeout
	await capture("fallen")
	shell.close_character_sheet()
	await frames()
	await keyboard()

func run() -> void:
	expect(ProjectSettings.globalize_path("user://").begins_with("/tmp/"), "isolated storage")
	if failures:
		quit(1)
		return
	viewport = SubViewport.new()
	viewport.gui_embed_subwindows = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.size = Vector2i(1280, 720)
	root.add_child(viewport)
	shell = SHELL.instantiate()
	state = shell.session
	state.directory = "user://party-briefing-" + str(Time.get_ticks_usec())
	viewport.add_child(shell)
	await frames()
	for id in state.characters:
		var short: String = DETAILS.CARD_ACTIONS.get(id, "")
		expect(not short.is_empty() and short.length() <= 7, "short action " + id)
	briefings()
	for dimensions in [Vector2i(960,540), Vector2i(1280,720), Vector2i(1920,1080)]:
		viewport.size = dimensions
		await frames()
		for final in [false, true]:
			for extra in [false, true]: await draft(final, extra)
		await formation()
	viewport.queue_free()
	await frames()
	print("CHRONICLE_PARTY_BRIEFING_SMOKE ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
