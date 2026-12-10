extends SceneTree
## Executed as an external script from an empty cwd against the exported PCK.
const MANIFEST := "res://assets/vfx/chronicle/manifest.json"
const LIBRARY := "res://scripts/ui/chronicle/presentation/chronicle_vfx_library.gd"
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("run")

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	expect(manifest is Dictionary and manifest.get("version") == 1 and manifest.get("transparent_padding") == 4
		and manifest.sheets.size() == 25, "both VFX waves and their gutter metadata are inside the export")
	var library := load(LIBRARY) as Script
	expect(library != null, "shared VFX loader is inside the export")
	if library != null:
		var instance: RefCounted = library.new()
		var sheets: Dictionary = instance.sheets()
		expect(sheets.size() == 25 and sheets.has("enemy_hostile_orb")
			and sheets.keys().filter(func(id): return id.begins_with("boss_")).size() == 9,
			"all player, boss and enemy textures resolve inside the pack")
		for entry: Dictionary in sheets.values():
			var image: Image = entry.texture.get_image()
			expect(image.get_size() == Vector2i(entry.cell) * Vector2i(entry.frames, 1) and image.detect_alpha() == Image.ALPHA_BIT,
				"packed texture retains dimensions and binary alpha")
		for shader: Shader in instance.SHADERS.values():
			expect(ResourceLoader.exists(shader.resource_path) and shader.code.contains("uniform float vfx_time"),
				"time-controlled VFX shader is inside the export")
	print("CHRONICLE_VFX_PACK_SMOKE ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
