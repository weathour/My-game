extends SceneTree
## Cross-mechanic ordering at payment, pulse, impact and disposal boundaries.
const BATTLE := preload("res://scripts/battle/battle_session.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const A := preload("res://scripts/content/ability_definition.gd")
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("run")

func expect(ok: bool, message: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(message)

func fixture() -> RefCounted:
	var members := ["JIA", "F04", "F06"]
	var records := {}
	for id in members: records[id] = C.record(id, 10)
	var b := BATTLE.new({"attempt_id":"effect-order", "members":members, "characters":records,
		"stage":C.stage("B01"), "equipment":{"accessory":"ember_seal"}, "seed":15})
	var target: RefCounted = b.director.spawn("E01", b.position + Vector2(60, 0))
	target.hp = 5000.0
	target.max_hp = target.hp
	b.enemies.append(target)
	return b

func field() -> Resource:
	var ability := A.make("pulse_probe", "Pulse", A.Kind.NOVA, 1.0, 150.0, 5.0, 30.0)
	ability.mechanic = "field"
	ability.target_scope = "active"
	ability.params = {"interval":1.0, "duration":3.0, "mana":1.0, "follow":true}
	return ability

func combined_clocks() -> void:
	var b := fixture()
	var actor: RefCounted = b.current()
	var target: RefCounted = b.enemies[0]
	var attack: float = actor.stats.attack
	var initial_mp: float = actor.mp
	b.mechanics.states.F06.ammo = 0
	expect(b._cast(field(), actor, true, true), "a paid field activates through the regular gate")
	expect(b.mechanics.refunds.size() == 1 and b.mechanics.states.F06.ammo == 1,
		"one payment announces one refund and refills one arrow")
	var first_refund: float = b.mechanics.refunds[0].portion
	expect(not b._cast(field(), actor, true, true), "cooldown rejects the second field")
	expect(b.mechanics.fields.size() == 1 and b.mechanics.refunds.size() == 1 and b.mechanics.states.F06.ammo == 1,
		"failed activation changes no inventory")
	b.mechanics.apply_curse(target.id, "F04", 12.0, 2.0, 2.0)
	b.mechanics._apply_exposure(target.id, {"ability":"mark", "source":"F04", "cast":0}, 0.5, 2.0)
	b.events.clear()
	b.mechanics.tick(2.0)
	expect(not b.mechanics.exposures.has(target.id) and not b.mechanics.curses.has(target.id),
		"both enemy clocks expire at the exact boundary")
	expect(b.events[0].get("mechanic") == "refund" and b.events[1].get("ability") == "pulse_probe",
		"the due installment precedes field restoration")
	expect(is_equal_approx(actor.mp, initial_mp - 30.0 + first_refund + 2.0),
		"two pulses and one installment pay the original active member")
	expect(b._hits.size() == 3 and b._hits[0].context.ability == "curse_dot",
		"the terminal curse payment queues before both field pulses")
	if b._hits.size() != 3: return
	var pulse: Dictionary = b._hits[1].context
	expect(pulse.source == "JIA" and pulse.secondary and not pulse.direct and pulse.enchant.is_empty()
		and pulse.delivery != b._hits[2].context.delivery, "independent deliveries keep launch ownership without enchantment")
	b._resolve_hits()
	expect(is_equal_approx(target.max_hp - target.hp, 12.0 + attack * 2.0),
		"neither expired exposure nor the launch accessory amplifies these deliveries")
	expect(b.projectiles.is_empty() and b.mechanics.states.F06.ammo == 1, "secondary damage never starts a follower")
	b.active = 1
	var next: RefCounted = b.current()
	next.mp -= 10.0
	var previous: float = next.mp
	b.mechanics.tick(5.0)
	expect(is_equal_approx(next.mp, previous + 1.0), "the last live pulse follows the new active member")
	expect(b._hits.size() == 1 and b._hits[0].context.source == actor.id,
		"overshoot produces no terminal pulse and cannot change the caster")
	expect(b.mechanics.fields.is_empty() and b.mechanics.refunds.is_empty(), "all finite effects close on overshoot")

func attempt_isolation() -> void:
	var a := fixture()
	var b := fixture()
	for session in [a, b]:
		session._cast(field(), session.current(), true, true)
		session.mechanics.apply_curse(session.enemies[0].id, "F04", 10.0, 2.0)
	var before: Array = b.mechanics.presentation_states()
	var detached: Array = b.mechanics.presentation_states()
	for row in detached: row.remaining = -100
	expect(b.mechanics.presentation_states() == before, "display records do not alias the underlying clocks")
	a.mechanics.clear()
	expect(a.mechanics.states.is_empty() and a.mechanics.fields.is_empty()
		and a.mechanics.curses.is_empty() and a.mechanics.refunds.is_empty(), "disposing a single attempt clears all active clocks")
	expect(b.mechanics.presentation_states() == before, "equal actor, enemy, and cast ids in a second attempt stay independent")
	var owner: WeakRef = weakref(b)
	var retained: RefCounted = b.mechanics
	b = null
	expect(owner.get_ref() == null and retained.battle() == null, "mechanics do not retain a discarded session")

func run() -> void:
	combined_clocks()
	attempt_isolation()
	print("CHRONICLE_MECHANIC_ORDER_SMOKE ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
