extends RefCounted
## Per-attempt terrain and story cues. None are additional victory conditions.
const SPACE := preload("res://scripts/battle/battle_space.gd")

var scene := ""
var route := ""
var phase := 0
var changed_at := 0.0
var caption := ""
var companion := ""
var focus := Vector2.ZERO
var opening_target := Vector2.ZERO
var opening_at := 0.0
var breach: Dictionary = {}
var _beats: Array = []

func prepare(stage: Dictionary, completed: Array) -> Dictionary:
	var plan: Dictionary = stage.get("situation", {})
	if plan.is_empty(): return stage
	var branches: Dictionary = plan.get("branches", {})
	for id in completed:
		if branches.has(id):
			route = id
			plan = branches[id]
			break
	scene = plan.scene
	caption = plan.opening
	_beats = plan.get("beats", [])
	var config := stage.duplicate()
	if plan.has("entry"): config.entry = plan.entry
	if plan.has("cover") or plan.has("clear"):
		config.arena_solids = []
		for solid: Dictionary in stage.get("arena_solids", []):
			if solid.id not in plan.get("clear", []): config.arena_solids.append(solid)
		config.arena_solids.append_array(plan.get("cover", []))
	if not _beats.is_empty() and _beats[0].has("at") and _beats[0].has("remove"):
		opening_at = _beats[0].at
		for obstacle in config.arena_solids:
			if obstacle.id == _beats[0].remove:
				opening_target = obstacle.a.lerp(obstacle.b, .5)
				break
	if plan.has("ranks") and not stage.get("waves", []).is_empty():
		config.opening_ranks = plan.ranks
		if plan.has("lead"):
			# Move one existing archer to the head of the first cycle only.
			var cycle: Array = stage.waves[0].cycle.duplicate()
			var index := cycle.find(plan.lead)
			if index > 0:
				cycle[index] = cycle[0]
				cycle[0] = plan.lead
				config.opening_cycle = cycle
	return config

func advance(battle: RefCounted) -> void:
	if phase >= _beats.size(): return
	var now: float = battle.director.elapsed
	var cursor := 0
	while phase < _beats.size():
		var beat: Dictionary = _beats[phase]
		if beat.has("at") and now < float(beat.at): return
		if beat.has("kills") and battle.director.kills < int(beat.kills): return
		if beat.get("boss", false) and not battle.director.boss_spawned: return
		if beat.has("event") or beat.has("phase"):
			var found := false
			while cursor < battle.events.size():
				var event: Dictionary = battle.events[cursor]
				cursor += 1
				if event.kind != beat.get("event", "boss_phase"): continue
				if beat.has("phase") and int(event.form_index) < 1: continue
				found = true
				for key in beat.get("where", {}):
					if event.get(key) != beat.where[key]: found = false; break
				if found: break
			if not found: return
		phase += 1
		changed_at = now
		focus = battle.position
		if beat.has("remove"):
			breach = battle.solid_obstacles.get(beat.remove, {})
			battle.remove_solid_obstacle(beat.remove)
		if beat.has("park"): _park(battle, beat.park)
		caption = str(beat.get("text", caption))
		for id in battle.members:
			if beat.get("companions", {}).has(id) and not battle.characters[id].dead:
				companion = id
				caption = beat.companions[id]
				break

# A dash can beat the cart to its parking place. Never close terrain on a body.
func _park(battle: RefCounted, cart: Dictionary) -> void:
	if not SPACE.solid_entry(battle.position, battle.position, SPACE.PLAYER_RADIUS, cart, true).is_empty(): return
	for enemy in battle.enemies:
		if not enemy.dead and not SPACE.solid_entry(enemy.position, enemy.position, enemy.radius, cart, true).is_empty():
			return
	battle.solid_obstacles[cart.id] = cart
