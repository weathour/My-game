extends RefCounted
## White Gate summons. Base stats precede the encounter multiplier.
const DEFINITIONS := {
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
			"targetable": true,
			"remove_with_owner": true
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
			"targetable": true,
			"remove_with_owner": true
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
