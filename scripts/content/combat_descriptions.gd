extends RefCounted
## Text is derived from a supplied definition. Never look up live actors or mutate skills.
const A := preload("res://scripts/content/ability_definition.gd")
const STAT_LABELS := {"hp":"生命上限", "mp":"魔法上限", "attack":"攻击", "armor":"防御", "speed":"每秒普攻次数", "move":"移速", "regen":"每秒回魔", "supply_hp":"补给回血比例", "supply_mp":"补给回魔比例"}

static func number(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else ("%.2f" % value).rstrip("0").rstrip(".")

static func _scope_label(scope: String) -> String:
	return {"active":"当前人物", "self":"施放者本人", "party":"全部存活编队人物", "lowest_hp":"生命比例最低的存活编队人物", "lowest_mp":"魔法比例最低的存活编队人物"}.get(scope, "当前人物")

static func owned_description(values: Dictionary, precise: bool = false) -> String:
	if values.is_empty(): return "固定主角；阵亡则本关失败。"
	var lines: Array[String] = []
	for stat in values:
		var ratio: bool = stat in ["supply_hp", "supply_mp"]
		var amount := float(values[stat]) * (100.0 if ratio else 1.0)
		var label := String.num(amount, 6) if precise else number(amount)
		lines.append("每级%s＋%s%s" % [STAT_LABELS.get(stat, stat), label, "%" if ratio else ""])
	return "；".join(lines) + "。持有即生效，候补与阵亡仍保留；全库同属性合计有上限。"

static func trait_description(def: Dictionary) -> String:
	var p: Dictionary = def.get("trait_params", {})
	match str(def.get("trait", "")):
		"echo": return "付费法术留下记录；离场后，其他存活队友实际付费施法消耗1次，重放伤害、减速强度与时长均削弱的版本。回响不再触发施法。"
		"ammo": return "特制箭上限%d，进关%d；每%s秒补%d，其他编队队友成功付费施法补%d。后台强化追击每%s秒至多花1；前台普攻不花箭。" % [p.get("capacity",6),p.get("initial",6),number(p.get("refill_interval",8)),p.get("refill_amount",2),p.get("cast_refill",1),number(p.get("followup_interval",2))]
		"refund": return "在后台时，其他队友实际扣除魔法的%s%%会在%s秒内分%s次返还原施法者；返还不再触发施法。" % [number(100 * p.get("fraction",.2)),number(p.get("duration",6)),p.get("ticks",3)]
		"relay": return "上一位成功付费施法者与本次不同时，本次耗魔减少%s%%，最低仍付%s；同一人连放不奖励，换人不算施法。" % [number(100*p.get("fraction",.2)),number(p.get("min_cost",1))]
		"curse": return "本人直接普攻／自动攻击至多每%s秒挂一次咒伤，%s秒共造成%s%%攻击伤害；相同来源刷新而不无限叠加。" % [number(p.get("interval",2)),number(p.get("duration",5)),number(100*p.get("dot_scale",.3))]
		"mark": return "在后台时，前台真实普攻命中每%d次触发一次本人的支援，至少间隔%s秒；同一次普攻命中多人只算1次，追击不再累计。" % [p.get("hits",3),number(def.support.cooldown if def.support != null else 0.0)]
		"rescue": return "在后台时，前台生命降至%s%%或以下可获得相当于生命上限%s%%的救急护盾，至少间隔%s秒。" % [number(100*p.critical_ratio),number(100*p.shield_ratio),number(p.cooldown)]
	return ""

static func back_description(def: Dictionary) -> String:
	var support: Resource = def.support
	if support == null: return "无后台支援；主角保留独立生命、魔法与冷却。"
	var condition := "后台每%s秒自动发动" % number(support.cooldown)
	if def.trait == "mark": condition = "后台由前台普攻累计命中触发"
	elif def.trait == "ammo": condition = "后台由前台直接攻击命中触发，至少间隔%s秒" % number(def.trait_params.followup_interval)
	elif support.mechanic == "projectile_guard": condition = "后台在敌弹逼近时发动，至少间隔%s秒" % number(support.cooldown)
	return "%s「%s」，不耗魔法；仅配置且存活时生效。" % [condition,support.title]

static func ability_description(ability: Resource, level: int = 1, attack: float = 0.0) -> String:
	if ability == null: return ""
	var p: Dictionary = ability.params
	var lines: Array[String] = []
	var kind: int = int(ability.kind)
	if str(ability.mechanic) in ["guard", "projectile_guard", "temper", "rally", "extend", "field", "refund_settle"]: pass
	elif kind == A.Kind.HEAL: lines.append("为%s恢复%s生命" % [_scope_label(ability.target_scope),number(A.heal_amount(ability.damage_scale, level))])
	elif kind == A.Kind.MANA and ability.mechanic != "refund_settle": lines.append("为%s恢复%s魔法" % [_scope_label(ability.target_scope),number(ability.damage_scale)])
	elif kind == A.Kind.WARD:
		if ability.damage_scale > 0: lines.append("给%s提供%s护盾，每人总盾上限为自身生命上限的%s%%" % [_scope_label(ability.target_scope),number(ability.damage_scale),number(100 * A.shield_limit(p))])
	elif kind not in [A.Kind.MANA]:
		var shape: String = {A.Kind.SWEEP:"扇形",A.Kind.THRUST:"贯穿直线",A.Kind.PROJECTILE:"单体弹道",A.Kind.NOVA:"圆形范围"}.get(kind,"攻击")
		var damage: String = "%s%%攻击" % number(ability.damage_scale * 100)
		if attack > 0: damage += "（约%s基础伤害）" % number(attack * ability.damage_scale)
		lines.append("%s攻击，范围%s，造成%s" % [shape,number(ability.reach),damage])
	if ability.slow > 0 and ability.duration > 0: lines.append("减速%s%%，持续%s秒" % [number(100*ability.slow),number(ability.duration)])
	if ability.knockback > 0: lines.append("可击退敌人，重型敌人抵抗更强")
	if ability.poise_damage > 0: lines.append("削减有架势目标的架势 %s 点" % number(ability.poise_damage))
	if p.has("overheal_ratio"): lines.append("溢出治疗的%s%%化为护盾，总盾上限为生命上限的%s%%" % [number(100*p.overheal_ratio),number(100*A.shield_limit(p))])
	if bool(p.get("cleanse", false)): lines.append("解除当前人物已受的减速")
	if p.has("clear_radius"): lines.append("斩掉%s范围内可拦截的敌弹" % number(p.clear_radius))
	if p.has("burst_scale"): lines.append("命中溅出%s范围火花，造成%s%%攻击伤害并击退" % [number(p.burst_radius),number(100*p.burst_scale)])
	match str(ability.mechanic):
		"echo_record": lines.append("付费成功后替换为%d次记录，保留%s秒；离场后队友付费技能触发原伤害%s%%、减速强度与时长各为原%s%%的回响" % [p.get("charges",2),number(p.get("duration",12)),number(100*p.get("damage_multiplier",.45)),number(100*p.get("slow_multiplier",.5))])
		"shield_strike": lines.append("成功施放后消耗自身至多%s盾；每点使本击伤害＋%s%%，满额增加%s范围；无盾仍有基础攻击" % [number(p.get("shield_max",30)),number(100*p.get("shield_ratio",.06)),number(p.get("reach_bonus",80))])
		"guard": lines.append("%s进入%s秒守势；至多承接%d次敌击，减伤%s%%并在%s范围反击%s%%攻击；敌击被护盾吸收也可触发，反击不递归" % [_scope_label(ability.target_scope),number(p.get("duration",4)),p.get("charges",1),number(100*p.get("reduction",.5)),number(p.get("radius",150)),number(100*p.get("counter_scale",1.5))])
		"projectile_guard": lines.append("在%s范围截下至多%d发逼近的敌弹，首次截弹时反斩并为前台提供%s秒护盾" % [number(p.radius),p.charges,number(p.shield_duration)])
		"barrier": lines.append("在人物身前架起铁壁%s秒，推开撞上的小怪并拦截敌弹" % number(p.duration))
		"vortex_detonate": lines.append("引爆自己已布下的牵阵；无阵时在身边起爆")
		"refund_settle": lines.append("提前结清本人的返还能力尚未付出的余额；不额外复制返还，仍付自身魔法与冷却")
		"curse":
			lines.append("命中附加%s秒咒伤，总计%s%%攻击；同源刷新" % [number(p.get("duration",6)),number(100*p.get("dot_scale",1))])
			if p.get("spread_targets",0) > 0: lines.append("已有咒伤时向%s范围至多%d个邻敌复制%s%%剩余咒伤，不递归传播" % [number(p.get("spread_radius",160)),p.spread_targets,number(100*p.get("spread_fraction",0))])
		"curse_cashout": lines.append("提前结算并移除目标剩余咒伤的%s%%；未中咒也有基础伤害" % number(100*p.get("fraction",.5)))
		"ammo_followup": lines.append("有箭消耗1特制箭；无箭仍有%s%%威力普通支援，不继承当前人物饰品" % number(100*p.get("normal_multiplier",.4)))
		"ammo_volley": lines.append("消耗至多%d箭，每箭使本击伤害＋%s%%；零箭仍能普通齐射" % [p.get("max_spend",4),number(100*p.get("bonus_per_arrow",.35))])
		"temper": lines.append("%s的直接攻击强化%s秒，范围＋%s、击退增强，命中时产生%s范围／%s%%攻击的火花" % [_scope_label(ability.target_scope),number(p.get("duration",8)),number(p.get("reach_bonus",50)),number(p.get("splash_radius",45)),number(100*p.get("spark_scale",.25))])
		"extend": lines.append("将其他存活队友已生效的法术记录／淬刃延长%s秒；同一实例总延长上限%s秒，不补次数、不会恢复已结束的效果" % [number(p.get("seconds",2)),number(p.get("max_extension",4))])
		"expose": lines.append("使命中目标承伤增加%s%%，持续%s秒；同类取最强不相加" % [number(100*p.get("multiplier",.15)),number(p.get("duration",4))])
		"rally": lines.append("%s获得%s秒强化：攻击＋%s%%、攻速＋%s%%；同类取最强" % [_scope_label(ability.target_scope),number(p.get("duration",6)),number(100*p.get("attack_multiplier",.15)),number(100*p.get("speed_multiplier",0))])
		"dash", "parry_dash", "shield_charge":
			var distance: float = float(p.get("distance",100))
			lines.append(("沿攻击方向后撤%s，不提供无敌" if distance < 0 else "向攻击方向移动%s，不提供无敌") % number(absf(distance)))
		"field":
			if p.has("pull_speed"):
				lines.append("在敌群中布阵或扩展已有牵阵，半径%s，持续%s秒；持续聚拢小怪，阵内目标每%s秒受伤并被施加%s%%易伤" % [number(p.radius),number(p.duration),number(p.interval),number(100*p.mark_multiplier)])
			else:
				lines.append("原地部署半径%s区域%s秒，每%s秒造成%s%%施放者攻击伤害；离场后仍按施放者计算" % [number(p.get("radius",120)),number(p.get("duration",6)),number(p.get("interval",1)),number(ability.damage_scale*100)])
			if float(p.get("heal",0)) > 0: lines.append("每次脉冲为区域内的%s恢复%s生命" % [_scope_label(ability.target_scope),number(p.get("heal",0))])
			if float(p.get("mana",0)) > 0: lines.append("每次脉冲为区域内的%s恢复%s魔法" % [_scope_label(ability.target_scope),number(p.get("mana",0))])

	if level < ability.unlock_level: lines.append("Lv.%d解锁" % ability.unlock_level)
	return "；".join(lines) + "。"
