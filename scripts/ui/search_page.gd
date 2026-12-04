class_name SearchPage
extends Control
## 검색: 입력할 때마다 제목, 메모, 태그, URL에서 부분 일치로 거른다.
## 위쪽 표시(이모지) 목록을 누르면 모든 폴더에서 그 표시가 붙은 링크를 한 번에 본다.

const MAX_TAGS: int = 12

var _edit: LineEdit
var _list: LinkList
var _tags: HFlowContainer
var _kinds: GridContainer
## 고른 표시 종류 {emoji, name}. 비면 표시로 거르지 않는다.
var _kind: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var col: VBoxContainer = VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 16)
	add_child(col)
	var hm: MarginContainer = _margin()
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
	# 표시(이모지) 전체 목록: 한 줄에 5개. 누르면 그 표시가 붙은 링크만, 다시 누르면 해제.
	var km: MarginContainer = _margin()
	_kinds = GridContainer.new()
	_kinds.columns = MarkFilter.PER_ROW
	_kinds.add_theme_constant_override("h_separation", 10)
	_kinds.add_theme_constant_override("v_separation", 10)
	km.add_child(_kinds)
	col.add_child(km)
	# 자주 쓴 태그 칩: 누르면 그 태그로 검색, 다시 누르면 해제.
	var tm: MarginContainer = _margin()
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


func _margin() -> MarginContainer:
	var m: MarginContainer = MarginContainer.new()
	m.add_theme_constant_override("margin_left", 32)
	m.add_theme_constant_override("margin_right", 32)
	return m


func _refresh() -> void:
	var q: String = _edit.text.strip_edges()
	var kinds: Array[Dictionary] = Store.all_mark_kinds()
	if not _kind.is_empty() and not kinds.any(func(k: Dictionary) -> bool: return k["emoji"] == _kind["emoji"] and k["name"] == _kind["name"]):
		_kind = {}   # 그 표시가 모든 폴더에서 지워졌으면 해제
	var result: Array[Dictionary] = []
	if _kind.is_empty():
		result = Store.search(q)
		_list.empty_text = "검색어를 입력하거나 표시·태그를 눌러 보세요" if q.is_empty() else "검색 결과가 없어요"
	else:
		var marked: Array[Dictionary] = Store.links_with_kind(str(_kind["emoji"]), str(_kind["name"]))
		if q.is_empty():
			result = marked
		else:
			var hits: Array[Dictionary] = Store.search(q)
			result.assign(marked.filter(func(l: Dictionary) -> bool: return hits.has(l)))
		_list.empty_text = "%s %s 표시한 링크가 없어요" % [_kind["emoji"], _kind["name"]]
	_list.set_links(result)
	_refresh_kinds(kinds)
	_refresh_tags(q)


func _refresh_kinds(kinds: Array[Dictionary]) -> void:
	for c: Node in _kinds.get_children():
		_kinds.remove_child(c)
		c.queue_free()
	for k: Dictionary in kinds:
		var n: int = Store.links_with_kind(str(k["emoji"]), str(k["name"])).size()
		var active: bool = not _kind.is_empty() and _kind["emoji"] == k["emoji"] and _kind["name"] == k["name"]
		var b: Button = MarkFilter._chip("%s %s%s" % [k["emoji"], k["name"], (" %d" % n) if n > 0 else ""], active)
		b.pressed.connect(func() -> void:
			_kind = {} if active else k
			_refresh())
		_kinds.add_child(b)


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
