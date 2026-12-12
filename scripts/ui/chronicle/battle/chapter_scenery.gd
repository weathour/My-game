extends RefCounted
## Use sprite regions from the unmodified transparent master. Cover is anchored
## at its physical foot, leaving a narrow shadow over its actual contact area.
const ATLAS := preload("res://assets/maps/white-gate/cover-atlas.png")
const REGIONS := {
	"stele":Rect2(100,13,254,415), "cart":Rect2(453,115,411,296),
	"stone_lantern":Rect2(987,13,234,415), "grain":Rect2(16,530,394,219),
	"palisade":Rect2(452,477,409,277), "capstan":Rect2(939,481,325,282),
	"battlement":Rect2(16,831,399,308), "oil_jar":Rect2(521,854,258,294),
	"ghost_lantern":Rect2(982,821,234,339)
}
const MOODS := {
	"B01":"452e1d", "B02":"292036", "B03":"442329", "B04":"64452d",
	"B05":"251540", "B06":"173534", "B07":"3e232b", "B08":"144352",
	"B09":"50332b", "B10":"242339", "B11":"403139", "B13":"34414a",
	"B14":"18384a", "B15":"542828", "B16":"30314d", "B17":"421b24"
}

static func floor_detail(p: CanvasItem, stage: String, arena: Rect2, visible: Rect2, time: float) -> void:
	if not MOODS.has(stage): return
	p.draw_rect(arena, Color(MOODS[stage], .19))
	# Players can tell the last walkable course from the mirrored scenery beyond.
	for span in [Rect2(0, 0, arena.size.x, 40), Rect2(0, arena.end.y - 40, arena.size.x, 40),
			Rect2(0, 40, 34, arena.size.y - 80), Rect2(arena.end.x - 34, 40, 34, arena.size.y - 80)]:
		if visible.intersects(span): p.draw_rect(span, Color("191722", .7))
	p.draw_rect(arena.grow(-38), Color("c6a674", .39), false, 2.0)
	var river := stage in ["B08","B14","B16"]
	var camp := stage in ["B03","B09","B15"]
	if river:
		# Cool glints follow the tide. No closed rings or bright attack colours.
		for i in 196:
			var point := Vector2((i * 571 + 61) % 3200, (i * 109 + 95) % 1800)
			if not visible.grow(64).has_point(point): continue
			var wave := sin(time * 1.32 + i)
			var width := 11.0 + (i % 5) * 6 + wave * 5.0
			var stroke := Vector2(width, -1.0)
			p.draw_line(point - stroke, point + stroke, Color("98cfcc", .15 + wave * .055), 1.8)
			p.draw_line(point + Vector2(-3, 4), point + Vector2(width * .58, 4), Color("adc9c8", .11), 1)
	elif camp or stage in ["B01", "B04"]:
		var rise := -.11 if stage in ["B01","B15"] else .06
		for n in 42:
			var x := n * 80.0
			var y := 900 + rise * (x - 1600) + sin(n * .2) * 18
			for offset in [-89, 89]:
				var at := Vector2(x, y + offset)
				if not visible.grow(100).has_point(at): continue
				var end := at + Vector2(68 - n % 3 * 8, rise * 72)
				p.draw_line(at, end, Color("211722", .24), 9, true)
				p.draw_line(at + Vector2(0, 4), end + Vector2(0, 4), Color("b38b62", .24), 1.5, true)
	else:
		# Torn paper offerings and ribbons sit flat on old stone.
		for i in 96:
			var a := Vector2((i * 673 + 128) % 3200, (i * 197 + 611) % 1800)
			if not visible.grow(36).has_point(a): continue
			var b := a + Vector2.from_angle(i * 1.73) * (13 + i % 11)
			p.draw_line(a, b, Color("cfaa6c" if i % 3 else "954139", .28), 6.0)
			p.draw_line(a.lerp(b, .27), a.lerp(b,.74), Color("332132", .32), 2.0)

static func draw_cover(p: CanvasItem, state: Dictionary, pool: Texture2D) -> void:
	var foot: Vector2 = state.a.lerp(state.b, .5)
	var radius: float = state.radius
	var width := 2.0 * (radius + foot.distance_to(state.a))
	var destructible: bool = state.kind in ["oil_jar", "ghost_lantern"]
	var shade := Vector2(width * 1.54, radius * 1.85)
	p.draw_texture_rect(pool, Rect2(foot - shade * .5, shade), false, Color("150f1c", .94))
	if not destructible:
		var rim := PackedVector2Array()
		for i in 19:
			var angle := i * PI / 18.0
			rim.append(foot + Vector2(cos(angle) * width * .5, sin(angle) * radius * .72))
		p.draw_polyline(rim, Color("c4a574", .45), 1.65, true)
	var region: Rect2 = REGIONS[state.kind]
	var size := region.size * minf(width / region.size.x, 121.0 / region.size.y)
	var offset := Vector2(size.x * .5, size.y - radius * .44)
	var tint := Color.WHITE if destructible else Color("e1d9d3")
	p.draw_texture_rect_region(ATLAS, Rect2((foot - offset).round(), size.round()), region, tint)
