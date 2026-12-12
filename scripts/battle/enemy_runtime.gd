extends RefCounted
const SPACE := preload("res://scripts/battle/battle_space.gd")
const STAGGER_DURATION := 2.5
const STAGGER_VULNERABILITY := 1.45
const WALL_STUN_DURATION := 0.6
const WALL_STUN_IMMUNITY := 2.5
const RANK_POISE := {"heavy":64.0, "field_elite":105.0, "boss":155.0}
const RANK_MASS := {"ordinary":1.0, "heavy":2.2, "field_elite":3.8}

var definition_id := ""
var behavior_id := ""
var elite_rule_id := ""
var visual_id := ""
var rank := "ordinary"
var reward_tag := ""
var parent_id := 0
var hp_owner_id := 0
var hp_owner: RefCounted
var targetable := true
var counts_for_threshold := true
var death_reason := ""
var body_height := 64.0
var state := "approach"
var active_remaining := 0.0
var active_total := 0.0
var active_hit := false
var guard_active := true
var action_serial := 0
var telegraph: Dictionary = {}
var definition: Dictionary = {}
var actions: Array = []
var current_action: Dictionary = {}
var params: Dictionary = {}
var spawned_total := 0
var spawned_waves := 0
var initialized := false
var anchor_position := Vector2.ZERO
var healing_received := 0.0
var rule_cooldown := 0.0
var protection_remaining := 0.0
var command_remaining := 0.0
var form_index := 0
var form_count := 1
var form_name := ""
var forms: Array = []
var encounter_max_hp := 0.0
var transition_remaining := 0.0
var observation_remaining := 0.0
var phase_damage_bank := 0.0
var phase_change_pending := false
var plague_lanterns := 0
var age := 0.0
var id := 0
var kind := ""
var position := Vector2.ZERO
var hp := 0.0
var max_hp := 0.0
var radius := 0.0
var speed := 0.0
var damage := 0.0
var xp := 0.0
var dead := false
var slow := 0.0
var slow_time := 0.0
var cooldown := 1.0
var windup := 0.0
var aim := Vector2.RIGHT
var attack := ""
var attack_index := 0
var poise := 0.0
var max_poise := 0.0
var stagger_remaining := 0.0
var poise_immunity_remaining := 0.0
var mass := INF
var knockback_velocity := Vector2.ZERO
var knockback_context: Dictionary = {}
var wall_stun_remaining := 0.0
var wall_stun_immunity_remaining := 0.0
var steering := {"obstacle_id":"", "side":1.0}
var _arena_bounds: Rect2

## Every body starts from a current enemy definition, including test fixtures.
func _init(key: int, value: Dictionary, point: Vector2, bounds: Rect2 = SPACE.BOUNDS) -> void:
	id = key
	_arena_bounds = bounds
	hp_owner_id = key
	anchor_position = point
	position = point
	kind = str(value.id)
	definition = value.duplicate(true)
	definition_id = str(value.id)
	behavior_id = str(value.behavior_id)
	visual_id = str(value.visual_id)
	elite_rule_id = str(value.get("elite_rule_id", ""))
	rank = str(value.rank)
	for attribute in ["hp", "damage", "speed", "radius", "xp", "body_height"]:
		set(attribute, float(value[attribute]))
	max_hp = hp
	params = value.params.duplicate(true)
	mass = maxf(1.0, float(params.get("mass", RANK_MASS.get(rank, INF))))
	max_poise = float(params.get("max_poise", RANK_POISE.get(rank, 0.0)))
	poise = max_poise
	targetable = bool(params.get("targetable", true))
	counts_for_threshold = bool(params.get("counts_for_threshold", counts_for_threshold))
	actions = value.attacks.duplicate(true)
	if rank in ["object", "proxy"]: counts_for_threshold = false; xp = 0
	if rank == "boss": kind = "boss"; counts_for_threshold = false
	if rank == "field_elite": counts_for_threshold = false
	forms = value.get("forms", []).duplicate(true)
	form_count = maxi(1, forms.size())
	if not forms.is_empty(): configure_form_budget(max_hp)

func damage_owner() -> RefCounted:
	return hp_owner if hp_owner != null else self

# A shared-HP proxy uses the same attack rules as its owning boss.
func is_boss_body() -> bool:
	return damage_owner().rank == "boss"

func advance_status(delta: float, actor: Vector2) -> void:
	age += delta
	if behavior_id == "E04":
		var was_guarding: bool = guard_active
		var duration := float(params.guard_duration)
		guard_active = windup <= 0 and stagger_remaining <= 0 and wall_stun_remaining <= 0 \
			and fmod(age, duration + 1.4) < duration
		if guard_active and (not was_guarding or not initialized):
			aim = position.direction_to(actor)
	slow_time = maxf(0, slow_time - delta)
	if slow_time <= 0: slow = 0
	command_remaining = maxf(0, command_remaining - delta)
	rule_cooldown = maxf(0, rule_cooldown - delta)
	protection_remaining = maxf(0, protection_remaining - delta)

func phase_protected() -> bool:
	return transition_remaining > 0 or observation_remaining > 0

func apply_poise_damage(amount: float, ignore_immunity: bool = false) -> bool:
	if amount <= 0 or max_poise <= 0 or stagger_remaining > 0 or phase_protected(): return false
	if poise_immunity_remaining > 0 and not ignore_immunity: return false
	poise = maxf(0, poise - amount)
	if poise > 0: return false
	stagger_remaining = STAGGER_DURATION
	_drop_guard()
	return true

func advance_control(delta: float) -> void:
	var after_wall_stun := maxf(0, delta - wall_stun_remaining)
	wall_stun_remaining = maxf(0, wall_stun_remaining - delta)
	wall_stun_immunity_remaining = maxf(0, wall_stun_immunity_remaining - after_wall_stun)
	if stagger_remaining > 0:
		var before := stagger_remaining
		stagger_remaining = maxf(0, stagger_remaining - delta)
		if stagger_remaining < 0.000001:
			stagger_remaining = 0
			poise = max_poise
			var immunity := 1.5 if rank == "boss" else 1.0
			poise_immunity_remaining = maxf(0, immunity - maxf(0, delta - before))
		return
	poise_immunity_remaining = maxf(0, poise_immunity_remaining - delta)

func apply_wall_stun() -> bool:
	if is_boss_body() or wall_stun_remaining > 0 or wall_stun_immunity_remaining > 0: return false
	_drop_guard()
	wall_stun_remaining = WALL_STUN_DURATION
	wall_stun_immunity_remaining = WALL_STUN_IMMUNITY
	return true

func _drop_guard() -> void:
	if behavior_id == "E04":
		guard_active = false
		protection_remaining = 0

func interrupt_action() -> void:
	windup = 0
	active_remaining = 0
	active_total = 0
	active_hit = false
	telegraph = {}
	current_action = {}
	attack = ""
	state = "recovery"

func configure_form_budget(total_hp: float) -> void:
	encounter_max_hp = total_hp
	if forms.is_empty():
		hp = total_hp; max_hp = total_hp
		return
	_apply_form(form_index)

func _apply_form(index: int) -> void:
	form_index = index
	var value: Dictionary = forms[index]
	max_poise = float(value.get("max_poise", params.get("max_poise", RANK_POISE.get(rank, 0.0))))
	poise = max_poise
	stagger_remaining = 0
	poise_immunity_remaining = 0
	form_name = str(value.name)
	visual_id = definition_id + ("_human" if index == 0 else "")
	body_height = float(value.body_height)
	radius = float(value.radius)
	speed = float(value.speed)
	actions = value.attacks.duplicate(true)
	var fraction := float(params.get("phase_hp_fraction", 0.4))
	max_hp = encounter_max_hp * (fraction if index == 0 else 1.0 - fraction)
	hp = max_hp
	attack_index = 0

## All already-calculated damage, including curse pools, crosses the form boundary.
## The bounded observation window preserves a visible second form for burst teams.
func receive_damage(amount: float, bypass_lanterns: bool = false) -> void:
	if plague_lanterns > 0 and not bypass_lanterns:
		amount *= 1.0 - plague_lanterns * float(params.get("lantern_reduction", 0.0))
	if transition_remaining > 0 or observation_remaining > 0:
		phase_damage_bank += maxf(0, amount)
		return
	var remainder := maxf(0, amount - hp)
	hp = maxf(0, hp - amount)
	if hp > 0: return
	if form_index + 1 < form_count:
		_apply_form(form_index + 1)
		position = SPACE.clamp_point(position, Vector2.ONE * radius, _arena_bounds)
		phase_damage_bank += remainder
		transition_remaining = float(params.get("transition_duration", 1.0))
		observation_remaining = float(params.get("phase_observation_duration", 0.65))
		phase_change_pending = true
		interrupt_action()
		knockback_velocity = Vector2.ZERO
		knockback_context.clear()
		wall_stun_remaining = 0
		wall_stun_immunity_remaining = 0
		state = "transition"; cooldown = 0
		# Old slows still expire naturally; they do not pause the transformation.
	else:
		dead = true

func advance_form(delta: float) -> bool:
	var safe_step := transition_remaining > 0
	if safe_step:
		var safe_time := minf(delta, transition_remaining)
		transition_remaining = maxf(0, transition_remaining - safe_time)
		delta = maxf(0, delta - safe_time)
		if transition_remaining < 0.000001: transition_remaining = 0
		state = "transition"
		if transition_remaining > 0: return true
	if observation_remaining > 0:
		observation_remaining = maxf(0, observation_remaining - delta)
		if observation_remaining < 0.000001: observation_remaining = 0
		if observation_remaining <= 0 and phase_damage_bank > 0:
			var bank := phase_damage_bank
			phase_damage_bank = 0
			receive_damage(bank)
	return dead or safe_step

func remaining_health_budget() -> float:
	var future := encounter_max_hp * (1.0 - float(params.get("phase_hp_fraction", 0.4))) if form_count > 1 and form_index == 0 else 0.0
	return maxf(0, hp + future - phase_damage_bank)
