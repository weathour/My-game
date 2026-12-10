extends SceneTree
## Lossless render-cache contracts. Pixel readbacks occur only in this verification.
const P=preload("res://scripts/ui/chronicle/presentation/skill_presentation_profiles.gd")
const VFX=preload("res://scripts/ui/chronicle/presentation/chronicle_vfx_library.gd")
const V=preload("res://scripts/ui/chronicle/presentation/skill_presentation.gd")
var checks:=0
var failures:=0
func _init() -> void:call_deferred("run")
func expect(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func run() -> void:
	for ability in P.all_profiles():
		var raw: Dictionary=P.all_profiles()[ability]
		var compiled:=P.render_profile(raw.source,ability)
		expect(compiled.is_read_only(),ability+" compiled profile immutable")
		expect(is_same(compiled,P.render_profile(raw.source,ability)),ability+" stable render lookup shares one dictionary")
		for key in raw:expect(compiled[key]==raw[key],ability+" retains raw "+str(key))
		expect(compiled._palette_color==Color(str(raw.palette)) and compiled._accent_color==Color(str(raw.accent)),ability+" exact parsed colors")
		var edited:=P.profile(raw.source,ability);edited.palette="ff0000"
		expect(P.profile(raw.source,ability).palette==raw.palette and P.render_profile(raw.source,ability)._palette_color==Color(str(raw.palette)),ability+" public copies cannot contaminate render cache")
		var count:=3+int(raw.signature)%5
		for i in count+1:expect(compiled._glyph_outline[i]==Vector2.from_angle(TAU*i/count),ability+" exact static glyph vertex")
	var blade:=P.render_profile("JIA","JIA_basic",0)
	var spear:=P.render_profile("JIA","JIA_basic",1)
	expect(blade.weapon=="dao" and spear.weapon=="spear" and spear.motion=="thrust","JIA equipment variant has its own compiled entry")
	expect(P.render_profile("F05","curse_dot").source=="F05" and P.render_profile("F05","curse_dot").material=="curse","curse alias retains actual source identity")
	expect(P.render_profile("F02","guard_counter").motion=="guard","guard alias retains counter identity")
	var first := VFX.sheets()
	var second := VFX.sheets()
	expect(is_same(first, second) and first.is_read_only(), "all attempts share immutable VFX atlas data")
	for key in first:
		var sheet: Dictionary = first[key]
		expect(sheet.is_read_only() and sheet.texture == second[key].texture, key + " retained texture identity")
		expect(sheet.texture.get_size() == Vector2(sheet.cell.x * sheet.frames, sheet.cell.y), key + " exact source frame geometry")
		expect(VFX.frame_index(sheet, 0.0, false) == sheet.contact and VFX.frame_index(sheet, 1.0, false) == sheet.frames - 1,
			key + " contact starts at the authored hit pose and dissipates")
		expect(VFX.frame_index(sheet, .98, true) == sheet.contact and VFX.frame_index(sheet, 1.0, false, VFX.Playback.LOOP) == 0,
			key + " stable comfort pose and exact loop seam")
	var visible:=Rect2(0,0,100,100)
	expect(not V.effect_visible({"origin":Vector2(-1000,50),"radius":20.0},visible),"entirely offscreen small effect is not drawn")
	expect(V.effect_visible({"origin":Vector2(-200,50),"radius":240.0},visible),"offscreen center with overlapping large ring remains visible")
	expect(V.effect_visible({"origin":Vector2(-600,50),"radius":700.0,"kind":"slash"},visible),"long attack tip crossing viewport remains visible")
	expect(V.effect_visible({"origin":Vector2(-1000,50),"radius":0.0,"position_after":Vector2(50,50)},visible),"actual dash end inside viewport retains its trail")
	expect(V.effect_visible({"origin":Vector2(-10000,0),"phase":"benefit"},visible),"screen-space actual receiver text is never world-culled")
	var viewport:=SubViewport.new();viewport.size=Vector2i(200,100);root.add_child(viewport)
	var parent:=Node2D.new();parent.position=Vector2(30,50);parent.scale=Vector2(2,2);viewport.add_child(parent)
	var painter:=Node2D.new();painter.position=Vector2(10,5);parent.add_child(painter);await process_frame
	var projected:=V.world_view(painter,Vector2(-100,-50),2.0)
	expect(projected.is_equal_approx(Rect2(-10.5,-38,146,121)),"viewport projection accounts for parent scale/translation and world scale")
	viewport.free()
	print("CHRONICLE_SKILL_CACHE_SMOKE ","PASS" if failures==0 else "FAIL"," checks=",checks," failures=",failures)
	quit(1 if failures else 0)
