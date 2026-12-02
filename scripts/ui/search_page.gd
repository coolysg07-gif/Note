class_name SearchPage
extends Control
## 검색: 입력할 때마다 제목, 메모, 태그, URL에서 부분 일치로 거른다.

var _edit: LineEdit
var _list: LinkList


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var col: VBoxContainer = VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 16)
	add_child(col)
	var hm: MarginContainer = MarginContainer.new()
	hm.add_theme_constant_override("margin_left", 32)
	hm.add_theme_constant_override("margin_right", 32)
	hm.add_theme_constant_override("margin_top", 24)
	_edit = UiKit.line_edit("제목, 메모, 태그, 주소 검색")
	_edit.text_changed.connect(func(_t: String) -> void: _refresh())
	_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var mag: TextureRect = TextureRect.new()
	mag.texture = UiKit.icon("search")
	mag.modulate = UiKit.COLOR_MUTED
	mag.custom_minimum_size = Vector2(64, 64)
	mag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mag)
	row.add_child(_edit)
	hm.add_child(row)
	col.add_child(hm)
	_list = LinkList.new()
	_list.show_folder = true
	_list.link_tapped.connect(Dlg.open_link)
	_list.link_long_pressed.connect(Dlg.link_menu)
	col.add_child(_list)
	Store.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var q: String = _edit.text.strip_edges()
	_list.empty_text = "검색어를 입력해 주세요" if q.is_empty() else "검색 결과가 없어요"
	_list.set_links(Store.search(q))
