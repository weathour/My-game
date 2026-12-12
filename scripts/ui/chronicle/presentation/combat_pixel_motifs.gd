extends RefCounted
## Original pixel inlays for the existing action sheets. Patterns face right.
## Each row is hand-set at native resolution. Shadows follow the silhouette.
const PATTERNS := {
	"arrow": [
		".................o....",
		"owww.............owo..",
		".owww............owwo.",
		"..owwwsssssssssssowwws",
		".osss............osso.",
		"osss.............oso..",
		".................o...."],
	"bolt": [
		"............oo.....",
		"...owo.......owo...",
		"oo..owo......owwo..",
		"oowwwwwwwwsoswwwwwo",
		"oo..oso......osso..",
		"...oso.......oso...",
		"............oo....."],
	"ice": [
		"....w.........",
		"....sw..ow....",
		".o...wwwws....",
		"..ww.owwwwo...",
		"...swwsssoww..",
		"..wwowwwwsosww",
		".o..sswwsso...",
		"...sosss......",
		"...o..s......."],
	"leaf": [
		"..........wws.",
		"........wwwwso",
		".....owwwwwsso",
		"....owwwwossso",
		"...owwwossso..",
		"...owosso.....",
		"..wosso.......",
		"owo...........",
		"o............."],
	"seal": [
		"...wwwwwwwo",
		"...wssowwso",
		"..wwwwwwso.",
		"..wssowsso.",
		"..wwwowwso.",
		".wsosowso..",
		".wwowwwso..",
		".wsooowso..",
		"wwwwwwso...",
		"ssssssso..."],
	"coin": [
		"...wwwww...",
		".owwwsswwo.",
		".wwssssssw.",
		"wwsooooossw",
		"wwso...owsw",
		"wsso...owso",
		"wsso...owso",
		"swsowwwwsso",
		".swssssssw.",
		".oswwwwwso.",
		"...ooooo..."],
	"chime": [
		".....ww.....",
		"....w..w....",
		"....osso....",
		"...wwwwss...",
		"..wwwssoss..",
		"..wssssoss..",
		"..wssssoss..",
		".wwssssosso.",
		"wwwwwwwwwwss",
		"ooooosoooooo",
		".....w......",
		"....ss......"],
	"ember": [
		"......w....",
		".....ws....",
		"....wss..s.",
		".s..sws..so",
		".ss.swws.so",
		".swswwwssso",
		"sswwwwwwsso",
		"sswwwwwwsso",
		".sswwwwsso.",
		"..ossssso.."],
	"shield": [
		"....owwso....",
		"..owwwsswso..",
		"owwwwssssssoo",
		"owosswwsssoso",
		"owowwwwwwsoso",
		"owosswwsssoso",
		".wosswwsssos.",
		".owsowwssoso.",
		"..owowwsoso..",
		"...owwwoso...",
		"....owwso....",
		".....oso....."],
	"fang": [
		"............wwwww",
		".........wwwwsso.",
		"......wwwwssso...",
		"....wwwsssso.....",
		"..wwwssso........",
		".wwssso..........",
		"wsso.............",
		"so..............."],
	"petal": [
		"......wwws.",
		"....wwwwsso",
		"...wwwwssso",
		"..wwwsossso",
		".wwwsosso..",
		".wwsosso...",
		".wwssoo....",
		".wso.......",
		".o........."],
	"spark": [
		"...........w.....",
		"..........sw.....",
		".........sws.....",
		".........ww......",
		".......swwwsswwww",
		"wwwwwwwwws.......",
		".....sssws.......",
		".......ws........",
		"......ws.........",
		"......w.........."],
}
static var _textures := {}

static func texture(id: String) -> Texture2D:
	if _textures.has(id): return _textures[id]
	var pattern: Array = PATTERNS[id]
	var img := Image.create_empty(pattern[0].length() + 2, pattern.size() + 2, false, Image.FORMAT_RGBA8)
	for y in pattern.size():
		var row: String = pattern[y]
		for x in row.length():
			if row[x] == ".": continue
			var p := Vector2i(x + 1, y + 1)
			for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT]:
				if img.get_pixelv(p + d).a == 0: img.set_pixelv(p + d, Color("211725"))
			img.set_pixelv(p, Color.WHITE if row[x] == "w" else Color("cfaf93") if row[x] == "s" else Color("694758"))
	_textures[id] = ImageTexture.create_from_image(img)
	return _textures[id]

static func for_profile(profile: Dictionary) -> String:
	match str(profile.motion):
		"ward", "guard": return "shield"
		"heal": return "leaf"
		"rally", "extend": return "chime"
		"mana", "refund_settle": return "coin"
	match str(profile.weapon):
		"bow": return "arrow"
		"crossbow": return "bolt"
		"ledger": return "coin"
		"talisman": return "seal"
		"medicine": return "leaf"
		"voice": return "chime"
		"forge", "cook": return "ember"
		"spell": return "ember" if profile.material == "fire" else "ice"
		"shield_blade", "blade_shield", "shield_spear", "sword_shield": return "shield"
		"halberd", "dao", "glaive": return "fang"
		"spear": return "petal" if profile.source == "F01" else "spark"
	return "spark"
