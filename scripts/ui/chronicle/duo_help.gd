extends RefCounted

const T := preload("res://scripts/ui/chronicle/chronicle_theme.gd")

const CATALOG := preload("res://scripts/content/duo_catalog.gd")

static func show_catalog(shell: Control) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "双辅助连携"
	dialog.ok_button_text = "返回整备"
	var guide_theme := shell.theme.duplicate() as Theme
	guide_theme.set_stylebox("panel", "AcceptDialog", T.box(Color("172722"), T.GOLD, 16))
	dialog.theme = guide_theme
	shell.add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(minf(620, shell.size.x - 90), minf(450, shell.size.y - 110))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.focus_mode = Control.FOCUS_ALL
	dialog.add_child(scroll)
	var column := T.column(scroll)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var matches := CATALOG.for_party(shell.session.data.party)
	column.add_child(T.paragraph("当前编队 · " + " / ".join(matches.map(func(guide): return guide.title)) if not matches.is_empty() else "当前编队尚未形成以下连携。", T.GOLD))
	for index in CATALOG.GUIDES.size():
		if index == 0 or index == 10:
			column.add_child(T.label("切换前台与通用连携" if index == 0 else "贾苇索留在前台", 18, T.GOLD, true))
		var guide := CATALOG.guide(index)
		var first: String = shell.session.characters[guide.members[0]].name
		var second: String = shell.session.characters[guide.members[1]].name
		column.add_child(T.label("%s · %s＋%s" % [guide.title, first, second], 15, T.LIGHT))
		column.add_child(T.paragraph(guide.summary, T.MUTED, 14))
	dialog.popup_centered()
	scroll.grab_focus()
