extends RefCounted
## Immutable authored encounter definitions. Base stats precede the stage multiplier.
## Elite rule identity never determines card/equipment reward ownership.
## B15–B18 attacks are authored only in boss_forms.gd; definition() projects the first form.
const BOSS_FORMS := preload("res://scripts/content/boss_forms.gd")
const DEFINITIONS := {
	"E01": {
		"id": "E01",
		"name": "草甲鬼卒",
		"behavior_id": "E01",
		"rank": "ordinary",
		"visual_id": "E01",
		"hp": 22,
		"damage": 10,
		"speed": 84,
		"radius": 13,
		"xp": 1,
		"body_height": 52,
		"attacks": [
			{
				"id": "swipe",
				"action": "swipe",
				"shape": "sector",
				"range": 48,
				"windup": 0.45,
				"recovery": 0.7,
				"damage_scale": 1.0,
				"radius": 48,
				"spread": 1.8,
				"warning_policy": "area"
			}
		],
		"params": {
			"role": "melee",
			"flank_bias": 0.21
		},
		"elite_rule_id": "",
		"description": "草甲鬼卒分头包抄，贴近后抬臂横挥。",
		"counterplay": [
			"趁鬼卒合围，把它们聚到一处横扫。",
			"从一侧打开缺口，别让后排堵住退路。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"E02": {
		"id": "E02",
		"name": "骨弓伥",
		"behavior_id": "E02",
		"rank": "ordinary",
		"visual_id": "E02",
		"hp": 24,
		"damage": 18.0,
		"speed": 52,
		"radius": 13,
		"xp": 2,
		"body_height": 64,
		"attacks": [
			{
				"id": "shot",
				"action": "shot",
				"shape": "line",
				"range": 850,
				"windup": 0.7,
				"recovery": 0.875,
				"damage_scale": 1.0,
				"length": 850,
				"half_width": 7,
				"speed": 245,
				"life": 3.5,
				"major": true,
				"warning_policy": "aim",
				"bullet_style": "needle",
				"hit_radius": 4.0,
				"burst_count": 2,
				"burst_interval": 0.4,
				"angle_step": 0.0,
				"aim_each_burst": false
			}
		],
		"params": {
			"role": "ranged"
		},
		"elite_rule_id": "",
		"description": "骨弓伥停步瞄准，沿同一条线连射两箭。",
		"counterplay": [
			"瞄准线一亮就侧移，等第二箭飞过再回身。",
			"躲到路碑或车架后，也可以截下飞箭。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"E03": {
		"id": "E03",
		"name": "轭骨奔兽",
		"behavior_id": "E03",
		"rank": "ordinary",
		"visual_id": "E03",
		"hp": 48,
		"damage": 27.2,
		"speed": 128,
		"radius": 16,
		"xp": 2,
		"body_height": 70,
		"attacks": [
			{
				"id": "charge",
				"action": "charge",
				"shape": "line",
				"range": 540,
				"windup": 0.85,
				"recovery": 0.98,
				"damage_scale": 1.0,
				"length": 500,
				"half_width": 25,
				"major": true,
				"warning_policy": "area"
			}
		],
		"params": {
			"role": "melee"
		},
		"elite_rule_id": "",
		"description": "奔兽伏低前身，沿直线冲出，撞上障碍会短暂眩晕。",
		"counterplay": [
			"等冲锋路线定下，横移让开。",
			"把奔兽引向障碍，趁它撞晕时反击。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"E04": {
		"id": "E04",
		"name": "扉甲卒",
		"behavior_id": "E04",
		"rank": "ordinary",
		"visual_id": "E04",
		"hp": 78,
		"damage": 25.5,
		"speed": 56,
		"radius": 18,
		"xp": 3,
		"body_height": 74,
		"attacks": [
			{
				"id": "swipe",
				"action": "swipe",
				"shape": "sector",
				"range": 65,
				"windup": 0.54,
				"recovery": 0.945,
				"damage_scale": 1.0,
				"radius": 65,
				"spread": 1.8,
				"warning_policy": "area"
			}
		],
		"params": {
			"role": "melee",
			"max_poise": 36.0,
			"shield_reduction": 0.4,
			"shield_arc": 1.8,
			"guard_duration": 2.6
		},
		"elite_rule_id": "",
		"description": "扉甲卒举盾时能挡住四成正面直击，抬手进攻时放盾。",
		"counterplay": [
			"绕到盾侧或背后出手。",
			"趁它放盾进攻，或打空架势再追击。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"E05": {
		"id": "E05",
		"name": "纸灯蛛",
		"behavior_id": "E05",
		"rank": "ordinary",
		"visual_id": "E05",
		"hp": 32,
		"damage": 18.0,
		"speed": 48,
		"radius": 16,
		"xp": 2,
		"body_height": 62,
		"attacks": [
			{
				"id": "fan",
				"action": "fan",
				"shape": "fan",
				"range": 820,
				"windup": 0.85,
				"recovery": 0.98,
				"damage_scale": 1.0,
				"count": 7,
				"spread": 2.0,
				"speed": 190,
				"life": 4.4,
				"major": true,
				"warning_policy": "aim",
				"bullet_style": "orb",
				"hit_radius": 4.0,
				"burst_count": 2,
				"burst_interval": 0.4,
				"angle_step": 0.0,
				"aim_each_burst": false
			}
		],
		"params": {
			"role": "ranged"
		},
		"elite_rule_id": "",
		"description": "纸灯蛛张开灯架，沿七条固定的弹道连射两轮。",
		"counterplay": [
			"看清灯架前的短线，沿两束灯弹之间的空隙走。",
			"截住迎面飞来的灯弹，趁第二轮过后贴近。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"E06": {
		"id": "E06",
		"name": "背瓮行脚",
		"behavior_id": "E06",
		"rank": "ordinary",
		"visual_id": "E06",
		"hp": 38,
		"damage": 21.0,
		"speed": 48,
		"radius": 17,
		"xp": 3,
		"body_height": 68,
		"attacks": [
			{
				"id": "pot",
				"action": "pot",
				"shape": "marker",
				"range": 750,
				"windup": 1.0,
				"recovery": 1.05,
				"damage_scale": 1.0,
				"radius": 90,
				"lead_time": 0.22,
				"duration": 2.0,
				"limit": 1,
				"major": true,
				"warning_policy": "area",
				"marker_count": 1,
				"marker_spacing": 175,
				"marker_delay": 0.3
			}
		],
		"params": {
			"role": "ranged",
			"hazard_limit": 1
		},
		"elite_rule_id": "",
		"description": "背瓮行脚把陶罐掷向你前方的落点，罐碎后留下短暂毒雾。",
		"counterplay": [
			"看见落点就转向，别顺着原路往前跑。",
			"绕开毒雾，趁它收手时近身。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"E07": {
		"id": "E07",
		"name": "鸣幡吏",
		"behavior_id": "E07",
		"rank": "ordinary",
		"visual_id": "E07",
		"hp": 48,
		"damage": 10,
		"speed": 46,
		"radius": 17,
		"xp": 2,
		"body_height": 82,
		"attacks": [
			{
				"id": "command",
				"action": "command",
				"shape": "disc",
				"range": 300,
				"windup": 0.85,
				"recovery": 1.05,
				"damage_scale": 1.0,
				"count": 3,
				"duration": 3.0,
				"major": true,
				"warning_policy": "area"
			},
			{
				"id": "swipe",
				"action": "swipe",
				"shape": "sector",
				"range": 48,
				"windup": 0.45,
				"recovery": 0.7,
				"damage_scale": 1.0,
				"radius": 48,
				"spread": 1.8,
				"warning_policy": "area"
			}
		],
		"params": {
			"role": "support",
			"command_limit": 3,
			"command_duration": 3.0,
			"prefer_heavy": false
		},
		"elite_rule_id": "",
		"description": "鸣幡吏挥幡催动至多三名部众。身边无人听令时，它会近身挥击。",
		"counterplay": [
			"趁它还在挥幡，把部众推出圈外。",
			"先清部众，再躲开鸣幡吏的近身挥击。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"E08": {
		"id": "E08",
		"name": "供碗祠巫",
		"behavior_id": "E08",
		"rank": "ordinary",
		"visual_id": "E08",
		"hp": 46,
		"damage": 8,
		"speed": 18,
		"radius": 18,
		"xp": 2,
		"body_height": 74,
		"attacks": [
			{
				"id": "heal",
				"action": "heal",
				"shape": "disc",
				"range": 230,
				"windup": 0.935,
				"recovery": 1.12,
				"damage_scale": 1.0,
				"count": 2,
				"major": true,
				"warning_policy": "area"
			},
			{
				"id": "swipe",
				"action": "swipe",
				"shape": "sector",
				"range": 48,
				"windup": 0.45,
				"recovery": 0.7,
				"damage_scale": 1.0,
				"radius": 48,
				"spread": 1.8,
				"warning_policy": "area"
			}
		],
		"params": {
			"role": "support",
			"heal_limit": 2,
			"heal_fraction": 0.04,
			"heal_received_cap": 0.15,
			"heal_radius": 230.0,
			"anchored": true
		},
		"elite_rule_id": "",
		"description": "祠巫原地举碗，为圈内至多两名伤兵疗伤。",
		"counterplay": [
			"把伤兵引出圈，祠巫便治不到它。",
			"趁祠巫举碗，把它击退到墙上打断治疗。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"E09": {
		"id": "E09",
		"name": "撼钟尸卫",
		"behavior_id": "E09",
		"rank": "heavy",
		"visual_id": "E09",
		"hp": 180,
		"damage": 44,
		"speed": 40,
		"radius": 25,
		"xp": 4,
		"body_height": 112,
		"attacks": [
			{
				"id": "slam",
				"action": "slam",
				"shape": "sector",
				"range": 143.0,
				"windup": 1.2,
				"recovery": 0.48,
				"damage_scale": 1.0,
				"radius": 143.0,
				"spread": 1.8,
				"major": true,
				"warning_policy": "area",
				"secondary_pattern": {
					"kind": "ring",
					"count": 16,
					"speed": 145,
					"life": 5.0,
					"hit_radius": 4.5,
					"burst_count": 1,
					"burst_interval": 0.34,
					"angle_step": 0.1,
					"angle_offset": 0.0,
					"aim_each_burst": false,
					"bullet_style": "orb",
					"gap_width": 1.5,
					"gap_angle_offset": -1.26
				}
			},
			{
				"id": "slam",
				"action": "slam",
				"shape": "sector",
				"range": 169.0,
				"windup": 1.0,
				"recovery": 1.55,
				"damage_scale": 1.0,
				"radius": 169.0,
				"spread": 1.6,
				"major": true,
				"warning_policy": "area",
				"secondary_pattern": {
					"kind": "ring",
					"count": 16,
					"speed": 145,
					"life": 5.0,
					"hit_radius": 4.5,
					"burst_count": 1,
					"burst_interval": 0.34,
					"angle_step": 0.1,
					"angle_offset": 0.0,
					"aim_each_burst": false,
					"bullet_style": "orb",
					"gap_width": 1.5,
					"gap_angle_offset": 1.26
				}
			}
		],
		"params": {
			"role": "heavy"
		},
		"elite_rule_id": "",
		"description": "尸卫接连落下两槌，槌风中飞出的环弹会换边留出缺口。",
		"counterplay": [
			"第一槌后别急着回身，留意第二道弧线。",
			"避过第二槌，趁它长时间回气时反击。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"E10": {
		"id": "E10",
		"name": "钩轮牵阵者",
		"behavior_id": "E10",
		"rank": "heavy",
		"visual_id": "E10",
		"hp": 145,
		"damage": 36,
		"speed": 54,
		"radius": 23,
		"xp": 4,
		"body_height": 108,
		"attacks": [
			{
				"id": "hook",
				"action": "hook",
				"shape": "line",
				"range": 600,
				"windup": 0.95,
				"recovery": 1.2,
				"damage_scale": 1.0,
				"length": 560,
				"half_width": 36,
				"slow": 0.25,
				"duration": 1.6,
				"major": true,
				"warning_policy": "area"
			}
		],
		"params": {
			"role": "heavy"
		},
		"elite_rule_id": "",
		"description": "牵阵者沿直线挥钩，钩过之处会让人减速。",
		"counterplay": [
			"从侧面避开钩镰，等减速带消失再折返。",
			"借障碍截住长钩，从侧面靠近。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"E11": {
		"id": "E11",
		"name": "负棺驮役",
		"behavior_id": "E11",
		"rank": "heavy",
		"visual_id": "E11",
		"hp": 165,
		"damage": 28,
		"speed": 36,
		"radius": 26,
		"xp": 4,
		"body_height": 104,
		"attacks": [
			{
				"id": "summon",
				"action": "summon",
				"shape": "disc",
				"range": 250,
				"windup": 1.105,
				"recovery": 1.2,
				"damage_scale": 1.0,
				"spawn_id": "D05",
				"spawn_count": 2,
				"limit": 4,
				"major": true,
				"warning_policy": "area"
			},
			{
				"id": "swipe",
				"action": "swipe",
				"shape": "sector",
				"range": 48,
				"windup": 0.45,
				"recovery": 0.75,
				"damage_scale": 1.0,
				"radius": 48,
				"spread": 1.8,
				"warning_policy": "area"
			}
		],
		"params": {
			"role": "heavy",
			"spawn_waves": 2,
			"spawn_count": 2,
			"spawn_limit": 4,
			"spawn_radius": 70.0
		},
		"elite_rule_id": "",
		"description": "驮役最多开棺两次，每次落下一至两枚棺卵。棺卵两秒后孵出援军。",
		"counterplay": [
			"赶在卵边的圆环走完前打碎棺卵。",
			"先击败驮役，剩下的棺卵就不会孵化。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"E12": {
		"id": "E12",
		"name": "碑背石龟",
		"behavior_id": "E12",
		"rank": "heavy",
		"visual_id": "E12",
		"hp": 205,
		"damage": 44,
		"speed": 32,
		"radius": 28,
		"xp": 4,
		"body_height": 116,
		"attacks": [
			{
				"id": "stele_arc_1",
				"action": "slam",
				"shape": "sector",
				"range": 169.0,
				"radius": 169.0,
				"windup": 1.2,
				"recovery": 0.9,
				"damage_scale": 1.0,
				"spread": 1.7,
				"major": true,
				"warning_policy": "area",
				"secondary_pattern": {
					"kind": "ring",
					"count": 16,
					"speed": 145,
					"life": 5.0,
					"hit_radius": 4.5,
					"burst_count": 1,
					"burst_interval": 0.34,
					"angle_step": 0.1,
					"angle_offset": 0.0,
					"aim_each_burst": false,
					"bullet_style": "orb",
					"gap_width": 1.5,
					"gap_angle_offset": 1.24
				}
			},
			{
				"id": "stele_arc_2",
				"action": "slam",
				"shape": "sector",
				"range": 195.0,
				"radius": 195.0,
				"windup": 1.2,
				"recovery": 1.05,
				"damage_scale": 1.0,
				"spread": 1.5,
				"major": true,
				"warning_policy": "area",
				"secondary_pattern": {
					"kind": "ring",
					"count": 16,
					"speed": 145,
					"life": 5.0,
					"hit_radius": 4.5,
					"burst_count": 1,
					"burst_interval": 0.34,
					"angle_step": 0.1,
					"angle_offset": 0.0,
					"aim_each_burst": false,
					"bullet_style": "orb",
					"gap_width": 1.5,
					"gap_angle_offset": -1.24
				}
			},
			{
				"id": "pulse",
				"action": "pulse",
				"shape": "ring_gap",
				"range": 234.0,
				"windup": 1.4,
				"recovery": 1.2,
				"damage_scale": 1.0,
				"radius": 234.0,
				"gap_angle": 0.85,
				"gap_width": 1.4,
				"major": true,
				"warning_policy": "area",
				"secondary_pattern": {
					"kind": "ring",
					"count": 22,
					"speed": 145,
					"life": 5.0,
					"hit_radius": 4.5,
					"burst_count": 1,
					"burst_interval": 0.34,
					"angle_step": 0.1,
					"angle_offset": 0.0,
					"aim_each_burst": false,
					"bullet_style": "orb",
					"gap_width": 1.5,
					"gap_angle_offset": 0.85
				}
			}
		],
		"params": {
			"role": "heavy",
			"gap_width": 1.4
		},
		"elite_rule_id": "",
		"description": "石龟接连扫出两道弧，随后踏出一道缺口环。",
		"counterplay": [
			"看清弧线，避开扫击后再转向。",
			"从缺口穿过震环，随后飞出的环弹也会让出这条路。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"L00": {
		"id": "L00",
		"name": "先遣重卒",
		"behavior_id": "E01",
		"rank": "field_elite",
		"visual_id": "E01",
		"hp": 280,
		"damage": 44.0,
		"speed": 44,
		"radius": 24,
		"xp": 18,
		"body_height": 116,
		"attacks": [
			{
				"id": "swipe",
				"action": "swipe",
				"shape": "sector",
				"range": 85,
				"windup": 0.68,
				"recovery": 1.15,
				"damage_scale": 1.0,
				"radius": 85,
				"spread": 1.8,
				"warning_policy": "area"
			}
		],
		"params": {
			"role": "heavy"
		},
		"elite_rule_id": "",
		"description": "先遣重卒径直逼近，挥击比草甲鬼卒更远，收手也更慢。",
		"counterplay": [
			"等它扬臂，横移出扇面。",
			"趁它收手时还击，别让旁边的小卒围上来。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"L01": {
		"id": "L01",
		"name": "旌威督军",
		"behavior_id": "E07",
		"rank": "field_elite",
		"visual_id": "L01",
		"hp": 340,
		"damage": 48.4,
		"speed": 42,
		"radius": 26,
		"xp": 18,
		"body_height": 140,
		"attacks": [
			{
				"id": "command",
				"action": "command",
				"shape": "disc",
				"range": 300,
				"windup": 0.85,
				"recovery": 1.125,
				"damage_scale": 1.0,
				"count": 3,
				"duration": 3.0,
				"major": true,
				"warning_policy": "area"
			},
			{
				"id": "swipe",
				"action": "swipe",
				"shape": "sector",
				"range": 48,
				"windup": 0.45,
				"recovery": 0.75,
				"damage_scale": 1.0,
				"radius": 48,
				"spread": 1.8,
				"warning_policy": "area"
			}
		],
		"params": {
			"role": "heavy",
			"command_limit": 3,
			"command_duration": 3.0,
			"prefer_heavy": true
		},
		"elite_rule_id": "L01",
		"description": "督军优先催动重型部众，一次最多号令三名。",
		"counterplay": [
			"趁号令未落，把重型部众推出圈外。",
			"先打破督军的架势，打断这道号令。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"L02": {
		"id": "L02",
		"name": "织阵灯母",
		"behavior_id": "E05",
		"rank": "field_elite",
		"visual_id": "L02",
		"hp": 340,
		"damage": 44.0,
		"speed": 36,
		"radius": 26,
		"xp": 18,
		"body_height": 138,
		"attacks": [
			{
				"id": "fan",
				"action": "fan",
				"shape": "fan",
				"range": 820,
				"windup": 0.85,
				"recovery": 1.05,
				"damage_scale": 1.0,
				"count": 9,
				"spread": 2.0,
				"speed": 190,
				"life": 4.4,
				"major": true,
				"warning_policy": "aim",
				"bullet_style": "orb",
				"hit_radius": 4.0,
				"burst_count": 2,
				"burst_interval": 0.4,
				"angle_step": 0.0,
				"aim_each_burst": false
			}
		],
		"params": {
			"role": "heavy",
			"anchor_count": 2,
			"anchor_limit": 2
		},
		"elite_rule_id": "L02",
		"description": "灯母借两盏灯锚织出九道灯火，连射两轮。",
		"counterplay": [
			"每打掉一盏灯锚，两侧各少两道灯火。",
			"穿过弹缝打破灯母的架势，阻止下一轮齐射。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"L03": {
		"id": "L03",
		"name": "缚契盾魁",
		"behavior_id": "E04",
		"rank": "field_elite",
		"visual_id": "L03",
		"hp": 400,
		"damage": 48.4,
		"speed": 40,
		"radius": 28,
		"xp": 18,
		"body_height": 146,
		"attacks": [
			{
				"id": "swipe",
				"action": "swipe",
				"shape": "sector",
				"range": 65,
				"windup": 0.54,
				"recovery": 1.013,
				"damage_scale": 1.0,
				"radius": 65,
				"spread": 1.8,
				"warning_policy": "area"
			}
		],
		"params": {
			"role": "heavy",
			"shield_reduction": 0.4,
			"shield_arc": 1.8,
			"guard_duration": 2.6,
			"escort_id": "D01",
			"escort_count": 1,
			"tether_distance": 220.0,
			"link_reduction": 0.25,
			"link_duration": 5.0,
			"link_cooldown": 8.0
		},
		"elite_rule_id": "L03",
		"description": "盾魁与护卫连契时少受四分之一伤害。",
		"counterplay": [
			"击退护卫，把它和盾魁分开。",
			"打空盾魁的架势，连契和盾防都会解除。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"L04": {
		"id": "L04",
		"name": "孵棺驮役",
		"behavior_id": "E11",
		"rank": "field_elite",
		"visual_id": "L04",
		"hp": 420,
		"damage": 48.4,
		"speed": 30,
		"radius": 30,
		"xp": 18,
		"body_height": 150,
		"attacks": [
			{
				"id": "summon",
				"action": "summon",
				"shape": "disc",
				"range": 250,
				"windup": 1.105,
				"recovery": 1.2,
				"damage_scale": 1.0,
				"spawn_id": "D05",
				"spawn_count": 2,
				"limit": 4,
				"major": true,
				"warning_policy": "area"
			},
			{
				"id": "swipe",
				"action": "swipe",
				"shape": "sector",
				"range": 48,
				"windup": 0.45,
				"recovery": 0.75,
				"damage_scale": 1.0,
				"radius": 48,
				"spread": 1.8,
				"warning_policy": "area"
			}
		],
		"params": {
			"role": "heavy",
			"spawn_waves": 2,
			"spawn_count": 2,
			"spawn_limit": 4,
			"spawn_radius": 112.0
		},
		"elite_rule_id": "L04",
		"description": "孵棺驮役把棺卵分到更远的两侧，第二批换个方向落下。",
		"counterplay": [
			"先打碎退路上的棺卵。",
			"趁它开棺时破势，阻止这一批棺卵落地。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"L05": {
		"id": "L05",
		"name": "镜影复唱鬼",
		"behavior_id": "E10",
		"rank": "field_elite",
		"visual_id": "L05",
		"hp": 360,
		"damage": 48.4,
		"speed": 44,
		"radius": 26,
		"xp": 18,
		"body_height": 144,
		"attacks": [
			{
				"id": "hook",
				"action": "hook",
				"shape": "line",
				"range": 600,
				"windup": 0.95,
				"recovery": 1.2,
				"damage_scale": 1.0,
				"length": 560,
				"half_width": 36,
				"slow": 0.25,
				"duration": 1.6,
				"major": true,
				"warning_policy": "area",
				"secondary_pattern": {
					"kind": "fan",
					"count": 9,
					"speed": 180,
					"life": 5.0,
					"hit_radius": 4.5,
					"burst_count": 2,
					"burst_interval": 0.34,
					"angle_step": 0.1,
					"angle_offset": 0.0,
					"aim_each_burst": false,
					"bullet_style": "orb",
					"spread": 2.4
				}
			}
		],
		"params": {
			"role": "heavy",
			"echo_count": 1,
			"echo_delay": 1.0
		},
		"elite_rule_id": "L05",
		"description": "镜影挥钩后，原来的钩路会再亮一次，虚影随即补上一击。",
		"counterplay": [
			"绕过原来的钩路，等虚影出招再折返。",
			"趁虚影蓄势，从侧面打破本体的架势。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"L06": {
		"id": "L06",
		"name": "鸣雷行刑鬼",
		"behavior_id": "E09",
		"rank": "field_elite",
		"visual_id": "L06",
		"hp": 430,
		"damage": 52.8,
		"speed": 42,
		"radius": 28,
		"xp": 18,
		"body_height": 152,
		"attacks": [
			{
				"id": "slam",
				"action": "slam",
				"shape": "sector",
				"range": 143.0,
				"windup": 1.2,
				"recovery": 0.48,
				"damage_scale": 1.0,
				"radius": 143.0,
				"spread": 1.8,
				"major": true,
				"warning_policy": "area",
				"secondary_pattern": {
					"kind": "ring",
					"count": 16,
					"speed": 145,
					"life": 5.0,
					"hit_radius": 4.5,
					"burst_count": 1,
					"burst_interval": 0.34,
					"angle_step": 0.1,
					"angle_offset": 0.0,
					"aim_each_burst": false,
					"bullet_style": "orb",
					"gap_width": 1.5,
					"gap_angle_offset": -1.26
				}
			},
			{
				"id": "slam",
				"action": "slam",
				"shape": "sector",
				"range": 169.0,
				"windup": 1.0,
				"recovery": 1.55,
				"damage_scale": 1.0,
				"radius": 169.0,
				"spread": 1.6,
				"major": true,
				"warning_policy": "area",
				"secondary_pattern": {
					"kind": "ring",
					"count": 16,
					"speed": 145,
					"life": 5.0,
					"hit_radius": 4.5,
					"burst_count": 1,
					"burst_interval": 0.34,
					"angle_step": 0.1,
					"angle_offset": 0.0,
					"aim_each_burst": false,
					"bullet_style": "orb",
					"gap_width": 1.5,
					"gap_angle_offset": 1.26
				}
			}
		],
		"params": {
			"role": "heavy",
			"marker_limit": 2,
			"marker_delay": 1.2
		},
		"elite_rule_id": "L06",
		"description": "行刑鬼落槌后，会在你当时站的位置留下一道雷标。",
		"counterplay": [
			"落槌时把雷标引向空处，随即移开。",
			"等第二槌落下，避开雷标再回身反击。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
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
			]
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
			"role": "boss"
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
	},
	"D01": {
		"id": "D01",
		"name": "有限援军",
		"behavior_id": "E01",
		"rank": "ordinary",
		"visual_id": "D01",
		"hp": 26,
		"damage": 8,
		"speed": 92,
		"radius": 11,
		"xp": 0,
		"body_height": 40,
		"attacks": [
			{
				"id": "swipe",
				"action": "swipe",
				"shape": "sector",
				"range": 48,
				"windup": 0.45,
				"recovery": 0.7,
				"damage_scale": 1.0,
				"radius": 48,
				"spread": 1.8,
				"warning_policy": "area"
			}
		],
		"params": {
			"role": "derivative",
			"flank_bias": 0.59,
			"counts_for_threshold": false,
			"targetable": true
		},
		"elite_rule_id": "",
		"description": "援军从侧翼绕近，贴身挥击。召唤者倒下后，已出场的援军仍会作战。",
		"counterplay": [
			"先清侧面的援军，给自己留条退路。",
			"趁援军靠拢，用横扫一起打退。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"D03": {
		"id": "D03",
		"name": "灯锚",
		"behavior_id": "E05",
		"rank": "object",
		"visual_id": "D03",
		"hp": 65,
		"damage": 0,
		"speed": 0,
		"radius": 16,
		"xp": 0,
		"body_height": 46,
		"attacks": [],
		"params": {
			"role": "derivative",
			"counts_for_threshold": false,
			"targetable": true
		},
		"elite_rule_id": "",
		"description": "灯锚替灯母撑开扇形灯阵，打碎后，灯母下次齐射的范围就会缩小。",
		"counterplay": [
			"两轮之间打碎灯锚，下一轮就会少几道灯火。",
			"沿着空出的侧路贴近灯母。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"D05": {
		"id": "D05",
		"name": "待孵棺卵",
		"behavior_id": "E11",
		"rank": "object",
		"visual_id": "D05",
		"hp": 45,
		"damage": 0,
		"speed": 0,
		"radius": 17,
		"xp": 0,
		"body_height": 38,
		"attacks": [],
		"params": {
			"role": "derivative",
			"hatch_time": 2.0,
			"counts_for_threshold": false,
			"targetable": true
		},
		"elite_rule_id": "",
		"description": "圆环走完一圈，棺卵就会孵出一名援军。",
		"counterplay": [
			"在两秒内打碎棺卵。",
			"先击败驮役，未孵出的棺卵也会消失。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"B10_R": {
		"id": "B10_R",
		"name": "封库双禁卫·右锁",
		"behavior_id": "D",
		"rank": "proxy",
		"visual_id": "B10_R",
		"hp": 3200,
		"damage": 0,
		"speed": 0,
		"radius": 38,
		"xp": 0,
		"body_height": 170,
		"attacks": [
			{"id":"lock_right", "title":"右锁横封", "action":"slam", "shape":"union",
				"range":780,
				"windup":1.26, "recovery":1.65, "damage_scale":1.04,
				"major":true, "vfx":"formation", "length":640, "half_width":47},
			{"id":"right_cut", "title":"右锁回斩", "action":"swipe", "shape":"sector",
				"range":330,
				"windup":1.22, "recovery":1.35, "damage_scale":1.0,
				"major":true, "vfx":"cleave", "radius":330, "spread":2.1, "approach_speed":155, "aim_offset":0.46}
		],
		"params": {
			"role": "derivative",
			"counts_for_threshold": false,
			"targetable": true
		},
		"elite_rule_id": "",
		"description": "右锁接过左锁的攻势，横封去路，又能从另一侧挥刀。",
		"counterplay": [
			"看清横线，往上或往下让开。", "两卫共用一条生命，趁换手时就近攻击。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"M03_WAR": {
		"id": "M03_WAR",
		"name": "高顺·城壁铠魂",
		"behavior_id": "I",
		"rank": "proxy",
		"visual_id": "M03_WAR",
		"hp": 1,
		"damage": 0,
		"speed": 0,
		"radius": 0,
		"xp": 0,
		"body_height": 200,
		"attacks": [],
		"params": {
			"role": "derivative",
			"counts_for_threshold": false,
			"targetable": false
		},
		"elite_rule_id": "",
		"description": "高顺的协同战相，以列阵配合张辽；自身不能被锁定。",
		"counterplay": [
			"离开列阵预告的路线。",
			"趁协同结束后的共同回气攻击张辽。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	},
	"M04_WAR": {
		"id": "M04_WAR",
		"name": "陈宫·卷轴冥相",
		"behavior_id": "I",
		"rank": "proxy",
		"visual_id": "M04_WAR",
		"hp": 1,
		"damage": 0,
		"speed": 0,
		"radius": 0,
		"xp": 0,
		"body_height": 190,
		"attacks": [],
		"params": {
			"role": "derivative",
			"counts_for_threshold": false,
			"targetable": false
		},
		"elite_rule_id": "",
		"description": "陈宫的协同战相，以延迟阵区配合张辽；自身不能被锁定。",
		"counterplay": [
			"离开阵区预告的落点。",
			"趁协同结束后的共同回气攻击张辽。"
		],
		"palette": [
			"72694f",
			"c5ad79",
			"9a4838"
		]
	}
}

static func definition(id: String) -> Dictionary:
	var value: Dictionary = DEFINITIONS.get(id, {}).duplicate(true)
	var authored := BOSS_FORMS.forms(id)
	if not authored.is_empty():
		value.forms = authored
		value.attacks = authored[0].attacks.duplicate(true)
		value.params.phase_hp_fraction = 0.4
		value.params.transition_duration = 1.0
		value.params.phase_observation_duration = 0.65
		value.params.solo = id == "B18"
	return value

static func ordinary_ids() -> Array:
	return ["E01", "E02", "E03", "E04", "E05", "E06", "E07", "E08", "E09", "E10", "E11", "E12"]

static func elite_ids() -> Array:
	return ["L01", "L02", "L03", "L04", "L05", "L06"]

static func boss_ids() -> Array:
	return ["B01", "B02", "B03", "B04", "B05", "B06", "B07", "B08", "B09", "B10", "B11", "B12", "B13", "B14", "B15", "B16", "B17", "B18"]

static func derivative_ids() -> Array:
	return ["D01", "D03", "D05", "B10_R", "M03_WAR", "M04_WAR"]

## Structural contract used before constructing a body; fixtures may copy a real definition.
static func runtime_errors(value: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key in ["id", "behavior_id", "rank", "visual_id", "hp", "damage", "speed", "radius", "xp", "body_height", "attacks", "params"]:
		if not value.has(key): errors.append("missing " + key)
	if not errors.is_empty(): return errors
	if str(value.id).is_empty() or str(value.visual_id).is_empty(): errors.append("missing enemy identity")
	if float(value.hp) <= 0 or float(value.radius) < 0: errors.append("invalid body stats")
	if value.attacks.is_empty() and str(value.rank) not in ["object", "proxy"]: errors.append("no authored attacks")
	for action in value.attacks:
		for key in ["id", "action", "shape", "range", "windup", "recovery", "damage_scale"]:
			if not action.has(key): errors.append("attack missing " + key)
		if float(action.get("windup", 0)) <= 0 or float(action.get("recovery", 0)) <= 0: errors.append("invalid attack timing")
	return errors

static func validate() -> Array:
	var errors: Array = []
	var required := ["id", "name", "behavior_id", "rank", "visual_id", "hp", "damage", "speed", "radius", "xp", "body_height", "attacks", "params", "elite_rule_id", "description", "counterplay", "palette"]
	for id in DEFINITIONS:
		var value: Dictionary = DEFINITIONS[id]
		for error in runtime_errors(definition(id)): errors.append(id + ": " + error)
		for key in required:
			if not value.has(key): errors.append(id + ": missing " + key)
		if value.id != id: errors.append(id + ": identity mismatch")
		if value.hp <= 0 or value.radius < 0: errors.append(id + ": invalid body stats")
		if value.counterplay.size() != 2: errors.append(id + ": two counterplay entries required")
		for action in value.attacks:
			for key in ["id", "action", "shape", "range", "windup", "recovery", "damage_scale"]:
				if not action.has(key): errors.append(id + ": attack missing " + key)
			if action.windup <= 0 or action.recovery <= 0: errors.append(id + ": invalid timing")
	return errors
