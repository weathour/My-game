extends RefCounted
## Read-only campaign information shared by the map, reader and reward pages.

static func phase(state: RefCounted) -> String:
	return state.campaign.segments[int(state.nodes[state.data.current].segment)]

static func completion_hint(state: RefCounted, id: String, on_route: bool) -> String:
	var recruit: String = state.campaign.recruits.get(id, "")
	if not recruit.is_empty() and not state.data.owned.has(recruit):
		var punctuation := "：" if on_route else "，"
		return "剧情结束后%s%s加入队伍并进入卡池。" % [punctuation, state.characters[recruit].name]
	if on_route and state.nodes[id].kind == "spring":
		return "饮泉休整后：已获得人物生命、魔法回满，阵亡辅助复活。"
	var names: Array[String] = []
	for person in state.campaign.unlocks.get(id, []):
		names.append(state.characters[person].name)
	if names.is_empty(): return ""
	var after_battle: bool = on_route and state.nodes[id].kind in ["battle", "elite", "boss"]
	return ("战后剧情结束后加入卡池：" if after_battle else "剧情结束后加入卡池：") + "、".join(names)

static func reward_hint(state: RefCounted, id: String) -> String:
	# Only an unconditional next scene can promise a free recruit.
	var successors: Array = state.nodes[id].next
	if successors.size() != 1: return ""
	var recruit: String = state.campaign.recruits.get(successors.front(), "")
	if recruit.is_empty(): return ""
	return "  ·  %s的剧情加入不占选卡名额。" % state.characters[recruit].name
