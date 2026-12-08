extends SceneTree
## Writes only the launcher-created checkpoint in its fresh Godot user directory.
const CAMPAIGN := preload("res://scripts/campaign/campaign_service.gd")
const CONTENT := preload("res://scripts/content/combat_catalog.gd")
const CORE := ["JIA", "F08", "M04", "M03", "F02", "F03"]
const CHECKPOINTS := {
	"B12":{"level":11, "companion_level":10, "party":["M04", "F08"]},
	"B18":{"level":13, "companion_level":12, "party":["M03", "F02"]}
}
const ROUTE_TO_ALLEY := ["S01", "B01", "S02", "B02", "S03", "B04", "B03", "S04", "F01",
	"S05", "B07", "B08", "S06", "F02", "S07", "S08", "S09", "B11"]
const ROUTE_TO_COURT := ["B12", "S10", "S11", "B13", "B15", "S12", "F03", "B16", "S13", "F04", "B17"]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var run_dir := OS.get_environment("MY_GAME_SLICE_RUN")
	var user_dir := ProjectSettings.globalize_path("user://").trim_suffix("/")
	if args.size() != 1 or not CHECKPOINTS.has(args[0]) or run_dir.is_empty() or user_dir != run_dir.path_join("data/godot/app_userdata/survivor_like"):
		push_error("Vertical slice checkpoint requires a fresh launcher directory and B12 or B18")
		quit(1)
		return
	if FileAccess.file_exists(CAMPAIGN.DIRECTORY + "/auto.json"):
		push_error("Vertical slice checkpoint is already present")
		quit(1)
		return
	var stage := args[0]
	var profile: Dictionary = CHECKPOINTS[stage]
	var campaign := CAMPAIGN.new()
	var route := ROUTE_TO_ALLEY if stage == "B12" else ROUTE_TO_ALLEY + ROUTE_TO_COURT
	for id in route:
		if id not in campaign.data.available:
			push_error("Invalid vertical slice route at " + id)
			quit(1)
			return
		campaign.unlock(id)
		campaign.advance(id)
	campaign.data.started = true
	campaign.data.reward_seed = 641812 if stage == "B12" else 641818
	campaign.data.party = profile.party.duplicate()
	for id in CORE:
		campaign.data.owned[id] = CONTENT.record(id, profile.level if id == "JIA" else profile.companion_level)
		if id != "JIA" and id not in campaign.data.pool: campaign.data.pool.append(id)
	for id in CORE:
		for stat in ["hp", "mp"]: campaign.data.owned[id][stat] = campaign.resource_max(id, stat)
	if campaign.data.current != stage or not campaign.save_slot("auto"):
		push_error("Could not save vertical slice checkpoint " + stage)
		quit(1)
		return
	print("VERTICAL_SLICE_BOOTSTRAP_OK stage=", stage, " characters=", CORE.size())
	quit()
