extends RefCounted
## A cast may emit one spark. Subsequent displacement and wall impacts keep its original attribution.
const A := preload("res://scripts/content/ability_definition.gd")
const TARGETS := preload("res://scripts/battle/targeting.gd")
const SPACE := preload("res://scripts/battle/battle_space.gd")
const ABILITY := preload("res://scripts/battle/ability_system.gd")

var spark_casts: Dictionary = {}

func clear() -> void:
	spark_casts.clear()

func apply(b: RefCounted, enemy: RefCounted, context: Dictionary, extra_poise: float) -> void:
	var direction: Vector2 = context.get("impact_direction", Vector2.RIGHT)
	if enemy.position != context.get("impact_origin", enemy.position) and int(context.get("ability_kind", -1)) != A.Kind.THRUST:
		direction = (enemy.position - Vector2(context.impact_origin)).normalized()
	if enemy.apply_poise_damage(float(context.get("poise_damage", 0)) + extra_poise):
		b.begin_stagger(enemy, context, direction)
	knockback(b, enemy, direction, float(context.get("knockback", 0)), context)

func spark_once(b: RefCounted, enemy: RefCounted, context: Dictionary) -> void:
	if not context.has("spark_damage") or spark_casts.has(int(context.cast)): return
	spark_casts[int(context.cast)] = true
	if spark_casts.size() > 256: spark_casts.erase(spark_casts.keys()[0])
	var spark := ABILITY.secondary(context)
	spark.source = context.get("temper_source", context.source)
	spark.ability = context.get("temper_ability", context.ability)
	spark.attack = context.get("temper_attack", context.attack)
	spark.damage = float(context.spark_damage)
	spark.knockback = float(context.get("spark_knockback", 0))
	spark.damage_type = A.DamageType.MAGIC
	spark.slow = 0.0
	spark.duration = 0.0
	spark.impact_origin = enemy.position
	spark.ability_kind = A.Kind.NOVA
	spark.make_read_only()
	spark = b.delivery_context(spark)
	var radius := float(context.splash_radius)
	b.add_presentation_fact({"kind":"spark_burst", "source":spark.source, "ability":spark.ability, "cast":spark.cast,
		"delivery":spark.delivery, "origin":context.impact_origin, "position":enemy.position, "direction":context.impact_direction,
		"target_id":enemy.id, "radius":radius, "time":b.director.elapsed})
	if context.has("temper_source") and spark.source != context.source:
		b.companion_support(spark, "temper_sparks", context.impact_origin, enemy.position, context.impact_direction, radius, context.source, enemy.id)
	for recipient in TARGETS.in_shape(b.enemies, enemy.position, Vector2.RIGHT, radius, false, true):
		b._hits.append({"target":recipient, "context":spark})

func knockback(b: RefCounted, enemy: RefCounted, direction: Vector2, impulse: float, context: Dictionary) -> void:
	if impulse <= 0 or direction.is_zero_approx(): return
	# A committed boss charge holds its line. Poise break can still interrupt it.
	if enemy.rank == "boss" and (enemy.windup > 0 or enemy.active_remaining > 0) and enemy.current_action.get("action", "") == "charge":
		return
	var mass: float = enemy.mass
	var braced: bool = mass == INF
	if braced:
		if enemy.form_index > 0 or not context.get("manual", false): return
		mass = float(enemy.params.get("pillar_slam_mass", INF))
		if mass == INF: return
	var push := direction.normalized() * impulse / mass
	if braced:
		# Human Lu Bu yields only if a manual blow can actually compress him
		# against an intact pillar with enough remaining speed for a slam.
		var contact := SPACE.obstacle_contact(enemy.position, enemy.position + push / 6.0, enemy.radius, b.solid_obstacles)
		var solid = b.solid_obstacles.get(contact.get("obstacle_id", ""), {})
		if not solid is Dictionary or solid.get("kind", "") != "pillar": return
		if -push.dot(contact.normal) * (1.0 - float(contact.fraction)) < 95.0: return
	if enemy.active_remaining > 0 and push.length() < 120: return
	if enemy.active_remaining > 0: b.interrupt_enemy_action(enemy)
	enemy.knockback_velocity = (enemy.knockback_velocity + push).limit_length(1050.0)
	enemy.knockback_context = ABILITY.secondary(context)
	b.add_presentation_fact({"kind":"knockback", "enemy_id":enemy.id, "rank":enemy.rank, "position":enemy.position,
		"source":context.source, "ability":context.ability, "cast":context.cast, "direction":push.normalized(),
		"velocity":enemy.knockback_velocity, "time":b.director.elapsed})

func step_displacement(b: RefCounted, delta: float) -> void:
	var remaining := exp(-6.0 * delta)
	for enemy in b.enemies:
		var velocity: Vector2 = enemy.knockback_velocity
		if enemy.dead or velocity.is_zero_approx(): continue
		var start: Vector2 = enemy.position
		var finish := start + velocity * (1.0 - remaining) / 6.0
		var hit := SPACE.motion_contact(start, finish, enemy.radius, b.solid_obstacles, b.arena_bounds)
		if hit.is_empty():
			enemy.position = finish
			enemy.knockback_velocity *= remaining
			if enemy.knockback_velocity.length_squared() < 144.0:
				enemy.knockback_velocity = Vector2.ZERO
				enemy.knockback_context = {}
		else:
			enemy.position = hit.position + hit.normal * 0.05
			var context: Dictionary = enemy.knockback_context
			enemy.knockback_velocity = Vector2.ZERO
			enemy.knockback_context = {}
			var collision_speed := -velocity.dot(hit.normal) * lerpf(1.0, remaining, hit.fraction)
			if collision_speed >= 95 and not context.is_empty():
				if enemy.apply_wall_stun():
					b.interrupt_enemy_action(enemy)
					enemy.state = "wall_stun"
				context.damage = maxf(8.0, float(context.get("attack", 0)) * 0.45)
				context.slow = 0.0
				context.duration = 0.0
				context.impact_direction = velocity.normalized()
				context.wall_contact = {"position":hit.position, "normal":hit.normal, "obstacle_id":hit.obstacle_id,
					"speed":collision_speed, "direction":velocity.normalized()}
				b._hits.append({"target":enemy, "context":b.delivery_context(context)})
		b.spatial.moved(enemy)
