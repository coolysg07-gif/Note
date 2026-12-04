class_name LinkList
extends ScrollContainer
## 링크 카드 목록. 탭과 길게 누르기를 신호로 알린다.

signal link_tapped(link: Dictionary)
signal link_long_pressed(link: Dictionary)
signal selection_changed

const MAX_SHOWN: int = 200

var empty_text: String = "저장한 링크가 없어요"
var show_folder: bool = false
## 폴더 안의 목록이면 그 폴더(미분류는 ""). 표시와 오른쪽 밀기가 이 폴더 기준이 된다.
var has_context: bool = false
var context_folder: String = ""
var _cheapest: Dictionary = {}
## 선택 모드: 누르면 선택/해제. selected는 id → true.
var selecting: bool = false
var selected: Dictionary = {}
var _box: VBoxContainer
var _links: Array[Dictionary] = []


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var margin: MarginContainer = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_bottom", 240)
	add_child(margin)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 20)
	margin.add_child(_box)


func start_selecting(first_id: String = "") -> void:
	selecting = true
	selected.clear()
	if not first_id.is_empty():
		selected[first_id] = true
	set_links(_links)
	selection_changed.emit()


func stop_selecting() -> void:
	selecting = false
	selected.clear()
	set_links(_links)
	selection_changed.emit()


func select_all() -> void:
	var all_on: bool = selected.size() == _links.size()
	selected.clear()
	if not all_on:
		for l: Dictionary in _links:
			selected[str(l["id"])] = true
	set_links(_links)
	selection_changed.emit()


func selected_ids() -> Array:
	return selected.keys()


func set_links(links: Array[Dictionary]) -> void:
	_links = links
	# 사라진 링크는 선택에서도 뺀다
	for id: Variant in selected.keys():
		if Store.get_link(str(id)).is_empty():
			selected.erase(id)
	for c: Node in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	if links.is_empty():
		var art: TextureRect = TextureRect.new()
		art.texture = load("res://assets/ui/illustrations/empty_state.png") as Texture2D
		art.custom_minimum_size = Vector2(0, 380)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.add_child(art)
		var l: Label = UiKit.muted_label(empty_text, 36)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_box.add_child(l)
		return
	_cheapest = Store.cheapest_ids(context_folder) if has_context else {}
	var shown: int = 0
	for link: Dictionary in links:
		if shown >= MAX_SHOWN:
			var more: Label = UiKit.muted_label("나머지는 검색으로 찾아 보세요 (상위 %d개만 표시)" % MAX_SHOWN)
			_box.add_child(more)
			break
		_box.add_child(_make_item(link))
		shown += 1


## 오른쪽 밀기 때 쓸 폴더: 폴더 안이면 그 폴더, 밖(검색)이면 링크가 담긴 첫 폴더(없으면 미분류).
func _swipe_folder(link: Dictionary) -> String:
	if has_context:
		return context_folder
	var ids: Array = Store.get_link(str(link["id"])).get("folder_ids", [])
	return "" if ids.is_empty() else str(ids[0])


func _make_item(link: Dictionary) -> Pressable:
	var item: Pressable = Pressable.new()
	var id: String = str(link["id"])
	var is_sel: bool = selecting and selected.has(id)
	var style: StyleBoxFlat = UiKit.card()
	if is_sel:
		style.bg_color = UiKit.COLOR_SOFT
		style.border_color = UiKit.COLOR_ACCENT
		style.set_border_width_all(4)
	item.add_theme_stylebox_override("panel", style)
	if selecting:
		var toggle_sel: Callable = func() -> void:
			if selected.has(id):
				selected.erase(id)
			else:
				selected[id] = true
			set_links(_links)
			selection_changed.emit()
		item.tapped.connect(toggle_sel)
		item.long_pressed.connect(toggle_sel)
	else:
		item.tapped.connect(func() -> void: link_tapped.emit(link))
		item.long_pressed.connect(func() -> void: link_long_pressed.emit(link))
		# 오른쪽 밀기: 내 정보의 설정대로 표시를 바꾼다(기본은 그 폴더 표시 중에서 고르기).
		var sw: Dictionary = Store.swipe_setting()
		item.swipe_left_text = "🗑 삭제"
		item.swipe_right_text = "🏷️ 표시" if sw["mode"] == "ask" else "%s %s" % [sw["emoji"], sw["name"]]
		item.swiped.connect(func(dir: int) -> void:
			if dir < 0:
				Dlg.delete_with_undo(link)
			else:
				Dlg.swipe_mark(link, _swipe_folder(link)))

	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for s: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + s, 20)
	item.add_child(margin)

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 24)
	margin.add_child(row)

	var url: String = str(link["url"])
	var domain: String = UrlUtil.domain(url)

	# 썸네일(상품 사진, 유튜브 화면 등)이 있을 때만 왼쪽에 보여 준다. 없으면 글자가 카드 폭을 다 쓴다.
	var tex: Texture2D = UiKit.thumb_texture(str(link["thumbnail_path"]))
	if tex != null:
		var thumb: TextureRect = TextureRect.new()
		thumb.custom_minimum_size = Vector2(168, 168)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.clip_contents = true
		thumb.texture = tex
		row.add_child(thumb)

	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	row.add_child(col)

	var title: Label = Label.new()
	title.text = str(link["title"]) if not str(link["title"]).is_empty() else domain
	var marks: String = Store.marks_text(link, context_folder) if has_context else Store.marks_text(link)
	if not marks.is_empty():
		title.text = marks + " " + title.text
	if is_sel:
		title.text = "☑ " + title.text
	title.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	title.max_lines_visible = 2
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.custom_minimum_size = Vector2(100, 0)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(title)

	var site: String = str(link["site_name"]) if not str(link["site_name"]).is_empty() else domain
	var meta: String = "%s · %s" % [site, UiKit.format_date(int(link["created_at"]))]
	if show_folder and not (link["folder_ids"] as Array).is_empty():
		meta += " · " + Store.link_folders_label(link)
	var meta_l: Label = UiKit.muted_label(meta)
	meta_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	meta_l.custom_minimum_size = Vector2(100, 0)
	col.add_child(meta_l)

	if not (link["tags"] as Array).is_empty():
		var chips: HFlowContainer = HFlowContainer.new()
		chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chips.add_theme_constant_override("h_separation", 8)
		chips.add_theme_constant_override("v_separation", 8)
		var shown_tags: int = 0
		for t: Variant in link["tags"]:
			if shown_tags >= 5:
				chips.add_child(UiKit.tag_chip("+%d" % ((link["tags"] as Array).size() - shown_tags)))
				break
			chips.add_child(UiKit.tag_chip("#" + str(t)))
			shown_tags += 1
		col.add_child(chips)
	var up: Dictionary = PriceUtil.unit_price(link)
	if up["ok"]:
		var prow: HBoxContainer = HBoxContainer.new()
		prow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		prow.add_theme_constant_override("separation", 12)
		var ptxt: String = PriceUtil.format_won(float(int(link["price"])))
		if not str(link["amount_text"]).is_empty():
			ptxt += " · %s" % str(link["amount_text"])
		ptxt += " · %s %s" % [up["label"], PriceUtil.format_won(float(up["value"]))]
		var pl: Label = UiKit.muted_label(ptxt, 28)
		pl.add_theme_color_override("font_color", UiKit.COLOR_TEXT)
		pl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pl.custom_minimum_size = Vector2(100, 0)
		prow.add_child(pl)
		if _cheapest.has(str(link["id"])):
			var badge: PanelContainer = PanelContainer.new()
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge.add_theme_stylebox_override("panel", UiKit.box(Color("#DCFCE7"), 12))
			var bl: Label = UiKit.muted_label(" 최저가 ", 26)
			bl.add_theme_color_override("font_color", Color("#166534"))
			badge.add_child(bl)
			prow.add_child(badge)
		col.add_child(prow)
	if not str(link["memo"]).is_empty():
		var ml: Label = UiKit.muted_label(str(link["memo"]))
		ml.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ml.custom_minimum_size = Vector2(100, 0)
		col.add_child(ml)
	return item
