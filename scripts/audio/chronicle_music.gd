extends RefCounted
## Presentation-only routing. Node identities never depend on the hovered map node.
const NODE_CUES := {
	"S01": "hero_daily",
	"B01": "gate_battle",
	"S02": "preparation",
	"B02": "old_streets",
	"S03": "haunted_market",
	"B04": "supply_road",
	"B05": "haunted_market",
	"B03": "stronghold_assault",
	"S04": "campaign_road",
	"F01": "rest_spring",
	"B06": "haunted_skirmish",
	"S05": "story_warmth",
	"B07": "old_streets",
	"B08": "gate_battle",
	"B09": "stronghold_assault",
	"B10": "preparation",
	"S06": "preparation",
	"F02": "rest_spring",
	"S07": "preparation",
	"S08": "aftermath",
	"S09": "aftermath",
	"B11": "haunted_market",
	"B12": "haunted_skirmish",
	"S10": "haunted_skirmish",
	"S11": "gate_battle",
	"B13": "gate_battle",
	"B14": "old_streets",
	"B15": "supply_road",
	"S12": "preparation",
	"F03": "rest_spring",
	"B16": "enemy_commander",
	"S13": "aftermath",
	"F04": "rest_spring",
	"B17": "tower_approach",
	"B18": "final_battle",
	"S14": "campaign_road"
}
const ROUTE_SEGMENT_CUES := ["campaign_road", "haunted_market", "old_streets", "haunted_market", "haunted_skirmish", "preparation"]
static var _node_segments := {}

static func node_cue(id: String) -> String:
	return str(NODE_CUES.get(id, "campaign_road"))

static func route_cue(current_node: String) -> String:
	if _node_segments.is_empty():
		var nodes: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/chronicle/route.json"))
		if nodes is Array:
			for node: Dictionary in nodes: _node_segments[str(node.id)] = int(node.segment)
	var segment := int(_node_segments.get(current_node, -1))
	return str(ROUTE_SEGMENT_CUES[segment]) if segment >= 0 and segment < ROUTE_SEGMENT_CUES.size() else "campaign_road"

static func page_cue(page: String, current_node: String, previous: String = "") -> String:
	match page:
		"home": return "title_theme"
		"world", "journal": return "campaign_road"
		"route": return route_cue(current_node)
		"preparation": return "preparation"
		"reward": return node_cue(current_node) # Same battle bed continues; reload starts the same full song.
		"failure": return "aftermath"
		"camp": return "camp_home"
		"roster", "equipment": return "preparation" if previous == "preparation" else "camp_home"
		"menu", "settings", "saves", "help", "about", "music": return ""
	return "campaign_road"

static func battle_cue(id: String, _form_index: int) -> String:
	return node_cue(id)

static func story_cue(event: Dictionary, line_id: String) -> String:
	var cue := str(event.get("music", node_cue(str(event.get("id", "")))))
	# Reconstruct authored changes up to a checkpoint without replaying old stingers.
	for line: Dictionary in event.get("lines", []):
		if line.has("music"): cue = str(line.music)
		if str(line.get("id", "")) == line_id: break
	return cue

static func line_stinger(event: Dictionary, line_id: String) -> String:
	for line: Dictionary in event.get("lines", []):
		if str(line.get("id", "")) == line_id: return str(line.get("stinger", ""))
	return ""
