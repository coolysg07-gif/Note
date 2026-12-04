class_name FoldersPage
extends Control
## 첫 탭: 폴더 목록 → 폴더 상세. 폴더 안은 🔗 링크 / 🖼 사진 두 칸으로 나눠 보여 준다.

var _content: Control
var _detail: bool = false
var _detail_id: String = ""
var _mark_filter: String = ""   # 폴더 안 표시 필터(다른 폴더로 가면 초기화)
var _tab: String = "links"      # 폴더 안에서 보고 있는 칸: links / photos
## 다시 그려도 같은 화면이면 스크롤 위치를 유지한다(썸네일이 채워지거나 표시를 바꿀 때 맨 위로 튀지 않게).
var _scroll: ScrollContainer
var _scroll_key: String = ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_content = Control.new()
	_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_content)
	Store.changed.connect(_refresh)
	_refresh()


func _view_key() -> String:
	return "%s|%s|%s|%s" % [_detail, _detail_id, _mark_filter, _tab]


func _refresh() -> void:
	var keep: int = -1
	if is_instance_valid(_scroll) and _scroll_key == _view_key():
		keep = _scroll.scroll_vertical
	_scroll = null
	for c: Node in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	if _detail and (_detail_id.is_empty() or not Store.get_folder(_detail_id).is_empty()):
		_build_detail()
	else:
		_detail = false
		_build_list()
	_scroll_key = _view_key()
	if keep > 0 and _scroll != null:
		var s: ScrollContainer = _scroll
		# 목록 크기가 정해진 뒤에 되돌린다
		(func() -> void:
			if is_instance_valid(s):
				s.scroll_vertical = keep).call_deferred()


func _margin(left: int = 32) -> MarginContainer:
	var m: MarginContainer = MarginContainer.new()
	m.add_theme_constant_override("margin_left", left)
	m.add_theme_constant_override("margin_right", 32)
	return m


func _build_list() -> void:
	var col: VBoxContainer = VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 16)
	_content.add_child(col)
	var top: MarginContainer = _margin()
	var row: HBoxContainer = HBoxContainer.new()
	var head: Label = UiKit.header("폴더")
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(head)
	var nb: Button = UiKit.icon_button("새 폴더", "plus", _new_folder)
	nb.custom_minimum_size = Vector2(260, UiKit.MIN_TOUCH)
	row.add_child(nb)
	top.add_child(row)
	col.add_child(top)

	var scroll: ScrollContainer = ScrollContainer.new()
	_scroll = scroll
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var m: MarginContainer = _margin()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(m)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	m.add_child(box)

	box.add_child(_folder_row("", "미분류"))
	for f: Dictionary in Store.sorted_folders():
		box.add_child(_folder_row(str(f["id"]), str(f["name"]), str(f.get("emoji", ""))))
	if Store.folders.is_empty():
		var hint: Label = UiKit.muted_label("'새 폴더'를 눌러 폴더를 만들어 보세요", 32)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.custom_minimum_size = Vector2(0, 200)
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.add_child(hint)
	# 아래쪽 여백: 마지막 폴더가 + 버튼에 가리지 않게
	var pad: Control = Control.new()
	pad.custom_minimum_size = Vector2(0, 200)
	box.add_child(pad)
	_content.add_child(UiKit.fab(func() -> void: Dlg.link_editor()))


func _folder_row(id: String, folder_name: String, emoji: String = "") -> Pressable:
	var item: Pressable = Pressable.new()
	item.custom_minimum_size = Vector2(0, 144)
	item.add_theme_stylebox_override("panel", UiKit.card())
	var m: MarginContainer = MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 32)
	m.add_theme_constant_override("margin_right", 32)
	item.add_child(m)
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(row)
	if emoji.is_empty():
		var fi: TextureRect = TextureRect.new()
		fi.texture = UiKit.icon("folder")
		fi.modulate = UiKit.COLOR_ACCENT
		fi.custom_minimum_size = Vector2(64, 64)
		fi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fi.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(fi)
	else:
		var el: Label = Label.new()
		el.text = emoji
		el.add_theme_font_size_override("font_size", 52)
		el.custom_minimum_size = Vector2(64, 64)
		el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		el.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		el.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		el.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(el)
	var name_l: Label = Label.new()
	name_l.text = "  " + folder_name
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_l)
	var np: int = Store.photos_in_folder(id).size()
	var cnt: Label = UiKit.muted_label("%d개%s" % [Store.link_count(id), (" · 사진 %d" % np) if np > 0 else ""], 32)
	cnt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(cnt)
	var chev: TextureRect = TextureRect.new()
	chev.texture = UiKit.icon("chevron_right")
	chev.modulate = UiKit.COLOR_MUTED
	chev.custom_minimum_size = Vector2(48, 48)
	chev.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chev.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(chev)
	item.tapped.connect(func() -> void:
		_detail = true
		_detail_id = id
		_mark_filter = ""
		_tab = "links"
		_refresh())
	if not id.is_empty():
		item.long_pressed.connect(func() -> void: _folder_menu(id))
	return item


func _folder_menu(id: String) -> void:
	var fname: String = Store.folder_label(id)
	Dlg.actions(fname, [
		{"text": "이름 · 이모지 바꾸기", "icon": "edit", "call": func() -> void: Dlg.folder_editor(id)},
		{"text": "폴더 공유하기 (코드 복사)", "icon": "export", "call": func() -> void: Dlg.share_folder(id)},
		{"text": "삭제", "icon": "trash", "call": func() -> void:
			Dlg.confirm("'%s' 폴더를 삭제할까요?\n안에 있는 링크 %d개는 지워지지 않아요(다른 폴더에도 담긴 링크는 그대로, 아니면 '미분류'로). 사진은 '미분류'로 옮겨져요." % [fname, Store.link_count(id)],
				func() -> void:
					Store.delete_folder(id)
					Dlg.toast("폴더를 삭제했어요"), "삭제")},
	])


func _new_folder() -> void:
	Dlg.folder_editor()


## 가격을 입력한 링크가 있으면 단위별 최저가를 한눈에 보여 준다. 누르면 전체 순위.
func _price_summary() -> Control:
	if _detail_id.is_empty():
		return null
	var groups: Array = PriceUtil.groups(Store.links_in_folder(_detail_id))
	if groups.is_empty():
		return null
	var card: Pressable = Pressable.new()
	card.add_theme_stylebox_override("panel", UiKit.box(UiKit.COLOR_SOFT, 20))
	card.tapped.connect(func() -> void: Dlg.price_compare(_detail_id))
	var m: MarginContainer = MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 20)
	card.add_child(m)
	var v: VBoxContainer = VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)
	var head: Label = Label.new()
	head.text = "가격 비교 (눌러서 전체 보기)"
	head.add_theme_font_size_override("font_size", 30)
	head.add_theme_color_override("font_color", UiKit.COLOR_ACCENT)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	for g: Dictionary in groups:
		var items: Array = g["items"]
		var best: Dictionary = items[0]
		var link: Dictionary = best["link"]
		var title: String = str(link["title"]) if not str(link["title"]).is_empty() else UrlUtil.domain(str(link["url"]))
		var l: Label = Label.new()
		l.text = "%s 최저 %s · %s" % [g["label"], PriceUtil.format_won(float(best["value"])), title]
		if items.size() < 2:
			l.text += " (비교할 상품이 더 필요해요)"
		l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		l.max_lines_visible = 2
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.custom_minimum_size = Vector2(100, 0)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	var wrap: MarginContainer = _margin()
	wrap.add_theme_constant_override("margin_bottom", 12)
	wrap.add_child(card)
	return wrap


func _build_detail() -> void:
	var col: VBoxContainer = VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	_content.add_child(col)
	var top: MarginContainer = _margin(16)
	var row: HBoxContainer = HBoxContainer.new()
	var back: Button = UiKit.icon_button("뒤로", "back", func() -> void:
		_detail = false
		_refresh())
	back.custom_minimum_size = Vector2(200, UiKit.MIN_TOUCH)
	row.add_child(back)
	var head: Label = UiKit.header(Store.folder_label(_detail_id))
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(head)
	if not _detail_id.is_empty():
		var mb: Button = UiKit.icon_button("관리", "more", func() -> void: _folder_menu(_detail_id))
		mb.custom_minimum_size = Vector2(200, UiKit.MIN_TOUCH)
		row.add_child(mb)
	top.add_child(row)
	col.add_child(top)
	var in_folder: Array[Dictionary] = Store.links_in_folder(_detail_id)
	var photos: Array[Dictionary] = Store.photos_in_folder(_detail_id)
	col.add_child(_segment(in_folder.size(), photos.size()))
	var fab: Button = UiKit.fab(func() -> void:
		Dlg.add_menu(_detail_id, func() -> void:
			_tab = "photos"
			_refresh()))
	if _tab == "photos":
		_build_photos(col, photos)
		_content.add_child(fab)
		return
	var summary: Control = _price_summary()
	if summary != null:
		col.add_child(summary)
	var filter: MarkFilter = MarkFilter.new()
	filter.folder_id = _detail_id
	filter.current = _mark_filter
	var shown: Array[Dictionary] = filter.apply(in_folder)
	_mark_filter = filter.current
	filter.refresh(in_folder)
	filter.changed.connect(func(k: String) -> void:
		_mark_filter = k
		_refresh())
	var fm: MarginContainer = _margin()
	fm.add_theme_constant_override("margin_bottom", 12)
	fm.add_child(filter)
	col.add_child(fm)
	var list: LinkList = LinkList.new()
	list.has_context = true
	list.context_folder = _detail_id
	var mi: Dictionary = Store.mark_info(_mark_filter)
	list.empty_text = "이 폴더에는 링크가 없어요" if mi.is_empty() else "%s %s 표시한 링크가 없어요" % [mi["emoji"], mi["name"]]
	list.link_tapped.connect(Dlg.open_link)
	list.link_long_pressed.connect(func(l: Dictionary) -> void: Dlg.link_menu(l, list))
	list.set_links(shown)
	col.add_child(list)
	_scroll = list
	_content.add_child(fab)
	SelectionBar.attach(_content, list, fab)


## [🔗 링크 3] [🖼 사진 5] 두 칸 전환.
func _segment(n_links: int, n_photos: int) -> Control:
	var m: MarginContainer = _margin()
	m.add_theme_constant_override("margin_bottom", 12)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	m.add_child(row)
	for pair: Array in [["links", "🔗 링크 %d" % n_links], ["photos", "🖼 사진 %d" % n_photos]]:
		var key: String = pair[0]
		var active: bool = _tab == key
		var b: Button = Button.new()
		b.text = pair[1]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 100)
		b.add_theme_font_size_override("font_size", 32)
		var sb: StyleBoxFlat = UiKit.box(UiKit.COLOR_ACCENT if active else Color("#F3F4F6"), 50)
		for st: String in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, Color.WHITE if active else UiKit.COLOR_TEXT)
		b.pressed.connect(func() -> void:
			_tab = key
			_refresh())
		row.add_child(b)
	return m


## 사진 격자(한 줄 3칸 또는 5칸). 누르면 크게 보기, 길게 누르면 삭제.
func _build_photos(col: VBoxContainer, photos: Array[Dictionary]) -> void:
	var cols: int = Store.photo_columns()
	var bar: MarginContainer = _margin()
	bar.add_theme_constant_override("margin_bottom", 8)
	var br: HBoxContainer = HBoxContainer.new()
	var info: Label = UiKit.muted_label("누르면 크게 보기 · 길게 누르면 삭제", 26)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	br.add_child(info)
	var cb: Button = UiKit.button("한 줄 %d칸 → %d칸" % [cols, 8 - cols], func() -> void:
		Store.set_photo_columns(8 - cols))
	cb.custom_minimum_size = Vector2(300, 90)
	cb.add_theme_font_size_override("font_size", 26)
	br.add_child(cb)
	bar.add_child(br)
	col.add_child(bar)
	var scroll: ScrollContainer = ScrollContainer.new()
	_scroll = scroll
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var m: MarginContainer = _margin()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_bottom", 240)
	scroll.add_child(m)
	if photos.is_empty():
		var l: Label = UiKit.muted_label("사진이 없어요.\n+ 버튼 → '사진 추가'로 사진첩에서 넣어 보세요.", 32)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(0, 300)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		m.add_child(l)
		return
	var grid: GridContainer = GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_child(grid)
	# 화면 폭에 맞춰 정사각형 칸 크기를 정한다.
	var width: float = maxf(size.x, get_viewport_rect().size.x) - 64.0
	var cell: float = floorf((width - 8.0 * (cols - 1)) / cols)
	for i: int in photos.size():
		var p: Dictionary = photos[i]
		var item: Pressable = Pressable.new()
		item.custom_minimum_size = Vector2(cell, cell)
		item.add_theme_stylebox_override("panel", UiKit.box(Color("#E5E7EB"), 8))
		item.swipe_left_text = ""
		item.swipe_right_text = ""
		var t: TextureRect = TextureRect.new()
		t.texture = UiKit.thumb_texture(str(p["thumb"]))
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.clip_contents = true
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(t)
		var idx: int = i
		item.tapped.connect(func() -> void: Dlg.photo_viewer(photos, idx))
		item.long_pressed.connect(func() -> void: Dlg.photo_menu(photos, idx))
		grid.add_child(item)
