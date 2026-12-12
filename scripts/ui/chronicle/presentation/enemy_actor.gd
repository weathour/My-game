extends Node2D
## Manifest-driven raster body. Presentation clock comes exclusively from the battle.
const MANIFEST := preload("res://scripts/ui/chronicle/presentation/enemy_visual_manifest.gd")
var clip_textures: Dictionary = {}
var sprite: Sprite2D
var metadata: Dictionary = {}
var visual_id := ""
var clip_name := ""
var clip_started := 0.0
var last_serial := -1
var clock := 0.0
var moving := false
var action_until := 0.0
var telling := false
var windup_progress := 0.0
var action_clip := "attack"
var action_started := 0.0
var contact_until := 0.0
var contact_direction := Vector2.ZERO
var contact_flash := false
var contact_motion := false

func setup(id: String) -> void:
	visual_id = id
	metadata = MANIFEST.resolved(id)
	var resource_id := str(metadata.get("resource_visual_id", id))
	for clip in metadata.get("clips", {}):
		var file := str(metadata.clips[clip].get("file", "idle.png"))
		clip_textures[file] = load(MANIFEST.ROOT + resource_id + "/" + file)
	sprite = Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)
	_select("idle", 0.0)

func body_profile() -> Vector2:
	return Vector2(float(metadata.get("body_height_px", 80)), 0)

func set_moving(value: bool, direction: Vector2) -> void:
	moving = value
	if absf(direction.x) > .01: sprite.flip_h = direction.x > 0 if bool(metadata.get("faces_left", false)) else direction.x < 0

func present(enemy: RefCounted, elapsed: float, is_paused: bool) -> void:
	if is_paused: return
	clock = elapsed
	if absf(enemy.aim.x) > .01: sprite.flip_h = enemy.aim.x > 0 if bool(metadata.get("faces_left", false)) else enemy.aim.x < 0
	var wanted := "move" if moving else "idle"
	telling = enemy.state == "tell"
	if telling:
		var total := float(enemy.telegraph.get("total", 0))
		windup_progress = clampf(1.0 - float(enemy.telegraph.get("remaining", enemy.windup)) / total, 0, 1) if total > 0 else 0.0
		var action := str(enemy.current_action.get("id", enemy.current_action.get("action", enemy.attack)))
		wanted = _clip_for_geometry(enemy.telegraph, action)
	elif elapsed < action_until or enemy.state == "active":
		wanted = action_clip
	if wanted != clip_name or (enemy.action_serial != last_serial and telling):
		_select(wanted, clock)
		if not telling and _is_action_clip(wanted): clip_started = action_started
	last_serial = enemy.action_serial
	_update_frame(clock)
	var strength := clampf((contact_until - elapsed) / .12, 0, 1)
	sprite.modulate = Color(1 + strength * .20, 1 + strength * .20, 1 + strength * .20) if contact_flash else Color.WHITE
	# Offset only the sprite; telegraphs, aim and the ground anchor remain exact.
	var clip: Dictionary = metadata.get("clips", {}).get(clip_name, {})
	var dimensions: Array = clip.get("frame_size", [192, 192])
	var anchor: Array = metadata.get("anchor_px", [96, 176])
	sprite.position = Vector2(float(dimensions[0]) * .5 - float(anchor[0]), float(dimensions[1]) * .5 - float(anchor[1]))
	if sprite.flip_h: sprite.position.x = -sprite.position.x
	if contact_motion and not telling and enemy.state != "active": sprite.position += contact_direction * strength * 3

func confirm_hit(elapsed: float, direction: Vector2, low_flash: bool, low_motion: bool) -> void:
	contact_until = elapsed + .12
	contact_direction = direction.normalized()
	contact_flash = not low_flash
	contact_motion = not low_motion
	# Brightness and recoil preserve the body's readable tell/active pose.

func play_release(geometry: Dictionary, elapsed: float) -> void:
	clock = elapsed
	telling = false
	var key := _clip_for_geometry(geometry, str(geometry.get("action_id", "")))
	action_clip = key
	_select(key, elapsed)
	var clip: Dictionary = metadata.get("clips", {}).get(clip_name, {})
	var contact := clampi(int(clip.get("contact_frame", 1)), 0, sprite.hframes - 1)
	var fps := maxf(1, float(clip.get("fps", 8)))
	clip_started = elapsed - contact / fps
	action_started = clip_started
	action_until = elapsed + (sprite.hframes - contact) / fps
	_update_frame(elapsed)

func present_summon_frame(clip: Dictionary, frame: int, direction: Vector2, alpha: float, offset: Vector2, elapsed: float) -> bool:
	var image: Texture2D = clip.get("texture")
	if image == null: return false
	clock = elapsed
	telling = false
	clip_name = "summon:" + str(clip.get("id", ""))
	if sprite.texture != image: sprite.texture = image
	var count := maxi(1, int(clip.get("frames", 1)))
	if sprite.hframes != count: sprite.hframes = count
	sprite.frame = clampi(frame, 0, count - 1)
	if absf(direction.x) > .01: sprite.flip_h = direction.x > 0 if bool(clip.get("faces_left",false)) else direction.x < 0
	var dimensions: Array = clip.get("frame_size", [768,640])
	var anchor: Array = clip.get("anchor_px", [384,608])
	var ratio := float(metadata.get("body_height_px",224)) / maxf(1,float(clip.get("body_height_px",224)))
	sprite.scale = Vector2.ONE * ratio
	sprite.position = (Vector2(float(dimensions[0]),float(dimensions[1]))*.5-Vector2(float(anchor[0]),float(anchor[1])))*ratio+offset
	sprite.modulate = Color(1,1,1,clampf(alpha,0,1))
	return true

func _clip_for_action(action_id: String, step: int = 0) -> String:
	var routes: Dictionary = metadata.get("action_clips", {})
	var mapped := str(routes.get(action_id + "@" + str(posmod(step, 2)), routes.get(action_id, "")))
	if not mapped.is_empty() and metadata.get("clips", {}).has(mapped): return mapped
	return "special" if action_id in ["charge", "pot", "pulse", "summon", "anchor", "command", "heal", "collaboration"] else "attack"

func _clip_for_geometry(g: Dictionary, fallback: String) -> String:
	if not str(g.get("vfx", "")).is_empty():
		fallback = str({"plague_lantern":"pulse", "lantern_wall":"pulse", "soul_wisp":"swipe",
			"cross_fissure":"swipe", "sky_detonation":"slam"}.get(g.vfx, g.action_id))
	return _clip_for_action(fallback, int(g.get("attack_step", 0)))

func _is_action_clip(key: String) -> bool:
	return key not in ["idle", "move", "hit"] and metadata.get("clips", {}).has(key)

func play_death() -> void:
	telling = false
	sprite.modulate = Color.WHITE
	sprite.material = null
	_select("death" if metadata.get("clips", {}).has("death") else "idle", 0.0)
	_update_frame(0.0)

func present_death(local_elapsed: float) -> void:
	# Caller passes battle/presentation elapsed since removal, including victory freeze.
	_update_frame(maxf(0.0, local_elapsed))

func preview(action: String, elapsed: float) -> void:
	telling = false
	if action != clip_name: _select(action, elapsed)
	_update_frame(elapsed)
	var clip: Dictionary = metadata.get("clips", {}).get(clip_name, {})
	sprite.frame = int(maxf(0, elapsed - clip_started) * float(clip.get("fps", 8))) % sprite.hframes

func _select(key: String, elapsed: float) -> void:
	sprite.scale = Vector2.ONE
	clip_name = key if metadata.get("clips", {}).has(key) else "idle"
	clip_started = elapsed
	var clip: Dictionary = metadata.get("clips", {}).get(clip_name, {})
	sprite.texture = clip_textures.get(str(clip.get("file", "idle.png")))
	sprite.hframes = maxi(1, int(clip.get("frames", 1)))
	sprite.frame = 0
	var size_data: Array = clip.get("frame_size", [192, 192])
	var anchor: Array = metadata.get("anchor_px", [96, 176])
	sprite.position = Vector2(float(size_data[0]) * .5 - float(anchor[0]), float(size_data[1]) * .5 - float(anchor[1]))
	if sprite.flip_h: sprite.position.x = -sprite.position.x

func _update_frame(elapsed: float) -> void:
	var clip: Dictionary = metadata.get("clips", {}).get(clip_name, {})
	var frame := int(floor(maxf(0, elapsed - clip_started) * float(clip.get("fps", 8)) + .00001))
	if telling and _is_action_clip(clip_name):
		# Use unused anticipation poses, never the contact pose, while the
		# actual warning is counting down. Interruptions cancel this immediately.
		var first := clampi(int(clip.get("windup_frame", 0)), 0, sprite.hframes - 1)
		var last := clampi(int(clip.get("contact_frame", 1)) - 1, first, sprite.hframes - 1)
		sprite.frame = mini(last, first + floori(windup_progress * (last - first + 1)))
	else:
		sprite.frame = frame % sprite.hframes if clip_name in ["idle", "move"] else mini(frame, sprite.hframes - 1)
