extends RefCounted
## Each stage owns one approach. Branches replace it only when that route was completed.
## The opening ranks reposition existing enemies. They never grant extra spawn slots.
const PLANS := {
	"B01": {
		"scene":"road", "opening":"鬼卒挤在路上，等它们靠近再横扫。",
		"ranks":[Vector2(365, -52), Vector2(343, -19), Vector2(343, 19), Vector2(365, 52)],
		"beats":[{"kills":8, "text":"前排散了，别让两翼合上！"}]
	},
	"B02": {
		"scene":"street", "opening":"旧街还有人，先让他们撤到车后。",
		"beats":[{"kills":12, "text":"人都过去了。借石灯躲箭！"}]
	},
	"B04": {
		"scene":"convoy", "opening":"把奔兽引向车架，撞晕了再打。",
		"beats":[{"boss":true, "text":"押粮鬼尉到了，避开牛角和落蹄！"}]
	},
	"B05": {
		"scene":"lanes", "opening":"巷窄，贴着石灯躲过第一轮鬼火。",
		"cover":[
			{"id":"alley_north", "kind":"stone_lantern", "a":Vector2(1440,716), "b":Vector2(1440,716), "radius":38.0},
			{"id":"alley_south", "kind":"stone_lantern", "a":Vector2(1760,1084), "b":Vector2(1760,1084), "radius":38.0}
		],
		"beats":[{"boss":true, "text":"鬼火分向两边，从中间穿过去！"}]
	},
	"B03": {
		"scene":"stockade", "opening":"寨旗在前，越过木栅！",
		"branches":{
			"B04":{
				"scene":"ram", "entry":Vector2(780,810), "opening":"粮车撞门，跟紧车辙！",
				"ranks":[Vector2(535, -63), Vector2(530, 46), Vector2(685, 0), Vector2(600, 90)],
				"beats":[{"at":.55, "remove":"palisade_1", "park":{"id":"breach_cart", "kind":"cart",
					"a":Vector2(1035,680), "b":Vector2(1125,680), "radius":39.0}}]
			},
			"B05":{
				"scene":"side_gate", "entry":Vector2(1350,345), "opening":"北边侧门开着，弓手就在下面。",
				"clear":["grain_3"],
				"cover":[
					{"id":"side_west", "kind":"palisade", "a":Vector2(1108,430), "b":Vector2(1212,430), "radius":32.0},
					{"id":"side_east", "kind":"palisade", "a":Vector2(1508,430), "b":Vector2(1612,430), "radius":32.0}
				],
				"ranks":[Vector2(0,425), Vector2(-85,585), Vector2(65,678), Vector2(70,582)],
				"lead":"E02"
			}
		}
	},
	"B06": {
		"scene":"shrine", "opening":"有人困在残碑后，先冲散围兵。",
		"beats":[{"kills":15, "remove":"stele_1", "text":"残碑倒了，走散的人正往寨子撤。"}]
	},
	"B07": {
		"scene":"seal", "opening":"守印的鬼卒堵住了官署前庭。",
		"beats":[{"boss":true, "remove":"palisade_3", "text":"前庭开了，当心脚下的印！"}]
	},
	"B08": {
		"scene":"sluice", "opening":"守住绞盘，让渡船过闸。",
		"beats":[{"kills":18, "text":"水闸升起来了，船能出去了！"}]
	},
	"B09": {
		"scene":"armory", "opening":"库门前有火油，等鬼卒聚拢再点。",
		"beats":[{"boss":true, "remove":"palisade_1", "text":"库前木栅散了，沿车架绕过去。"}]
	},
	"B10": {
		"scene":"locks", "opening":"库门贴着封条，两名禁卫不许人靠近。",
		"beats":[{"boss":true, "text":"双卫轮流落锁，伤了一个，另一个也会受伤。"}]
	},
	"B11": {
		"scene":"evacuate", "opening":"让出旧街，先送人过巷口。",
		"branches":{
			"B08":{
				"scene":"ferry", "opening":"水门已开，街坊上船。沿西岸走！",
				"ranks":[Vector2(565,-182), Vector2(475,94), Vector2(594,90), Vector2(503,144)],
				"beats":[{"at":1.7, "remove":"cart_1"}]
			},
			"B09":{
				"scene":"barricades", "opening":"库里的拒马架好了，守住两侧缺口！",
				"cover":[
					{"id":"store_north", "kind":"palisade", "a":Vector2(1770,792), "b":Vector2(1874,792), "radius":32.0},
					{"id":"store_south", "kind":"palisade", "a":Vector2(1770,1008), "b":Vector2(1874,1008), "radius":32.0}
				],
				"ranks":[Vector2(490,-110), Vector2(516,110), Vector2(602,0), Vector2(584,134)]
			}
		}
	},
	"B12": {
		"scene":"plague", "opening":"巷里还有人。留意阵主牵出的两道火线。",
		"beats":[{"event":"lantern_backlash", "text":"断了一道火线，下一堵灯墙的缺口会更宽。"},
			{"event":"lantern_backlash", "where":{"remaining_lanterns":0}, "text":"两盏瘟灯都灭了，让街坊趁现在走！"}]
	},
	"B13": {
		"scene":"wall", "opening":"吕玲绮去了渡口。把东门的敌骑引到城垛前！",
		"beats":[{"boss":true, "text":"敌将冲过之后，当心头顶落砖。"}]
	},
	"B14": {
		"scene":"ford", "opening":"吕玲绮守东门。拦住上岸的鬼卒！",
		"beats":[{"boss":true, "text":"浪分两道，下一杖要打中间！"}]
	},
	"B15": {
		"scene":"siege", "opening":"曹休的弓手列阵，借木栅躲箭。",
		"branches":{
			"B13":{
				"scene":"river_flank", "opening":"吕玲绮从渡口杀到，跟她冲左营！",
				"ranks":[Vector2(485,50), Vector2(480,110), Vector2(614,62), Vector2(610,136)],
				"beats":[{"at":1.05, "remove":"palisade_1"}]
			},
			"B14":{
				"scene":"gate_flank", "opening":"吕玲绮从东门绕到敌后，跟她冲右营！",
				"ranks":[Vector2(-487,-115), Vector2(-482,-42), Vector2(-603,-120), Vector2(-605,-52)],
				"beats":[{"at":1.05, "remove":"palisade_2"}]
			}
		}
	},
	"B16": {
		"scene":"cavalry", "opening":"曹纯的骑队分冲两翼，别被堵在岸边！",
		"ranks":[Vector2(-510,-132), Vector2(510,132), Vector2(-610,-148), Vector2(610,148)],
		"beats":[{"phase":true, "text":"让过枪锋，再防他沿原路折返！"}]
	},
	"B17": {
		"scene":"litters", "opening":"张辽三人守着石阶，身后还有伤员。",
		"beats":[{"boss":true, "text":"担架还没过完，张辽亲自断后。"},
			{"phase":true, "text":"最后一副担架抬出去了，当心三路冲阵！"}]
	},
	"B18": {
		"scene":"duel", "opening":"庭柱能挡住冲锋，留神吕布拔戟。",
		"beats":[{"phase":true, "text":"庭柱尽碎，火缝还在烧！",
			"companions":{"M02":"张辽高喊「破了鬼神相，留将军一命！」",
				"M03":"高顺催促「快破开鬼神相，救将军！」",
				"M04":"陈宫叮嘱「避开火缝，别伤了将军性命！」"}}]
	}
}
