extends RefCounted
## Characters retain their identity and growth across campaign boundaries.
const INDEX := preload("res://scripts/content/definition_index.gd")
const COMMANDERS := preload("res://scripts/content/roster/commanders.gd")
const COMPANIONS := preload("res://scripts/content/roster/companions.gd")
const SOLDIERS := preload("res://scripts/content/roster/soldiers.gd")

static var DATA := INDEX.collect([COMMANDERS.KITS, COMPANIONS.KITS, SOLDIERS.KITS])
