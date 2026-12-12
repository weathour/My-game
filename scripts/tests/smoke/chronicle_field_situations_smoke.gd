extends SceneTree
## Branches alter the same battle session the player drives. No campaign write access.
const BATTLE := preload("res://scripts/battle/battle_session.gd")
const CONTENT := preload("res://scripts/content/combat_catalog.gd")
const STAGES := preload("res://scripts/content/stage_catalog.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")
const STEP := 1.0 / 60
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("run")

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

static func request(id: String, completed: Array = [], members: Array = ["JIA"]) -> Dictionary:
	var roster := {}
	for actor in members: roster[actor] = CONTENT.record(actor, 8)
	return {"attempt_id":"situations-" + id, "members":members, "characters":roster, "completed":completed,
		"equipment":{"weapon":"plain_blade","armor":"cloth_armor","accessory":""},
		"stage":CONTENT.stage(id), "seed":1702, "node":{"id":id,"name":id}}

func advance(b: RefCounted, frames: int) -> void:
	for frame in frames: b.tick(STEP, Vector2.ZERO)

func run() -> void:
	for id: String in STAGES.ROUTE_ORDER:
		var stage := CONTENT.stage(id)
		var routes: Array = [""] + stage.situation.get("branches", {}).keys()
		for route: String in routes:
			var req := request(id, ["S01", route] if route else [])
			var b := BATTLE.new(req)
			expect(b.director.configuration_error.is_empty() and not b.situation.scene.is_empty(), id + " authored encounter")
			expect(b.situation.route == route and not b.situation.caption.is_empty(), id + " opening")
			expect(SPACE.obstacle_contact(b.position, b.position, SPACE.PLAYER_RADIUS, b.solid_obstacles, true).is_empty(),
				id + " clear entrance")
			for key in ["enemy_cap","boss_time","boss_kills","bonus_time","boss_hp","enemy_damage","enemy_hp","action_budget"]:
				expect(stage[key] == b.director.config[key], id + " unchanged " + key)
			advance(b, 37)
			expect(not b.enemies.is_empty() and b.outcome.is_empty(), id + " first attack")
			expect(req.stage == stage and CONTENT.stage(id) == stage, id + " isolated stage data")
			b._finish("failed")
	check_branches()
	check_beats()
	check_lanterns()
	check_generals()
	print("CHRONICLE_FIELD_SITUATIONS_SMOKE ", "PASS" if not failures else "FAIL", " checks=", checks,
		" failures=", failures, " stages=", STAGES.ROUTE_ORDER.size(), " branches=6")
	quit(0 if not failures else 1)

func check_branches() -> void:
	var front := BATTLE.new(request("B03", ["B04"]))
	var side := BATTLE.new(request("B03", ["B05"]))
	expect(front.position.x < 900 and side.position.y < 400 and front.position != side.position, "two real staging points")
	expect(front.solid_obstacles.has("palisade_1") and not side.solid_obstacles.has("grain_3"), "north entry is already open")
	var end := front.position + Vector2.RIGHT * 500
	expect(not SPACE.obstacle_contact(front.position, end, SPACE.PLAYER_RADIUS, front.solid_obstacles).is_empty(), "front gate blocks walking")
	advance(front, 20)
	front.set_paused(true)
	advance(front, 90)
	expect(front.solid_obstacles.has("palisade_1") and front.situation.phase == 0, "the ram stops on pause")
	front.set_paused(false)
	advance(front, 18)
	advance(side, 38)
	expect(front.solid_obstacles.has("breach_cart") and SPACE.obstacle_contact(front.position, end,
		SPACE.PLAYER_RADIUS, front.solid_obstacles).is_empty(), "parked cart opens a traversable gate")
	expect(side.enemies[0].definition_id == "E02" and side.enemies[0].position.y > side.position.y
		and front.enemies[0].definition_id == "E01" and front.enemies[0].position.x > front.position.x, "side route reaches archers first")
	var retry := BATTLE.new(request("B03", ["B04"]))
	expect(retry.situation.phase == 0 and retry.solid_obstacles.has("palisade_1"), "retry restores the gate")
	retry.position = Vector2(1080,680)
	advance(retry, 36)
	expect(not retry.solid_obstacles.has("breach_cart"), "cart cannot trap an early dash")
	var ferry := BATTLE.new(request("B11", ["B08"]))
	var store := BATTLE.new(request("B11", ["B09"]))
	advance(ferry, 106)
	advance(store, 106)
	expect(not ferry.solid_obstacles.has("cart_1") and store.solid_obstacles.has("cart_1"), "ferry opens the west road")
	var start := Vector2(1600,792)
	var goal := Vector2(1910,792)
	expect(SPACE.obstacle_contact(start,goal,5,ferry.solid_obstacles).is_empty()
		and not SPACE.obstacle_contact(start,goal,5,store.solid_obstacles).is_empty(), "armory provides real cover against projectiles")
	var east := BATTLE.new(request("B15", ["B13"]))
	var river := BATTLE.new(request("B15", ["B14"]))
	advance(east, 66)
	advance(river, 66)
	for b in [east,river]:
		expect(b.solid_obstacles.has("palisade_1") == (b == river)
			and b.solid_obstacles.has("palisade_2") == (b == east), "ally opens the opposite flank")
		expect((b.enemies[0].position.x > b.position.x) == (b == east), "first rank opposes the breakthrough")

func check_beats() -> void:
	for id in ["B01", "B02", "B04", "B05", "B07", "B08", "B09", "B10", "B13", "B14", "B16"]:
		var b := BATTLE.new(request(id))
		var beat: Dictionary = b.director.config.situation.beats.front()
		var opening: String = b.situation.caption
		if beat.has("kills"):
			b.director.kills = beat.kills - 1
			advance(b,1)
			expect(b.situation.phase == 0, id + " waits for enough enemies to fall")
			b.director.kills += 1
		else:
			b.director.elapsed = b.director.config.boss_time
		advance(b,1)
		if beat.has("phase"):
			expect(b.situation.phase == 0, id + " waits for the next form")
			b.enemies[0].receive_damage(b.enemies[0].hp)
			advance(b,1)
		expect(b.situation.phase == 1 and b.situation.caption != opening and b.outcome.is_empty(), id + " live field cue")
		if beat.has("remove"):
			expect(b.situation.breach.id == beat.remove and not b.solid_obstacles.has(beat.remove), id + " terrain opens")
	var shrine := BATTLE.new(request("B06"))
	shrine.director.kills = 15
	advance(shrine,1)
	expect(not shrine.solid_obstacles.has("stele_1") and shrine.situation.phase == 1 and shrine.outcome.is_empty(), "survivors can leave without an escort gate")
	var gate := BATTLE.new(request("B17"))
	gate.director.elapsed = gate.director.config.boss_time
	advance(gate,1)
	expect(gate.situation.phase == 1, "Zhang Liao covers the second litter")
	gate.enemies[0].receive_damage(gate.enemies[0].hp)
	advance(gate,1)
	expect(gate.situation.phase == 2 and gate.outcome.is_empty(), "the last litter leaves on transition")

func check_lanterns() -> void:
	var b := BATTLE.new(request("B12"))
	b.director.elapsed = b.director.config.boss_time
	advance(b,1)
	var boss: RefCounted = b.enemies[0]
	b.props.summon_plague_lanterns(boss, [Vector2(1180,510), Vector2(1430,620)], b.hazards)
	for i in 3:
		if i == 1: b.props.summon_plague_lanterns(boss, [Vector2(1160,540)], b.hazards)
		b.events.clear()
		var prop: RefCounted = b.props.items.filter(func(item): return item.kind == "plague_lantern" and item.hp > 0).back()
		b.props.hit_prop(b, prop, {"source":"JIA","ability":"jia_sweep","cast":i,"damage":200.0,"direct":true})
		b.situation.advance(b)
		expect(b.situation.phase == (2 if i == 2 else 1), "street clears only after simultaneous darkness")

func check_generals() -> void:
	for ally in ["", "M02", "M03", "M04", "dead", "reserve"]:
		var with_ally: bool = ally not in ["", "reserve"]
		var id: String = "M02" if ally == "dead" else ally
		var req := request("B18", ["B17"], ["JIA", id] if with_ally else ["JIA"])
		if ally == "reserve": req.characters.M02 = CONTENT.record("M02", 8)
		var b := BATTLE.new(req)
		if ally == "dead": b.characters.M02.dead = true
		b.enemies[0].receive_damage(b.enemies[0].hp)
		advance(b,1)
		expect(b.situation.phase == 1 and b.situation.companion == (id if with_ally and ally != "dead" else ""),
			"only a living, deployed commander speaks " + ally)
		expect(b.enemies.size() == 1 and b.props.rubble.size() == 4 and not b.director.choose_field(0), "solo duel remains intact")
