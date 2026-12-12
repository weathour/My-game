extends Control
const JIA_APPEARANCE := preload("res://scripts/content/jia_appearance.gd")
signal presentation_events(events: Array)
signal music_duck(gain: float)
## Scene/animation adapter. No Player, enemy AI, collision bodies, or save dependencies.
const FIELD_SCENERY := preload("res://scripts/ui/chronicle/battle/field_scenery.gd")
const CAMERA := preload("res://scripts/ui/chronicle/battle/boss_camera.gd")
const COMBAT_FEEDBACK := preload("res://scripts/ui/chronicle/battle/combat_feedback.gd")
const ACCENTS := preload("res://scripts/audio/boss_sound.gd")
const GROUND := preload("res://scripts/ui/chronicle/battle/battle_ground.gd")
const BOSS_FEEDBACK := preload("res://scripts/ui/chronicle/battle/boss_feedback.gd")
const SETTINGS := preload("res://scripts/shared/settings.gd")
const ZHANG_LIAO_SUMMONS := preload("res://scripts/ui/chronicle/presentation/zhang_liao_summon_presentation.gd")
const ENEMY_EFFECTS := preload("res://scripts/ui/chronicle/presentation/enemy_battle_effects.gd")
const THREATS := preload("res://scripts/ui/chronicle/presentation/enemy_threat_view.gd")
const ART := preload("res://scripts/ui/chronicle/presentation/battle_art.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")
const HURTBOX := preload("res://scripts/battle/player_hurtbox.gd")
const IMPACTS := preload("res://scripts/ui/chronicle/battle/battle_impacts.gd")
const MANIFESTATIONS := preload("res://scripts/ui/chronicle/battle/battle_manifestations.gd")
const ATMOSPHERE := preload("res://scripts/ui/chronicle/battle/arena_atmosphere.gd")
const VFX := preload("res://scripts/ui/chronicle/presentation/chronicle_vfx_library.gd")
const AUTHORED_EFFECTS := preload("res://scripts/ui/chronicle/presentation/authored_battle_effects.gd")
const SPRITE_BOUNDS := preload("res://scripts/ui/chronicle/presentation/battle_sprite_bounds.gd")
var battle: RefCounted
var stage_id := "B01"
var jia_appearance := ""
var actor_appearance := ""
var actor_anchor: Node2D
var actor_visual: Node2D
var actor_kind := ""
# Hold only the party's last three sheet sets until this battle view is freed.
# A fresh controller still resets its action/pose on each switch, while shared
# source textures stay uploaded instead of being evicted with the old actor.
var actor_frame_assets: Dictionary = {}
var world_scale := 1.0
var origin := Vector2.ZERO
var moving := false
var actors: Node2D
var enemy_views: Dictionary = {}
var vfx := VFX.new()
var ground_vfx: Node2D
var ground_glow: Node2D
var foreground_vfx: Node2D
var foreground_glow: Node2D
var foreground: Foreground
var authored_effects: RefCounted
var last_seen_cast := 0
var pending_actor_casts: Array[Dictionary] = []
var actor_effects_seen: Dictionary = {}
var killed_views: Dictionary = {}
var death_views: Array[Dictionary] = []
var released_threats: Array[Dictionary] = []
var zhang_liao_summons: RefCounted
var enemy_effects: RefCounted
var camera: RefCounted = CAMERA.new()
var boss_feedback: Node
var safe_top := 82.0
var safe_bottom := 150.0
var presentation_finished := false
var camera_body_envelopes: Dictionary = {}
var summon_camera_envelopes: Dictionary = {}
var ground := GROUND.new()
var combat_feedback: Node
var impacts := IMPACTS.new()
var manifestations := MANIFESTATIONS.new()
var atmosphere := ATMOSPHERE.new()
var arena_states: Array[Dictionary] = []
# Opt-in benchmark counters; disabled in ordinary play and never consulted by
# simulation or rendering decisions. The draw callbacks run after refresh().
var performance_trace_enabled := false
var performance_counters := {"draw_us":0, "foreground_us":0, "draw_calls":0,
	"foreground_calls":0, "bounds_readbacks":0, "bounds_readback_us":0}

class Foreground:
	extends Node2D
	var canvas: Control
	func _draw() -> void:
		canvas.draw_foreground(self)


func _ready() -> void:
	if jia_appearance.is_empty(): jia_appearance = JIA_APPEARANCE.for_node(stage_id)
	ACCENTS.warm_combat_streams()
	combat_feedback = COMBAT_FEEDBACK.new()
	add_child(combat_feedback)
	combat_feedback.choreograph_boss = BOSS_FEEDBACK.INTRO.has(stage_id)
	combat_feedback.audio.music_duck.connect(func(gain: float): music_duck.emit(gain))
	boss_feedback = BOSS_FEEDBACK.new()
	add_child(boss_feedback)
	atmosphere.setup(stage_id, battle.arena_bounds)
	enemy_effects = ENEMY_EFFECTS.new()
	zhang_liao_summons = ZHANG_LIAO_SUMMONS.new(enemy_effects)
	if stage_id == "B17": zhang_liao_summons.warmup()
	authored_effects = AUTHORED_EFFECTS.new()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	# The canvas itself draws the arena and atmosphere first. All danger,
	# hostile projectile cores and the player's red dot share the top painter.
	ground_vfx = vfx.make_base("ground_vfx", vfx.ground)
	ground_vfx.z_index = 1
	add_child(ground_vfx)
	ground_glow = vfx.make_glow("ground_glow", vfx.ground)
	ground_glow.z_index = 2
	add_child(ground_glow)
	actors = Node2D.new()
	actors.name = "actors"
	actors.y_sort_enabled = true
	actors.z_index = 3
	add_child(actors)
	foreground_vfx = vfx.make_base("foreground_vfx", vfx.foreground)
	foreground_vfx.z_index = 4
	add_child(foreground_vfx)
	foreground_glow = vfx.make_glow("foreground_glow", vfx.foreground)
	foreground_glow.z_index = 5
	add_child(foreground_glow)
	foreground = Foreground.new()
	foreground.canvas = self
	foreground.z_index = 6
	add_child(foreground)

func refresh(is_moving: bool) -> void:
	if actors == null: return
	if battle.outcome == "failed": _clear_transients()
	elif not battle.outcome.is_empty(): released_threats.clear()
	_update_transients()
	moving = is_moving
	authored_effects.sync(battle)
	enemy_effects.sync(battle)
	actors.process_mode = Node.PROCESS_MODE_DISABLED if battle.paused else Node.PROCESS_MODE_INHERIT
	var id: String = battle.current().id
	var appearance := jia_appearance if id == "JIA" else JIA_APPEARANCE.COMMON
	if actor_visual == null or id != actor_kind or appearance != actor_appearance:
		if is_instance_valid(actor_anchor): actors.remove_child(actor_anchor); actor_anchor.queue_free()
		var scene := ART.actor(id, appearance)
		if scene == null:
			actor_anchor = null
			actor_visual = null
			actor_kind = ""
			return
		actor_visual = scene.instantiate()
		actor_anchor = Node2D.new()
		actors.add_child(actor_anchor)
		actor_anchor.add_child(actor_visual)
		actor_kind = id
		actor_appearance = appearance
		var actor_sprite = actor_visual.get("sprite")
		if actor_sprite is AnimatedSprite2D:
			if not actor_frame_assets.has(id) and actor_frame_assets.size() >= 3:
				actor_frame_assets.erase(actor_frame_assets.keys()[0])
			actor_frame_assets[id] = actor_sprite.sprite_frames
	actor_anchor.position = battle.position
	if not battle.paused:
		if actor_visual.has_method("set_weapon"): actor_visual.set_weapon(battle.equipment.get("weapon", ""))
		actor_visual.set_moving(moving, battle.facing)
		_present_casts()
	ART.fit_actor(actor_visual, id)
	actor_visual.modulate = (Color("a8dfeb") if combat_feedback.player_guarded else Color("ffb1a1")) if combat_feedback.player_flash > 0 and not combat_feedback.reduced_flash and combat_feedback.player_id == id else Color.WHITE
	var live: Dictionary = {}
	var newly_bound_boss := false
	zhang_liao_summons.sync(battle)
	for enemy in battle.enemies:
		live[enemy.id] = true
		if enemy_views.has(enemy.id) and str(enemy_views[enemy.id].node.get_meta("visual_id", "")) != str(enemy.visual_id):
			# Forms retain their simulation identity; only the presentation node changes.
			impacts.hits.erase(enemy.id)
			var previous: Node2D = enemy_views[enemy.id].anchor
			var previous_body: Node2D = enemy_views[enemy.id].node
			var previous_sprite = previous_body.get("sprite")
			if previous_sprite is Sprite2D: previous_sprite.material = enemy_views[enemy.id].material
			if previous_body.has_method("play_death"):
				previous_body.play_death()
				death_views.append({"node":previous, "body":previous_body, "start":battle.director.elapsed, "presentation_start":boss_feedback.clock})
			else:
				actors.remove_child(previous)
				previous.queue_free()
			enemy_views.erase(enemy.id)
		if not enemy_views.has(enemy.id):
			if enemy.rank == "boss":
				newly_bound_boss = true
				if enemy.form_index == 0 and not battle.paused:
					var intro: Dictionary = BOSS_FEEDBACK.INTRO.get(stage_id, {})
					if boss_feedback.begin_intro(intro, enemy.id):
						combat_feedback.audio.play_cue(intro.cue, enemy.position, {"category":"boss", "stage":"intro", "priority":5})
			var visual: Node2D = ART.create_enemy(enemy, stage_id)
			var anchor := Node2D.new()
			actors.add_child(anchor)
			anchor.add_child(visual)
			ART.fit_enemy_instance(visual, enemy, stage_id)
			var sprite = visual.get("sprite")
			enemy_views[enemy.id] = {"node":visual, "anchor":anchor, "position":enemy.position,
				"material":sprite.material if sprite is Sprite2D else null, "serial":-1}

		var entry: Dictionary = enemy_views[enemy.id]
		var node: Node2D = entry.node
		var direction: Vector2 = enemy.position - entry.position
		entry.anchor.position = enemy.position
		var frozen := impacts.pose_frozen(enemy.id) and int(entry.serial) == int(enemy.action_serial)
		if not battle.paused and not frozen:
			if node.has_method("set_moving"): node.set_moving(direction.length_squared() > .001, direction if direction.length_squared() > .001 else enemy.aim)
			if not zhang_liao_summons.present_actor(enemy,node,battle) and node.has_method("present"):
				var presenter: RefCounted = enemy
				if not enemy.targetable and enemy.parent_id > 0:
					for source in battle.enemies:
						if source.id == enemy.parent_id: presenter = source; break
				node.present(presenter, battle.director.elapsed, false)
			entry.serial = enemy.action_serial
		if enemy.targetable: impacts.apply_pose(node, entry, enemy)
		node.modulate = Color("acd8e9") if enemy.slow_time > 0 else Color.WHITE
		# Retain ground-based sorting, but reveal the controlled body behind tall enemies.
		var player_body := Rect2(battle.position + Vector2(-18, -72), Vector2(36, 72))
		var visual_ground: Vector2=enemy.position
		if not enemy.targetable and enemy.parent_id>0: visual_ground=zhang_liao_summons.presentation_point(enemy)
		var obscures_player: bool = visual_ground.y > battle.position.y and _body_rect(node, enemy.position).intersects(player_body)
		node.modulate.a = .42 if obscures_player else .78 if not enemy.targetable else 1.0
		if enemy.definition_id == "B18" and enemy.form_index == 1 and boss_feedback.war_form and boss_feedback.phase_remaining > .48:
			node.modulate.a *= lerpf(.28, 1.0, clampf((.95 - boss_feedback.phase_remaining) / .47, 0, 1))
		entry["obscures_player"] = obscures_player
		entry.position = enemy.position
	for key in enemy_views.keys():
		if not live.has(key):
			var node: Node2D = enemy_views[key].anchor
			if killed_views.has(key) and battle.outcome != "failed":
				var body: Node2D = enemy_views[key].node
				if body.has_method("play_death"): body.play_death()
				var sprite = body.get("sprite")
				if sprite is Sprite2D: sprite.material = impacts.flash_for(key)
				death_views.append({"node":node, "body":body, "start":battle.director.elapsed,
					"presentation_start":boss_feedback.clock, "victory":bool(killed_views[key].get("target_is_boss", false)), "id":key})
			else:
				actors.remove_child(node)
				node.queue_free()
			enemy_views.erase(key)
	# Use this frame's actual pose, including the first frame of a new clip/form.
	# Animation contact frames must not outrun the visibility constraint by one tick.
	_sync_camera_body_bounds()
	if newly_bound_boss: camera.initialized = false
	camera.intro_push = boss_feedback.intro_weight()
	camera.update(battle, size, 0, SETTINGS.comfort_enabled("reduced_motion"), safe_top, safe_bottom)
	world_scale = camera.scale
	origin = camera.origin
	actors.position = origin
	actors.scale = Vector2.ONE * world_scale
	# A crouched running frame is shorter than the 72px standing reference.
	# Keep that actual silhouette readable at the farthest camera scale too;
	# this affects presentation only, never the ground marker or hit geometry.
	var controlled_body := _body_rect(actor_visual, battle.position)
	if controlled_body.size.y > 0 and controlled_body.size.y * world_scale < 32.4:
		actor_visual.scale *= 32.4 / (controlled_body.size.y * world_scale)
	killed_views.clear()
	combat_feedback.contacts.clear()
	_sync_vfx()
	queue_redraw()
	foreground.queue_redraw()

func _body_rect(node: Node2D, point: Vector2) -> Rect2:
	var sprite = node.get("sprite")
	if not (sprite is AnimatedSprite2D or sprite is Sprite2D): return Rect2(point, Vector2.ZERO)
	var texture: Texture2D
	var region := Rect2i()
	if sprite is AnimatedSprite2D:
		texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	elif sprite.texture != null:
		texture = sprite.texture
		var cell: Vector2i = Vector2i(texture.get_size()) / Vector2i(sprite.hframes, sprite.vframes)
		region = Rect2i(Vector2i(sprite.frame % sprite.hframes, sprite.frame / sprite.hframes) * cell, cell)
	if texture == null: return Rect2(point, Vector2.ZERO)
	var previous_readbacks: int = SPRITE_BOUNDS.readbacks if performance_trace_enabled else 0
	var previous_readback_us: int = SPRITE_BOUNDS.readback_usec if performance_trace_enabled else 0
	var used: Rect2i = SPRITE_BOUNDS.used_rect(texture, region)
	if performance_trace_enabled:
		performance_counters.bounds_readbacks += SPRITE_BOUNDS.readbacks - previous_readbacks
		performance_counters.bounds_readback_us += SPRITE_BOUNDS.readback_usec - previous_readback_us
	var dimensions: Vector2 = Vector2(region.size) if region.has_area() else texture.get_size()
	var bounds := Rect2(used)
	bounds.position += sprite.offset - dimensions * .5
	if sprite.flip_h: bounds.position.x = -bounds.end.x
	return Transform2D(0, point) * node.transform * sprite.transform * bounds

func _sync_camera_body_bounds() -> void:
	camera.visual_bounds.clear()
	for enemy in battle.enemies:
		if enemy.rank != "boss" or not enemy_views.has(enemy.id): continue
		var node: Node2D = enemy_views[enemy.id].node
		if str(node.get_meta("visual_id", "")) != str(enemy.visual_id): continue
		var rect := _body_rect(node, enemy.position)
		if not rect.has_area(): continue
		var key := str(enemy.id) + ":" + str(enemy.visual_id) + ":" + str(node.scale)
		var relative := Rect2(rect.position - enemy.position, rect.size)
		# A direction change or idle frame must not make the camera breathe. Keep
		# the observed pose envelope for this form, including its mirrored weapon.
		relative = relative.merge(Rect2(Vector2(-relative.end.x, relative.position.y), relative.size))
		camera_body_envelopes[key] = Rect2(camera_body_envelopes.get(key, relative)).merge(relative)
		var envelope: Rect2 = camera_body_envelopes[key]
		camera.visual_bounds[enemy.id] = Rect2(enemy.position + envelope.position, envelope.size)

	# Active B17 collaborators are part of their owner's readable silhouette.
	# Keep their cast-local pose envelope separate from the ordinary boss form,
	# so the framing addition disappears when this collaboration is cancelled.
	var active_summons: Dictionary={}
	if zhang_liao_summons!=null:
		for binding: Dictionary in zhang_liao_summons.framing_entries():
			var owner_id:=int(binding.owner_id)
			var proxy_id:=int(binding.proxy_id)
			if not camera.visual_bounds.has(owner_id) or not enemy_views.has(owner_id) or not enemy_views.has(proxy_id): continue
			var proxy_node: Node2D=enemy_views[proxy_id].node
			if not proxy_node.visible: continue
			var owner_point: Vector2=enemy_views[owner_id].position
			var rect:=_body_rect(proxy_node,enemy_views[proxy_id].position)
			if not rect.has_area(): continue
			# The camera origin is finally snapped to pixels; reserve two screen
			# pixels instead of allowing a fractional edge to cross the HUD.
			rect=rect.grow(2.0/maxf(.25,world_scale))
			var relative:=Rect2(rect.position-owner_point,rect.size)
			var key:=str(binding.key)+":"+str(proxy_id)
			active_summons[key]=true
			summon_camera_envelopes[key]=Rect2(summon_camera_envelopes.get(key,relative)).merge(relative)
			var envelope: Rect2=summon_camera_envelopes[key]
			camera.visual_bounds[owner_id]=Rect2(camera.visual_bounds[owner_id]).merge(Rect2(owner_point+envelope.position,envelope.size))
	for key in summon_camera_envelopes.keys():
		if not active_summons.has(key): summon_camera_envelopes.erase(key)

func advance_presentation(delta: float) -> void:
	if boss_feedback == null or battle == null: return
	combat_feedback.advance(delta, battle.paused, battle.outcome)
	var climax: Dictionary = boss_feedback.advance(delta, battle.paused, battle.outcome)
	if not climax.is_empty():
		combat_feedback.audio.release_duck("boss")
		combat_feedback.play_boss_event(climax, battle)
	var reduced_motion := SETTINGS.comfort_enabled("reduced_motion")
	var reduced_flash := SETTINGS.comfort_enabled("reduced_flash")
	impacts.advance(delta, battle.paused, reduced_motion, reduced_flash)
	manifestations.advance(delta, battle.paused, reduced_motion, reduced_flash)
	if not battle.outcome.is_empty() and (battle.outcome == "failed" or boss_feedback.victory_remaining <= 0):
		if not presentation_finished:
			camera.reset()
			boss_feedback.clear()
			_clear_transients()
			presentation_finished = true
	_sync_camera_body_bounds()
	camera.intro_push = boss_feedback.intro_weight()
	camera.update(battle, size, delta, reduced_motion, safe_top, safe_bottom)

func victory_presentation_pending() -> bool:
	return boss_feedback != null and boss_feedback.victory_remaining > 0

func camera_state() -> Dictionary:
	return camera.snapshot()

func _exit_tree() -> void:
	camera.reset()
	camera_body_envelopes.clear()
	summon_camera_envelopes.clear()
	if boss_feedback != null: boss_feedback.clear()
	if combat_feedback != null: combat_feedback.clear()
	_clear_transients()

func consume_events(events: Array) -> void:
	# Optional read-only telemetry before BattleView clears the simulation batch.
	if not presentation_events.get_connections().is_empty(): presentation_events.emit(events.duplicate(true))
	if not battle.paused and battle.outcome != "failed":
		camera.consume(events, SETTINGS.comfort_enabled("reduced_motion"))
		var poses := {}
		for event: Dictionary in events:
			if event.kind == "boss_motion" and not poses.has(event.enemy_id):
				poses[event.enemy_id] = _boss_pose(event.enemy_id)
		if boss_feedback != null: boss_feedback.consume(events, poses)
	elif battle.outcome == "failed" and boss_feedback != null:
		boss_feedback.clear()
	authored_effects.consume(events,battle)
	for event: Dictionary in events:
		if event.kind in ["ability_release", "intro_strike"]: _record_actor_cast(event)
	combat_feedback.consume(events, battle, camera.bounds)
	if not battle.paused and battle.outcome != "failed":
		var pose := {}
		for event in events:
			if event.kind in ["active_switch", "dash_travel"]:
				pose = _actor_pose()
				break
		impacts.consume(events, camera.bounds, combat_feedback.audio, pose)
		manifestations.consume(events, combat_feedback.audio, pose, camera.bounds)
	enemy_effects.consume(events, battle)
	zhang_liao_summons.consume(events,battle)
	for event in events:
		if event.kind == "kill": killed_views[int(event.id)] = event
		if event.kind == "enemy_release" and event.has("geometry"):
			var geometry: Dictionary = event.geometry.duplicate(true)
			if enemy_views.has(int(event.id)) and not zhang_liao_summons.owns_event(event):
				var actor: Node2D = enemy_views[int(event.id)].node
				if actor.has_method("play_release"): actor.play_release(geometry, battle.director.elapsed)
			if str(geometry.get("action_id", "")) == "collaboration" and not zhang_liao_summons.owns_event(event):
				for child in battle.enemies:
					if child.parent_id == int(event.id) and not child.targetable and enemy_views.has(child.id):
						var apparition: Node2D = enemy_views[child.id].node
						if apparition.has_method("play_release"): apparition.play_release(geometry, battle.director.elapsed)
			if event.get("rank", "") != "boss":
				geometry["view_until"] = battle.director.elapsed + .18
				released_threats.append(geometry)

func _update_transients() -> void:
	for index in range(death_views.size() - 1, -1, -1):
		var entry: Dictionary = death_views[index]
		var elapsed: float = boss_feedback.clock - float(entry.get("presentation_start", boss_feedback.clock)) if battle.outcome == "victory" else battle.director.elapsed - entry.start
		var duration := .30
		var pose_age := elapsed
		var fade_age := elapsed
		if bool(entry.get("victory", false)):
			duration = BOSS_FEEDBACK.FINISH_DURATION
			var hold := 0.0 if impacts.reduced_motion else .10
			fade_age = maxf(0, elapsed - hold) * duration / (duration - hold)
			pose_age = maxf(0, elapsed - hold) * (.80 if impacts.reduced_motion else .56)
		if entry.has("id"):
			var sprite = entry.body.get("sprite")
			if sprite is Sprite2D: sprite.material = impacts.flash_for(int(entry.id))
		if entry.has("body") and entry.body.has_method("present_death"): entry.body.present_death(pose_age)
		entry.node.modulate.a = clampf(1 - fade_age / duration, 0, 1)
		if elapsed >= duration:
			entry.node.queue_free()
			death_views.remove_at(index)
	for index in range(released_threats.size() - 1, -1, -1):
		if battle.director.elapsed >= released_threats[index].view_until: released_threats.remove_at(index)

func _clear_transients() -> void:
	for entry in death_views: entry.node.queue_free()
	death_views.clear()
	released_threats.clear()
	killed_views.clear()
	if combat_feedback != null: combat_feedback.clear()
	impacts.clear()
	manifestations.clear()
	if authored_effects != null: authored_effects.clear()
	if zhang_liao_summons != null: zhang_liao_summons.clear()
	if enemy_effects != null: enemy_effects.clear()
	summon_camera_envelopes.clear()
	pending_actor_casts.clear();actor_effects_seen.clear()

func _actor_pose() -> Dictionary:
	if not is_instance_valid(actor_visual): return {}
	var sprite = actor_visual.get("sprite")
	if not sprite is AnimatedSprite2D: return {}
	var texture: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if texture == null: return {}
	var shape: Transform2D = actor_visual.transform * sprite.transform
	var fit := shape.get_scale()
	if sprite.flip_h: fit.x *= -1
	return {"id":actor_kind, "texture":texture, "offset":shape.origin, "fit":fit, "sprite_offset":sprite.offset}

func _boss_pose(enemy_id: int) -> Dictionary:
	if not enemy_views.has(enemy_id): return {}
	var visual: Node2D = enemy_views[enemy_id].node
	var sprite := visual.get("sprite") as Sprite2D
	if sprite == null or sprite.texture == null: return {}
	var frame_size := sprite.texture.get_size() / Vector2(sprite.hframes, sprite.vframes)
	var source := Rect2(Vector2(sprite.frame_coords) * frame_size, frame_size)
	var transform_to_actor := visual.transform * sprite.transform
	var rect := transform_to_actor * sprite.get_rect()
	if sprite.flip_h: rect.size.x *= -1.0
	return {"texture":sprite.texture, "rect":rect, "region":source}

func _record_actor_cast(effect: Dictionary) -> void:
	if not bool(effect.get("direct",false)): return
	var key := AUTHORED_EFFECTS.SKILL.effect_key(effect)
	if actor_effects_seen.has(key): return
	actor_effects_seen[key] = battle.director.elapsed
	var entry := effect.duplicate(true)
	if entry.has("effect_kind"): entry.kind = entry.effect_kind
	elif entry.kind == "intro_strike":
		entry.kind = "cast" if entry.intro_kind in ["medicine", "bagua", "frost", "curse", "supply", "arrow"] else "slash"
	pending_actor_casts.append(entry)
	while pending_actor_casts.size()>16: pending_actor_casts.pop_front()

func _present_casts() -> void:
	# The event queue survives a long frame that has already aged out .22s effects.
	for effect: Dictionary in battle.effects:
		if str(effect.get("kind","")) != "impact": _record_actor_cast(effect)
	var selected: Dictionary = {}
	for effect: Dictionary in pending_actor_casts:
		if str(effect.get("source","")) != actor_kind: continue
		if selected.is_empty() or bool(effect.get("manual",str(effect.get("color","")) == "manual")): selected=effect
	pending_actor_casts.clear()
	last_seen_cast=battle.cast_serial
	for key in actor_effects_seen.keys():
		if battle.director.elapsed-float(actor_effects_seen[key])>4: actor_effects_seen.erase(key)
	if selected.is_empty(): return
	selected=AUTHORED_EFFECTS.SKILL.decorated(selected)
	if actor_visual.has_method("present_cast"): actor_visual.present_cast(selected)
	elif actor_visual.has_method("play_attack"): actor_visual.play_attack(selected.direction,bool(selected.manual))

func _sync_vfx() -> void:
	var visible := Rect2(-origin / world_scale, size / world_scale)
	vfx.begin_frame(boss_feedback.clock, SETTINGS.comfort_enabled("reduced_motion"), SETTINGS.comfort_enabled("reduced_flash"))
	arena_states = battle.arena_presentation()
	atmosphere.dark_rows = battle.situation.phase if battle.situation.scene == "plague" else 0
	if battle.outcome != "failed":
		manifestations.collect(vfx, authored_effects.skill.states.values(), visible)
		impacts.collect(vfx, visible)
		boss_feedback.skill_effects.collect(vfx, battle, visible, arena_states)
		authored_effects.collect(vfx, battle, visible)
		enemy_effects.collect(vfx, battle, visible)
	atmosphere.collect_glow(vfx, visible, arena_states, _war_depth())
	for layer in [ground_vfx, ground_glow, foreground_vfx, foreground_glow]:
		layer.position = origin
		layer.scale = Vector2.ONE * world_scale
		layer.queue_redraw()
	for layer in [ground_glow, foreground_glow]:
		for pass_layer: Node2D in layer.get_children(): pass_layer.queue_redraw()

func _war_depth() -> float:
	return clampf(1.0 - boss_feedback.phase_remaining / .95, .12, 1.0) if boss_feedback.war_form else 0.0

func _draw() -> void:
	if battle == null: return
	var draw_started := Time.get_ticks_usec() if performance_trace_enabled else 0
	draw_rect(Rect2(Vector2.ZERO, size), Color("1d2522"))
	draw_set_transform(origin, 0, Vector2.ONE * world_scale)
	ground.draw(self, stage_id, origin, world_scale, size, battle.arena_bounds)
	if atmosphere.pool != null:
		atmosphere.draw(self, origin, world_scale, size, arena_states, vfx.vfx_time, vfx.reduced_motion, vfx.reduced_flash, _war_depth())
	var visible_world := Rect2(-origin / world_scale, size / world_scale)
	FIELD_SCENERY.draw(self, battle, visible_world, vfx.reduced_motion)
	boss_feedback.skill_effects.draw_echoes(self, visible_world, vfx)
	var font := get_theme_font("font")
	var names := ["补给", "修习", "选卡精英", "装备精英"]
	for i in (4 if battle.director.config.get("fields_enabled", true) else 0):
		var point: Vector2 = battle.director.field_positions[i]
		var available: bool = battle.director.field == -1
		var chosen: bool = battle.director.field == i
		var color := Color("e4d5a0") if available else Color("9aa87a") if chosen else Color("697568")
		draw_circle(point, 38, Color(color, 0.12))
		draw_arc(point, 38, 0, TAU, 40, color, 2, true)
		var label: String = names[i] if available else "已选" if chosen else "关闭"
		var font_size := clampi(roundi(20 * world_scale), 14, 22)
		var box := field_label_rect(point, label, font_size)
		if not box.has_area(): continue
		draw_set_transform(Vector2.ZERO)
		var baseline := box.position + Vector2(0, font.get_ascent(font_size))
		draw_string_outline(font, baseline, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color("151a18"))
		draw_string(font, baseline, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
		draw_set_transform(origin, 0, Vector2.ONE * world_scale)
	for gem in battle.gems:
		draw_colored_polygon(PackedVector2Array([gem.position + Vector2(0,-5), gem.position + Vector2(4,0), gem.position + Vector2(0,5), gem.position + Vector2(-4,0)]), Color("a5d4ce"))
	for enemy in battle.enemies:
		var point: Vector2 = enemy.position
		# Mark important bodies and the selected target. Hundreds of ordinary
		# foot circles would compete with enemy bullets and the controlled red dot.
		if enemy.targetable and (enemy.id == battle.target_id or enemy.rank in ["heavy", "field_elite", "boss"]):
			draw_arc(point, enemy.radius, 0, TAU, 32, Color("ad8b68", .38), 1, true)
		if enemy.rank in ["heavy", "field_elite", "boss"]:
			draw_circle(point, 3, Color("e7ca9b"))
		if enemy.id == battle.target_id: draw_arc(point, enemy.radius + 4, 0.3, 2.8, 16, Color("e3dcac"), 1.5, true)
	draw_set_transform(origin, 0, Vector2.ONE * world_scale)
	if battle.current().shield > 0: draw_arc(battle.position, 27, 0, TAU, 32, Color("a8c8d0"), 2, true)
	if performance_trace_enabled:
		performance_counters.draw_us = Time.get_ticks_usec() - draw_started
		performance_counters.draw_calls += 1

func draw_foreground(painter: Node2D) -> void:
	if battle == null: return
	var draw_started := Time.get_ticks_usec() if performance_trace_enabled else 0
	painter.draw_set_transform(origin, 0, Vector2.ONE * world_scale)
	var visible_world := Rect2(-origin / world_scale, size / world_scale)
	zhang_liao_summons.draw(painter,battle,visible_world)
	enemy_effects.draw(painter, battle, visible_world)
	manifestations.draw_traces(painter, origin, world_scale)
	painter.draw_set_transform(origin, 0, Vector2.ONE * world_scale)
	for enemy in battle.enemies:
		if not enemy.targetable: continue
		if not _health_bar_visible(enemy): continue
		var owner: RefCounted = enemy.damage_owner()
		var width := 56.0 if owner.max_poise > 0 else 44.0
		var thickness := maxf(3.0, 2.3 / world_scale)
		var pos: Vector2 = enemy.position + Vector2(-width * .5, enemy.radius + 10)
		var bar := Rect2(pos, Vector2(width, thickness))
		if not visible_world.intersects(bar): continue
		painter.draw_rect(bar.grow(1.25), Color("17131a"))
		painter.draw_rect(bar, Color("462b31"))
		painter.draw_rect(Rect2(pos, Vector2(width * owner.hp / maxf(1, owner.max_hp), thickness)), Color("d48973"))
		if owner.max_poise > 0:
			var poise := poise_state(owner)
			var gauge := Rect2(pos + Vector2(0, thickness + 2.7), Vector2(width, maxf(2.5, 1.8 / world_scale)))
			painter.draw_rect(gauge.grow(1.25), Color("17131a"))
			painter.draw_rect(gauge, Color("524157") if poise.broken else Color("3f352d"))
			painter.draw_rect(Rect2(gauge.position, Vector2(width * poise.ratio, gauge.size.y)), poise.color)
			if poise.broken:
				var fractured := gauge.position + Vector2(width * .5, -.7)
				painter.draw_line(fractured, fractured + Vector2(-2.5, gauge.size.y + 1.4), Color("17131a"), 2.2, true)
	authored_effects.skill.draw(painter, battle, origin, world_scale, get_theme_font("font"),
		vfx.reduced_motion, vfx.reduced_flash, visible_world.grow(96.0))
	combat_feedback.draw(painter, origin, world_scale, get_theme_font("font"), size)
	painter.draw_set_transform(origin, 0, Vector2.ONE * world_scale)
	impacts.draw(painter, visible_world, origin, world_scale)
	boss_feedback.draw(painter, origin, world_scale, impacts.reduced_motion, impacts.reduced_flash, battle)
	var intro_avoid := Rect2()
	if boss_feedback.intro_remaining > 0:
		var body: Rect2 = camera.visual_bounds.get(boss_feedback.intro_boss_id, Rect2())
		if body.has_area(): intro_avoid = Rect2(origin + body.position * world_scale, body.size * world_scale).grow(4)
		var player := Rect2(origin + (battle.position - Vector2(21, 75)) * world_scale, Vector2(42, 77) * world_scale)
		intro_avoid = player if not intro_avoid.has_area() else intro_avoid.merge(player)
	boss_feedback.draw_intro(painter, size, safe_top, impacts.reduced_motion, intro_avoid)
	painter.draw_set_transform(origin, 0, Vector2.ONE * world_scale)
	# Persistent threats render over every body, so even the final Boss cannot conceal them.
	if battle.outcome.is_empty():
		var poses := {}
		for descriptor: Dictionary in battle.telegraphs:
			if descriptor.has("phantom_origin") or descriptor.get("phantom", false):
				poses[descriptor.owner_id] = _boss_pose(descriptor.owner_id)
		boss_feedback.skill_effects.draw_guides(painter, battle, visible_world, poses, arena_states)
		for descriptor in battle.hazards:
			if str(descriptor.get("phase", "active")) != "tell": THREATS.draw(painter, descriptor, true, world_scale, visible_world)
		for descriptor in battle.telegraphs: THREATS.draw(painter, descriptor, false, world_scale, visible_world)
		for descriptor in released_threats: THREATS.draw(painter, descriptor, true, world_scale, visible_world)
		for enemy in battle.enemies: _draw_enemy_state(painter, enemy, visible_world)
		# Hostile cores stay above friendly effects and translucent warning interiors.
		# Their real positions and radii remain visible in overlapping attack patterns.
		enemy_effects.draw_projectiles(painter, battle, world_scale, visible_world)
	_draw_minimap(painter)
	_draw_controlled_hurtbox(painter)
	if performance_trace_enabled:
		performance_counters.foreground_us = Time.get_ticks_usec() - draw_started
		performance_counters.foreground_calls += 1

func controlled_hurtbox() -> Dictionary:
	# Shared with hostile collision. White/dark contrast rims are presentation,
	# while the red filled circle alone is the exact damage-receiving area.
	return {"center":HURTBOX.center(battle.position), "radius":HURTBOX.RADIUS, "visible":battle.outcome.is_empty()}

func _draw_controlled_hurtbox(painter: Node2D) -> void:
	var hit := controlled_hurtbox()
	if not hit.visible: return
	painter.draw_set_transform(origin, 0, Vector2.ONE * world_scale)
	var rim := .85 / maxf(.25, world_scale)
	painter.draw_circle(hit.center, hit.radius + rim * 2, Color("1a0d17"))
	painter.draw_circle(hit.center, hit.radius + rim, Color("fff4e9"))
	painter.draw_circle(hit.center, hit.radius, Color("ff294a"))

func _health_bar_visible(enemy: RefCounted) -> bool:
	if enemy.rank in IMPACTS.IMPORTANT or enemy.kind in ["boss", "card_elite", "equipment_elite"]: return true
	if enemy.hp >= enemy.max_hp and enemy.poise >= enemy.max_poise: return false
	return enemy.id == battle.target_id or combat_feedback.focused_targets.has(enemy.id)

func poise_state(enemy: RefCounted) -> Dictionary:
	return IMPACTS.poise(enemy, impacts.clock, impacts.reduced_flash, impacts.reduced_motion)

func boss_recovering(enemy: RefCounted) -> bool:
	return BOSS_FEEDBACK.major_recovery(enemy)

func _draw_enemy_state(painter: Node2D, enemy: RefCounted, visible_world: Rect2) -> void:
	var point: Vector2 = enemy.position
	if enemy.behavior_id == "E04" and visible_world.grow(enemy.radius + 12).has_point(point):
		var guarding: bool = enemy.guard_active and enemy.state != "recovery"
		var angle: float = enemy.aim.angle()
		var half_arc := float(enemy.params.get("shield_arc", 1.8)) * .5
		painter.draw_arc(point, enemy.radius + 7, angle - half_arc, angle + half_arc, 20, Color("b4dae2") if guarding else Color("7a796b", .45), 4 if guarding else 1, true)
	if enemy.command_remaining > 0:
		var flag := point + Vector2(0, -enemy.body_height - 8)
		if visible_world.grow(14).has_point(flag):
			painter.draw_line(flag, flag + Vector2(0, -11), Color("f5cb71"), 2, true)
			painter.draw_colored_polygon(PackedVector2Array([flag + Vector2(0,-11), flag + Vector2(9,-8), flag + Vector2(0,-5)]), Color("f5cb71"))
	if enemy.protection_remaining > 0:
		for child in battle.enemies:
			if child.parent_id == enemy.id and child.definition_id == "D01" and not child.dead and child.position.distance_to(point) <= 220:
				painter.draw_line(point, child.position, Color("9bc9cb", .8), 2, true)
				painter.draw_arc(point, enemy.radius + 5, 0, TAU, 32, Color("9bc9cb"), 2, true)

func _minimap_rect() -> Rect2:
	var arena_size: Vector2 = battle.arena_bounds.size
	var extent := arena_size * minf(168.0 / arena_size.x, 100.0 / arena_size.y)
	return Rect2(Vector2(size.x - extent.x - 10, 82), extent)

func field_label_rect(point: Vector2, label: String, font_size: int) -> Rect2:
	var screen := origin + point * world_scale
	var radius := 38.0 * world_scale
	var area := Rect2(6, safe_top + 6, size.x - 12, size.y - safe_top - safe_bottom - 12)
	# Show a full name only while part of its ring is in the play area.
	# Off-screen destinations remain marked on the overview.
	if not area.grow(radius).has_point(screen): return Rect2()
	var extent := get_theme_font("font").get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).ceil()
	var at := screen - Vector2(extent.x * .5, radius + 4 + extent.y)
	if at.y < area.position.y: at.y = screen.y + radius + 4
	var box := Rect2(at.clamp(area.position, area.end - extent).round(), extent)
	var map := _minimap_rect().grow(8)
	if box.intersects(map): box.position.x = floorf(map.position.x - box.size.x)
	for obstacle in camera.hud_obstacles:
		if box.intersects(obstacle.grow(5)): box.position.y = floorf(obstacle.position.y - 5 - box.size.y)
	return box

func _draw_minimap(painter: Node2D) -> void:
	painter.draw_set_transform(Vector2.ZERO)
	# Same overview convention as the existing battle HUD: framed bounds,
	# hostile dots and a bright controlled actor, now with four optional fields.
	var arena_size: Vector2 = battle.arena_bounds.size
	var rect := _minimap_rect()
	painter.draw_rect(rect.grow(4), Color("101a15e0"))
	var ground_preview := ART.map_preview_texture(stage_id, arena_size)
	if ground_preview != null: painter.draw_texture_rect(ground_preview, rect, false, Color("758278") * ART.map_tint(stage_id))
	painter.draw_rect(rect, Color("b28b4b"), false, 1)
	var ratio := rect.size / arena_size
	var viewport_rect := Rect2(rect.position + camera.bounds.position * ratio, camera.bounds.size * ratio)
	viewport_rect = viewport_rect.intersection(rect)
	painter.draw_rect(viewport_rect, Color("e8e4d0"), false, 1)
	for state in arena_states:
		if state.get("broken", false): continue
		var a: Vector2 = rect.position + state.a * ratio
		match str(state.kind):
			"oil_jar":
				painter.draw_rect(Rect2(a - Vector2.ONE * 2, Vector2.ONE * 4), Color("ffad51"))
			"ghost_lantern", "plague_lantern":
				var tint := Color("90f4db") if state.kind == "ghost_lantern" else Color("ca93fd")
				painter.draw_colored_polygon(PackedVector2Array([a + Vector2.UP * 3, a + Vector2.RIGHT * 2.5,
					a + Vector2.DOWN * 3, a + Vector2.LEFT * 2.5]), tint)
			_:
				var b: Vector2 = rect.position + state.b * ratio
				var radius := maxf(1.6, float(state.radius) * ratio.x)
				var stone := Color("b2afa1")
				painter.draw_circle(a, radius, stone)
				if a != b:
					painter.draw_line(a, b, stone, radius * 2)
					painter.draw_circle(b, radius, stone)
	for i in (4 if battle.director.config.get("fields_enabled", true) else 0):
		if battle.director.field != -1 and battle.director.field != i: continue
		var point: Vector2 = rect.position + battle.director.field_positions[i] * ratio
		painter.draw_circle(point, 3, Color("e4d5a0"))
		painter.draw_string(get_theme_font("font"), point + Vector2(5 if i % 2 == 0 else -16, 4), ["补", "习", "卡", "装"][i], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("fff0c8"))
	for enemy in battle.enemies:
		painter.draw_circle(rect.position + enemy.position * ratio, 3 if enemy.kind == "boss" else 1.5, Color("f39b81") if enemy.kind == "boss" else Color("d76651"))
	painter.draw_circle(rect.position + battle.position * ratio, 3, Color("d4f4ff"))
