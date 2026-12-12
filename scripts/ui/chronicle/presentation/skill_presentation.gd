extends RefCounted
## Bounded, fact-driven skill rendering. It never invokes combat, timers, audio, or RNG.
const PROFILES := preload("res://scripts/ui/chronicle/presentation/skill_presentation_profiles.gd")
const C := preload("res://scripts/content/combat_catalog.gd")
const VFX := preload("res://scripts/ui/chronicle/presentation/chronicle_vfx_library.gd")
const ACTION_EFFECTS := preload("res://scripts/ui/chronicle/presentation/player_action_effects.gd")
const SLOW_COLOR := Color("a6dce9",.65)
const EXPOSE_COLOR := Color("e8bd88",.6)
const MAX_TRANSIENTS := 112
const MAX_STATE_DRAWS := 64
var clock := 0.0
var transients: Array[Dictionary] = []
var seen: Dictionary = {}
var states: Dictionary = {}
var counters := {"releases":0,"contacts":0,"benefits":0,"state_starts":0,"state_pulses":0,"state_ends":0,"peak":0}

static func effect_key(effect: Dictionary) -> String:
	if effect.has("presentation_id"): return "fact:%d" % int(effect.presentation_id)
	return "%s:%s:%s:%s:%s:%s:%s" % [effect.get("source",""),effect.get("cast",0),effect.get("delivery",0),effect.get("kind",""),effect.get("visual_time",0),effect.get("origin",Vector2.ZERO),effect.get("target_id",0)]

static func decorated(effect: Dictionary) -> Dictionary:
	var result := effect.duplicate(false)
	var profile := PROFILES.render_profile(str(effect.get("source","")),str(effect.get("ability","")),int(effect.get("ability_kind",-1)))
	if result.has("beneficiaries"): result.beneficiaries=result.beneficiaries.duplicate()
	result.profile = profile
	result.action = profile.motion
	result.manual = bool(effect.get("manual",str(effect.get("color","")) == "manual"))
	return result

static func vfx_sheet(effect: Dictionary, profile: Dictionary = {}) -> String:
	var source := str(effect.get("source", ""))
	var ability := str(effect.get("ability", ""))
	if profile.is_empty():
		profile = PROFILES.render_profile(source, ability, int(effect.get("ability_kind", -1)))
	var motion := str(profile.motion)
	var material := str(profile.material)
	match ability:
		"emma_star": return VFX.THUNDER
		"emma_ice": return VFX.FROST
	match source:
		"F02": return VFX.IAIJUTSU
		"F08": return VFX.FORGE
		"M03":
			if motion in ["ward", "field"]: return VFX.BASTION
		"M04":
			if ability != "M04_basic": return VFX.BAGUA
	if motion in ["ward", "guard"]: return VFX.BASTION
	if motion in ["heal", "rally", "extend"]: return VFX.LOTUS
	if material == "curse": return VFX.MIASMA
	if bool(effect.get("narrow", false)) or motion in ["thrust", "dash"]: return VFX.THRUST
	if motion == "slash": return VFX.IAIJUTSU if profile.weapon in ["blade", "blade_shield"] else VFX.WARLORD
	if motion == "burst":
		match material:
			"ice": return VFX.FROST
			"fire": return VFX.FORGE
			"ink", "resonance": return VFX.BAGUA
		return VFX.WARLORD
	if motion in ["mana", "refund_settle", "field"]: return VFX.BAGUA
	return VFX.COMET

func _remember_release(effect: Dictionary) -> void:
	var key := "release:" + effect_key(effect)
	if seen.has(key): return
	seen[key] = clock
	var entry := decorated(effect)
	if entry.has("effect_kind"): entry.kind = entry.effect_kind
	entry.phase = "release"
	_add(entry, float(entry.profile.release_duration))
	counters.releases += 1

func _contact_key(fact: Dictionary) -> String:
	return "contact:%s:%s:%s:%s:%s" % [fact.get("source", ""), fact.get("cast", 0), fact.get("delivery", 0),
		fact.get("target_id", 0), fact.get("time", fact.get("visual_time", clock))]

func _add(entry: Dictionary, duration: float) -> void:
	entry.started = clock
	entry.duration = duration
	if str(entry.get("phase","")) in ["benefit","transfer"]: entry._benefit_label=_benefit_label(entry)
	transients.append(entry)
	if transients.size() > MAX_TRANSIENTS:
		var remove := 0
		for i in transients.size():
			if not bool(transients[i].get("manual",false)) and str(transients[i].get("phase","")) != "benefit": remove=i;break
		transients.remove_at(remove)
	counters.peak = maxi(counters.peak,transients.size())

func clear() -> void:
	transients.clear();seen.clear();states.clear()

func sync(battle: RefCounted) -> void:
	clock = battle.director.elapsed
	if not battle.outcome.is_empty(): clear();return
	for effect: Dictionary in battle.effects:
		if str(effect.get("source", "")).is_empty() or effect.get("hostile", false): continue
		if effect.kind == "impact":
			# A standalone refresh can see projectile contact before event delivery.
			var key := _contact_key(effect)
			if not seen.has(key):
				seen[key] = clock
				var entry := decorated(effect)
				entry.phase = "contact"
				_add(entry, float(entry.profile.contact_duration))
				counters.contacts += 1
		else:
			_remember_release(effect)
	var next: Dictionary={}
	for snapshot: Dictionary in battle.presentation_states():
		var key: String=snapshot.key
		var entry:=snapshot
		if states.has(key) and str(states[key].get("source",""))==str(snapshot.get("source","")) and str(states[key].get("ability",""))==str(snapshot.get("ability","")):
			entry.profile=states[key].profile
		else: entry.profile=_state_profile(snapshot)
		entry.initial=maxf(float(snapshot.get("remaining",0)),float(states.get(key,{}).get("initial",0)))
		next[key]=entry
		var changed := not states.has(key)
		if states.has(key):
			changed = float(snapshot.get("remaining",0))>float(states[key].get("remaining",0))+.05 or float(snapshot.get("value",0))!=float(states[key].get("value",0))
		if changed and (float(snapshot.get("value",0))>0 or float(snapshot.get("remaining",0))>0):
			if not states.has(key): counters.state_starts+=1
			else: counters.state_pulses+=1
	for key in states:
		if next.has(key): continue
		counters.state_ends += 1
		var state: Dictionary = states[key]
		if str(state.kind) in ["shield", "guard", "temper", "rally"]:
			var ending := state.duplicate(false)
			ending.phase = "state_end"
			_add(ending, .30)
	states=next
	for i in range(transients.size()-1,-1,-1):
		if clock-float(transients[i].started)>=float(transients[i].duration): transients.remove_at(i)
	for key in seen.keys():
		if clock-float(seen[key])>4: seen.erase(key)

func _state_profile(state: Dictionary) -> Dictionary:
	var source:=str(state.get("source",""))
	var ability:=str(state.get("ability",""))
	if ability.is_empty() and not C.definition(source).is_empty(): ability=str(C.definition(source).basic.id)
	return PROFILES.render_profile(source,ability)

func consume(events: Array, battle: RefCounted) -> void:
	clock=battle.director.elapsed
	if battle.paused or not battle.outcome.is_empty(): return
	var contact_counts: Dictionary = {}
	var settled_receivers: Dictionary = {}
	for fact: Dictionary in events:
		if str(fact.get("kind","")) == "ability_effect" and float(fact.get("mp_delta",0))>0:
			var profile:=PROFILES.render_profile(str(fact.get("source","")),str(fact.get("ability","")))
			if str(profile.motion)=="refund_settle": settled_receivers[str(fact.get("source",""))+":"+str(fact.get("recipient",""))]=true
	for fact: Dictionary in events:
		var kind:=str(fact.get("kind",""))
		if kind not in ["ability_release","damage_dealt","ability_effect","mechanic"]: continue
		if kind == "ability_release":
			_remember_release(fact)
			continue
		if kind=="mechanic" and str(fact.get("mechanic","")) not in ["refund","echo"]: continue
		# Settlement already supplies one exact aggregate receiver delta; do not display the same transfer twice.
		if kind=="mechanic" and str(fact.get("mechanic",""))=="refund" and settled_receivers.has(str(fact.get("id",""))+":"+str(fact.get("payer",""))): continue
		var key: String
		if kind=="damage_dealt":
			key = _contact_key(fact)
			var group: String="%s:%s" % [fact.get("source",""),fact.get("delivery",0)]
			var maximum:=1 if bool(fact.get("secondary",false)) else 3
			if int(contact_counts.get(group,0))>=maximum: continue
			contact_counts[group]=int(contact_counts.get(group,0))+1
		elif kind=="ability_effect":
			key="benefit:%s:%s:%s:%s:%s:%s" % [fact.get("source",""),fact.get("cast",0),fact.get("delivery",0),fact.get("recipient",""),fact.get("presentation_id",0),clock]
		else: key="mechanic:%s:%s:%s:%s:%s" % [fact.get("mechanic",""),fact.get("id",""),fact.get("payer",""),fact.get("presentation_id",fact.get("cast",0)),clock]
		if seen.has(key): continue
		seen[key]=clock
		var entry:=fact.duplicate(false)
		entry.source=str(fact.get("source",fact.get("id","")))
		entry.origin=fact.get("position",battle.position)
		entry.profile=PROFILES.render_profile(entry.source,str(fact.get("ability","")),int(fact.get("ability_kind",-1)))
		entry.manual=bool(fact.get("manual",false))
		if kind=="damage_dealt":
			entry.phase="contact";_add(entry,float(entry.profile.contact_duration));counters.contacts+=1
		elif kind=="ability_effect":
			if float(fact.get("hp_delta",0))+float(fact.get("mp_delta",0))+float(fact.get("shield_delta",0))<=0: continue
			entry.phase="benefit";_add(entry,.78);counters.benefits+=1
		else:
			entry.phase="transfer"
			if str(fact.get("mechanic",""))=="refund":
				if float(fact.get("amount",0))<=0: continue
				entry.recipient=str(fact.get("payer",""));entry.mp_delta=float(fact.amount)
			_add(entry,.55)

func _glyph(painter: Node2D, point: Vector2, radius: float, profile: Dictionary, alpha: float, turn: float = 0.0) -> void:
	var color:=Color(profile._palette_color,alpha)
	var points:=PackedVector2Array()
	if turn==0.0:
		for unit: Vector2 in profile._glyph_outline: points.append(point+unit*radius)
	else:
		for angle: float in profile._glyph_angles: points.append(point+Vector2.from_angle(turn+angle)*radius)
	painter.draw_polyline(points,color,1.3,true)
	if turn==0.0:
		for unit: Vector2 in profile._glyph_marks:
			painter.draw_line(point+unit*radius*.35,point+unit*radius*.75,color,1.2,true)
	else:
		for angle: float in profile._glyph_mark_angles:
			var unit:=Vector2.from_angle(turn+angle)
			painter.draw_line(point+unit*radius*.35,point+unit*radius*.75,color,1.2,true)

func collect(vfx: RefCounted, battle: RefCounted, visible: Rect2) -> void:
	var state_draws := 0
	for state: Dictionary in states.values():
		if state_draws >= MAX_STATE_DRAWS: break
		if not _state_visible(state, battle, visible): continue
		if _collect_state(vfx, state): state_draws += 1
	# A burst, its echoes and two supporters can hit the same body on one
	# frame. Keep all facts, labels and target flashes. Give the freshest
	# primary contact the bright layer and avoid stacking identical blooms.
	var contacts := {}
	var benefits := {}
	for entry: Dictionary in transients:
		if not effect_visible(entry, visible): continue
		var age := _progress(entry)
		var alpha := minf(1.0, (1.0 - age) * 2.0)
		match str(entry.phase):
			"release":
				var sheet := vfx_sheet(entry, entry.profile)
				# Party healing/wards belong to the actual beneficiaries.
				var beneficiaries: Array = entry.get("beneficiaries", [])
				if not beneficiaries.is_empty() and battle.current().id not in beneficiaries: continue
				var intensity := 1.0 if entry.manual or int(entry.get("combo_step", 0)) == 3 else .82
				if entry.get("secondary", false): intensity *= .55
				elif not entry.get("direct", true): intensity *= .68
				ACTION_EFFECTS.release(vfx, entry, sheet, age, alpha * intensity)
			"contact":
				var target: int = entry.get("target_id", 0)
				if target <= 0:
					ACTION_EFFECTS.contact(vfx, entry, vfx_sheet(entry, entry.profile), age, alpha)
					continue
				var heavy := bool(entry.get("manual", false)) or bool(entry.get("empowered", false)) or int(entry.get("combo_step", 0)) == 3
				var priority := 1.0 if entry.get("secondary", false) else 3.0 if heavy else 2.0
				var score := priority * alpha + .2 * (1.0 - age)
				if not contacts.has(target) or score >= float(contacts[target].score):
					contacts[target] = {"entry":entry, "score":score, "age":age, "alpha":alpha}
			"benefit", "transfer":
				if str(entry.get("recipient", "")) != str(battle.current().id) or not str(entry.get("intro_kind", "")).is_empty(): continue
				# The off-field physician's confirmed trace already supplies the bloom.
				if entry.source == "F03" and not entry.get("direct", false): continue
				var sheet := VFX.LOTUS if float(entry.get("hp_delta", 0)) > 0 else VFX.BASTION if float(entry.get("shield_delta", 0)) > 0 else VFX.BAGUA
				if not benefits.has(sheet) or age < float(benefits[sheet].age):
					benefits[sheet] = {"age":age, "alpha":alpha}
			"state_end":
				if _state_visible(entry, battle, visible) and str(entry.kind) in ["shield", "guard", "temper", "rally"]:
					_collect_state(vfx, entry, (1.0 - age) * .7)
	for sheet: String in benefits:
		var lift := Vector2.ZERO if sheet == VFX.LOTUS else Vector2(26, -42)
		vfx.sprite(sheet, battle.position + lift, Vector2(62, 54), 0, benefits[sheet].age, benefits[sheet].alpha * .52,
			sheet == VFX.LOTUS, Color.WHITE, VFX.Playback.START)
	for contact: Dictionary in contacts.values():
		var entry: Dictionary = contact.entry
		ACTION_EFFECTS.contact(vfx, entry, vfx_sheet(entry, entry.profile), contact.age, contact.alpha)

func _collect_state(vfx: RefCounted, state: Dictionary, fade: float = 1.0) -> bool:
	var point: Vector2 = state.position
	match str(state.kind):
		"field":
			var extent := float(state.radius) * 2.2
			vfx.sprite(vfx_sheet(state, state.profile), point, Vector2(extent, extent * .72), 0, 0, fade * .38, true,
				Color.WHITE, VFX.Playback.HOLD)
		"shield", "guard":
			vfx.sprite(VFX.BASTION, point + Vector2(34, -36), Vector2(39, 48), 0, 0, fade * .45,
				false, Color.WHITE, VFX.Playback.HOLD)
		"temper":
			vfx.sprite(VFX.FORGE, point + Vector2(24, -17), Vector2(61, 61), 0, 0, fade * .46,
				false, Color.WHITE, VFX.Playback.HOLD)
		"rally":
			vfx.sprite(VFX.LOTUS, point, Vector2(83, 78), 0, 0, fade * .32, true, Color.WHITE, VFX.Playback.HOLD)
		_: return false
	return true

func _progress(entry: Dictionary) -> float:
	return clampf((clock - float(entry.started)) / float(entry.duration), 0, 1)

func _state_visible(state: Dictionary, battle: RefCounted, visible: Rect2) -> bool:
	if state.has("recipient") and str(state.recipient) != str(battle.current().id): return false
	if str(state.kind) in ["ammo", "mark", "relay"] and float(state.get("value", 0)) <= 0: return false
	return effect_visible(state, visible)

func draw(painter: Node2D, battle: RefCounted, origin: Vector2, scale: float, font: Font, reduced_motion: bool, reduced_flash: bool, visible_world: Rect2 = Rect2()) -> void:
	var visible := visible_world if visible_world.has_area() else world_view(painter, origin, scale)
	var state_draws := 0
	for state: Dictionary in states.values():
		if state_draws >= MAX_STATE_DRAWS: break
		if not _state_visible(state, battle, visible): continue
		if str(state.kind) not in ["slow", "expose", "curse", "echo", "ammo", "mark", "relay", "refund"]: continue
		_draw_state(painter, state, origin, scale, reduced_motion)
		state_draws += 1
	var row := 0
	for entry: Dictionary in transients:
		if str(entry.phase) not in ["benefit", "transfer"]: continue
		if str(entry.get("_benefit_label", "")).is_empty(): continue
		var alpha := (1.0 - _progress(entry)) * (.55 if reduced_flash else .85)
		_draw_benefit(painter, entry, font, alpha, row)
		row += 1
		if row >= 6: break

func _draw_state(painter: Node2D, state: Dictionary, origin: Vector2, scale: float, reduced: bool) -> void:
	var profile: Dictionary=state.profile
	var kind:=str(state.kind)
	var point: Vector2=state.position
	var color:=Color(profile._palette_color,.5)
	point += Vector2(0, -40 if state.has("target_id") else -36)
	painter.draw_set_transform(origin + point * scale, 0, Vector2.ONE * scale)
	match kind:
		"slow":
			for i in 3: painter.draw_line(Vector2((i-1)*9,-20),Vector2((i-1)*9,-9),SLOW_COLOR,1.6,true)
		"expose":
			for side in [-1,1]: painter.draw_polyline(PackedVector2Array([Vector2(side*17,-13),Vector2(side*24,-13),Vector2(side*24,12),Vector2(side*17,12)]),EXPOSE_COLOR,2,true)
		"curse": _glyph(painter,Vector2(0,-19),9,profile,.65,0 if reduced else clock*.7)
		"echo":
			for i in int(state.value): _glyph(painter,Vector2((i-.5)*17,-29),6,profile,.6)
		"ammo","mark","relay","refund": _glyph(painter,Vector2(27,-22),7,profile,.55)
	var remaining:=float(state.get("remaining",0))
	if remaining>0 and float(state.get("initial",0))>0:
		painter.draw_arc(Vector2.ZERO,31,-PI*.5,-PI*.5+TAU*clampf(remaining/float(state.initial),0,1),24,Color(color,.24),1.2,true)

func _draw_benefit(painter: Node2D, entry: Dictionary, font: Font, alpha: float, row: int) -> void:
	if font == null: return
	var label: String = entry._benefit_label
	var color := Color(entry.profile._palette_color, alpha)
	painter.draw_set_transform(Vector2.ZERO)
	painter.draw_string_outline(font,Vector2(24,128+row*21),label,HORIZONTAL_ALIGNMENT_LEFT,-1,13,3,Color(.06,.10,.08,alpha))
	painter.draw_string(font,Vector2(24,128+row*21),label,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color(color,alpha))

func _benefit_label(entry: Dictionary) -> String:
	var parts: Array[String]=[]
	for pair in [["hp_delta","HP"],["mp_delta","MP"],["shield_delta","盾"]]:
		var value:=float(entry.get(pair[0],0))
		if value>0: parts.append("+%s%s" % [String.num(value,1).trim_suffix(".0"),pair[1]])
	if parts.is_empty(): return ""
	var source:=str(entry.get("source",""))
	var recipient:=str(entry.get("recipient",""))
	return str(C.definition(source).get("name",source))+" → "+str(C.definition(recipient).get("name",recipient))+" "+" ".join(parts)

# Conservative painter-local viewport mapping, including parent Control transforms.
# Margins cover the body-height lift, rims, chips, and source glyphs. Large areas
# are tested by their whole footprint, never only by their center.
static func world_view(painter: Node2D, origin: Vector2, scale: float) -> Rect2:
	if scale<=.00001: return Rect2()
	var local: Rect2=painter.get_global_transform_with_canvas().affine_inverse()*painter.get_viewport_rect()
	return Rect2((local.position-origin)/scale,local.size/scale).grow(96.0/scale)

static func effect_visible(entry: Dictionary, visible: Rect2) -> bool:
	if not visible.has_area(): return true
	if str(entry.get("phase","")) in ["benefit","transfer"]: return true # Receiver text is screen-space UI.
	var point: Vector2=entry.get("origin",entry.get("position",Vector2.ZERO))
	var radius: float=maxf(0,maxf(float(entry.get("footprint_radius",0)),float(entry.get("radius",0))))*1.5+160
	var bounds:=Rect2(point-Vector2.ONE*radius,Vector2.ONE*radius*2)
	if entry.has("position_after"): bounds=bounds.expand(Vector2(entry.position_after)).grow(32)
	return visible.intersects(bounds,true)
