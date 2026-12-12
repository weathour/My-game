extends RefCounted
## Preserve declaration order (used by seeded draws and previews) and reject
## collisions before a duplicate identity can silently hide another definition.
static func collect(packs: Array) -> Dictionary:
	var entries := {}
	for pack: Dictionary in packs:
		for id: String in pack:
			if entries.has(id):
				push_error("Duplicate content ID: " + id)
				return {}
			entries[id] = pack[id]
	entries.make_read_only()
	return entries
