extends RefCounted
## White Gate binds content, route gates, and the chapter's one legacy ordering change.
const ENCOUNTERS := preload("res://scripts/content/chapters/white_gate/stages.gd")
const STORIES := preload("res://scripts/content/story_catalog.gd")
const CONTENT := preload("res://scripts/content/combat_catalog.gd")
const ID := "white_gate"
const FINAL_STAGE := "B18"
const ROUTE := "res://assets/data/chronicle/route.json"
const SEGMENTS := ["听说鬼城有美人", "抢个寨子住下", "本大爷也当官了", "白门楼的女儿", "谁敢抢我的地盘", "天下无双"]
const UNLOCKS := {
	"S02":["F11"], "S03":["F03", "N18", "F04"], "S04":["F07", "M07", "F08"],
	"B06":["N14", "F05"], "S05":["F09"], "S06":["M08", "F02", "F06", "F10", "N02", "N05", "N08"],
	"B15":["M06", "N09", "N11", "N15"], "B16":["M05", "N12"],
	"B17":["M02", "M03", "M04", "N03", "N06", "N10"], "S14":["M01", "F01"]
}
const POST_BATTLE_STORIES := ["B06", "B15", "B16", "B17"]

static func definition() -> Dictionary:
	return {
		"id":ID, "title":"白门楼", "province":"徐州", "ui_key":"baimen",
		"description":"下邳旧城，鬼火未息。旧将据城，鬼曹军已逼近城外。",
		"map_lanes":{"B04":-1, "B05":1, "B06":-1, "B08":-1, "B09":1, "B10":-1, "B12":-1, "B13":-1, "B14":1, "B17":-1},
		"map_terrain":"res://assets/ui/chronicle/baimen-terrain.png",
		"map_notes": preload("res://scripts/content/chapters/white_gate/map_notes.gd").NOTES,
		"start":"S01", "segments":SEGMENTS, "route":JSON.parse_string(FileAccess.get_file_as_string(ROUTE)),
		"stories":STORIES, "stages":ENCOUNTERS.STAGES, "battle_order":ENCOUNTERS.ROUTE_ORDER,
		"initial_pool":CONTENT.INITIAL_POOL, "unlocks":UNLOCKS, "post_battle_stories":POST_BATTLE_STORIES,
		"recruits":{"S02":"F11"}, "recruit_log":{"S02":"艾玛随行 · 剧情加入，不占本关选卡名额。"},
		"first_stage":"B01", "final_stage":FINAL_STAGE, "epilogue":"S14", "legacy_recruit_event":"S02",
	}
