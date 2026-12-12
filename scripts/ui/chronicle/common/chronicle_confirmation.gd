extends ColorRect
## The opener may have been replaced by a page reflow while this dialog was open.
const STYLE := preload("res://scripts/ui/chronicle/common/chronicle_theme.gd")
var opener: WeakRef

func setup(shell: Control, title: String, message: String, callback: Callable, cancellable: bool,
		default_cancel: bool, confirm_label: String, cancel_label: String) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if is_instance_valid(focus): opener = weakref(focus)
	color = Color(0.08, .1, .08, .78)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := STYLE.panel(center)
	panel.custom_minimum_size.x = 470
	var column := STYLE.column(panel)
	column.add_child(STYLE.label(title, 26, STYLE.INK, true))
	var scroll := ScrollContainer.new()
	scroll.name = "modal_content"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var content_height := maxf(64, (ceilf(message.length() / 25.0) + message.count("\n")) * 25)
	scroll.custom_minimum_size.y = minf(content_height, size.y - 220)
	if content_height > scroll.custom_minimum_size.y: scroll.focus_mode = Control.FOCUS_ALL
	column.add_child(scroll)
	var words := STYLE.paragraph(message)
	words.custom_minimum_size.x = 420
	scroll.add_child(words)
	var buttons := STYLE.row(column)
	var accept := func():
		shell.close_modal()
		if callback.is_valid(): callback.call()
	var label := confirm_label if not confirm_label.is_empty() else "确认" if cancellable else "知道了"
	var yes: Button = shell.action(buttons, label, accept, "modal_confirm", true)
	var no: Button
	if cancellable:
		no = shell.action(buttons, cancel_label if not cancel_label.is_empty() else "取消", shell.close_modal, "modal_cancel")
	var targets: Array = [yes, no] if cancellable else [yes]
	if scroll.focus_mode == Control.FOCUS_ALL: targets.append(scroll)
	for i in targets.size():
		targets[i].focus_next = targets[(i + 1) % targets.size()].get_path()
		targets[i].focus_previous = targets[(i + targets.size() - 1) % targets.size()].get_path()
	shell._focus_control.call_deferred(weakref(no if default_cancel and cancellable else yes))

func dismiss() -> void:
	queue_free()
	var target: Variant = opener.get_ref() if opener != null else null
	if is_instance_valid(target) and target.is_inside_tree(): target.grab_focus()
