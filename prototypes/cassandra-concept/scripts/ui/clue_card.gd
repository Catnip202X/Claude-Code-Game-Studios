# PROTOTYPE - NOT FOR PRODUCTION
class_name ClueCard
extends PanelContainer
## A draggable pinned record on the clue board.

signal moved
signal activated(entry_id: String)

var entry_id: String = ""
var _dragging: bool = false


func setup(id: String, title: String, kind: String) -> void:
	entry_id = id
	custom_minimum_size = Vector2(160, 64)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#e8dcb8")
	sb.set_border_width_all(2)
	sb.border_color = Color("#3b2f1e")
	sb.set_content_margin_all(8)
	add_theme_stylebox_override("panel", sb)
	var box := VBoxContainer.new()
	add_child(box)
	var k := Label.new()
	k.text = kind.to_upper()
	k.add_theme_font_size_override("font_size", 11)
	k.add_theme_color_override("font_color", Color("#7a6a4a"))
	box.add_child(k)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 16)
	t.add_theme_color_override("font_color", Color("#1d160c"))
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(t)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for c in box.get_children():
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE


func center_point() -> Vector2:
	return position + size / 2.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			move_to_front()
			if event.double_click:
				activated.emit(entry_id)
	elif event is InputEventMouseMotion and _dragging:
		var parent_size := (get_parent() as Control).size
		position = (position + event.relative).clamp(Vector2.ZERO, (parent_size - size).max(Vector2.ZERO))
		moved.emit()
