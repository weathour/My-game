extends RefCounted
## Original deterministic combat accents. PCM is bounded, short, and attempt-cached.
const RATE := 22050
const DURATIONS := {"boss_impact":.24, "boss_phase":.46, "boss_defeated":.42,
	"intro_alley":.76, "intro_court":.91, "poise_shatter":.27, "weapon_entry":.16,
	"parry":.19, "medicine":.35, "forge":.21, "finisher":.48}
const RESONANCES := {
	"intro_alley": {"tones":[98.0, 147.0, 293.0, 441.0], "decay":5.6, "crack":.15},
	"intro_court": {"tones":[65.4, 98.1, 134.6, 204.7], "decay":4.1, "crack":.27},
	"poise_shatter": {"tones":[267.0, 691.0, 1283.0, 1997.0], "decay":18.0, "crack":.74},
	"weapon_entry": {"tones":[508.0, 1135.0, 1980.0], "decay":25.0, "crack":.35},
	"parry": {"tones":[760.0, 1531.0, 2452.0], "decay":18.0, "crack":.47},
	"medicine": {"tones":[440.0, 659.25, 880.0], "decay":9.0, "crack":.015},
	"forge": {"tones":[189.0, 587.0, 1069.0], "decay":23.0, "crack":.64},
	"finisher": {"tones":[50.0, 74.0, 106.0, 149.0], "decay":8.0, "crack":.31}
}
static var _combat_streams: Dictionary = {}

static func combat_cue(cue: String) -> Dictionary:
	if not RESONANCES.has(cue): return {}
	return {"gain_db":-2.0 if cue in ["intro_alley", "intro_court", "finisher", "poise_shatter"] else -5.0,
		"cooldown_sec":.085, "max_instances":1 if cue != "poise_shatter" else 2}

static func combat_stream(cue: String) -> AudioStreamWAV:
	if not _combat_streams.has(cue): _combat_streams[cue] = create(cue)
	return _combat_streams[cue]

static func warm_combat_streams() -> void:
	for cue in RESONANCES: combat_stream(cue)

static func create(cue: String) -> AudioStreamWAV:
	if not DURATIONS.has(cue): return null
	var duration: float = DURATIONS[cue]
	var samples := int(duration * RATE)
	var bytes := PackedByteArray()
	bytes.resize(samples * 2)
	var random := RandomNumberGenerator.new()
	random.seed = 47013 if cue == "boss_impact" else 47017 if cue == "boss_phase" else 47023
	var phase := 0.0
	var landing_phase := 0.0
	var previous_noise := 0.0
	var resonance: Dictionary = RESONANCES.get(cue, {})
	for index in samples:
		var t := float(index) / RATE
		var noise := random.randf_range(-1, 1)
		var crack := noise - previous_noise * .65
		previous_noise = noise
		var value := 0.0
		match cue:
			"boss_impact":
				# A few milliseconds of broadband contact followed by a falling body.
				phase += TAU * (48 + 172 * exp(-t * 36)) / RATE
				value = sin(phase) * .54 * exp(-t * 19)
				value += sin(TAU * 51 * t) * .16 * exp(-t * 24)
				value += crack * .20 * exp(-t * 95)
			"boss_phase":
				# The low swell yields to a distinct landing; there is no long stinger.
				var progress := clampf(t / .35, 0, 1)
				phase += TAU * (42 + 100 * progress * progress) / RATE
				value = sin(phase) * .30 * pow(sin(PI * progress), 2)
				value += noise * .035 * pow(sin(PI * progress), 2)
				if t >= .30:
					var landing := t - .30
					landing_phase += TAU * (47 + 116 * exp(-landing * 32)) / RATE
					var attack := 1 - exp(-landing * 950)
					value += sin(landing_phase) * .55 * exp(-landing * 23) * attack
					value += crack * .16 * exp(-landing * 85) * attack
			"boss_defeated":
				# A compact resolved chord, quieter than the physical impact.
				for frequency in [146.832, 184.997, 220.0]:
					value += sin(TAU * frequency * t) * .16
				value *= (1 - exp(-t * 150)) * exp(-t * 7)
			_:
				var tones: Array = resonance.tones
				for band in tones.size():
					var frequency: float = tones[band]
					# Inharmonic modes decay faster than the grounded fundamental.
					value += sin(TAU * frequency * t) * exp(-t * float(resonance.decay) * (1 + .33 * band)) / tones.size()
				value += crack * float(resonance.crack) * exp(-t * 92)
		# Shared contact fade avoids DC steps/clicks without clipping the waveform.
		var envelope := minf(1, t / .0025) * clampf((duration - t) / .024, 0, 1)
		var sample := int(round(clampf(value * envelope * .76, -1, 1) * 32767))
		bytes.encode_s16(index * 2, sample)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = bytes
	return stream
