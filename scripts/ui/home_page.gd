class_name HomePage
extends Control
## 홈: 최근 저장한 링크.

var _list: LinkList


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var col: VBoxContainer = VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(col)
	var head: Label = UiKit.header("최근 저장")
	head.add_theme_constant_override("line_spacing", 0)
	var hm: MarginContainer = MarginContainer.new()
	hm.add_theme_constant_override("margin_left", 32)
	hm.add_child(head)
	col.add_child(hm)
	_list = LinkList.new()
	_list.show_folder = true
	_list.link_tapped.connect(Dlg.open_link)
	_list.link_long_pressed.connect(Dlg.link_menu)
	col.add_child(_list)
	add_child(UiKit.fab(func() -> void: Dlg.link_editor()))
	Store.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	_list.set_links(Store.links)
