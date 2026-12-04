class_name SelectionBar
extends PanelContainer
## 링크 여러 개를 골랐을 때 화면 아래에 뜨는 막대: 전체 선택, 폴더 변경, 삭제, 취소.
## 쓰는 법: SelectionBar.attach(page, list, fab)

var _list: LinkList
var _fab: Control
var _count: Label


static func attach(page: Control, list: LinkList, fab: Control = null) -> SelectionBar:
	var bar: SelectionBar = SelectionBar.new()
	bar._list = list
	bar._fab = fab
	page.add_child(bar)
	list.selection_changed.connect(bar._update)
	bar._update()
	return bar


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	offset_top = -168
	var sb: StyleBoxFlat = UiKit.box(Color("#1F2937"), 0)
	add_theme_stylebox_override("panel", sb)
	var m: MarginContainer = MarginContainer.new()
	for s: String in ["left", "right"]:
		m.add_theme_constant_override("margin_" + s, 24)
	add_child(m)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	m.add_child(row)
	_count = Label.new()
	_count.add_theme_color_override("font_color", Color.WHITE)
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_count)
	for pair: Array in [["전체", _all], ["폴더", _move], ["삭제", _delete], ["취소", _cancel]]:
		var b: Button = UiKit.button(pair[0], pair[1])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(150, UiKit.MIN_TOUCH)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if pair[0] == "삭제":
			b.add_theme_color_override("font_color", Color("#DC2626"))
		row.add_child(b)


func _update() -> void:
	visible = _list.selecting
	if _fab != null:
		_fab.visible = not _list.selecting
	if _count != null:
		_count.text = "%d개 선택" % _list.selected.size()


func _all() -> void:
	_list.select_all()


func _move() -> void:
	var ids: Array = _list.selected_ids()
	if ids.is_empty():
		Dlg.toast("먼저 링크를 골라 주세요")
		return
	Dlg.pick_folders_many(ids, _list.stop_selecting)


func _delete() -> void:
	var ids: Array = _list.selected_ids()
	if ids.is_empty():
		Dlg.toast("먼저 링크를 골라 주세요")
		return
	Dlg.confirm("링크 %d개를 삭제할까요?" % ids.size(), func() -> void:
		var n: int = Store.delete_links(ids)
		_list.stop_selecting()
		Dlg.toast("%d개를 삭제했어요" % n), "삭제")


func _cancel() -> void:
	_list.stop_selecting()
