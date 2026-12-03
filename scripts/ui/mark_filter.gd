class_name MarkFilter
extends GridContainer
## 표시별로 링크를 거르는 칩 묶음: [전체] [❤️ 찜 3] ... [✏️ 편집]. 한 줄에 5개, 넘치면 아래 줄로.
## refresh(링크들)로 개수를 다시 세고, 칩을 누르면 changed(key)를 알린다. key가 비면 전체.

signal changed(key: String)

const PER_ROW: int = 5

var current: String = ""


func _init() -> void:
	columns = PER_ROW
	add_theme_constant_override("h_separation", 10)
	add_theme_constant_override("v_separation", 10)


## 지금 고른 표시로 거른 목록.
func apply(src: Array[Dictionary]) -> Array[Dictionary]:
	if not current.is_empty() and Store.mark_info(current).is_empty():
		current = ""   # 표시가 지워졌으면 전체로
	return Storage.filter_by_mark(src, current)


func refresh(src: Array[Dictionary]) -> void:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	_add_chip("전체", "", current.is_empty())
	for m: Dictionary in Store.marks:
		var n: int = Storage.filter_by_mark(src, str(m["key"])).size()
		_add_chip("%s %s%s" % [m["emoji"], m["name"], (" %d" % n) if n > 0 else ""], str(m["key"]), current == m["key"])
	var edit: Button = _chip("✏️ 편집", false)
	edit.pressed.connect(Dlg.mark_manager)
	add_child(edit)


func _add_chip(text: String, key: String, active: bool) -> void:
	var b: Button = _chip(text, active)
	b.pressed.connect(func() -> void:
		current = key
		changed.emit(key))
	add_child(b)


static func _chip(text: String, active: bool) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.add_theme_font_size_override("font_size", 28)
	b.custom_minimum_size = Vector2(0, 88)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb: StyleBoxFlat = UiKit.box(UiKit.COLOR_ACCENT if active else Color("#F3F4F6"), 44)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	for st: String in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, sb)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color.WHITE if active else UiKit.COLOR_TEXT)
	return b
