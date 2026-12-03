class_name SearchPage
extends Control
## 검색: 입력할 때마다 제목, 메모, 태그, URL에서 부분 일치로 거른다.

const MAX_TAGS: int = 12

var _edit: LineEdit
var _list: LinkList
var _tags: HFlowContainer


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
	# 자주 쓴 태그 칩: 누르면 그 태그로 검색, 다시 누르면 해제.
	var tm: MarginContainer = MarginContainer.new()
	tm.add_theme_constant_override("margin_left", 32)
	tm.add_theme_constant_override("margin_right", 32)
	_tags = HFlowContainer.new()
	_tags.add_theme_constant_override("h_separation", 10)
	_tags.add_theme_constant_override("v_separation", 10)
	tm.add_child(_tags)
	col.add_child(tm)
	_list = LinkList.new()
	_list.show_folder = true
	_list.link_tapped.connect(Dlg.open_link)
	_list.link_long_pressed.connect(func(l: Dictionary) -> void: Dlg.link_menu(l, _list))
	col.add_child(_list)
	SelectionBar.attach(self, _list)
	Store.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var q: String = _edit.text.strip_edges()
	_list.empty_text = "검색어를 입력하거나 태그를 눌러 보세요" if q.is_empty() else "검색 결과가 없어요"
	_list.set_links(Store.search(q))
	_refresh_tags(q)


func _refresh_tags(q: String) -> void:
	for c: Node in _tags.get_children():
		_tags.remove_child(c)
		c.queue_free()
	var n: int = 0
	for t: Dictionary in Store.all_tags():
		if n >= MAX_TAGS:
			break
		var tag: String = "#" + str(t["tag"])
		var active: bool = q == tag
		var chip: Control = UiKit.tag_chip(("✓ " if active else "") + tag, func() -> void:
			_edit.text = "" if active else tag
			_refresh(), 30)
		_tags.add_child(chip)
		n += 1
