extends RefCounted
## Authored whole-chapter encounters. Initial tuning, not a balance certification.
## Boss HP is absolute. enemy_hp scales ordinary/field elites; damage scales once.
const ENEMIES := preload("res://scripts/content/enemy_catalog.gd")
const ROUTE_ORDER := ["B01", "B02", "B04", "B05", "B03", "B06", "B07", "B08", "B09", "B10", "B11", "B12", "B13", "B14", "B15", "B16", "B17", "B18"]
const STAGES := {
	"B01": {
		# 荒道。路碑分列大路两侧，首战留下贯通的东西走廊。
		"arena_size": Vector2(3200, 1800),
		"arena_solids": [
			{"id":"stele_1", "kind":"stele", "a":Vector2(1130, 865), "b":Vector2(1130, 865), "radius":42.0},
			{"id":"stele_2", "kind":"stele", "a":Vector2(2010, 1000), "b":Vector2(2010, 1000), "radius":42.0},
			{"id":"cart_3", "kind":"cart", "a":Vector2(1615, 380), "b":Vector2(1705, 380), "radius":39.0}
		],
		"arena_props": [
			{"id":"oil_1", "kind":"oil_jar", "position":Vector2(1330, 677), "radius":23.0, "hp":65.0},
			{"id":"ghost_2", "kind":"ghost_lantern", "position":Vector2(1790, 1190), "radius":19.0, "hp":38.0}
		],
		"boss_time": 65.0,
		"boss_kills": 90,
		"bonus_time": 105.0,
		"spawn_interval": 0.78,
		"enemy_cap": 58,
		"boss_hp": 550.0,
		"boss_name": "荒道鬼校·空面碑甲",
		"seed": 1701,
		"enemy_hp": 1,
		"enemy_damage": 1.0,
		"boss_definition": "B01",
		"field_elites": [
			"L00",
			"L00"
		],
		"action_budget": {
			"major": 3,
			"melee": 6
		},
		"derivative_cap": 6,
		"boss_derivative_cap": 4,
		"role_caps": {
			"support": 1,
			"heavy": 2,
			"ranged": 5
		},
		"waves": [
			{
				"at": 0.0,
				"count": 4,
				"cycle": [
					"E01",
					"E01",
					"E01"
				],
				"interval": 0.78,
				"formation": "surround",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			},
			{
				"at": 28.0,
				"interval": 0.72,
				"count": 5,
				"cycle": [
					"E01",
					"E01",
					"E01",
					"E01",
					"E01",
					"E01",
					"E01",
					"E01",
					"E01"
				],
				"formation": "flank",
				"spawn_radius": 620,
				"formation_spread": 1.25,
				"intercept_lead": 1.0
			},
			{
				"at": 58.0,
				"interval": 0.66,
				"count": 5,
				"cycle": [
					"E01",
					"E01",
					"E01",
					"E01",
					"E01",
					"E01",
					"E01",
					"E01",
					"E01"
				],
				"formation": "intercept",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			}
		],
		"boss_min_time": 28.0
	},
	"B02": {
		# 旧街。灯龛沿街错落，西侧空出近身绕行的余地。
		"arena_size": Vector2(3200, 1800),
		"arena_solids": [
			{"id":"stone_lantern_1", "kind":"stone_lantern", "a":Vector2(1140, 925), "b":Vector2(1140, 925), "radius":40.0},
			{"id":"stone_lantern_2", "kind":"stone_lantern", "a":Vector2(1850, 475), "b":Vector2(1850, 475), "radius":40.0},
			{"id":"cart_3", "kind":"cart", "a":Vector2(1995, 970), "b":Vector2(2085, 970), "radius":39.0},
			{"id":"stone_lantern_4", "kind":"stone_lantern", "a":Vector2(1500, 1480), "b":Vector2(1500, 1480), "radius":40.0}
		],
		"arena_props": [
			{"id":"oil_1", "kind":"oil_jar", "position":Vector2(1390, 1200), "radius":23.0, "hp":65.0},
			{"id":"ghost_2", "kind":"ghost_lantern", "position":Vector2(1840, 690), "radius":19.0, "hp":38.0},
			{"id":"oil_3", "kind":"oil_jar", "position":Vector2(825, 885), "radius":23.0, "hp":65.0}
		],
		"boss_time": 80.0,
		"boss_kills": 122,
		"bonus_time": 120.0,
		"spawn_interval": 0.768,
		"enemy_cap": 60,
		"boss_hp": 900.0,
		"boss_name": "守街尸将·檐面巡将",
		"seed": 1702,
		"enemy_hp": 1.05,
		"enemy_damage": 1.047,
		"boss_definition": "B02",
		"field_elites": [
			"L01",
			"L01"
		],
		"action_budget": {
			"major": 3,
			"melee": 6
		},
		"derivative_cap": 6,
		"boss_derivative_cap": 4,
		"role_caps": {
			"support": 1,
			"heavy": 2,
			"ranged": 5
		},
		"waves": [
			{
				"at": 0.0,
				"count": 4,
				"cycle": [
					"E01",
					"E01",
					"E01",
					"E01",
					"E01",
					"E01",
					"E01",
					"E01",
					"E02"
				],
				"interval": 0.768,
				"formation": "surround",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			},
			{
				"at": 28.0,
				"interval": 0.708,
				"count": 5,
				"cycle": [
					"E01",
					"E01",
					"E01",
					"E01",
					"E01",
					"E02",
					"E01",
					"E01",
					"E01",
					"E01",
					"E01",
					"E01"
				],
				"formation": "flank",
				"spawn_radius": 620,
				"formation_spread": 1.25,
				"intercept_lead": 1.0
			},
			{
				"at": 58.0,
				"interval": 0.648,
				"count": 5,
				"cycle": [
					"E01",
					"E01",
					"E01",
					"E01",
					"E01",
					"E02",
					"E01",
					"E01",
					"E01",
					"E01",
					"E01",
					"E01"
				],
				"formation": "intercept",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			}
		],
		"boss_min_time": 29.0
	},
	"B04": {
		# 运粮道。歪斜的车队与断开的车辙。
		"arena_size": Vector2(3200, 1800),
		"arena_solids": [
			{"id":"cart_1", "kind":"cart", "a":Vector2(765, 830), "b":Vector2(855, 830), "radius":39.0},
			{"id":"grain_2", "kind":"grain", "a":Vector2(1190, 965), "b":Vector2(1250, 965), "radius":37.0},
			{"id":"cart_3", "kind":"cart", "a":Vector2(1615, 410), "b":Vector2(1705, 410), "radius":39.0},
			{"id":"cart_4", "kind":"cart", "a":Vector2(1995, 880), "b":Vector2(2085, 880), "radius":39.0},
			{"id":"grain_5", "kind":"grain", "a":Vector2(2360, 1060), "b":Vector2(2420, 1060), "radius":37.0}
		],
		"arena_props": [
			{"id":"oil_1", "kind":"oil_jar", "position":Vector2(1010, 990), "radius":23.0, "hp":65.0},
			{"id":"oil_2", "kind":"oil_jar", "position":Vector2(1840, 700), "radius":23.0, "hp":65.0},
			{"id":"ghost_3", "kind":"ghost_lantern", "position":Vector2(1620, 1230), "radius":19.0, "hp":38.0}
		],
		"boss_time": 85.0,
		"boss_kills": 141,
		"bonus_time": 130.0,
		"spawn_interval": 0.744,
		"enemy_cap": 64,
		"boss_hp": 1250.0,
		"boss_name": "押粮鬼尉·轭骨牛督",
		"seed": 1704,
		"enemy_hp": 1.2,
		"enemy_damage": 1.094,
		"boss_definition": "B04",
		"field_elites": [
			"L01",
			"L05"
		],
		"action_budget": {
			"major": 3,
			"melee": 6
		},
		"derivative_cap": 6,
		"boss_derivative_cap": 4,
		"role_caps": {
			"support": 1,
			"heavy": 2,
			"ranged": 5
		},
		"waves": [
			{
				"at": 0.0,
				"count": 4,
				"cycle": [
					"E01",
					"E01",
					"E03",
					"E01",
					"E01",
					"E03",
					"E01",
					"E01",
					"E01"
				],
				"interval": 0.744,
				"formation": "surround",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			},
			{
				"at": 28.0,
				"interval": 0.684,
				"count": 5,
				"cycle": [
					"E01",
					"E01",
					"E04",
					"E04",
					"E01",
					"E01",
					"E01",
					"E01",
					"E03",
					"E01",
					"E01",
					"E02"
				],
				"formation": "flank",
				"spawn_radius": 620,
				"formation_spread": 1.25,
				"intercept_lead": 1.0
			},
			{
				"at": 58.0,
				"interval": 0.624,
				"count": 5,
				"cycle": [
					"E01",
					"E01",
					"E04",
					"E04",
					"E01",
					"E01",
					"E01",
					"E01",
					"E03",
					"E01",
					"E01",
					"E02"
				],
				"formation": "intercept",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			}
		],
		"boss_min_time": 31.0
	},
	"B05": {
		# 冥市。冷灯连成两弯月牙。
		"arena_size": Vector2(3200, 1800),
		"arena_solids": [
			{"id":"stone_lantern_1", "kind":"stone_lantern", "a":Vector2(965, 875), "b":Vector2(965, 875), "radius":40.0},
			{"id":"stone_lantern_2", "kind":"stone_lantern", "a":Vector2(1250, 480), "b":Vector2(1250, 480), "radius":40.0},
			{"id":"stone_lantern_3", "kind":"stone_lantern", "a":Vector2(1750, 360), "b":Vector2(1750, 360), "radius":40.0},
			{"id":"stone_lantern_4", "kind":"stone_lantern", "a":Vector2(2210, 830), "b":Vector2(2210, 830), "radius":40.0},
			{"id":"stone_lantern_5", "kind":"stone_lantern", "a":Vector2(1860, 1350), "b":Vector2(1860, 1350), "radius":40.0}
		],
		"arena_props": [
			{"id":"oil_1", "kind":"oil_jar", "position":Vector2(1880, 980), "radius":23.0, "hp":65.0},
			{"id":"ghost_2", "kind":"ghost_lantern", "position":Vector2(1180, 980), "radius":19.0, "hp":38.0},
			{"id":"ghost_3", "kind":"ghost_lantern", "position":Vector2(1600, 1280), "radius":19.0, "hp":38.0},
			{"id":"ghost_4", "kind":"ghost_lantern", "position":Vector2(1640, 560), "radius":19.0, "hp":38.0}
		],
		"boss_time": 90.0,
		"boss_kills": 115,
		"bonus_time": 140.0,
		"spawn_interval": 0.732,
		"enemy_cap": 66,
		"boss_hp": 1150.0,
		"boss_name": "冥灯术士·悬灯道人",
		"seed": 1705,
		"enemy_hp": 1.2,
		"enemy_damage": 1.141,
		"boss_definition": "B05",
		"field_elites": [
			"L05",
			"L01"
		],
		"action_budget": {
			"major": 3,
			"melee": 6
		},
		"derivative_cap": 6,
		"boss_derivative_cap": 4,
		"role_caps": {
			"support": 1,
			"heavy": 2,
			"ranged": 5
		},
		"waves": [
			{
				"at": 0.0,
				"count": 4,
				"cycle": [
					"E01",
					"E01",
					"E04",
					"E01",
					"E01",
					"E04",
					"E01",
					"E01",
					"E05"
				],
				"interval": 0.732,
				"formation": "surround",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			},
			{
				"at": 28.0,
				"interval": 0.672,
				"count": 5,
				"cycle": [
					"E01",
					"E01",
					"E05",
					"E05",
					"E01",
					"E01",
					"E01",
					"E01",
					"E06",
					"E01",
					"E01",
					"E04"
				],
				"formation": "flank",
				"spawn_radius": 620,
				"formation_spread": 1.25,
				"intercept_lead": 1.0
			},
			{
				"at": 58.0,
				"interval": 0.612,
				"count": 5,
				"cycle": [
					"E01",
					"E01",
					"E05",
					"E05",
					"E01",
					"E01",
					"E01",
					"E01",
					"E06",
					"E01",
					"E01",
					"E04"
				],
				"formation": "intercept",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			}
		],
		"boss_min_time": 32.0
	},
	"B03": {
		# 匪寨。两列寨栅夹住粮堆，阵门内可借火破围。
		"arena_size": Vector2(3200, 1800),
		"arena_solids": [
			{"id":"palisade_1", "kind":"palisade", "a":Vector2(1028, 810), "b":Vector2(1132, 810), "radius":32.0},
			{"id":"palisade_2", "kind":"palisade", "a":Vector2(2058, 960), "b":Vector2(2162, 960), "radius":32.0},
			{"id":"grain_3", "kind":"grain", "a":Vector2(1320, 430), "b":Vector2(1380, 430), "radius":37.0},
			{"id":"grain_4", "kind":"grain", "a":Vector2(1830, 1370), "b":Vector2(1890, 1370), "radius":37.0},
			{"id":"palisade_5", "kind":"palisade", "a":Vector2(648, 1120), "b":Vector2(752, 1120), "radius":32.0}
		],
		"arena_props": [
			{"id":"oil_1", "kind":"oil_jar", "position":Vector2(1250, 970), "radius":23.0, "hp":65.0},
			{"id":"oil_2", "kind":"oil_jar", "position":Vector2(2030, 755), "radius":23.0, "hp":65.0},
			{"id":"ghost_3", "kind":"ghost_lantern", "position":Vector2(1490, 570), "radius":19.0, "hp":38.0}
		],
		"boss_time": 100.0,
		"boss_kills": 173,
		"bonus_time": 150.0,
		"spawn_interval": 0.756,
		"enemy_cap": 62,
		"boss_hp": 1750.0,
		"boss_name": "盘寨鬼魁·三面裂旗魁",
		"seed": 1703,
		"enemy_hp": 1.35,
		"enemy_damage": 1.188,
		"boss_definition": "B03",
		"field_elites": [
			"L05",
			"L01"
		],
		"action_budget": {
			"major": 3,
			"melee": 6
		},
		"derivative_cap": 6,
		"boss_derivative_cap": 4,
		"role_caps": {
			"support": 1,
			"heavy": 2,
			"ranged": 5
		},
		"waves": [
			{
				"at": 0.0,
				"count": 4,
				"cycle": [
					"E01",
					"E01",
					"E03",
					"E01",
					"E01",
					"E03",
					"E01",
					"E01",
					"E04",
					"E01",
					"E01",
					"E02"
				],
				"interval": 0.756,
				"formation": "surround",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			},
			{
				"at": 28.0,
				"interval": 0.696,
				"count": 5,
				"cycle": [
					"E01",
					"E01",
					"E06",
					"E06",
					"E01",
					"E01",
					"E01",
					"E01",
					"E03",
					"E01",
					"E01",
					"E04"
				],
				"formation": "flank",
				"spawn_radius": 620,
				"formation_spread": 1.25,
				"intercept_lead": 1.0
			},
			{
				"at": 58.0,
				"interval": 0.636,
				"count": 5,
				"cycle": [
					"E01",
					"E01",
					"E06",
					"E06",
					"E01",
					"E01",
					"E01",
					"E01",
					"E03",
					"E01",
					"E01",
					"E04"
				],
				"formation": "intercept",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			}
		],
		"boss_min_time": 30.0
	},
	"B06": {
		# 兵冢。墓碑错位，西侧残碑留有绕行缺口。
		"arena_size": Vector2(3200, 1800),
		"arena_solids": [
			{"id":"stele_1", "kind":"stele", "a":Vector2(1130, 975), "b":Vector2(1130, 975), "radius":42.0},
			{"id":"stele_2", "kind":"stele", "a":Vector2(1410, 520), "b":Vector2(1410, 520), "radius":42.0},
			{"id":"stele_3", "kind":"stele", "a":Vector2(1830, 425), "b":Vector2(1830, 425), "radius":42.0},
			{"id":"stele_4", "kind":"stele", "a":Vector2(2110, 990), "b":Vector2(2110, 990), "radius":42.0},
			{"id":"stele_5", "kind":"stele", "a":Vector2(1450, 1410), "b":Vector2(1450, 1410), "radius":42.0},
			{"id":"stele_6", "kind":"stele", "a":Vector2(740, 800), "b":Vector2(740, 800), "radius":42.0}
		],
		"arena_props": [
			{"id":"ghost_1", "kind":"ghost_lantern", "position":Vector2(1780, 1130), "radius":19.0, "hp":38.0},
			{"id":"ghost_2", "kind":"ghost_lantern", "position":Vector2(1260, 735), "radius":19.0, "hp":38.0},
			{"id":"oil_3", "kind":"oil_jar", "position":Vector2(1920, 815), "radius":23.0, "hp":65.0}
		],
		"boss_time": 105.0,
		"boss_kills": 154,
		"bonus_time": 160.0,
		"spawn_interval": 0.72,
		"enemy_cap": 68,
		"boss_hp": 2150.0,
		"boss_name": "荒祠镇将·祠脊石兽",
		"seed": 1706,
		"enemy_hp": 1.5,
		"enemy_damage": 1.235,
		"boss_definition": "B06",
		"field_elites": [
			"L01",
			"L05"
		],
		"action_budget": {
			"major": 3,
			"melee": 6
		},
		"derivative_cap": 6,
		"boss_derivative_cap": 4,
		"role_caps": {
			"support": 1,
			"heavy": 2,
			"ranged": 5
		},
		"waves": [
			{
				"at": 0.0,
				"count": 4,
				"cycle": [
					"E01",
					"E01",
					"E04",
					"E04",
					"E01",
					"E02",
					"E01",
					"E01",
					"E03"
				],
				"interval": 0.72,
				"formation": "surround",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			},
			{
				"at": 28.0,
				"interval": 0.66,
				"count": 5,
				"cycle": [
					"E01",
					"E01",
					"E05",
					"E05",
					"E01",
					"E01",
					"E01",
					"E01",
					"E06",
					"E01",
					"E01",
					"E04"
				],
				"formation": "flank",
				"spawn_radius": 620,
				"formation_spread": 1.25,
				"intercept_lead": 1.0
			},
			{
				"at": 58.0,
				"interval": 0.6,
				"count": 5,
				"cycle": [
					"E01",
					"E01",
					"E05",
					"E05",
					"E01",
					"E01",
					"E01",
					"E01",
					"E06",
					"E01",
					"E01",
					"E04"
				],
				"formation": "intercept",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			}
		],
		"boss_min_time": 33.0
	},
	"B07": {
		# 官署。前庭双灯与两道拒马。
		"arena_size": Vector2(3200, 1800),
		"arena_solids": [
			{"id":"stone_lantern_1", "kind":"stone_lantern", "a":Vector2(1200, 895), "b":Vector2(1200, 895), "radius":40.0},
			{"id":"stone_lantern_2", "kind":"stone_lantern", "a":Vector2(2000, 895), "b":Vector2(2000, 895), "radius":40.0},
			{"id":"palisade_3", "kind":"palisade", "a":Vector2(1378, 405), "b":Vector2(1482, 405), "radius":32.0},
			{"id":"palisade_4", "kind":"palisade", "a":Vector2(1718, 405), "b":Vector2(1822, 405), "radius":32.0},
			{"id":"stele_5", "kind":"stele", "a":Vector2(1600, 1470), "b":Vector2(1600, 1470), "radius":42.0}
		],
		"arena_props": [
			{"id":"oil_1", "kind":"oil_jar", "position":Vector2(1310, 1100), "radius":23.0, "hp":65.0},
			{"id":"oil_2", "kind":"oil_jar", "position":Vector2(1900, 1100), "radius":23.0, "hp":65.0},
			{"id":"ghost_3", "kind":"ghost_lantern", "position":Vector2(1600, 595), "radius":19.0, "hp":38.0}
		],
		"boss_time": 95.0,
		"boss_kills": 144,
		"bonus_time": 175.0,
		"spawn_interval": 0.708,
		"enemy_cap": 70,
		"boss_hp": 2400.0,
		"boss_name": "官署号令者·悬印司令",
		"seed": 1707,
		"enemy_hp": 1.55,
		"enemy_damage": 1.282,
		"boss_definition": "B07",
		"field_elites": [
			"L03",
			"L06"
		],
		"action_budget": {
			"major": 4,
			"melee": 8
		},
		"derivative_cap": 6,
		"boss_derivative_cap": 4,
		"role_caps": {
			"support": 1,
			"heavy": 3,
			"ranged": 7
		},
		"waves": [
			{
				"at": 0.0,
				"count": 5,
				"cycle": [
					"E01",
					"E01",
					"E07",
					"E01",
					"E01",
					"E07",
					"E01",
					"E01",
					"E04",
					"E01",
					"E01",
					"E02"
				],
				"interval": 0.708,
				"formation": "surround",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			},
			{
				"at": 34.0,
				"interval": 0.648,
				"count": 6,
				"cycle": [
					"E01",
					"E01",
					"E09",
					"E09",
					"E01",
					"E01",
					"E01",
					"E01",
					"E03",
					"E01",
					"E01",
					"E07"
				],
				"formation": "flank",
				"spawn_radius": 620,
				"formation_spread": 1.25,
				"intercept_lead": 1.0
			},
			{
				"at": 58.0,
				"interval": 0.588,
				"count": 6,
				"cycle": [
					"E01",
					"E01",
					"E09",
					"E09",
					"E01",
					"E01",
					"E01",
					"E01",
					"E03",
					"E01",
					"E01",
					"E07"
				],
				"formation": "intercept",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			}
		],
		"boss_min_time": 34.0
	},
	"B08": {
		# 水门。两对绞盘各守一道水闸。
		"arena_size": Vector2(3200, 1800),
		"arena_solids": [
			{"id":"capstan_1", "kind":"capstan", "a":Vector2(1080, 795), "b":Vector2(1080, 795), "radius":44.0},
			{"id":"capstan_2", "kind":"capstan", "a":Vector2(1080, 1035), "b":Vector2(1080, 1035), "radius":44.0},
			{"id":"capstan_3", "kind":"capstan", "a":Vector2(2120, 805), "b":Vector2(2120, 805), "radius":44.0},
			{"id":"capstan_4", "kind":"capstan", "a":Vector2(2120, 1045), "b":Vector2(2120, 1045), "radius":44.0},
			{"id":"cart_5", "kind":"cart", "a":Vector2(1645, 385), "b":Vector2(1735, 385), "radius":39.0}
		],
		"arena_props": [
			{"id":"oil_1", "kind":"oil_jar", "position":Vector2(1300, 915), "radius":23.0, "hp":65.0},
			{"id":"oil_2", "kind":"oil_jar", "position":Vector2(1920, 875), "radius":23.0, "hp":65.0},
			{"id":"ghost_3", "kind":"ghost_lantern", "position":Vector2(1590, 1220), "radius":19.0, "hp":38.0}
		],
		"boss_time": 100.0,
		"boss_kills": 154,
		"bonus_time": 180.0,
		"spawn_interval": 0.696,
		"enemy_cap": 72,
		"boss_hp": 2700.0,
		"boss_name": "水门冲将·闸齿鳄首",
		"seed": 1708,
		"enemy_hp": 1.65,
		"enemy_damage": 1.329,
		"boss_definition": "B08",
		"field_elites": [
			"L06",
			"L03"
		],
		"action_budget": {
			"major": 4,
			"melee": 8
		},
		"derivative_cap": 6,
		"boss_derivative_cap": 4,
		"role_caps": {
			"support": 1,
			"heavy": 3,
			"ranged": 7
		},
		"waves": [
			{
				"at": 0.0,
				"count": 5,
				"cycle": [
					"E01",
					"E01",
					"E03",
					"E03",
					"E01",
					"E04",
					"E01",
					"E01",
					"E02"
				],
				"interval": 0.696,
				"formation": "surround",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			},
			{
				"at": 34.0,
				"interval": 0.636,
				"count": 6,
				"cycle": [
					"E01",
					"E01",
					"E10",
					"E10",
					"E01",
					"E01",
					"E01",
					"E01",
					"E07",
					"E01",
					"E01",
					"E03"
				],
				"formation": "flank",
				"spawn_radius": 620,
				"formation_spread": 1.25,
				"intercept_lead": 1.0
			},
			{
				"at": 58.0,
				"interval": 0.576,
				"count": 6,
				"cycle": [
					"E01",
					"E01",
					"E10",
					"E10",
					"E01",
					"E01",
					"E01",
					"E01",
					"E07",
					"E01",
					"E01",
					"E03"
				],
				"formation": "intercept",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			}
		],
		"boss_min_time": 35.0
	},
	"B09": {
		# 军械库。层层矮栅与火油。
		"arena_size": Vector2(3200, 1800),
		"arena_solids": [
			{"id":"palisade_1", "kind":"palisade", "a":Vector2(1138, 890), "b":Vector2(1242, 890), "radius":32.0},
			{"id":"palisade_2", "kind":"palisade", "a":Vector2(1968, 900), "b":Vector2(2072, 900), "radius":32.0},
			{"id":"cart_3", "kind":"cart", "a":Vector2(1335, 410), "b":Vector2(1425, 410), "radius":39.0},
			{"id":"cart_4", "kind":"cart", "a":Vector2(1805, 1390), "b":Vector2(1895, 1390), "radius":39.0},
			{"id":"palisade_5", "kind":"palisade", "a":Vector2(718, 1110), "b":Vector2(822, 1110), "radius":32.0},
			{"id":"palisade_6", "kind":"palisade", "a":Vector2(2388, 710), "b":Vector2(2492, 710), "radius":32.0}
		],
		"arena_props": [
			{"id":"oil_1", "kind":"oil_jar", "position":Vector2(1310, 720), "radius":23.0, "hp":65.0},
			{"id":"oil_2", "kind":"oil_jar", "position":Vector2(1850, 700), "radius":23.0, "hp":65.0},
			{"id":"oil_3", "kind":"oil_jar", "position":Vector2(1520, 1320), "radius":23.0, "hp":65.0},
			{"id":"ghost_4", "kind":"ghost_lantern", "position":Vector2(2130, 1100), "radius":19.0, "hp":38.0}
		],
		"boss_time": 100.0,
		"boss_kills": 154,
		"bonus_time": 180.0,
		"spawn_interval": 0.684,
		"enemy_cap": 74,
		"boss_hp": 2850.0,
		"boss_name": "军械库将·炉腹铁鬼",
		"seed": 1709,
		"enemy_hp": 1.65,
		"enemy_damage": 1.376,
		"boss_definition": "B09",
		"field_elites": [
			"L03",
			"L06"
		],
		"action_budget": {
			"major": 4,
			"melee": 8
		},
		"derivative_cap": 6,
		"boss_derivative_cap": 4,
		"role_caps": {
			"support": 1,
			"heavy": 3,
			"ranged": 7
		},
		"waves": [
			{
				"at": 0.0,
				"count": 5,
				"cycle": [
					"E01",
					"E01",
					"E09",
					"E09",
					"E01",
					"E01",
					"E01",
					"E01",
					"E04"
				],
				"interval": 0.684,
				"formation": "surround",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			},
			{
				"at": 34.0,
				"interval": 0.624,
				"count": 6,
				"cycle": [
					"E01",
					"E01",
					"E10",
					"E10",
					"E01",
					"E02",
					"E01",
					"E01",
					"E07",
					"E01",
					"E01",
					"E01"
				],
				"formation": "flank",
				"spawn_radius": 620,
				"formation_spread": 1.25,
				"intercept_lead": 1.0
			},
			{
				"at": 58.0,
				"interval": 0.564,
				"count": 6,
				"cycle": [
					"E01",
					"E01",
					"E10",
					"E10",
					"E01",
					"E02",
					"E01",
					"E01",
					"E07",
					"E01",
					"E01",
					"E01"
				],
				"formation": "intercept",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			}
		],
		"boss_min_time": 36.0
	},
	"B10": {
		# 封库。双狮碑之间留出左右锁换位的中庭。
		"arena_size": Vector2(3200, 1800),
		"arena_solids": [
			{"id":"stele_1", "kind":"stele", "a":Vector2(985, 925), "b":Vector2(985, 925), "radius":42.0},
			{"id":"stele_2", "kind":"stele", "a":Vector2(2215, 925), "b":Vector2(2215, 925), "radius":42.0},
			{"id":"palisade_3", "kind":"palisade", "a":Vector2(1358, 425), "b":Vector2(1462, 425), "radius":32.0},
			{"id":"palisade_4", "kind":"palisade", "a":Vector2(1738, 425), "b":Vector2(1842, 425), "radius":32.0},
			{"id":"palisade_5", "kind":"palisade", "a":Vector2(1358, 1375), "b":Vector2(1462, 1375), "radius":32.0},
			{"id":"palisade_6", "kind":"palisade", "a":Vector2(1738, 1375), "b":Vector2(1842, 1375), "radius":32.0}
		],
		"arena_props": [
			{"id":"oil_1", "kind":"oil_jar", "position":Vector2(1250, 890), "radius":23.0, "hp":65.0},
			{"id":"oil_2", "kind":"oil_jar", "position":Vector2(1950, 890), "radius":23.0, "hp":65.0},
			{"id":"ghost_3", "kind":"ghost_lantern", "position":Vector2(1600, 590), "radius":19.0, "hp":38.0},
			{"id":"ghost_4", "kind":"ghost_lantern", "position":Vector2(1600, 1210), "radius":19.0, "hp":38.0}
		],
		"boss_time": 110.0,
		"boss_kills": 173,
		"bonus_time": 195.0,
		"spawn_interval": 0.672,
		"enemy_cap": 76,
		"boss_hp": 3200.0,
		"boss_name": "封库双禁卫·左锁",
		"seed": 1710,
		"enemy_hp": 1.75,
		"enemy_damage": 1.424,
		"boss_definition": "B10",
		"field_elites": [
			"L06",
			"L03"
		],
		"action_budget": {
			"major": 4,
			"melee": 8
		},
		"derivative_cap": 6,
		"boss_derivative_cap": 4,
		"role_caps": {
			"support": 1,
			"heavy": 3,
			"ranged": 7
		},
		"waves": [
			{
				"at": 0.0,
				"count": 5,
				"cycle": [
					"E01",
					"E01",
					"E09",
					"E09",
					"E01",
					"E04",
					"E01",
					"E01",
					"E02"
				],
				"interval": 0.672,
				"formation": "surround",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			},
			{
				"at": 34.0,
				"interval": 0.612,
				"count": 6,
				"cycle": [
					"E01",
					"E01",
					"E10",
					"E10",
					"E01",
					"E01",
					"E01",
					"E01",
					"E07",
					"E01",
					"E01",
					"E03"
				],
				"formation": "flank",
				"spawn_radius": 620,
				"formation_spread": 1.25,
				"intercept_lead": 1.0
			},
			{
				"at": 58.0,
				"interval": 0.552,
				"count": 6,
				"cycle": [
					"E01",
					"E01",
					"E10",
					"E10",
					"E01",
					"E01",
					"E01",
					"E01",
					"E07",
					"E01",
					"E01",
					"E03"
				],
				"formation": "intercept",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			}
		],
		"boss_min_time": 37.0
	},
	"B11": {
		# 旧城。巷口散着弃车，交替形成掩体。
		"arena_size": Vector2(3200, 1800),
		"arena_solids": [
			{"id":"cart_1", "kind":"cart", "a":Vector2(1075, 955), "b":Vector2(1165, 955), "radius":39.0},
			{"id":"stone_lantern_2", "kind":"stone_lantern", "a":Vector2(1570, 500), "b":Vector2(1570, 500), "radius":40.0},
			{"id":"cart_3", "kind":"cart", "a":Vector2(2015, 810), "b":Vector2(2105, 810), "radius":39.0},
			{"id":"stone_lantern_4", "kind":"stone_lantern", "a":Vector2(1740, 1390), "b":Vector2(1740, 1390), "radius":40.0},
			{"id":"cart_5", "kind":"cart", "a":Vector2(680, 725), "b":Vector2(770, 725), "radius":39.0},
			{"id":"cart_6", "kind":"cart", "a":Vector2(2445, 1070), "b":Vector2(2535, 1070), "radius":39.0}
		],
		"arena_props": [
			{"id":"oil_1", "kind":"oil_jar", "position":Vector2(1330, 765), "radius":23.0, "hp":65.0},
			{"id":"oil_2", "kind":"oil_jar", "position":Vector2(2125, 1050), "radius":23.0, "hp":65.0},
			{"id":"ghost_3", "kind":"ghost_lantern", "position":Vector2(1510, 1200), "radius":19.0, "hp":38.0},
			{"id":"ghost_4", "kind":"ghost_lantern", "position":Vector2(2400, 600), "radius":19.0, "hp":38.0}
		],
		"boss_time": 100.0,
		"boss_kills": 154,
		"bonus_time": 185.0,
		"spawn_interval": 0.66,
		"enemy_cap": 78,
		"boss_hp": 3150.0,
		"boss_name": "巡城灯师·伞眼灯灵",
		"seed": 1711,
		"enemy_hp": 1.8,
		"enemy_damage": 1.471,
		"boss_definition": "B11",
		"field_elites": [
			"L02",
			"L03"
		],
		"action_budget": {
			"major": 4,
			"melee": 8
		},
		"derivative_cap": 6,
		"boss_derivative_cap": 4,
		"role_caps": {
			"support": 1,
			"heavy": 3,
			"ranged": 7
		},
		"waves": [
			{
				"at": 0.0,
				"count": 5,
				"cycle": [
					"E01",
					"E01",
					"E08",
					"E01",
					"E01",
					"E08",
					"E01",
					"E01",
					"E05",
					"E01",
					"E01",
					"E04"
				],
				"interval": 0.66,
				"formation": "surround",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			},
			{
				"at": 34.0,
				"interval": 0.6,
				"count": 6,
				"cycle": [
					"E01",
					"E01",
					"E10",
					"E10",
					"E01",
					"E02",
					"E01",
					"E01",
					"E08",
					"E01",
					"E01",
					"E01"
				],
				"formation": "flank",
				"spawn_radius": 620,
				"formation_spread": 1.25,
				"intercept_lead": 1.0
			},
			{
				"at": 58.0,
				"interval": 0.54,
				"count": 6,
				"cycle": [
					"E01",
					"E01",
					"E10",
					"E10",
					"E01",
					"E02",
					"E01",
					"E01",
					"E08",
					"E01",
					"E01",
					"E01"
				],
				"formation": "intercept",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			}
		],
		"boss_min_time": 38.0
	},
	"B12": {
		"arena_size": Vector2(2600, 1160),
		"arena_solids": [
			{"id":"cart_west", "kind":"cart", "a":Vector2(425, 320), "b":Vector2(505, 320), "radius":38.0},
			{"id":"lamp_north", "kind":"stone_lantern", "a":Vector2(1040, 255), "b":Vector2(1040, 255), "radius":42.0},
			{"id":"cart_east", "kind":"cart", "a":Vector2(1720, 270), "b":Vector2(1800, 270), "radius":40.0},
			{"id":"lamp_east", "kind":"stone_lantern", "a":Vector2(2210, 710), "b":Vector2(2210, 710), "radius":46.0},
			{"id":"cart_south", "kind":"cart", "a":Vector2(790, 865), "b":Vector2(870, 865), "radius":40.0},
			{"id":"lamp_south", "kind":"stone_lantern", "a":Vector2(1480, 875), "b":Vector2(1480, 875), "radius":42.0}
		],
		"arena_props": [
			{"id":"oil_west", "kind":"oil_jar", "position":Vector2(580, 685), "radius":23.0, "hp":65.0},
			{"id":"oil_east", "kind":"oil_jar", "position":Vector2(1910, 548), "radius":23.0, "hp":65.0},
			{"id":"oil_south", "kind":"oil_jar", "position":Vector2(1220, 827), "radius":23.0, "hp":65.0},
			{"id":"oil_north", "kind":"oil_jar", "position":Vector2(1360, 302), "radius":23.0, "hp":65.0},
			{"id":"ghost_west", "kind":"ghost_lantern", "position":Vector2(900, 485), "radius":19.0, "hp":38.0},
			{"id":"ghost_east", "kind":"ghost_lantern", "position":Vector2(2030, 910), "radius":19.0, "hp":38.0},
			{"id":"ghost_north", "kind":"ghost_lantern", "position":Vector2(1545, 360), "radius":19.0, "hp":38.0}
		],
		"boss_time": 102.0,
		"boss_kills": 290,
		"boss_min_time": 88.0,
		"bonus_time": 155.0,
		"spawn_interval": 0.91,
		"enemy_cap": 80,
		"boss_hp": 4400.0,
		"boss_name": "瘟灯阵主·多手幡灯大巫",
		"seed": 1712,
		"enemy_hp": 1.9,
		"enemy_damage": 1.518,
		"boss_definition": "B12",
		"field_elites": ["L02", "L05"],
		"encounter_elites": [{"at":58.0, "id":"L05"}],
		"action_budget": {"major":4, "melee":8},
		"derivative_cap": 6,
		"boss_derivative_cap": 4,
		"role_caps": {"support":1, "heavy":4, "ranged":7},
		"waves": [
			{"at":0.0, "count":5, "interval":0.91, "cycle":["E01", "E01", "E11", "E01", "E01", "E11"], "formation":"surround", "spawn_radius":540},
			{"at":37.0, "count":5, "interval":0.96, "cycle":["E01", "E02", "E01", "E04", "E11", "E01", "E06", "E08"], "formation":"flank", "spawn_radius":555},
			{"at":68.0, "count":6, "interval":1.05, "cycle":["E01", "E04", "E05", "E01", "E11", "E06", "E01", "E05", "E11"], "formation":"intercept", "spawn_radius":560, "formation_spread":1.6}
		]
	},
	"B13": {
		# 东门。城垛夹道，守门军旗落在垛后。
		"arena_size": Vector2(3200, 1800),
		"arena_solids": [
			{"id":"battlement_1", "kind":"battlement", "a":Vector2(1013, 835), "b":Vector2(1087, 835), "radius":42.0},
			{"id":"battlement_2", "kind":"battlement", "a":Vector2(2063, 970), "b":Vector2(2137, 970), "radius":42.0},
			{"id":"battlement_3", "kind":"battlement", "a":Vector2(1363, 435), "b":Vector2(1437, 435), "radius":42.0},
			{"id":"battlement_4", "kind":"battlement", "a":Vector2(1773, 1380), "b":Vector2(1847, 1380), "radius":42.0},
			{"id":"battlement_5", "kind":"battlement", "a":Vector2(743, 1090), "b":Vector2(817, 1090), "radius":42.0},
			{"id":"battlement_6", "kind":"battlement", "a":Vector2(2423, 750), "b":Vector2(2497, 750), "radius":42.0}
		],
		"arena_props": [
			{"id":"oil_1", "kind":"oil_jar", "position":Vector2(1300, 980), "radius":23.0, "hp":65.0},
			{"id":"oil_2", "kind":"oil_jar", "position":Vector2(1900, 825), "radius":23.0, "hp":65.0},
			{"id":"ghost_3", "kind":"ghost_lantern", "position":Vector2(1690, 490), "radius":19.0, "hp":38.0},
			{"id":"ghost_4", "kind":"ghost_lantern", "position":Vector2(1470, 1300), "radius":19.0, "hp":38.0}
		],
		"boss_time": 105.0,
		"boss_kills": 166,
		"bonus_time": 195.0,
		"spawn_interval": 0.636,
		"enemy_cap": 82,
		"boss_hp": 3650.0,
		"boss_name": "城垣冲将·石鸱裂垛",
		"seed": 1713,
		"enemy_hp": 2,
		"enemy_damage": 1.565,
		"boss_definition": "B13",
		"field_elites": [
			"L04",
			"L06"
		],
		"action_budget": {
			"major": 5,
			"melee": 10
		},
		"derivative_cap": 6,
		"boss_derivative_cap": 4,
		"role_caps": {
			"support": 2,
			"heavy": 4,
			"ranged": 9
		},
		"waves": [
			{
				"at": 0.0,
				"count": 6,
				"cycle": [
					"E01",
					"E01",
					"E03",
					"E03",
					"E01",
					"E04",
					"E01",
					"E01",
					"E07",
					"E01",
					"E01",
					"E02"
				],
				"interval": 0.636,
				"formation": "surround",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			},
			{
				"at": 34.0,
				"interval": 0.576,
				"count": 7,
				"cycle": [
					"E01",
					"E01",
					"E09",
					"E09",
					"E01",
					"E05",
					"E01",
					"E01",
					"E01",
					"E01",
					"E01",
					"E10"
				],
				"formation": "flank",
				"spawn_radius": 620,
				"formation_spread": 1.25,
				"intercept_lead": 1.0
			},
			{
				"at": 58.0,
				"interval": 0.516,
				"count": 7,
				"cycle": [
					"E01",
					"E01",
					"E09",
					"E09",
					"E01",
					"E05",
					"E01",
					"E01",
					"E01",
					"E01",
					"E01",
					"E10"
				],
				"formation": "intercept",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			}
		],
		"boss_min_time": 40.0
	},
	"B14": {
		# 外河。渡船的绞盘与转运的粮车。
		"arena_size": Vector2(3200, 1800),
		"arena_solids": [
			{"id":"capstan_1", "kind":"capstan", "a":Vector2(1070, 1000), "b":Vector2(1070, 1000), "radius":44.0},
			{"id":"cart_2", "kind":"cart", "a":Vector2(1445, 490), "b":Vector2(1535, 490), "radius":39.0},
			{"id":"grain_3", "kind":"grain", "a":Vector2(1770, 1370), "b":Vector2(1830, 1370), "radius":37.0},
			{"id":"capstan_4", "kind":"capstan", "a":Vector2(2100, 800), "b":Vector2(2100, 800), "radius":44.0},
			{"id":"capstan_5", "kind":"capstan", "a":Vector2(2490, 1040), "b":Vector2(2490, 1040), "radius":44.0}
		],
		"arena_props": [
			{"id":"oil_1", "kind":"oil_jar", "position":Vector2(1230, 795), "radius":23.0, "hp":65.0},
			{"id":"oil_2", "kind":"oil_jar", "position":Vector2(1590, 1240), "radius":23.0, "hp":65.0},
			{"id":"ghost_3", "kind":"ghost_lantern", "position":Vector2(1920, 1010), "radius":19.0, "hp":38.0},
			{"id":"ghost_4", "kind":"ghost_lantern", "position":Vector2(1700, 600), "radius":19.0, "hp":38.0}
		],
		"boss_time": 105.0,
		"boss_kills": 166,
		"bonus_time": 195.0,
		"spawn_interval": 0.624,
		"enemy_cap": 84,
		"boss_hp": 3650.0,
		"boss_name": "渡口号令者·引舟鬼帅",
		"seed": 1714,
		"enemy_hp": 2,
		"enemy_damage": 1.612,
		"boss_definition": "B14",
		"field_elites": [
			"L04",
			"L02"
		],
		"action_budget": {
			"major": 5,
			"melee": 10
		},
		"derivative_cap": 6,
		"boss_derivative_cap": 4,
		"role_caps": {
			"support": 2,
			"heavy": 4,
			"ranged": 9
		},
		"waves": [
			{
				"at": 0.0,
				"count": 6,
				"cycle": [
					"E01",
					"E01",
					"E12",
					"E01",
					"E01",
					"E12",
					"E01",
					"E01",
					"E07",
					"E01",
					"E01",
					"E02"
				],
				"interval": 0.624,
				"formation": "surround",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			},
			{
				"at": 34.0,
				"interval": 0.564,
				"count": 7,
				"cycle": [
					"E01",
					"E01",
					"E10",
					"E10",
					"E01",
					"E05",
					"E01",
					"E01",
					"E04",
					"E01",
					"E01",
					"E01"
				],
				"formation": "flank",
				"spawn_radius": 620,
				"formation_spread": 1.25,
				"intercept_lead": 1.0
			},
			{
				"at": 58.0,
				"interval": 0.504,
				"count": 7,
				"cycle": [
					"E01",
					"E01",
					"E10",
					"E10",
					"E01",
					"E05",
					"E01",
					"E01",
					"E04",
					"E01",
					"E01",
					"E01"
				],
				"formation": "intercept",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			}
		],
		"boss_min_time": 40.0
	},
	"B15": {
		# 军阵。中间留一道冲营口，外侧两排木栅交错。
		"arena_size": Vector2(3200, 1800),
		"arena_solids": [
			{"id":"palisade_1", "kind":"palisade", "a":Vector2(1078, 830), "b":Vector2(1182, 830), "radius":32.0},
			{"id":"palisade_2", "kind":"palisade", "a":Vector2(1958, 940), "b":Vector2(2062, 940), "radius":32.0},
			{"id":"palisade_3", "kind":"palisade", "a":Vector2(1488, 465), "b":Vector2(1592, 465), "radius":32.0},
			{"id":"palisade_4", "kind":"palisade", "a":Vector2(1558, 1350), "b":Vector2(1662, 1350), "radius":32.0},
			{"id":"cart_5", "kind":"cart", "a":Vector2(745, 1020), "b":Vector2(835, 1020), "radius":39.0},
			{"id":"cart_6", "kind":"cart", "a":Vector2(2375, 745), "b":Vector2(2465, 745), "radius":39.0},
			{"id":"grain_7", "kind":"grain", "a":Vector2(2100, 1480), "b":Vector2(2160, 1480), "radius":37.0}
		],
		"arena_props": [
			{"id":"oil_1", "kind":"oil_jar", "position":Vector2(1080, 1040), "radius":23.0, "hp":65.0},
			{"id":"oil_2", "kind":"oil_jar", "position":Vector2(1790, 630), "radius":23.0, "hp":65.0},
			{"id":"ghost_3", "kind":"ghost_lantern", "position":Vector2(1820, 1180), "radius":19.0, "hp":38.0},
			{"id":"ghost_4", "kind":"ghost_lantern", "position":Vector2(2180, 765), "radius":19.0, "hp":38.0}
		],
		"boss_time": 110.0,
		"boss_kills": 179,
		"bonus_time": 205.0,
		"spawn_interval": 0.612,
		"enemy_cap": 86,
		"boss_hp": 4300.0,
		"boss_name": "曹休",
		"seed": 1715,
		"enemy_hp": 2.15,
		"enemy_damage": 1.659,
		"boss_definition": "B15",
		"field_elites": [
			"L04",
			"L01"
		],
		"action_budget": {
			"major": 5,
			"melee": 10
		},
		"derivative_cap": 6,
		"boss_derivative_cap": 4,
		"role_caps": {
			"support": 2,
			"heavy": 4,
			"ranged": 9
		},
		"waves": [
			{
				"at": 0.0,
				"count": 6,
				"cycle": [
					"E01",
					"E01",
					"E12",
					"E12",
					"E01",
					"E02",
					"E01",
					"E01",
					"E07",
					"E01",
					"E01",
					"E01"
				],
				"interval": 0.612,
				"formation": "surround",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			},
			{
				"at": 34.0,
				"interval": 0.552,
				"count": 7,
				"cycle": [
					"E01",
					"E01",
					"E09",
					"E09",
					"E01",
					"E05",
					"E01",
					"E01",
					"E03",
					"E01",
					"E01",
					"E04"
				],
				"formation": "flank",
				"spawn_radius": 620,
				"formation_spread": 1.25,
				"intercept_lead": 1.0
			},
			{
				"at": 58.0,
				"interval": 0.492,
				"count": 7,
				"cycle": [
					"E01",
					"E01",
					"E09",
					"E09",
					"E01",
					"E05",
					"E01",
					"E01",
					"E03",
					"E01",
					"E01",
					"E04"
				],
				"formation": "intercept",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			}
		],
		"boss_min_time": 40.0
	},
	"B16": {
		# 河岸帅营。岸边辘轳、残垛夹住东西两翼。
		"arena_size": Vector2(3200, 1800),
		"arena_solids": [
			{"id":"battlement_1", "kind":"battlement", "a":Vector2(1113, 900), "b":Vector2(1187, 900), "radius":42.0},
			{"id":"battlement_2", "kind":"battlement", "a":Vector2(2013, 900), "b":Vector2(2087, 900), "radius":42.0},
			{"id":"capstan_3", "kind":"capstan", "a":Vector2(1580, 405), "b":Vector2(1580, 405), "radius":44.0},
			{"id":"capstan_4", "kind":"capstan", "a":Vector2(1590, 1395), "b":Vector2(1590, 1395), "radius":44.0},
			{"id":"capstan_5", "kind":"capstan", "a":Vector2(820, 675), "b":Vector2(820, 675), "radius":44.0},
			{"id":"capstan_6", "kind":"capstan", "a":Vector2(2360, 1110), "b":Vector2(2360, 1110), "radius":44.0}
		],
		"arena_props": [
			{"id":"oil_1", "kind":"oil_jar", "position":Vector2(1420, 650), "radius":23.0, "hp":65.0},
			{"id":"oil_2", "kind":"oil_jar", "position":Vector2(1770, 1170), "radius":23.0, "hp":65.0},
			{"id":"ghost_3", "kind":"ghost_lantern", "position":Vector2(960, 1060), "radius":19.0, "hp":38.0},
			{"id":"ghost_4", "kind":"ghost_lantern", "position":Vector2(2260, 730), "radius":19.0, "hp":38.0}
		],
		"boss_time": 115.0,
		"boss_kills": 192,
		"bonus_time": 215.0,
		"spawn_interval": 0.6,
		"enemy_cap": 88,
		"boss_hp": 4800.0,
		"boss_name": "曹纯",
		"seed": 1716,
		"enemy_hp": 2.25,
		"enemy_damage": 1.706,
		"boss_definition": "B16",
		"field_elites": [
			"L06",
			"L04"
		],
		"action_budget": {
			"major": 5,
			"melee": 10
		},
		"derivative_cap": 6,
		"boss_derivative_cap": 4,
		"role_caps": {
			"support": 2,
			"heavy": 4,
			"ranged": 9
		},
		"waves": [
			{
				"at": 0.0,
				"count": 6,
				"cycle": [
					"E01",
					"E01",
					"E11",
					"E11",
					"E01",
					"E04",
					"E01",
					"E01",
					"E02",
					"E01",
					"E01",
					"E01"
				],
				"interval": 0.6,
				"formation": "surround",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			},
			{
				"at": 34.0,
				"interval": 0.54,
				"count": 7,
				"cycle": [
					"E01",
					"E01",
					"E12",
					"E12",
					"E01",
					"E08",
					"E01",
					"E01",
					"E03",
					"E01",
					"E01",
					"E05"
				],
				"formation": "flank",
				"spawn_radius": 620,
				"formation_spread": 1.25,
				"intercept_lead": 1.0
			},
			{
				"at": 58.0,
				"interval": 0.48,
				"count": 7,
				"cycle": [
					"E01",
					"E01",
					"E12",
					"E12",
					"E01",
					"E08",
					"E01",
					"E01",
					"E03",
					"E01",
					"E01",
					"E05"
				],
				"formation": "intercept",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			}
		],
		"boss_min_time": 40.0
	},
	"B17": {
		# 白门楼前。六段残垣分隔协同进攻的侧翼。
		"arena_size": Vector2(3200, 1800),
		"arena_solids": [
			{"id":"battlement_1", "kind":"battlement", "a":Vector2(973, 970), "b":Vector2(1047, 970), "radius":42.0},
			{"id":"battlement_2", "kind":"battlement", "a":Vector2(2113, 810), "b":Vector2(2187, 810), "radius":42.0},
			{"id":"battlement_3", "kind":"battlement", "a":Vector2(1263, 465), "b":Vector2(1337, 465), "radius":42.0},
			{"id":"battlement_4", "kind":"battlement", "a":Vector2(1863, 465), "b":Vector2(1937, 465), "radius":42.0},
			{"id":"battlement_5", "kind":"battlement", "a":Vector2(1263, 1335), "b":Vector2(1337, 1335), "radius":42.0},
			{"id":"battlement_6", "kind":"battlement", "a":Vector2(1863, 1335), "b":Vector2(1937, 1335), "radius":42.0}
		],
		"arena_props": [
			{"id":"oil_1", "kind":"oil_jar", "position":Vector2(1240, 850), "radius":23.0, "hp":65.0},
			{"id":"oil_2", "kind":"oil_jar", "position":Vector2(1960, 975), "radius":23.0, "hp":65.0},
			{"id":"ghost_3", "kind":"ghost_lantern", "position":Vector2(1580, 520), "radius":19.0, "hp":38.0},
			{"id":"ghost_4", "kind":"ghost_lantern", "position":Vector2(1620, 1280), "radius":19.0, "hp":38.0}
		],
		"boss_time": 115.0,
		"boss_kills": 192,
		"bonus_time": 215.0,
		"spawn_interval": 0.588,
		"enemy_cap": 90,
		"boss_hp": 6200.0,
		"boss_name": "张辽",
		"seed": 1717,
		"enemy_hp": 2.35,
		"enemy_damage": 1.753,
		"boss_definition": "B17",
		"field_elites": [
			"L03",
			"L05"
		],
		"action_budget": {
			"major": 5,
			"melee": 10
		},
		"derivative_cap": 6,
		"boss_derivative_cap": 4,
		"role_caps": {
			"support": 2,
			"heavy": 4,
			"ranged": 9
		},
		"waves": [
			{
				"at": 0.0,
				"count": 6,
				"cycle": [
					"E01",
					"E01",
					"E09",
					"E09",
					"E01",
					"E07",
					"E01",
					"E01",
					"E04",
					"E01",
					"E01",
					"E02"
				],
				"interval": 0.588,
				"formation": "surround",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			},
			{
				"at": 34.0,
				"interval": 0.528,
				"count": 7,
				"cycle": [
					"E01",
					"E01",
					"E12",
					"E12",
					"E01",
					"E05",
					"E01",
					"E01",
					"E11",
					"E01",
					"E01",
					"E01"
				],
				"formation": "flank",
				"spawn_radius": 620,
				"formation_spread": 1.25,
				"intercept_lead": 1.0
			},
			{
				"at": 58.0,
				"interval": 0.468,
				"count": 7,
				"cycle": [
					"E01",
					"E01",
					"E12",
					"E12",
					"E01",
					"E05",
					"E01",
					"E01",
					"E11",
					"E01",
					"E01",
					"E01"
				],
				"formation": "intercept",
				"spawn_radius": 620,
				"formation_spread": 1.7,
				"intercept_lead": 1.0
			}
		],
		"boss_min_time": 40.0
	},
	"B18": {
		"arena_size": Vector2(1900, 1500),
		"arena_solids": [
			{"id":"pillar_nw", "kind":"pillar", "a":Vector2(475, 465), "b":Vector2(475, 465), "radius":56.0},
			{"id":"pillar_ne", "kind":"pillar", "a":Vector2(1425, 465), "b":Vector2(1425, 465), "radius":56.0},
			{"id":"pillar_sw", "kind":"pillar", "a":Vector2(475, 1035), "b":Vector2(475, 1035), "radius":56.0},
			{"id":"pillar_se", "kind":"pillar", "a":Vector2(1425, 1035), "b":Vector2(1425, 1035), "radius":56.0}
		],
		"phase_shock_push": 84.0,
		"pillar_slam_mass": 3.1,
		"boss_poise": [132.0, 164.0],
		"boss_recovery_scale": 1.16,
		"encounter_mode": "boss_duel",
		"fields_enabled": false,
		"boss_time": 0.0,
		"boss_kills": 0,
		"bonus_time": 100.0,
		"spawn_interval": 1.35,
		"enemy_cap": 0,
		"boss_hp": 23500.0,
		"boss_name": "吕布",
		"seed": 1718,
		"enemy_hp": 2.5,
		"enemy_damage": 1.8,
		"boss_definition": "B18",
		"field_elites": [],
		"action_budget": {
			"major": 2,
			"melee": 2
		},
		"derivative_cap": 0,
		"boss_derivative_cap": 0,
		"role_caps": {
			"support": 1,
			"heavy": 2,
			"ranged": 4
		},
		"waves": [],
		"boss_min_time": 0.0
	}
}

static func stage(id: String) -> Dictionary:
	return STAGES.get(id, {}).duplicate(true)

## Fail before simulation when a stage cannot supply its authored spawn definitions.
static func runtime_errors(value: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key in ["boss_definition", "boss_time", "boss_kills", "boss_hp", "bonus_time", "enemy_hp", "enemy_damage", "enemy_cap", "spawn_interval", "waves", "field_elites"]:
		if not value.has(key): errors.append("missing " + key)
	if not errors.is_empty(): return errors
	var boss := ENEMIES.definition(str(value.boss_definition))
	if boss.get("rank", "") != "boss": errors.append("invalid boss definition " + str(value.boss_definition))
	for error in ENEMIES.runtime_errors(boss): errors.append("boss: " + error)
	if float(value.boss_hp) <= 0: errors.append("invalid boss health")
	var duel := str(value.get("encounter_mode", "")) == "boss_duel"
	if duel:
		if float(value.boss_time) != 0 or int(value.boss_kills) != 0: errors.append("duel must begin immediately")
		if bool(value.get("fields_enabled", true)) or not value.field_elites.is_empty() or not value.waves.is_empty() or int(value.enemy_cap) != 0: errors.append("duel cannot spawn waves or field elites")
	else:
		if value.waves.is_empty() or float(value.waves[0].get("at", -1)) != 0: errors.append("ordinary encounter requires a wave at time zero")
		if bool(value.get("fields_enabled", true)) and value.field_elites.size() != 2: errors.append("two field elite definitions required")
	for elite_id in value.field_elites:
		var elite := ENEMIES.definition(str(elite_id))
		if elite.get("rank", "") != "field_elite": errors.append("invalid field elite " + str(elite_id))
		for error in ENEMIES.runtime_errors(elite): errors.append(str(elite_id) + ": " + error)
	for encounter in value.get("encounter_elites", []):
		if duel or float(encounter.get("at", -1)) < 0 or ENEMIES.definition(str(encounter.get("id", ""))).get("rank") != "field_elite":
			errors.append("invalid scheduled field elite")
	if value.has("arena_size"):
		var size: Vector2 = value.arena_size
		if size.x < 600 or size.y < 450: errors.append("arena is too small")
		var arena := Rect2(Vector2.ZERO, size)
		var ids := {}
		for solid in value.get("arena_solids", []):
			if not solid.has_all(["id", "kind", "a", "b", "radius"]) or ids.has(solid.id):
				errors.append("solid requires a unique id, capsule endpoints and radius")
				continue
			ids[solid.id] = true
			var radius := float(solid.radius)
			if radius <= 0 or not arena.grow(-radius).has_point(solid.a) or not arena.grow(-radius).has_point(solid.b):
				errors.append("invalid solid placement " + str(solid.id))
		for prop in value.get("arena_props", []):
			if not prop.has_all(["id", "kind", "position", "radius", "hp"]) or ids.has(prop.id):
				errors.append("prop requires a unique id, position, radius and health")
				continue
			ids[prop.id] = true
			if prop.kind not in ["oil_jar", "ghost_lantern"] or float(prop.hp) <= 0 or float(prop.radius) <= 0 or not arena.grow(-float(prop.radius)).has_point(prop.position):
				errors.append("invalid destructible prop " + str(prop.id))
	var previous_time := -1.0
	for wave in value.waves:
		for key in ["at", "count", "cycle"]:
			if not wave.has(key): errors.append("wave missing " + key)
		if not wave.has_all(["at", "count", "cycle"]): continue
		if float(wave.at) < previous_time or float(wave.get("interval", value.spawn_interval)) <= 0 or int(wave.count) <= 0: errors.append("invalid wave schedule")
		previous_time = float(wave.at)
		if wave.cycle.is_empty(): errors.append("empty authored wave cycle")
		for enemy_id in wave.cycle:
			var enemy := ENEMIES.definition(str(enemy_id))
			if enemy.get("rank", "") not in ["ordinary", "heavy"]: errors.append("invalid ordinary definition " + str(enemy_id))
			for error in ENEMIES.runtime_errors(enemy): errors.append(str(enemy_id) + ": " + error)
	return errors

static func validate() -> Array:
	var errors: Array = []
	if STAGES.size() != 18: errors.append("chapter must author all 18 combat nodes")
	for id in STAGES:
		var value: Dictionary = STAGES[id]
		for error in runtime_errors(value): errors.append(id + ": " + error)
		var boss := ENEMIES.definition(value.boss_definition)
		if boss.is_empty() or boss.rank != "boss": errors.append(id + ": invalid boss")
		var duel := str(value.get("encounter_mode", "")) == "boss_duel"
		if value.boss_hp <= 0: errors.append(id + ": invalid boss health")
		if duel:
			if value.boss_time != 0 or value.boss_kills != 0: errors.append(id + ": duel must begin immediately")
			if value.get("fields_enabled", true) or not value.field_elites.is_empty() or not value.waves.is_empty(): errors.append(id + ": duel must not offer reinforcements or fields")
			if value.enemy_cap != 0 or value.derivative_cap != 0 or value.boss_derivative_cap != 0: errors.append(id + ": duel population must contain only its boss")
		else:
			if value.boss_time <= 0 or value.boss_kills <= 0: errors.append(id + ": invalid gate")
			if value.field_elites.size() != 2: errors.append(id + ": two reward slot profiles required")
		for elite_id in value.field_elites:
			if ENEMIES.definition(elite_id).get("rank") != "field_elite": errors.append(id + ": invalid field elite")
		if not duel and (value.enemy_cap < 58 or value.enemy_cap > 94): errors.append(id + ": ordinary cap outside authored range")
		if value.action_budget.major != (2 if duel else (3 if int(id.substr(1)) <= 6 else (4 if int(id.substr(1)) <= 12 else 5))): errors.append(id + ": action budget mismatch")
		for wave in value.waves:
			if wave.cycle.is_empty(): errors.append(id + ": empty wave")
			for enemy_id in wave.cycle:
				if enemy_id not in ENEMIES.ordinary_ids(): errors.append(id + ": invalid ordinary " + enemy_id)
	return errors
