extends "res://scripts/tests/smoke/chronicle_story_replay_smoke.gd"
## Use the live reader. Jump directly to the saved line, including one-shot artwork.
const READER := preload("res://scripts/ui/chronicle/story/chronicle_story_view.gd")
const SHOTS := [
	["S02", "s02_17", 2], ["S03", "s03_ship_02", 3], ["S04", "s04_new54", 0],
	["S07", "s07_n20", 1], ["S10", "s10_n10", 1], ["S10", "s10_n11", 0],
	["S10", "s10_n12", 1], ["S14", "s14_05", 2], ["S14", "s14_lord_21", 0],
	["S14", "s14_lord_23", 1], ["S14", "s14_lord_38", 0], ["CE16", "ce16_07", 1]
]

func run() -> void:
	expect(ProjectSettings.globalize_path("user://").begins_with("/tmp/"), "isolated comfort settings")
	if failures: quit(1); return
	var motion := SETTINGS.comfort_enabled("reduced_motion")
	var large := SETTINGS.comfort_enabled("large_story_text")
	SETTINGS.save_comfort("reduced_motion", true)
	viewport = SubViewport.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var events := CATALOG.events()
	events.merge(CATALOG.optional_events())
	for dimensions in [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		SETTINGS.save_comfort("large_story_text", dimensions.x == 960)
		viewport.size = dimensions
		var reader := READER.new()
		reader.setup(events.S02)
		viewport.add_child(reader)
		await frames()
		for shot in SHOTS:
			var id: String = shot[1]
			reader.setup(events[shot[0]], id)
			await frames(3)
			expect(reader._line_index >= 0 and reader.current_line_id == id, "restored line " + id)
			if reader._line_index < 0: continue
			var line: Dictionary = reader._lines[reader._line_index]
			expect(reader._actors.size() == shot[2], "visible cast " + id)
			expect(reader._words.visible_characters == -1, "instant text with reduced motion " + id)
			expect(reader._background.texture != null, "loaded background " + id)
			if line.has("illustration"):
				expect(reader._background.texture.resource_path == line.illustration, "restored cutaway " + id)
			if id == "s10_n12":
				expect(reader._background.texture.resource_path == events.S10.background, "cutaway ends after one line")
			if id == "s14_lord_23":
				expect(reader._background.texture.resource_path.ends_with("/lord-hall.png"), "restore previous room after chair")
			if line.has("reaction"):
				var listener: TextureRect = reader._actors[line.reaction]
				expect(listener.modulate.is_equal_approx(Color("fff3dd")), "reaction lit " + id)
			for actor in line.get("actors", []):
				var portrait: TextureRect = reader._actors[actor.id]
				expect(portrait.visible and portrait.texture != null, "portrait present " + id)
				if actor.has("gesture"):
					expect(portrait.texture is AtlasTexture and portrait.get_meta("close_up"), "paired portrait " + id)
					expect(portrait.position.y >= 84 and is_equal_approx(portrait.get_rect().end.y, reader._dialogue.position.y), "close-up clears header and ends at text box")
					if actor.id == "F11": expect(portrait.flip_h, "Emma faces her partner")
			expect(reader._reading_scroll.get_h_scroll_bar().max_value <= reader._reading_scroll.size.x + 1, "text fits " + id)
			await capture(id + "-" + str(dimensions.x))
		reader.queue_free()
		await frames()
	viewport.queue_free()
	await frames()
	SETTINGS.save_comfort("reduced_motion", motion)
	SETTINGS.save_comfort("large_story_text", large)
	print("WHITE_GATE_STORY_DIRECTION_RENDER_SMOKE ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
