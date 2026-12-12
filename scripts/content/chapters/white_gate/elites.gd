extends RefCounted
## White Gate elites. Base stats precede the encounter multiplier.
const DEFINITIONS := {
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
	}
}
