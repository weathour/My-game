extends RefCounted
const A := preload("res://scripts/content/ability_definition.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const EMPOWERMENT_DAMAGE := 1.35
const EMPOWERMENT_REACH := 1.12
const ATTACK_KINDS := [A.Kind.SWEEP, A.Kind.THRUST, A.Kind.PROJECTILE, A.Kind.NOVA]

## The sole MP/cooldown gate. Cost overrides are calculated before any mutation.
static func activate(ability: Resource, source: RefCounted, origin: Vector2, target: RefCounted, facing: Vector2, equipment: Dictionary, direct: bool, sequence: int, cost_override: float = -1.0, manual: bool = false) -> Dictionary:
	if source.dead: return {"error":"人物已阵亡"}
	if source.level < ability.unlock_level: return {"error":"Lv.%d 解锁" % ability.unlock_level}
	if float(source.cooldowns.get(ability.id, 0)) > 0: return {"error":"技能尚未冷却"}
	var cost: float = ability.mana_cost if cost_override < 0 else cost_override
	if source.mp + 0.00001 < cost: return {"error":"魔法不足"}
	if ability.needs_target() and target == null: return {"error":"范围内没有目标"}
	source.mp = maxf(0, source.mp - cost)
	var interval: float = ability.cooldown
	if str(ability.id).ends_with("_basic"): interval = 1.0 / source.stats.speed
	source.cooldowns[str(ability.id)] = interval
	var direction: Vector2 = facing if target == null else (target.position - origin).normalized()
	if direction.length_squared() < 0.1: direction = Vector2.RIGHT
	var parameters: Dictionary = ability.params.duplicate(true)
	parameters.make_read_only()
	var context := {"source":source.id, "ability":str(ability.id), "cast":sequence, "damage":source.stats.attack * ability.damage_scale,
		"attack":float(source.stats.attack), "enchant":equipment.get("accessory", "") if direct else "", "direct":direct,
		"damage_type":ability.damage_type, "slow":ability.slow, "duration":ability.duration, "paid":cost if manual else 0.0,
		"knockback":ability.knockback, "poise_damage":ability.poise_damage,
		"ability_kind":int(ability.kind), "manual":manual, "basic":str(ability.id).ends_with("_basic"), "secondary":false, "mechanic":ability.mechanic, "params":parameters}
	context.make_read_only()
	return {"ability":ability, "context":context, "origin":origin, "direction":direction, "reach":ability.reach,
		"target_id":int(target.id) if target != null else -1, "target_position":target.position if target != null else origin}

static func empowers(ability: Resource, source: RefCounted) -> bool:
	return source.empowerment_remaining > 0 and ability.damage_scale > 0 and ability.kind in ATTACK_KINDS

static func shield_spend_limit(ability: Resource) -> float:
	return maxf(0.01, float(ability.params.get("shield_max", 30)))

# Only a successful activation can consume shields, ammunition, the combo step
# or perfect-dodge empowerment. Reach queries use the same pre-spend limit.
static func spend_resources(ability: Resource, source: RefCounted, state: Dictionary, context: Dictionary) -> void:
	var p: Dictionary = ability.params
	if ability.mechanic == "shield_strike":
		var spent := minf(source.shield, shield_spend_limit(ability))
		source.shield -= spent
		context.damage *= 1 + spent * float(p.get("shield_ratio", 0.06))
		context.shield_spent = spent
	elif ability.mechanic == "ammo_volley":
		var spent := mini(int(state.ammo), int(p.get("max_spend", 4)))
		state.ammo -= spent
		context.damage *= 1 + spent * float(p.get("bonus_per_arrow", 0.35))
		context.ammo_spent = spent
	elif ability.mechanic == "ammo_followup":
		if int(state.ammo) > 0:
			state.ammo -= 1
			context.ammo_spent = 1
		else:
			context.ammo_spent = 0
			context.damage *= float(p.get("normal_multiplier", 0.4))
		context.secondary = true
		context.enchant = ""

static func apply_direct(cast: Dictionary, source: RefCounted, rally: Dictionary, temper: Dictionary, context: Dictionary) -> void:
	var ability: Resource = cast.ability
	if not rally.is_empty():
		context.damage *= 1 + float(rally.get("attack_multiplier", 0.15))
		var speed := float(rally.get("speed_multiplier", 0))
		if speed > 0 and bool(context.basic): source.cooldowns[str(ability.id)] /= 1 + speed
	if not temper.is_empty() and ability.kind in ATTACK_KINDS:
		context.splash_radius = float(temper.get("splash_radius", 45))
		context.temper_source = temper.owner
		context.temper_ability = temper.ability
		context.temper_attack = temper.attack
		context.spark_damage = float(temper.attack) * float(temper.get("spark_scale", 0.25))
		context.knockback += float(temper.get("knockback_bonus", 0))
		context.spark_knockback = float(temper.get("spark_knockback", 0))
	if context.basic: _advance_combo(cast, source, context)
	if context.empowered:
		source.empowerment_remaining = 0.0
		context.damage *= EMPOWERMENT_DAMAGE
		context.knockback += 85.0
		context.poise_damage += 7.0

static func _advance_combo(cast: Dictionary, source: RefCounted, context: Dictionary) -> void:
	var ability: Resource = cast.ability
	context.combo_step = source.combo_step
	source.combo_step = source.combo_step % 3 + 1
	source.combo_remaining = source.COMBO_RESET
	if context.combo_step == 3:
		context.damage *= C.COMBO_FINISHER_DAMAGE
		context.knockback = float(context.knockback) * 1.5 + 65
		context.poise_damage += 8.0
		var finish: Dictionary = ability.params.get("finisher", {})
		context.knockback += float(finish.get("knockback", 0))
		if finish.has("slow"):
			context.slow = finish.slow
			context.duration = finish.duration
		if finish.has("expose"):
			context.exposure = {"multiplier":finish.expose, "duration":finish.duration}
		if ability.kind == A.Kind.THRUST and not finish.get("keep_line", false):
			cast.shape = "sweep"
			context.ability_kind = A.Kind.SWEEP
		source.cooldowns[str(ability.id)] *= C.COMBO_HEAVY_INTERVAL
	else: source.cooldowns[str(ability.id)] *= C.COMBO_QUICK_INTERVAL

# Derived damage inherits the original source and cast identity. Its caller
# finalizes the new payload before assigning a delivery id.
static func secondary(context: Dictionary) -> Dictionary:
	var copy: Dictionary = context.duplicate()
	copy.direct = false
	copy.enchant = ""
	copy.secondary = true
	copy.manual = false
	copy.basic = false
	copy.paid = 0.0
	copy.mechanic = ""
	copy.params = {}
	copy.knockback = 0.0
	copy.poise_damage = 0.0
	copy.erase("exposure")
	copy.erase("spark_damage")
	copy.erase("spark_knockback")
	copy.erase("temper_source")
	copy.erase("temper_ability")
	copy.erase("temper_attack")
	copy.erase("splash_radius")
	copy.erase("combo_step")
	copy.erase("empowered")
	copy.erase("manual_slot")
	copy.erase("intro_kind")
	return copy
