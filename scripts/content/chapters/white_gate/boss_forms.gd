extends RefCounted
## Each encounter spends one stage HP budget across two authored forms.
## Shapes use the same descriptors for warning drawing, reachability and hits.
const CHEN_IMPACT_DELAY := .9
const FORM_COPY := {
	"B15": [
		{
			"description": "曹休连瞄三次，放出扇箭后再直线突进。",
			"counterplay": [
				"每条瞄准线亮起时横移，第三箭射出后靠近。", "顺着扇箭缺口往前走，避开突进后趁他收步还击。"
			]
		},
		{
			"description": "鬼猎兽相追着箭雨飞扑，落地后两爪分向左右，随后连点五处猎印。",
			"counterplay": [
				"侧身躲开扑击，从两爪之间穿过。", "离开猎印，等它横扫过后再贴身攻击。"
			]
		}
	],
	"B16": [
		{
			"description": "曹纯持枪直冲，近身横斩。再度冲出后，他会沿原路折返。",
			"counterplay": [
				"横移避开枪锋，别急着踏回原路。", "等他折返回来，在起步处的侧面还击。"
			]
		},
		{
			"description": "虎豹甲骑长驱直入，踏出六道震痕，还会折返冲锋，掀起环形震波。",
			"counterplay": [
				"横移躲开冲锋，往两道震痕之间走。折返时留在侧面。", "震波和飞弹的缺口在同一处，沿缺口靠近反击。"
			]
		}
	],
	"B17": [
		{
			"description": "张辽突进横斩，高顺和陈宫轮流助阵。",
			"counterplay": [
				"高顺列阵时横移让路，陈宫布阵时避开三处落点。", "趁高顺或陈宫退去时，赶上去攻击张辽。"
			]
		},
		{
			"description": "张辽现出夜叉将相。高顺分三路冲阵，陈宫依次引爆五处阵眼。",
			"counterplay": [
				"从高顺的阵列间穿过。陈宫布阵时，避开地上的五个圆圈。", "沿震波的缺口贴近张辽，趁他收势还击。"
			]
		}
	],
	"B18": [
		{
			"description": "画戟三连由左扫、进身右扫接劈地重斩。吕布还会掷戟钉地、瞬身拔戟，或沿预警直线冲锋。",
			"counterplay": [
				"前两斩可用瞬步争取绝闪。第三斩落地后，趁吕布收势还击。",
				"避开落戟和钉地雷火，退到拔戟横扫圈外。冲锋时向侧面离开预警。"
			]
		},
		{
			"description": "庭柱尽碎后，吕布以双戟斩出交叉火缝，并与残影错拍夹击。末招依次钉下五柄巨戟，蓄雷后齐爆。",
			"counterplay": [
				"瞬步穿过火缝。先避吕布，再看残影的斜向冲锋线。",
				"躲开五处落点，在起雷时移入爆圈之间的空地。齐爆后可趁吕布力竭抢攻。"
			]
		}
	]
}

const FORM_DEFINITIONS := {
	"B15": [
		{
			"name": "曹休",
			"body_height": 120,
			"radius": 30,
			"speed": 66,
			"attacks": [
				{"id":"hunter_aim", "title":"三点追魂", "action":"shot", "shape":"line",
					"range":1300,
					"windup":0.93, "recovery":1.58, "damage_scale":0.78,
					"major":true, "vfx":"salvo", "length":1300, "half_width":8, "speed":510, "life":2.6,
					"warning_policy":"aim", "bullet_style":"needle", "hit_radius":4.0,
					"followups":[
						{"windup":0.77},
						{"windup":0.79, "damage_scale":1.14}
					]},
				{"id":"hunter_volley", "title":"分翎箭", "action":"fan", "shape":"fan",
					"range":1100,
					"windup":1.02, "recovery":1.45, "damage_scale":0.78,
					"major":true, "vfx":"salvo", "warning_policy":"aim", "count":19, "spread":2.95, "speed":230,
					"life":4.6, "hit_radius":4.0, "bullet_style":"orb", "burst_count":3, "burst_interval":0.3,
					"gap_width":0.55, "gap_angle_offset":-0.56, "angle_step":0.12},
				{"id":"hunter_reposition", "title":"掠阵", "action":"charge", "shape":"line",
					"range":816,
					"windup":1.2, "recovery":1.58, "damage_scale":1.0,
					"major":true, "vfx":"charge", "length":816, "half_width":43}
			]
		},
		{
			"name": "鬼猎兽相",
			"body_height": 204,
			"radius": 43,
			"speed": 78,
			"attacks": [
				{"id":"beast_hunt", "title":"兽牙攒射", "action":"fan", "shape":"fan",
					"range":1100,
					"windup":1.02, "recovery":1.45, "damage_scale":0.78,
					"major":true, "vfx":"salvo", "warning_policy":"aim", "count":25, "spread":3.6, "speed":230,
					"life":4.6, "hit_radius":4.0, "bullet_style":"orb", "burst_count":4, "burst_interval":0.3,
					"gap_width":0.54, "angle_step":-0.13, "gap_angle_offset":0.62},
				{"id":"beast_leap", "title":"扑身分爪", "action":"charge", "shape":"line",
					"range":826,
					"windup":1.2, "recovery":1.58, "damage_scale":1.0,
					"major":true, "vfx":"charge", "length":826, "half_width":58, "check_exit":true,
					"followups":[
						{"action":"slam", "shape":"union", "vfx":"formation",
							"windup":1.14, "length":547, "half_width":52}
					]},
				{"id":"hunt_mark", "title":"五印逐猎", "action":"marker", "shape":"marker",
					"range":1050,
					"windup":1.27, "recovery":1.93, "damage_scale":1.04,
					"major":true, "vfx":"ground_slam", "radius":105, "marker_count":5, "marker_spacing":279,
					"marker_delay":0.21},
				{"id":"beast_rend", "title":"裂爪", "action":"slam", "shape":"sector",
					"range":343,
					"windup":1.24, "recovery":1.72, "damage_scale":1.16,
					"major":true, "vfx":"cleave", "radius":343, "spread":2.58, "approach_speed":183,
					"secondary_pattern":{"kind":"ring", "count":35, "speed":175, "life":4.0, "hit_radius":4.5, "gap_width":1.37,
						"gap_angle_offset":2.71, "damage_scale":0.63}}
			]
		}
	],
	"B16": [
		{
			"name": "曹纯",
			"body_height": 128,
			"radius": 31,
			"speed": 62,
			"attacks": [
				{"id":"rider_lance", "title":"挺枪冲阵", "action":"charge", "shape":"line",
					"range":812,
					"windup":1.2, "recovery":1.58, "damage_scale":1.0,
					"major":true, "vfx":"charge", "length":812, "half_width":48},
				{"id":"rider_cleave", "title":"鞍前横斩", "action":"slam", "shape":"sector",
					"range":298,
					"windup":1.2, "recovery":1.2, "damage_scale":0.94,
					"major":true, "vfx":"cleave", "radius":298, "spread":2.36, "approach_speed":183},
				{"id":"rider_return", "title":"回马枪", "action":"charge", "shape":"line",
					"range":773,
					"windup":1.2, "recovery":1.58, "damage_scale":1.0,
					"major":true, "vfx":"charge", "length":773, "half_width":55, "check_exit":true,
					"followups":[
						{"windup":1.05, "damage_scale":1.14, "charge_speed":1410}
					]}
			]
		},
		{
			"name": "虎豹甲骑巨相",
			"body_height": 218,
			"radius": 44,
			"speed": 70,
			"attacks": [
				{"id":"tiger_long_charge", "title":"虎骑长驱", "action":"charge", "shape":"line",
					"range":1100,
					"windup":1.2, "recovery":1.58, "damage_scale":1.0,
					"major":true, "vfx":"charge", "length":1100, "half_width":71,
					"secondary_pattern":{"kind":"fan", "count":23, "spread":3.8, "speed":201, "life":3.5, "gap_width":0.85,
						"gap_angle_offset":0.85, "damage_scale":0.66}},
				{"id":"tiger_trample", "title":"六方踏阵", "action":"slam", "shape":"union",
					"range":496,
					"windup":1.32, "recovery":1.52, "damage_scale":1.04,
					"major":true, "vfx":"formation", "length":505, "half_width":38, "approach_speed":195},
				{"id":"leopard_return", "title":"豹返", "action":"charge", "shape":"line",
					"range":919,
					"windup":1.2, "recovery":1.58, "damage_scale":1.0,
					"major":true, "vfx":"charge", "length":919, "half_width":65, "check_exit":true,
					"followups":[
						{"windup":1.03, "damage_scale":1.12, "charge_speed":1630}
					]},
				{"id":"cavalry_break", "title":"铁骑破围", "action":"pulse", "shape":"ring_gap",
					"range":477,
					"windup":1.74, "recovery":2.05, "damage_scale":1.2,
					"major":true, "vfx":"shock", "radius":477, "inner_radius":88, "gap_width":1.48, "gap_angle":0.9,
					"secondary_pattern":{"kind":"ring", "count":42, "speed":175, "life":4.0, "hit_radius":4.5, "gap_width":1.48,
						"gap_angle_offset":0.9, "damage_scale":0.63, "burst_count":3, "burst_interval":0.3,
						"angle_step":0.14}}
			]
		}
	],
	"B17": [
		{
			"name": "张辽",
			"body_height": 130,
			"radius": 32,
			"speed": 64,
			"attacks": [
				{"id":"general_lunge", "title":"破军突进", "action":"charge", "shape":"line",
					"range":820,
					"windup":1.2, "recovery":1.58, "damage_scale":1.0,
					"major":true, "vfx":"charge", "length":820, "half_width":50},
				{"id":"general_cut", "title":"追身斩", "action":"slam", "shape":"sector",
					"range":306,
					"windup":1.24, "recovery":1.15, "damage_scale":0.97,
					"major":true, "vfx":"cleave", "radius":306, "spread":2.4, "approach_speed":210,
					"secondary_pattern":{"kind":"ring", "count":30, "speed":175, "life":4.0, "hit_radius":4.5, "gap_width":1.37,
						"gap_angle_offset":2.55, "damage_scale":0.63}},
				{"id":"human_formation", "title":"陷阵与连营", "action":"collaboration", "shape":"line",
					"impact_delay":CHEN_IMPACT_DELAY,
					"range":1200,
					"windup":1.4, "recovery":1.5, "damage_scale":1.0,
					"major":true, "vfx":"overhead", "length":1100, "half_width":80, "radius":225, "marker_count":3,
					"marker_spacing":320, "marker_delay":0.22}
			]
		},
		{
			"name": "夜叉裂阵将相",
			"body_height": 220,
			"radius": 45,
			"speed": 72,
			"attacks": [
				{"id":"yaksha_break", "title":"夜叉冲阵", "action":"charge", "shape":"line",
					"range":869,
					"windup":1.2, "recovery":1.58, "damage_scale":1.0,
					"major":true, "vfx":"charge", "length":869, "half_width":66,
					"secondary_pattern":{"kind":"fan", "count":23, "spread":3.7, "speed":211, "life":3.2, "gap_width":0.94,
						"gap_angle_offset":-0.94, "damage_scale":0.68}},
				{"id":"yaksha_cleave", "title":"夜叉回斩", "action":"slam", "shape":"sector",
					"range":399,
					"windup":1.48, "recovery":1.26, "damage_scale":1.05,
					"major":true, "vfx":"cleave", "radius":399, "spread":2.6, "approach_speed":201,
					"secondary_pattern":{"kind":"ring", "count":39, "speed":175, "life":4.0, "hit_radius":4.5, "gap_width":1.37,
						"gap_angle_offset":-2.5, "damage_scale":0.63}},
				{"id":"war_formation", "title":"三军五阵", "action":"collaboration", "shape":"line",
					"impact_delay":CHEN_IMPACT_DELAY,
					"range":1190,
					"windup":1.4, "recovery":2.9, "damage_scale":1.15,
					"major":true, "vfx":"overhead", "length":1130, "half_width":51, "radius":119, "marker_count":5,
					"marker_spacing":309, "marker_delay":0.185},
				{"id":"yaksha_pulse", "title":"夜叉开阵", "action":"pulse", "shape":"ring_gap",
					"range":493,
					"windup":1.8, "recovery":2.03, "damage_scale":1.16,
					"major":true, "vfx":"shock", "radius":493, "inner_radius":87, "gap_width":1.4, "gap_angle":-0.95,
					"secondary_pattern":{"kind":"ring", "count":42, "speed":175, "life":4.0, "hit_radius":4.5, "gap_width":1.4,
						"gap_angle_offset":-0.95, "damage_scale":0.63, "burst_count":3, "burst_interval":0.31,
						"angle_step":0.14}}
			]
		}
	],
	"B18": [
		{
			"name": "温侯无双",
			"max_poise": 145,
			"body_height": 144,
			"radius": 34,
			"speed": 92,
			"attacks": [
				{"id":"halberd_triple", "title":"画戟三连绝杀", "action":"slam", "shape":"sector",
					"range":340.0, "radius":340.0, "spread":2.12, "aim_offset":-.24,
					"windup":.72, "recovery":1.65, "damage_scale":.84, "major":true, "vfx":"cleave",
					"followups":[
						{"radius":365.0, "spread":2.36, "aim_offset":.24, "windup":1.31,
							"damage_scale":.98, "advance":94.0, "advance_time":.30},
						{"shape":"line", "length":535.0, "half_width":46.0, "aim_offset":0.0,
							"windup":1.02, "damage_scale":1.25, "vfx":"overhead"}
					]},
				{"id":"halberd_anchor", "title":"掷戟钉地 · 瞬身拔戟", "action":"marker", "shape":"marker",
					"range":1060.0, "radius":108.0, "windup":1.06, "recovery":1.72,
					"damage_scale":.98, "major":true, "vfx":"halberd_anchor",
					"followups":[
						{"action":"slam", "shape":"disc", "radius":174.0, "windup":1.8, "warning_lead":1.04,
							"advance_time":.18, "damage_scale":1.12, "vfx":"halberd_recall"}
					]},
				{"id":"warlord_charge", "title":"霸王裂地冲锋", "action":"charge", "shape":"line",
					"range":965.0, "length":965.0, "half_width":49.0, "charge_speed":1650.0,
					"windup":1.04, "recovery":1.28, "damage_scale":1.24, "major":true, "vfx":"charge"}
			]
		},
		{
			"name": "四臂鬼神相",
			"max_poise": 182,
			"body_height": 248,
			"radius": 46,
			"speed": 92,
			"attacks": [
				{"id":"cross_fissure", "title":"十字焚天裂地斩", "action":"slam", "shape":"union",
					"range":1250.0, "half_width":29.0, "windup":1.14, "recovery":1.32,
					"damage_scale":1.13, "major":true, "vfx":"cross_fissure"},
				{"id":"phantom_pincer", "title":"鬼神残影双路夹击", "action":"charge", "shape":"line",
					"range":1000.0, "length":875.0, "half_width":51.0, "charge_speed":1700.0,
					"windup":1.03, "recovery":1.56, "damage_scale":1.12, "major":true, "vfx":"charge",
					"followups":[
						{"phantom":true, "length":645.0, "half_width":44.0, "charge_speed":1550.0,
							"windup":1.32, "damage_scale":.94, "vfx":"phantom_charge"}
					]},
				{"id":"sky_halberd_array", "title":"天穹落戟绝阵", "action":"marker", "shape":"marker",
					"range":1350.0, "radius":98.0, "windup":1.06, "recovery":2.68, "damage_scale":.81,
					"major":true, "vfx":"sky_halberd", "plant_interval":.23, "charge_time":1.4,
					"followups":[
						{"shape":"union", "radius":160.0, "damage_scale":1.43, "vfx":"sky_detonation"}
					]}
			]
		}
	]
}

## Project the initial move set into an isolated runtime definition.
static func apply(value: Dictionary) -> void:
	if not FORM_DEFINITIONS.has(value.id): return
	var forms: Array = FORM_DEFINITIONS[value.id].duplicate(true)
	for index in forms.size(): forms[index].merge(FORM_COPY[value.id][index], true)
	value.forms = forms
	value.attacks = forms[0].attacks.duplicate(true)
	value.params.phase_hp_fraction = 0.4
	value.params.transition_duration = 1.0
	value.params.phase_observation_duration = 0.65
	value.params.solo = bool(value.params.get("solo", false))
