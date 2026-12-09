extends SceneTree
## Runs two full war-form cycles through the production scheduler.
const E := preload("res://scripts/battle/enemy_runtime.gd")
const C := preload("res://scripts/content/enemy_catalog.gd")
const S := preload("res://scripts/battle/enemy_system.gd")
const DT := .01
const ORDER := [["cross_fissure", 0], ["phantom_pincer", 0], ["phantom_pincer", 1],
	["sky_halberd_array", 0], ["sky_halberd_array", 1]]
var checks := 0
var failures := 0

func _init() -> void: call_deferred("run")

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	var boss := E.new(1, C.definition("B18"), Vector2(1600, 900))
	boss._apply_form(1)
	boss.cooldown = 0
	var tells: Array = []
	var releases: Array = []
	var elapsed := 0.0
	var world := {"actor_speed":215.0, "hazards":[]}
	for _frame in 5000:
		elapsed += DT
		var actor: Vector2 = boss.position + Vector2(120, 96)
		var output := S.step([boss], actor, DT, world)
		for event: Dictionary in output.events:
			if event.kind == "enemy_tell":
				tells.append({"move":event.move_id, "beat":event.geometry.beat, "time":elapsed,
					"warning":event.geometry.total})
			elif event.kind == "enemy_release":
				releases.append({"move":event.move_id, "beat":event.geometry.beat, "time":elapsed,
					"recovery":boss.cooldown, "active":boss.active_remaining})
		if tells.size() > ORDER.size() * 2: break
	expect(tells.size() == 11 and releases.size() == 10, "two complete cycles reach the next opening")
	for index in mini(releases.size(), tells.size() - 1):
		var beat: Array = ORDER[index % ORDER.size()]
		var released: Dictionary = releases[index]
		var tell: Dictionary = tells[index]
		var next: Dictionary = tells[index + 1]
		expect([released.move, released.beat] == beat and [tell.move, tell.beat] == beat, "authored order and beat preserved")
		var warning := float(released.time) - float(tell.time)
		expect(warning >= float(tell.warning) - .001 and warning <= float(tell.warning) + DT, "every beat keeps its full locked warning")
		var gap := float(next.time) - float(released.time)
		var chained: bool = released.move == next.move
		var reset := float(released.active) + (0.0 if chained else float(released.recovery))
		expect(gap >= reset - .001 and gap <= reset + DT * 3.0, "followup waits for the lunge and final beats keep their recovery")
		print("BOSS_COMBO_BEAT ", JSON.stringify({"move":beat[0], "beat":beat[1],
			"warning":snappedf(warning, DT), "release_to_next_tell":snappedf(gap, DT)}))
	print("BOSS_COMBO_TIMING_SMOKE ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
