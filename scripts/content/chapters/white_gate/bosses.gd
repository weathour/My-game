extends RefCounted
## White Gate bosses. Base stats precede the encounter multiplier.
const DEFINITIONS := {
	"B01": {
		"id": "B01",
		"name": "荒道鬼校·空面碑甲",
		"behavior_id": "A",
		"rank": "boss",
		"visual_id": "B01",
		"hp": 550,
		"damage": 30.578,
		"speed": 42,
		"radius": 29,
		"xp": 30,
		"body_height": 128,
		"attacks": [
			{"id":"stele_sweep", "title":"踏步横扫", "action":"swipe", "shape":"sector",
				"range":270,
				"windup":1.22, "recovery":1.35, "damage_scale":1.0,
				"major":true, "vfx":"cleave", "radius":270, "spread":2.35, "approach_speed":155, "advance":64,
				"advance_time":0.27},
			{"id":"stele_drop", "title":"倒碑", "action":"slam", "shape":"line",
				"range":495,
				"windup":1.26, "recovery":1.85, "damage_scale":1.12,
				"major":true, "vfx":"overhead", "length":495, "half_width":58}
		],
		"params": {
			"role": "boss",
			"command_limit": 3,
			"spawn_limit": 4,
			"anchor_limit": 2
		},
		"elite_rule_id": "",
		"description": "鬼校踏前一步，挥动碑甲横扫，随后放倒石碑。",
		"counterplay": [
			"等扇形定住再绕到他身后。", "往侧面让开倒下的石碑，趁他收势还击。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"B02": {
		"id": "B02",
		"name": "守街尸将·檐面巡将",
		"behavior_id": "A",
		"rank": "boss",
		"visual_id": "B02",
		"hp": 900,
		"damage": 37.28,
		"speed": 42,
		"radius": 30,
		"xp": 30,
		"body_height": 148,
		"attacks": [
			{"id":"eave_rows", "title":"两檐夹街", "action":"slam", "shape":"union",
				"range":640,
				"windup":1.32, "recovery":1.68, "damage_scale":1.04,
				"major":true, "vfx":"formation", "length":665, "half_width":42},
			{"id":"patrol_sweep", "title":"巡街横扫", "action":"swipe", "shape":"sector",
				"range":275,
				"windup":1.22, "recovery":1.35, "damage_scale":1.0,
				"major":true, "vfx":"cleave", "radius":275, "spread":2.34, "approach_speed":155,
				"secondary_pattern":{"kind":"ring", "count":18, "speed":175, "life":4.0, "hit_radius":4.5, "gap_width":1.37,
					"gap_angle_offset":2.6, "damage_scale":0.63}}
		],
		"params": {
			"role": "boss",
			"command_limit": 3,
			"spawn_limit": 4,
			"anchor_limit": 2
		},
		"elite_rule_id": "",
		"description": "巡将抖落两排檐瓦，追上来再挥刀横扫。",
		"counterplay": [
			"两排檐瓦之间留着一条窄路，沿路贴近巡将。", "横扫时绕到他背后，等他收势再打。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"B03": {
		"id": "B03",
		"name": "盘寨鬼魁·三面裂旗魁",
		"behavior_id": "B",
		"rank": "boss",
		"visual_id": "B03",
		"hp": 1750,
		"damage": 50.295,
		"speed": 42,
		"radius": 31,
		"xp": 30,
		"body_height": 172,
		"attacks": [
			{"id":"flag_charge", "title":"裂旗冲阵", "action":"charge", "shape":"line",
				"range":780,
				"windup":1.2, "recovery":1.58, "damage_scale":1.0,
				"major":true, "vfx":"charge", "length":780, "half_width":52, "check_exit":true,
				"followups":[
					{"action":"slam", "shape":"union", "vfx":"formation",
						"windup":1.16, "length":710, "half_width":30, "damage_scale":0.88}
				]},
			{"id":"flag_sweep", "title":"卷旗扫阵", "action":"swipe", "shape":"sector",
				"range":335,
				"windup":1.22, "recovery":1.35, "damage_scale":1.0,
				"major":true, "vfx":"cleave", "radius":335, "spread":2.45, "approach_speed":155,
				"secondary_pattern":{"kind":"ring", "count":26, "speed":175, "life":4.0, "hit_radius":4.5, "gap_width":1.37,
					"gap_angle_offset":2.64, "damage_scale":0.63}}
		],
		"params": {
			"role": "boss",
			"command_limit": 3,
			"spawn_limit": 4,
			"anchor_limit": 2
		},
		"elite_rule_id": "",
		"description": "鬼魁冲过身旁，回身放出三道旗影，近处再卷旗横扫。",
		"counterplay": [
			"横移避开冲锋，等三道旗影落定，从空隙里接近。", "横扫时绕到鬼魁背后，趁他收旗抢攻。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"B04": {
		"id": "B04",
		"name": "押粮鬼尉·轭骨牛督",
		"behavior_id": "B",
		"rank": "boss",
		"visual_id": "B04",
		"hp": 1250,
		"damage": 51.66,
		"speed": 42,
		"radius": 32,
		"xp": 30,
		"body_height": 164,
		"attacks": [
			{"id":"ox_charge", "title":"负轭冲阵", "action":"charge", "shape":"line",
				"range":780,
				"windup":1.2, "recovery":1.58, "damage_scale":1.0,
				"major":true, "vfx":"charge", "length":780, "half_width":58, "check_exit":true,
				"followups":[
					{"action":"slam", "shape":"disc", "vfx":"ground_slam", "radius":146,
						"windup":1.12, "damage_scale":1.15}
				]},
			{"id":"ox_horn", "title":"挑角", "action":"swipe", "shape":"sector",
				"range":305,
				"windup":1.22, "recovery":1.35, "damage_scale":1.0,
				"major":true, "vfx":"cleave", "radius":305, "spread":1.94, "approach_speed":155,
				"aim_offset":-0.32}
		],
		"params": {
			"role": "boss",
			"command_limit": 3,
			"spawn_limit": 4,
			"anchor_limit": 2
		},
		"elite_rule_id": "",
		"description": "牛督低头直冲，停步时抬起前蹄，朝脚下重重踏落。",
		"counterplay": [
			"侧身让过牛角，看清它停在哪里。", "等蹄子落地再靠近，挑角时绕到另一侧。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"B05": {
		"id": "B05",
		"name": "冥灯术士·悬灯道人",
		"behavior_id": "C",
		"rank": "boss",
		"visual_id": "B05",
		"hp": 1150,
		"damage": 53.025,
		"speed": 42,
		"radius": 33,
		"xp": 30,
		"body_height": 166,
		"attacks": [
			{"id":"split_flame", "title":"分灯引火", "action":"fan", "shape":"fan",
				"range":1100,
				"windup":1.02, "recovery":1.45, "damage_scale":0.78,
				"major":true, "vfx":"salvo", "warning_policy":"aim", "count":17, "spread":2.65, "speed":230,
				"life":4.6, "hit_radius":4.0, "bullet_style":"orb", "burst_count":3, "burst_interval":0.3,
				"gap_width":0.53, "angle_step":0.12},
			{"id":"lantern_pots", "title":"三盏冥灯", "action":"pot", "shape":"marker",
				"range":1100,
				"windup":1.25, "recovery":1.9, "damage_scale":0.78,
				"major":true, "vfx":"ground_slam", "radius":97, "duration":2.0, "marker_count":3,
				"marker_spacing":277, "marker_delay":0.34}
		],
		"params": {
			"role": "boss",
			"command_limit": 3,
			"spawn_limit": 4,
			"anchor_limit": 2
		},
		"elite_rule_id": "",
		"description": "道人把扇形鬼火分向两边，随后横排点起三盏冥灯。",
		"counterplay": [
			"鬼火散开时，沿扇面中央的空隙靠近。", "三盏灯依次点燃。穿过灯间空地，趁道人停手时反击。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"B06": {
		"id": "B06",
		"name": "荒祠镇将·祠脊石兽",
		"behavior_id": "D",
		"rank": "boss",
		"visual_id": "B06",
		"hp": 2150,
		"damage": 54.39,
		"speed": 42,
		"radius": 34,
		"xp": 30,
		"body_height": 184,
		"attacks": [
			{"id":"shrine_quake", "title":"石兽两踏", "action":"slam", "shape":"sector",
				"range":358,
				"windup":1.28, "recovery":1.86, "damage_scale":1.0,
				"major":true, "vfx":"cleave", "radius":358, "spread":2.25, "approach_speed":170, "check_exit":true,
				"followups":[
					{"shape":"ring", "radius":422, "inner_radius":122,
						"windup":1.2, "damage_scale":1.04, "vfx":"shock"}
				]}
		],
		"params": {
			"role": "boss",
			"command_limit": 3,
			"spawn_limit": 4,
			"anchor_limit": 2
		},
		"elite_rule_id": "",
		"description": "石兽先向前踏下一足，第二足落地时，震波在身外围成一圈。",
		"counterplay": [
			"第一踏往侧面躲，第二踏贴近石兽或退出外圈。", "留在内圈，趁它收足时抢攻。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"B07": {
		"id": "B07",
		"name": "官署号令者·悬印司令",
		"behavior_id": "E",
		"rank": "boss",
		"visual_id": "B07",
		"hp": 2400,
		"damage": 58.41,
		"speed": 42,
		"radius": 35,
		"xp": 30,
		"body_height": 184,
		"attacks": [
			{"id":"seal_stamp", "title":"十字落印", "action":"slam", "shape":"union",
				"range":880,
				"windup":1.32, "recovery":1.77, "damage_scale":1.04,
				"major":true, "vfx":"formation", "length":294, "half_width":47},
			{"id":"seal_command", "title":"悬印点兵", "action":"command", "shape":"disc",
				"range":900,
				"windup":1.0, "recovery":1.15, "damage_scale":0,
				"major":true, "vfx":"shock", "radius":300, "approach_speed":185},
			{"id":"scroll_sweep", "title":"卷宗横扫", "action":"swipe", "shape":"sector",
				"range":350,
				"windup":1.22, "recovery":1.35, "damage_scale":1.0,
				"major":true, "vfx":"cleave", "radius":350, "spread":2.5, "approach_speed":155}
		],
		"params": {
			"role": "boss",
			"command_limit": 3,
			"spawn_limit": 4,
			"anchor_limit": 2
		},
		"elite_rule_id": "",
		"description": "司令在你脚下盖下十字大印，举印时还能催动身边的兵卒。",
		"counterplay": [
			"十字落定就往斜角走，避开两笔印痕。", "先清身边的兵卒，趁司令收印时上前。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"B08": {
		"id": "B08",
		"name": "水门冲将·闸齿鳄首",
		"behavior_id": "B",
		"rank": "boss",
		"visual_id": "B08",
		"hp": 2700,
		"damage": 59.84,
		"speed": 42,
		"radius": 36,
		"xp": 30,
		"body_height": 176,
		"attacks": [
			{"id":"sluice_rush", "title":"破闸", "action":"charge", "shape":"line",
				"range":978,
				"windup":1.2, "recovery":1.58, "damage_scale":1.0,
				"major":true, "vfx":"charge", "length":978, "half_width":69, "check_exit":true,
				"followups":[
					{"action":"slam", "shape":"union", "vfx":"formation",
						"windup":1.2, "half_width":44, "length":564}
				]},
			{"id":"tail_sweep", "title":"摆尾横扫", "action":"swipe", "shape":"sector",
				"range":365,
				"windup":1.22, "recovery":1.35, "damage_scale":1.0,
				"major":true, "vfx":"cleave", "radius":365, "spread":2.56, "approach_speed":155,
				"secondary_pattern":{"kind":"ring", "count":28, "speed":175, "life":4.0, "hit_radius":4.5, "gap_width":1.37,
					"gap_angle_offset":-2.46, "damage_scale":0.63}}
		],
		"params": {
			"role": "boss",
			"command_limit": 3,
			"spawn_limit": 4,
			"anchor_limit": 2
		},
		"elite_rule_id": "",
		"description": "闸齿鳄首冲出水门，回头咬合两排闸齿，随后摆尾横扫。",
		"counterplay": [
			"往侧面躲开冲锋，再看两排闸齿在哪儿合拢。", "避开交点，从侧面追上去，趁它收口时攻击。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"B09": {
		"id": "B09",
		"name": "军械库将·炉腹铁鬼",
		"behavior_id": "D",
		"rank": "boss",
		"visual_id": "B09",
		"hp": 2850,
		"damage": 61.27,
		"speed": 42,
		"radius": 37,
		"xp": 30,
		"body_height": 184,
		"attacks": [
			{"id":"forge_hammer", "title":"炉锤落地", "action":"slam", "shape":"disc",
				"range":238,
				"windup":1.28, "recovery":1.8, "damage_scale":1.05,
				"major":true, "vfx":"ground_slam", "radius":187, "approach_speed":174, "check_exit":true,
				"followups":[
					{"shape":"union", "vfx":"formation",
						"windup":1.12, "radius":85, "damage_scale":0.88}
				]},
			{"id":"forge_breath", "title":"炉火四溅", "action":"fan", "shape":"fan",
				"range":970,
				"windup":1.05, "recovery":1.28, "damage_scale":0.72,
				"major":true, "vfx":"salvo", "count":15, "spread":2.62, "speed":243, "burst_count":3,
				"burst_interval":0.28, "angle_step":-0.19, "bullet_color":"ffa363"}
		],
		"params": {
			"role": "boss",
			"command_limit": 3,
			"spawn_limit": 4,
			"anchor_limit": 2
		},
		"elite_rule_id": "",
		"description": "铁鬼举锤砸地，炉火从落锤处向四周溅开。",
		"counterplay": [
			"先退出锤下的圆圈。第二拍火星落地前，折回铁鬼脚边。", "留意扇形炉火扫过的方向，从空隙里接近。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"B10": {
		"id": "B10",
		"name": "封库双禁卫·左锁",
		"behavior_id": "D",
		"rank": "boss",
		"visual_id": "B10",
		"hp": 3200,
		"damage": 62.7,
		"speed": 42,
		"radius": 38,
		"xp": 30,
		"body_height": 170,
		"attacks": [
			{"id":"lock_left", "title":"左锁合围", "action":"slam", "shape":"union",
				"range":780,
				"windup":1.25, "recovery":1.47, "damage_scale":1.04,
				"major":true, "vfx":"formation", "length":640, "half_width":41},
			{"id":"left_cut", "title":"左锁横斩", "action":"swipe", "shape":"sector",
				"range":330,
				"windup":1.22, "recovery":1.35, "damage_scale":1.0,
				"major":true, "vfx":"cleave", "radius":330, "spread":2.1, "approach_speed":155, "aim_offset":-0.46}
		],
		"params": {
			"role": "boss",
			"command_limit": 3,
			"spawn_limit": 4,
			"anchor_limit": 2,
			"partner_id": "B10_R"
		},
		"elite_rule_id": "",
		"description": "左锁在你脚下并排落锁，右锁随后横封去路。两卫轮流出手，共用一条生命。",
		"counterplay": [
			"避开左锁的两道竖线，右锁出手时改往上下躲。", "趁换手时攻击任一锁卫。一次范围攻击只算一次伤害。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"B11": {
		"id": "B11",
		"name": "巡城灯师·伞眼灯灵",
		"behavior_id": "C",
		"rank": "boss",
		"visual_id": "B11",
		"hp": 3150,
		"damage": 64.13,
		"speed": 42,
		"radius": 39,
		"xp": 30,
		"body_height": 178,
		"attacks": [
			{"id":"umbrella_fan", "title":"开伞流萤", "action":"fan", "shape":"fan",
				"range":1100,
				"windup":1.02, "recovery":1.45, "damage_scale":0.78,
				"major":true, "vfx":"salvo", "warning_policy":"aim", "count":23, "spread":3.55, "speed":230,
				"life":4.6, "hit_radius":4.0, "bullet_style":"orb", "burst_count":4, "burst_interval":0.3,
				"gap_width":0.61, "angle_step":0.16, "gap_angle_offset":0.59},
			{"id":"umbrella_eyes", "title":"伞眼点灯", "action":"pot", "shape":"marker",
				"range":1100,
				"windup":1.27, "recovery":2.22, "damage_scale":0.77,
				"major":true, "vfx":"ground_slam", "radius":93, "duration":2.1}
		],
		"params": {
			"role": "boss",
			"command_limit": 3,
			"spawn_limit": 4,
			"anchor_limit": 2
		},
		"elite_rule_id": "",
		"description": "伞眼灯灵转伞洒出流萤，灯火从脚下向两翼依次亮起。",
		"counterplay": [
			"流萤转动时，扇面偏向一侧的缺口留在原处。", "脚下第一盏灯一亮就向灯灵靠近，避开两翼随后亮起的灯。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"B12": {
		"id": "B12",
		"name": "瘟灯阵主·多手幡灯大巫",
		"behavior_id": "plague_witch",
		"rank": "boss",
		"visual_id": "B12",
		"hp": 3600,
		"damage": 65.56,
		"speed": 48,
		"radius": 40,
		"xp": 30,
		"body_height": 202,
		"attacks": [
			{"id":"plague_lanterns", "title":"招魂瘟灯阵", "action":"summon", "shape":"union",
				"range":1100.0, "windup":1.05, "recovery":.72, "damage_scale":0.0,
				"major":true, "vfx":"plague_lantern"},
			{"id":"lantern_wall", "title":"鬼巷推灯墙", "action":"pulse", "shape":"union",
				"range":1200.0, "windup":1.12, "recovery":1.17, "damage_scale":.71,
				"major":true, "vfx":"lantern_wall"},
			{"id":"soul_wisp", "title":"噬魂追踪妖火", "action":"fan", "shape":"disc",
				"range":1050.0, "radius":68.0, "windup":.82, "recovery":1.54, "damage_scale":.64,
				"major":true, "vfx":"soul_wisp", "warning_policy":"none",
				"projectile_pattern":{"kind":"fan", "count":3, "spread":1.05, "speed":208.0, "life":3.7,
					"hit_radius":9.0, "bullet_style":"soul_wisp", "bullet_color":"9ef4bc",
					"homing_time":1.28, "turn_speed":1.62}}
		],
		"params": {"role":"boss", "max_poise":140, "lantern_reduction":.22},
		"elite_rule_id": "",
		"description": "阵主用两盏瘟灯系出鬼火连线，每盏替他减伤 22%。他会错排推来两列灯墙，并放出三团追踪妖火。",
		"counterplay": [
			"亲手击碎瘟灯，沿断线反噬阵主 9% 最大生命、削去 35% 最大架势，并熄灭附近妖火。",
			"灯越少，下次两列灯墙的缺口越宽。可瞬步穿过灯墙与连线。蕾娜能斩灭妖火，高顺能列盾拦截。"
		],
		"palette": ["72694f", "c5ad79", "9a4838"]
	},
	"B13": {
		"id": "B13",
		"name": "城垣冲将·石鸱裂垛",
		"behavior_id": "B",
		"rank": "boss",
		"visual_id": "B13",
		"hp": 3650,
		"damage": 66.99,
		"speed": 42,
		"radius": 41,
		"xp": 30,
		"body_height": 188,
		"attacks": [
			{"id":"merlon_rush", "title":"石鸱裂垛", "action":"charge", "shape":"line",
				"range":1040,
				"windup":1.2, "recovery":1.58, "damage_scale":1.0,
				"major":true, "vfx":"charge", "length":1040, "half_width":70, "check_exit":true,
				"followups":[
					{"action":"slam", "shape":"union", "vfx":"formation",
						"windup":1.26, "radius":81, "damage_scale":0.94}
				]},
			{"id":"merlon_wing", "title":"扫垛", "action":"swipe", "shape":"sector",
				"range":376,
				"windup":1.22, "recovery":1.35, "damage_scale":1.0,
				"major":true, "vfx":"cleave", "radius":376, "spread":2.56, "approach_speed":155,
				"secondary_pattern":{"kind":"ring", "count":34, "speed":175, "life":4.0, "hit_radius":4.5, "gap_width":1.37,
					"gap_angle_offset":2.45, "damage_scale":0.63}}
		],
		"params": {
			"role": "boss",
			"command_limit": 3,
			"spawn_limit": 4,
			"anchor_limit": 2
		},
		"elite_rule_id": "",
		"description": "石鸱压低前身猛冲，沿冲过的路砸下几块城砖。",
		"counterplay": [
			"横移躲开石鸱。等砖影落定，从两砖之间穿过。", "贴着冲锋路线的侧边追上去，趁它收翅时还击。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"B14": {
		"id": "B14",
		"name": "渡口号令者·引舟鬼帅",
		"behavior_id": "E",
		"rank": "boss",
		"visual_id": "B14",
		"hp": 3650,
		"damage": 68.42,
		"speed": 42,
		"radius": 42,
		"xp": 30,
		"body_height": 188,
		"attacks": [
			{"id":"ferry_wake", "title":"分水行舟", "action":"slam", "shape":"union",
				"range":935,
				"windup":1.23, "recovery":1.86, "damage_scale":1.04,
				"major":true, "vfx":"formation", "length":960, "half_width":53, "check_exit":true,
				"followups":[
					{"action":"slam", "shape":"line", "vfx":"overhead", "half_width":53,
						"windup":1.07, "damage_scale":0.98}
				]},
			{"id":"ferry_command", "title":"引舟号令", "action":"command", "shape":"disc",
				"range":900,
				"windup":1.0, "recovery":1.15, "damage_scale":0,
				"major":true, "vfx":"shock", "radius":300, "approach_speed":185},
			{"id":"oar_sweep", "title":"横桨", "action":"swipe", "shape":"sector",
				"range":362,
				"windup":1.22, "recovery":1.35, "damage_scale":1.0,
				"major":true, "vfx":"cleave", "radius":362, "spread":2.6, "approach_speed":155,
				"secondary_pattern":{"kind":"ring", "count":34, "speed":175, "life":4.0, "hit_radius":4.5, "gap_width":1.37,
					"gap_angle_offset":-2.65, "damage_scale":0.63}}
		],
		"params": {
			"role": "boss",
			"command_limit": 3,
			"spawn_limit": 4,
			"anchor_limit": 2
		},
		"elite_rule_id": "",
		"description": "鬼帅先分开两道水浪，又挥杖劈向两浪之间，身边的兵卒听令进攻。",
		"counterplay": [
			"先走两浪中间，等中路亮起就转向侧面。", "清掉随从，趁鬼帅收杖时上前攻击。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"B15": {
		"id": "B15",
		"name": "曹休·鬼猎兽相",
		"behavior_id": "G",
		"rank": "boss",
		"visual_id": "B15",
		"hp": 4300,
		"damage": 69.85,
		"speed": 42,
		"radius": 43,
		"xp": 40,
		"body_height": 204,
		"attacks": [],
		"params": {
			"role": "boss"
		},
		"elite_rule_id": "",
		"description": "曹休连瞄三次，放出扇箭后再直线突进。",
		"counterplay": [
			"每条瞄准线亮起时横移，第三箭射出后靠近。", "顺着扇箭缺口往前走，避开突进后趁他收步还击。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"B16": {
		"id": "B16",
		"name": "曹纯·虎豹甲骑巨相",
		"behavior_id": "H",
		"rank": "boss",
		"visual_id": "B16",
		"hp": 4800,
		"damage": 71.28,
		"speed": 46,
		"radius": 44,
		"xp": 40,
		"body_height": 218,
		"attacks": [],
		"params": {
			"role": "boss"
		},
		"elite_rule_id": "",
		"description": "曹纯持枪直冲，近身横斩。再度冲出后，他会沿原路折返。",
		"counterplay": [
			"横移避开枪锋，别急着踏回原路。", "等他折返回来，在起步处的侧面还击。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"B17": {
		"id": "B17",
		"name": "张辽·夜叉裂阵将相",
		"behavior_id": "I",
		"rank": "boss",
		"visual_id": "B17",
		"hp": 6200,
		"damage": 72.71,
		"speed": 42,
		"radius": 45,
		"xp": 40,
		"body_height": 220,
		"attacks": [],
		"params": {
			"role": "boss",
			"collaborators": [
				"M03_WAR",
				"M04_WAR"
			],
			"collaborator_profiles": {
				"M03_WAR": {
					"role":"gaoshun", "shape":"line", "war_row_spacing":213.0,
					"visual_ids":["M03_human", "M03_WAR"], "body_heights":[128.0, 200.0]
				},
				"M04_WAR": {
					"role":"chengong", "shape":"marker",
					"visual_ids":["M04_human", "M04_WAR"], "body_heights":[120.0, 190.0]
				}
			}
		},
		"elite_rule_id": "",
		"description": "张辽突进横斩，高顺和陈宫轮流助阵。",
		"counterplay": [
			"高顺列阵时横移让路，陈宫布阵时避开三处落点。", "趁高顺或陈宫退去时，赶上去攻击张辽。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"B18": {
		"id": "B18",
		"name": "吕布·四臂鬼神相",
		"behavior_id": "J",
		"rank": "boss",
		"visual_id": "B18",
		"hp": 7600,
		"damage": 74.14,
		"speed": 46,
		"radius": 46,
		"xp": 60,
		"body_height": 248,
		"attacks": [],
		"params": {
			"role": "boss", "solo": true, "major_breaks_pillars_from_form": 1
		},
		"elite_rule_id": "",
		"description": "温侯吕布独守白门楼。人形执画戟连斩，庭柱震碎后化作四臂鬼神。",
		"counterplay": [
			"顺着连斩的节奏瞬步，避开钉地雷火和冲锋预警。",
			"穿过火缝、避开残影，五戟齐爆后趁他力竭反击。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	}
}
