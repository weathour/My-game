extends RefCounted
## White Gate ordinary. Base stats precede the encounter multiplier.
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
	}
}
