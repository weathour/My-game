extends SceneTree
const LOCAL_DRIVER := preload("res://scripts/tests/helpers/reference_walk_driver.gd")
const SHELL := preload("res://scenes/chronicle/chronicle_shell.tscn")
const TARGET := preload("res://scripts/battle/targeting.gd")
const PARTY_DRAG := preload("res://scripts/ui/chronicle/pages/chronicle_party_drag_card.gd")
const DIRECTOR := preload("res://scripts/battle/stage_director.gd")
const SETTINGS := preload("res://scripts/shared/settings.gd")
const ART := preload("res://scripts/ui/chronicle/presentation/battle_art.gd")
var shell: Control
var failures := 0
var capture_dir := ""
var viewport: SubViewport

func choose_weapon(id: String) -> void:
	var picker := shell.find_child("prep_gear_weapon", true, false) as OptionButton
	picker.show_popup()
	await frames()
	for index in picker.item_count:
		if picker.get_item_metadata(index) == id:
			picker.item_selected.emit(index)
			picker.get_popup().hide()
			break
	await frames()

func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): capture_dir = arg.trim_prefix("--capture=")
	call_deferred("run")

func expect(condition: bool, message: String) -> void:
	if not condition: failures += 1; push_error(message)

func frames(count: int = 4) -> void:
	for i in count: await process_frame

func capture(name: String) -> void:
	await frames(4)
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(capture_dir)
	viewport.get_texture().get_image().save_png(capture_dir.path_join(name + ".png"))
	expect(Vector2i(viewport.get_texture().get_size()) == viewport.size, "capture matches requested viewport")
	print("CAPTURE ", name, " ", viewport.get_texture().get_size())

func resize_view(dimensions: Vector2i) -> void:
	viewport.size = dimensions
	await frames(10)

func click(id: String) -> void:
	var button := shell.find_child(id, true, false) as Button
	expect(button != null and button.is_visible_in_tree() and not button.disabled, "usable " + id)
	if button != null and not button.disabled: button.pressed.emit()
	await frames()

func drag_character(id: String, slot: int) -> void:
	var source := shell.find_child("character_" + id, true, false) as Control
	var target := shell.find_child("prep_member_" + str(slot + 1), true, false) as Control
	expect(source != null and target != null, "drag controls for " + id)
	if source == null or target == null: return
	var scroll := shell.find_child("roster_scroll", true, false) as ScrollContainer
	scroll.ensure_control_visible(source)
	await frames()
	var start := source.get_global_rect().get_center()
	var finish := target.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = start
	motion.global_position = start
	viewport.push_input(motion)
	var click := InputEventMouseButton.new()
	click.position = start
	click.global_position = start
	click.button_index = MOUSE_BUTTON_LEFT
	click.button_mask = MOUSE_BUTTON_MASK_LEFT
	click.pressed = true
	viewport.push_input(click)
	await frames(2)
	for point in [start + Vector2(24, -18), finish]:
		motion = InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		motion.relative = point - start
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		viewport.push_input(motion)
		await frames(2)
	expect(viewport.gui_is_dragging(), "native party drag starts " + id)
	click.position = finish
	click.global_position = finish
	click.button_mask = 0
	click.pressed = false
	viewport.push_input(click)
	await frames(8)
	expect(shell.session.data.party[slot] == id, "native party drag configures " + id)

func key(code: int, pressed: bool = true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	viewport.push_input(event)
	for i in 3: await physics_frame
	if pressed:
		event = event.duplicate()
		event.pressed = false
		Input.parse_input_event(event)
		viewport.push_input(event)
		await frames(2)

func finish_story() -> void:
	if shell.page != "event": return
	# A line can take one click to reveal and another to advance. Count the
	# resolved script so a longer scene or extra companion line still fits.
	var budget: int = 2 * shell.story_view._lines.size()
	for step in budget:
		var current: String = shell.story_view.current_line_id
		await click("event_continue")
		if shell.page != "event": return
		# The reader debounces real advances to prevent accidental double input.
		if shell.story_view.current_line_id != current: await create_timer(.16).timeout
	expect(false, "linear story completes within its bounded line count")

func run() -> void:
	expect(ProjectSettings.globalize_path("user://").begins_with("/tmp/"), "isolated test saves")
	if failures: quit(1); return
	var original_layout := SETTINGS.load_hud_layout()
	SETTINGS.save_hud_layout(SETTINGS.HUD_LAYOUT_SIMPLE)
	# An actual rendered viewport avoids host window-manager/DPI resize races.
	viewport = SubViewport.new()
	viewport.size = Vector2i(1280,720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	shell = SHELL.instantiate()
	shell.session.directory = "user://chronicle_playable_ui_tests/" + str(Time.get_ticks_usec())
	viewport.add_child(shell)
	await frames(10)
	await resize_view(Vector2i(1280,720))
	await capture("01-title")
	await click("new_campaign")
	await click("modal_confirm")
	# Fixed test seed; production new campaigns receive a fresh reward stream.
	shell.session.data.reward_seed = 781103
	await click("route_forward")
	var first_line: String = shell.story_view.current_line_id
	await key(KEY_ENTER)
	expect(shell.page == "event" and shell.story_view.current_line_id == first_line, "Enter reveals the current line before advancing")
	await key(KEY_SPACE)
	var second_line: String = shell.story_view.current_line_id
	expect(second_line != first_line and shell.session.data.story_checkpoint.line == second_line, "Space advances and saves the next stable line")
	await key(KEY_ENTER)
	await create_timer(.16).timeout
	await key(KEY_ENTER)
	expect(shell.story_view.current_line_id != second_line, "keyboard continues through several story lines")
	await finish_story()
	await click("route_forward")
	await click("prep_start")
	expect(shell.page == "battle", "real combat opened")
	var view: Control = shell.battle_view
	expect(view.canvas.actor_visual.scene_file_path == "res://assets/players/jia/jia.tscn", "Jia uses his dedicated combat animation")
	expect(view.hud.layout_key == SETTINGS.HUD_LAYOUT_SIMPLE, "simple HUD preference is loaded")
	expect(view.hud.presentation.members[0].root.visible and not view.hud.presentation.members[1].root.visible and not view.hud.presentation.members[2].root.visible, "solo HUD has no duplicated party members or empty-slot labels")
	var before: Vector2 = view.battle.position
	await key(KEY_W)
	expect(view.battle.position.y < before.y, "keyboard movement")
	await key(KEY_ESCAPE)
	expect(view.battle.paused, "keyboard pause")
	var time: float = view.battle.director.elapsed
	var sprite: AnimatedSprite2D = view.canvas.actor_visual.sprite
	var animation_frame := sprite.frame
	var animation_progress := sprite.frame_progress
	await frames(12)
	expect(view.battle.director.elapsed == time, "paused game clock frozen")
	expect(sprite.frame == animation_frame and is_equal_approx(sprite.frame_progress, animation_progress), "character animation freezes with battle pause")
	await capture("02-pause")
	await key(KEY_ESCAPE)
	await play_stage(3, "03-first-battle")
	if failures: quit(1); return
	expect(shell.page == "reward" and shell.session.data.current == "B01", "real victory opens first reward")
	expect("long_spear" in shell.session.data.inventory, "equipment elite yielded weapon")
	expect(not shell.session.data.owned.has("F11") and "F11" not in shell.session.data.pending.candidates, "first reward precedes Emma recruitment and pool unlock")
	await capture("04-first-reward")
	var first_candidates: Array = shell.session.data.pending.candidates
	var auxiliary: String = "N16" if "N16" in first_candidates else str(first_candidates[0])
	var other_pick: String = ""
	for id: String in first_candidates:
		if id != auxiliary: other_pick = id; break
	await click("reward_card_" + auxiliary)
	await click("reward_card_" + other_pick)
	await click("reward_claim")
	expect(shell.page == "event" and shell.session.data.current == "S02", "first claim directly opens Emma reader")
	await finish_story()
	expect(shell.session.data.owned.has("F11") and shell.session.data.pending.is_empty(), "Emma joins after reading and consumes no reward pick")
	await click("nav_party")
	await drag_character("F11", 0)
	await drag_character(auxiliary, 1)
	await capture("05-roster")
	await choose_weapon("long_spear")
	expect(shell.page == "roster", "equipment selection stays in roster")
	expect(shell.session.data.equipped.weapon == "long_spear", "between-stage equipment change")
	await click("page_back")
	await click("route_forward")
	await choose_weapon("plain_blade")
	expect(shell.page == "preparation" and shell.session.data.equipped.weapon == "plain_blade", "preparation can switch equipment without leaving the start action")
	await choose_weapon("long_spear")
	expect(shell.session.data.equipped.weapon == "long_spear", "preparation can switch back to an owned weapon")
	await capture("06-preparation")
	(shell.find_child("prep_member_1", true, false) as Control).grab_focus()
	await key(KEY_SPACE)
	expect(not PARTY_DRAG.carried(shell).is_empty(), "pick up a living auxiliary before starting battle")
	await click("prep_start")
	view = shell.battle_view
	expect(PARTY_DRAG.carried(shell).is_empty(), "starting battle clears preparation carry")
	await key(KEY_ESCAPE)
	expect(view.battle.paused, "first battle Escape pauses after an unfinished keyboard pickup")
	await key(KEY_ESCAPE)
	expect(not view.battle.paused, "battle resumes normally after carry cleanup")
	await key(KEY_E)
	expect(view.battle.current().id == "F11", "keyboard switches to Emma")
	var emma_visual: Node = view.canvas.actor_visual
	var emma_scene: PackedScene = ART.ROSTER.get("F11")
	expect(emma_scene != null and emma_scene == ART.actor("F11") and emma_visual.scene_file_path == emma_scene.resource_path, "Emma resolves her dedicated roster scene")
	expect(str(emma_visual.get("character_id")) == "F11", "Emma actor retains its independent character identity")
	expect(emma_visual.has_method("present_cast"), "Emma actor exposes the successful-cast presentation API")
	var emma_sprite := emma_visual.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	expect(emma_sprite != null and emma_sprite.sprite_frames != null and emma_sprite.sprite_frames.has_animation(&"idle") and emma_sprite.sprite_frames.has_animation(&"special"), "Emma actor owns manifested SpriteFrames for her actions")
	expect(view.hud.presentation.actor_name.text.begins_with("艾玛") and view.hud.presentation.skills[0].key.text == "J", "simple HUD follows controlled member")
	expect(view.hud.presentation.members[0].label.text.begins_with("主") and view.hud.presentation.members[0].hp.value > 0, "protagonist health remains visible off-field")
	var mana: float = view.battle.current().mp
	await key(KEY_J)
	expect(view.battle.current().mp < mana - 20, "manual ability consumes Emma mana")
	await capture("07-emma")
	await resize_view(Vector2i(960,540))
	expect(Rect2(Vector2.ZERO, view.canvas.size).has_point(view.canvas.origin + view.battle.position * view.canvas.world_scale), "following camera keeps actor in compact viewport")
	var simple: Control = view.hud.presentation
	expect(simple.band.position.x >= 0 and simple.band.position.x + simple.WIDTH * simple.band.scale.x <= view.hud.size.x, "simple bar fits compact viewport")
	await capture("08-compact")
	await key(KEY_ESCAPE)
	var layout_choice := view.find_child("battle_hud_layout", true, false) as OptionButton
	expect(layout_choice != null, "layout can be changed while paused")
	var hp_before: float = view.battle.current().hp
	var mp_before: float = view.battle.current().mp
	var cooldowns_before: Dictionary = view.battle.current().cooldowns.duplicate()
	view.battle.current().mp = 0
	view.battle.current().cooldowns.clear()
	view.hud.refresh()
	expect(view.hud.presentation.skills[0].state.text == "缺魔", "mana shortage differs from cooldown")
	view.battle.current().mp = mp_before
	view.battle.current().cooldowns = cooldowns_before.duplicate()
	var reserve: RefCounted = view.battle.characters[view.battle.members[2]]
	reserve.dead = true
	view.hud.refresh()
	expect(view.hud.presentation.members[2].label.text == "阵亡", "fallen auxiliary has explicit unavailable state")
	reserve.dead = false
	view.hud.refresh()
	layout_choice.select(1)
	layout_choice.item_selected.emit(1)
	await frames()
	expect(view.hud.layout_key == SETTINGS.HUD_LAYOUT_TEAM_BAND and SETTINGS.load_hud_layout() == SETTINGS.HUD_LAYOUT_TEAM_BAND, "team layout selected and persisted")
	expect(view.battle.current().hp == hp_before and view.battle.current().mp == mp_before and view.battle.current().cooldowns == cooldowns_before, "layout changes preserve resources and cooldowns")
	await key(KEY_ESCAPE)
	await capture("08-team-compact")
	var team: Control = view.hud.presentation
	expect(team.band.position.x >= 0 and team.band.position.x + team.WIDTH * team.band.scale.x <= view.hud.size.x, "team band fits compact viewport")
	expect(team.rows[1].row.active and team.rows[1].slots[2].glyph.text == "J", "team HUD follows controlled member")
	await key(KEY_ESCAPE)
	layout_choice = view.find_child("battle_hud_layout", true, false) as OptionButton
	layout_choice.select(0)
	layout_choice.item_selected.emit(0)
	await key(KEY_ESCAPE)
	await resize_view(Vector2i(1920,1080))
	await capture("09-large")
	await resize_view(Vector2i(1280,720))
	view.battle.switch_cooldown = 0
	await key(KEY_Q)
	expect(view.battle.current().id == "JIA", "return to protagonist")
	await play_stage(2, "10-second-battle")
	if failures: quit(1); return
	expect(shell.page == "reward" and shell.session.data.pending.picks == 3, "extra elite yields actual five choose three")
	await capture("11-extra-reward")
	var candidates: Array = shell.session.data.pending.candidates.duplicate()
	for i in 3: await click("reward_card_" + candidates[i])
	await click("reward_claim")
	expect(shell.page == "event" and shell.session.data.current == "S03", "second claim directly opens market reader")
	await finish_story()
	await capture("12-next-content")
	var forward := shell.find_child("route_forward", true, false) as Button
	expect(forward != null and not forward.disabled and shell.session.battle_available("B04"), "second segment is reachable after the market")
	shell.open_page("settings")
	await frames()
	var saved_choice := shell.find_child("hud_layout", true, false) as OptionButton
	expect(saved_choice != null and saved_choice.item_count == 2 and saved_choice.selected == 0, "settings page exposes both layouts and reads saved preference")
	print("CHRONICLE_PLAYABLE_UI_SMOKE ", "PASS" if failures == 0 else "FAIL", " failures=", failures)
	shell.queue_free()
	await frames()
	viewport.queue_free()
	await frames()
	SETTINGS.save_hud_layout(original_layout)
	quit(0 if failures == 0 else 1)

func play_stage(field: int, screenshot: String) -> void:
	var view: Control = shell.battle_view
	view.set_physics_process(false)
	var b: RefCounted = view.battle
	var captured := false
	var captured_wave := false
	for frame in 18000:
		if not b.outcome.is_empty(): break
		var movement: Vector2 = LOCAL_DRIVER.drive(b)
		if b.director.field == -1: movement = (b.director.field_positions[field] - b.position).normalized()
		# The reward depends on defeating the chosen elite before the boss.
		# Pursue a ranged elite that backs away from the normal mob route.
		elif field in [2, 3]:
			for body in b.enemies:
				if body.dead or body.kind not in ["card_elite", "equipment_elite"]: continue
				if b.position.distance_to(body.position) > 105.0:
					movement = b.position.direction_to(body.position)
				break
		if frame % 15 == 0: b.request_skill(0); b.request_skill(1)
		b.tick(1.0 / 60.0, movement)
		if frame >= 480 and not captured_wave:
			view.canvas.refresh(true)
			view.refresh()
			expect(view.canvas.enemy_views.size() == b.enemies.size(), "one presentation instance per live enemy")
			await capture(screenshot + "-wave")
			captured_wave = true
		if b.director.boss_spawned and not captured:
			view.canvas.refresh(true)
			view.refresh()
			await capture(screenshot)
			captured = true
	print("UI_BATTLE_RESULT ",JSON.stringify({"scene":screenshot,"stage":b.director.config.get("id",""),"outcome":b.outcome,"seconds":b.director.elapsed,"hp":b.current().hp,"kills":b.director.kills}))
	expect(b.outcome == "victory", "actual win " + screenshot)
	expect(b.director.field == field, "entered the selected field " + screenshot)
	if field == 2: expect(b.director.card_elite, "defeated the card elite before the boss")
	if field == 3: expect(b.director.equipment_elite, "defeated the equipment elite before the boss")
	view._physics_process(0)
	# This driver disables automatic physics. Advance the finisher clock until
	# the shell opens the already-saved result.
	for finish_frame in 36:
		if not is_instance_valid(view) or not view.is_inside_tree(): break
		view._physics_process(1.0 / 60.0)
		await process_frame
	await frames()
