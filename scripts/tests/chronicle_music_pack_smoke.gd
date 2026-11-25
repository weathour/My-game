extends SceneTree
## Run against an exported PCK from outside the source tree.
var failures: Array[String] = []
var checked := 0

func _init() -> void:
	call_deferred("run")

func expect(ok: bool, label: String) -> void:
	checked += 1
	if not ok:
		failures.append(label)
		push_error(label)

func run() -> void:
	for excluded_root in ["res://builds", "res://design", "res://scripts/tests"]:
		expect(DirAccess.open(excluded_root) == null and not FileAccess.file_exists(excluded_root), "export excludes verification/source root: " + excluded_root)
	var path := "res://assets/data/audio/music_catalog.json"
	expect(FileAccess.file_exists(path), "export contains the raw music catalog JSON")
	if not failures.is_empty():
		quit(1)
		return
	var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	expect(catalog is Dictionary and catalog.get("soundtrack", "") == "touhou_project" and catalog.get("cues", []).size() == 17, "export contains all 17 Touhou tracks")
	if not failures.is_empty():
		quit(1)
		return
	var ids: Dictionary = {}
	var paths: Dictionary = {}
	for row: Dictionary in catalog.cues:
		var id := str(row.id)
		var resource_path := str(row.path)
		expect(not ids.has(id), "unique exported cue: " + id)
		ids[id] = true
		expect(resource_path.begins_with("res://assets/music/touhou/") and not paths.has(resource_path), "unique Touhou audio resource: " + id)
		paths[resource_path] = true
		var stream: AudioStream = load(resource_path) as AudioStream
		expect(stream is AudioStreamOggVorbis, "exported Vorbis actually decodes: " + id)
		if stream == null: continue
		expect(bool(row.loop) and stream.get_length() > 1.0, "full-song asset remains complete and loopable: " + id)
		expect(absf(stream.get_length() - float(row.duration_seconds)) < 0.001, "export retains full render duration: " + id)
		expect(str(row.source.sha256).length() == 64 and str(row.render_sha256).length() == 64, "export retains recording provenance: " + id)
		expect(str(row.work).begins_with("东方") and not str(row.composer).is_empty(), "export retains credits: " + id)
		expect(row.has("integrated_lufs") and row.has("true_peak_dbtp"), "export retains game-level loudness metadata: " + id)
	var directory := DirAccess.open("res://assets/music")
	expect(directory != null, "export contains music resources")
	if directory != null:
		expect(directory.get_directories() == PackedStringArray(["touhou"]), "export contains only the Touhou soundtrack")
		var tracks := DirAccess.open("res://assets/music/touhou")
		for file: String in tracks.get_files():
			var audio_path := "res://assets/music/touhou/" + file.trim_suffix(".remap").trim_suffix(".import")
			expect(paths.has(audio_path), "every packaged audio resource is cataloged: " + file)
	var runtime_catalog: Script = load("res://scripts/audio/music_catalog.gd")
	expect(runtime_catalog != null and runtime_catalog.chapter_cues().size() == 17, "exported runtime resolves the same catalog")
	print("CHRONICLE_MUSIC_PACK_SMOKE ", "PASS" if failures.is_empty() else "FAIL", " cues=", ids.size(), " checks=", checked, " failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
