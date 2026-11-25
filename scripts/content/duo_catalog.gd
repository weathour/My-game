extends RefCounted

# Player-facing descriptions, in the order used in the build guide.
const GUIDES := [
	["furnace", ["M07","F08"], "火圈越扫越大", "淬刃期间切臧霸横扫。卷进新敌，为下一次火圈添炉火。"],
	["crossfire", ["M06","N08"], "后撤串射", "曹休退阵射留标。切弩手贯射串起箭标，为曹休争取再退射。"],
	["guard_charge", ["M02","F02"], "防住再穿阵", "张辽接住护剑下的一击，再突进命中敌人，补回护剑。"],
	["rupture", ["M08","M05"], "再破一次", "侯成开破绽，曹纯催阵。趁收招连续直击，让下一记重手打进深处。"],
	["expanding_fields", ["M03","M04"], "阵地向外推", "相近处放铁壁阵和阵前令，在重叠处迎敌，让阵地扩大。"],
	["curse_chain", ["F05","N15"], "散咒再引爆", "祝青蘅施咒，切祭师催咒。把爆发传给活着的邻敌，再引爆下一代。"],
	["shield_lance", ["F03","F07"], "护盾换下一枪", "田秀回春攒盾，切马三娘用断阵刺耗盾。命中带来的回疗为下一枪补盾。"],
	["echo_song", ["F11","F09"], "回响接着唱", "柳续过艾玛的记录后，切人付费引出回响。打中敌人便为艾玛下一份记录添一次复唱。"],
	["arrow_chain", ["F06","N07"], "穿靶分箭", "普攻带出猎户援射，再用秦雁齐射贯穿箭靶。返箭与分矢为下一轮铺靶。"],
	["medicine_wave", ["F03","N13"], "救人蓄药", "符师实际回元后，切田秀按 J 回春蓄药，再按 K 护命放出药浪。打中可为田秀回魔。"],
	["hero_pierce", ["N07","N04"], "直线破列", "贾苇索留在前台。猎户挂远靶，枪手画穿阵线，沿线用普攻贯到后排。"],
	["hero_furnace", ["F08","F09"], "续火横扫", "贾苇索留在前台。陶淬刃、柳续火，横扫卷进新敌，为下一刀扩出火圈。"],
	["hero_counter", ["N03","F02"], "受击反震", "贾苇索留在前台。护剑减伤、重盾承伤后按 J 反震，打实再补下一面盾。"],
	["hero_snipe", ["M08","M06"], "破绽定射", "贾苇索留在前台。侯成开破绽，曹休定射接上。对同一敌人用 K 撕深破绽。"],
	["hero_charge", ["N10","F07"], "沿路重斩", "贾苇索留在前台。马减速、游骑穿出跑道，沿路积势后用 K 贯穿。"],
	["hero_curse", ["F05","N14"], "织咒收割", "贾苇索留在前台。两位咒师织咒，可按 J 散咒，或用 K 集中结算。"],
	["hero_echo", ["F11","F10"], "移位夹击", "贾苇索留在前台。艾玛记下他的刀招，陆知微留下刀影。移位后付费出下一刀，两面夹击。"],
	["hero_field", ["M03","M04"], "推阵守脚", "贾苇索留在前台。高顺供盾，陈宫立阵。用 K 推阵，用 J 收阵，命中给下一面盾出力。"],
	["hero_mana", ["F04","N13"], "攒蓝连斩", "贾苇索留在前台。付费出招后实收钱绮罗退款和符师回魔，可以更快再出一招。"],
	["hero_gate", ["M01","F01"], "两戟开门", "贾苇索留在前台。吕玲绮标侧、吕布压阵。用 K 穿过两戟打开的缺口。"],
]

static func guide(index: int) -> Dictionary:
	var row: Array = GUIDES[index]
	return {"id":row[0], "members":row[1], "title":row[2], "summary":row[3], "frontline":index >= 10}

static func for_party(members: Array) -> Array:
	var result := []
	for index in GUIDES.size():
		var assistants: Array = GUIDES[index][1]
		if assistants[0] in members and assistants[1] in members:
			result.append(guide(index))
	return result
