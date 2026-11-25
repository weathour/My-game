extends "res://scripts/tests/chronicle_enemy_sessions_smoke.gd"
const E := preload("res://scripts/content/enemy_catalog.gd")
const RESOLVER := preload("res://scripts/battle/combat_resolver.gd")
var balance_output := "/tmp/balance-probe.json"
func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): balance_output = arg.trim_prefix("--output=")
	var fixtures: Array = [
		{"stage":"B01","team":"solo","policy":"stationary","levels":{"JIA":1}},
		{"stage":"B01","team":"solo","policy":"reactive","levels":{"JIA":1}},
		{"stage":"B07","team":"solo","policy":"reactive","levels":{"JIA":9}},
		{"stage":"B07","team":"sample_jia","policy":"stationary","levels":sample_levels()},
		{"stage":"B07","team":"sample_jia","policy":"reactive","levels":sample_levels()},
		{"stage":"B07","team":"sample_emma","policy":"reactive","levels":sample_levels()},
		{"stage":"B12","team":"solo","policy":"reactive","levels":{"JIA":11}},
		{"stage":"B12","team":"combat","policy":"reactive","levels":{"JIA":11,"N07":9,"N04":9}},
		{"stage":"B12","team":"function","policy":"reactive","levels":{"JIA":11,"F03":8,"N13":8}},
		{"stage":"B18","team":"solo","policy":"reactive","levels":{"JIA":15}},
		{"stage":"B18","team":"combat","policy":"reactive","levels":{"JIA":15,"F06":12,"F08":12}},
		{"stage":"B18","team":"function","policy":"stationary","levels":{"JIA":15,"F03":12,"F02":12}},
		{"stage":"B18","team":"function","policy":"reactive","levels":{"JIA":15,"F03":12,"F02":12}}]
	var data := {"fixture_version":1,"dt":1.0/60,"human_playtest":false,"driver":"visible production warnings/reference_walk_driver; held J/K each .5s; no automatic survival switch","fixtures":fixtures,"parameters":{},"reports":[],"controlled":[]}
	for id in C.IDS: data.parameters[id] = C.character_details(id,10)
	data.parameters.owned_caps = C.OWNED_CAPS
	for id in ["B01","B07","B12","B18"]:
		data.parameters[id] = S.stage(id)
		data.controlled.append(controlled_hit(id))
	for fixture in fixtures:
		data.reports.append(simulate_fixture(fixture))
		await process_frame
	var file := FileAccess.open(balance_output,FileAccess.WRITE)
	file.store_string(JSON.stringify(data,"  "))
	print("BALANCE_PROBE_COMPLETE samples=",fixtures.size()," path=",balance_output)
	quit(0)
func sample_levels() -> Dictionary:
	return {"JIA":9,"F11":10,"F03":5,"F04":3,"N01":1,"N07":7,"N13":2,"N14":4,"N16":1,"N18":3}
func simulate_fixture(fixture: Dictionary) -> Dictionary:
	var records := {}
	for id in fixture.levels: records[id] = C.record(id,fixture.levels[id])
	var members: Array = ["JIA"]
	match str(fixture.team):
		"sample_jia","sample_emma": members = ["JIA","F11","F03"]
		"combat": members = ["JIA","N07","N04"] if fixture.stage == "B12" else ["JIA","F06","F08"]
		"function": members = ["JIA","F03","N13"] if fixture.stage == "B12" else ["JIA","F03","F02"]
	var equipment := {"weapon":"long_spear","armor":"cloth_armor","accessory":"ember_seal"}
	var b := B.new({"attempt_id":fixture.stage+fixture.team+fixture.policy,"members":members,"characters":records,"equipment":equipment,"stage":S.stage(fixture.stage),"seed":S.stage(fixture.stage).seed})
	if fixture.team == "sample_emma": b.active = 1
	var metric := begin_metrics(b)
	var max_hit := 0.0
	var skill_recovery := {}
	var level_recovery := {}
	var natural_mana := {}
	for frame in 10800:
		if not b.outcome.is_empty(): break
		var movement := drive(b) if fixture.policy == "reactive" else Vector2.ZERO
		if frame % 30 == 0: b.request_skill(0); b.request_skill(1)
		var before := {}
		for id in members:
			before[id] = b.characters[id].snapshot()
			natural_mana[id] = float(natural_mana.get(id,0)) + (minf(b.characters[id].stats.regen/60.0,b.characters[id].stats.mp-b.characters[id].mp) if not b.characters[id].dead else 0.0)
		b.tick(1.0/60,movement)
		observe_metrics(b,metric)
		var tick_recovery := {}
		var tick_hurt := {}
		for event in b.events:
			if event.kind == "hurt":
				max_hit = maxf(max_hit,float(event.amount))
				tick_hurt[event.id] = float(tick_hurt.get(event.id,0))+float(event.amount)
			if event.kind == "ability_effect":
				var key: String = str(event.source)+":"+str(event.ability)+":"+str(event.recipient)
				if not skill_recovery.has(key): skill_recovery[key] = {"hp":0.0,"mp":0.0,"shield":0.0}
				skill_recovery[key].hp += float(event.get("hp_delta",0))
				skill_recovery[key].mp += float(event.get("mp_delta",0))
				skill_recovery[key].shield += float(event.get("shield_delta",0))
				tick_recovery[event.recipient] = float(tick_recovery.get(event.recipient,0))+float(event.get("hp_delta",0))
		for id in members:
			if b.characters[id].level > int(before[id].level): level_recovery[id] = float(level_recovery.get(id,0))+maxf(0,b.characters[id].hp-float(before[id].hp)+float(tick_hurt.get(id,0))-float(tick_recovery.get(id,0)))
	var result := end_metrics(b,metric)
	result.fixture = fixture
	result.seconds = b.director.elapsed
	result.outcome = b.outcome if not b.outcome.is_empty() else "timeout"
	result.kills = b.director.kills
	result.max_hit = max_hit
	result.skill_recovery_exact = skill_recovery
	result.level_hp_recovery = level_recovery
	result.natural_mp_recovery = natural_mana
	print("BALANCE_SAMPLE ",fixture.stage," ",fixture.team," ",fixture.policy," ",result.outcome," seconds=",snappedf(b.director.elapsed,.1)," hurt=",JSON.stringify(result.hurt_total)," support_damage=",result.support_damage)
	return result
func controlled_hit(stage: String) -> Dictionary:
	var level := 1 if stage == "B01" else 9 if stage == "B07" else 11 if stage == "B12" else 15
	var b := B.new({"attempt_id":"controlled","members":["JIA"],"characters":{"JIA":C.record("JIA",level)},"equipment":{},"stage":S.stage(stage),"seed":1})
	var enemy: RefCounted = b.director.spawn("boss",b.position)
	var hits := []
	for action in enemy.actions:
		var raw: float = enemy.damage * float(action.get("damage_scale",1))
		b.current().hp = b.current().stats.hp; b.current().hurt_lock = 0
		var loss := RESOLVER.hit_character(b.current(),raw,{})
		hits.append({"action":action.id,"raw":raw,"loss":loss,"hp_fraction":loss/b.current().stats.hp,"windup":action.get("windup",0)})
	return {"stage":stage,"level":level,"hp":b.current().stats.hp,"boss_actions":hits}
