extends AudioStreamPlayer
## One-shot listening room player. The campaign bed keeps its own playback state.
const SETTINGS := preload("res://scripts/shared/settings.gd")

var _slider: HSlider
var _clock: Label
var _dragging := false

func play_recording(path: String) -> bool:
	var recording := load(path) as AudioStream if ResourceLoader.exists(path) else null
	if recording == null:
		return false
	# The same imported recording can simultaneously be the looping campaign bed.
	stream = recording.duplicate()
	if stream is AudioStreamOggVorbis:
		stream.loop = false
	volume_linear = SETTINGS.load_music_gain()
	stream_paused = false
	play()
	return true

func bind_transport(slider: HSlider, clock: Label) -> void:
	_slider = slider
	_clock = clock
	_dragging = false
	slider.max_value = stream.get_length() if stream != null else 1.0
	slider.drag_started.connect(func(): _dragging = true)
	slider.drag_ended.connect(func(_changed: bool): _dragging = false)
	slider.value_changed.connect(seek)

func _process(_delta: float) -> void:
	volume_linear = SETTINGS.load_music_gain()
	if stream == null or not is_instance_valid(_slider) or not is_instance_valid(_clock):
		return
	var position := get_playback_position()
	if not _dragging:
		_slider.set_value_no_signal(position)
	var elapsed := int(position)
	var duration := int(_slider.max_value)
	_clock.text = "%02d:%02d / %02d:%02d" % [elapsed / 60, elapsed % 60, duration / 60, duration % 60]
