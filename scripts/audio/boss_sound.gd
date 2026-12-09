extends RefCounted
## Original deterministic combat accents. PCM is bounded, short, and attempt-cached.
const RATE := 22050
const DURATIONS := {"boss_impact":.24, "boss_phase":.46, "boss_defeated":.42,
	"intro_alley":.76, "intro_court":.91, "poise_shatter":.27, "weapon_entry":.16,
	"parry":.19, "medicine":.35, "forge":.21, "finisher":.48,
	"occult_ritual":.48, "occult_wall":.42, "occult_wisp":.39, "occult_backlash":.46,
	"halberd_clang":.25, "halberd_plant":.38, "halberd_reap":.31,
	"charge_ground":.34, "sky_charge":.49, "sky_detonation":.48}
const RESONANCES := {
	"intro_alley": {"tones":[98.0, 147.0, 293.0, 441.0], "decay":5.6, "crack":.15},
	"intro_court": {"tones":[65.4, 98.1, 134.6, 204.7], "decay":4.1, "crack":.27},
	"poise_shatter": {"tones":[267.0, 691.0, 1283.0, 1997.0], "decay":18.0, "crack":.74},
	"weapon_entry": {"tones":[508.0, 1135.0, 1980.0], "decay":25.0, "crack":.35},
	"parry": {"tones":[760.0, 1531.0, 2452.0], "decay":18.0, "crack":.47},
	"medicine": {"tones":[440.0, 659.25, 880.0], "decay":9.0, "crack":.015},
	"forge": {"tones":[189.0, 587.0, 1069.0], "decay":23.0, "crack":.64},
	"finisher": {"tones":[50.0, 74.0, 106.0, 149.0], "decay":8.0, "crack":.31},
	"occult_ritual":{"tones":[118.0, 177.0, 253.0, 536.0], "decay":6.2, "crack":.09, "swell":.18, "flutter":11.0},
	"occult_wall":{"tones":[88.0, 141.0, 218.0, 465.0], "decay":8.1, "crack":.22, "swell":.10, "flutter":19.0},
	"occult_wisp":{"tones":[391.0, 554.0, 829.0, 1292.0], "decay":9.4, "crack":.07, "swell":.068, "flutter":27.0},
	"occult_backlash":{"tones":[210.0, 493.0, 930.0, 1781.0], "decay":9.0, "crack":.61, "swell":.13, "flutter":37.0},
	"halberd_clang":{"tones":[124.0, 545.0, 1143.0, 2176.0], "decay":17.0, "crack":.48},
	"halberd_plant":{"tones":[56.0, 211.0, 491.0, 1514.0], "decay":11.6, "crack":.55},
	"halberd_reap":{"tones":[91.0, 303.0, 668.0, 1544.0], "decay":15.0, "crack":.55},
	"charge_ground":{"tones":[46.0, 74.0, 152.0, 282.0], "decay":13.0, "crack":.58},
	"sky_charge":{"tones":[83.0, 125.0, 199.0, 314.0], "decay":3.9, "crack":.17, "swell":.27, "flutter":22.0},
	"sky_detonation":{"tones":[42.0, 61.0, 99.0, 237.0], "decay":7.2, "crack":.43}
}
static var _combat_streams: Dictionary = {}

static func combat_cue(cue: String) -> Dictionary:
	if not RESONANCES.has(cue): return {}
	return {"gain_db":-2.0 if cue in ["intro_alley", "intro_court", "finisher", "poise_shatter", "sky_detonation", "occult_backlash"] else -5.0,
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
					var flutter := float(resonance.get("flutter", 0.0))
					var bend := .72 * sin(TAU * (flutter + band * .78) * t) if flutter > 0.0 else 0.0
					value += sin(TAU * frequency * t + bend) * exp(-t * float(resonance.decay) * (1 + .33 * band)) / tones.size()
				value += crack * float(resonance.crack) * exp(-t * 92)
				var swell := float(resonance.get("swell", 0.0))
				if swell > 0:
					value *= .31 + .69 * sin(PI * minf(.55, t / swell)) * (.87 + .13 * sin(TAU * float(resonance.flutter) * t))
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
