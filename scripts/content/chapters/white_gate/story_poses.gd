extends RefCounted
## Each strip contains two independent close-ups. No transform affects combat art.
const STRIPS := {
	"F11":{"path":"res://assets/story/chronicle/white-gate/F11.png", "sides":["retort", "smile"], "faces_left":[false, false]},
	"JIA":{"path":"res://assets/story/chronicle/white-gate/JIA.png", "sides":["laugh", "command"], "faces_left":[false, false]},
	"F01":{"path":"res://assets/story/chronicle/white-gate/F01.png", "sides":["rally", "defy"], "faces_left":[true, false]}
}

static func valid(actor: Dictionary) -> bool:
	var id: Variant = actor.get("id")
	return id is String and STRIPS.has(id) and actor.get("gesture") in STRIPS[id].sides
