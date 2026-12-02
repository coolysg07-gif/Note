class_name LinkList
extends ScrollContainer
## 링크 카드 목록. 탭과 길게 누르기를 신호로 알린다.

signal link_tapped(link: Dictionary)
signal link_long_pressed(link: Dictionary)

const MAX_SHOWN: int = 200

var empty_text: String = "저장한 링크가 없어요"
var show_folder: bool = false
var _box: VBoxContainer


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


func set_links(links: Array[Dictionary]) -> void:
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
	var shown: int = 0
	for link: Dictionary in links:
		if shown >= MAX_SHOWN:
			var more: Label = UiKit.muted_label("나머지는 검색으로 찾아 보세요 (상위 %d개만 표시)" % MAX_SHOWN)
			_box.add_child(more)
			break
		_box.add_child(_make_item(link))
		shown += 1


func _make_item(link: Dictionary) -> Pressable:
	var item: Pressable = Pressable.new()
	item.add_theme_stylebox_override("panel", UiKit.card())
	item.tapped.connect(func() -> void: link_tapped.emit(link))
	item.long_pressed.connect(func() -> void: link_long_pressed.emit(link))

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

	var thumb: TextureRect = TextureRect.new()
	thumb.custom_minimum_size = Vector2(168, 168)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.clip_contents = true
	var tex: Texture2D = UiKit.thumb_texture(str(link["thumbnail_path"]))
	if tex != null:
		thumb.texture = tex
		row.add_child(thumb)
	else:
		var ph: PanelContainer = PanelContainer.new()
		ph.custom_minimum_size = Vector2(168, 168)
		ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ph.add_theme_stylebox_override("panel", UiKit.box(UiKit.COLOR_SOFT, 20))
		var glyph: TextureRect = TextureRect.new()
		glyph.texture = UiKit.icon("link")
		glyph.modulate = UiKit.COLOR_ACCENT
		glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glyph.custom_minimum_size = Vector2(72, 72)
		glyph.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ph.add_child(glyph)
		row.add_child(ph)

	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	row.add_child(col)

	var title: Label = Label.new()
	title.text = str(link["title"]) if not str(link["title"]).is_empty() else domain
	title.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	title.max_lines_visible = 2
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.custom_minimum_size = Vector2(100, 0)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(title)

	var site: String = str(link["site_name"]) if not str(link["site_name"]).is_empty() else domain
	var meta: String = "%s · %s" % [site, UiKit.format_date(int(link["created_at"]))]
	if show_folder and not str(link["folder_id"]).is_empty():
		meta += " · " + Store.folder_name(str(link["folder_id"]))
	col.add_child(UiKit.muted_label(meta))

	var tags: PackedStringArray = PackedStringArray()
	for t: Variant in link["tags"]:
		tags.append("#" + str(t))
	if not tags.is_empty():
		var tl: Label = UiKit.muted_label(" ".join(tags))
		tl.add_theme_color_override("font_color", UiKit.COLOR_ACCENT)
		tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tl.custom_minimum_size = Vector2(100, 0)
		col.add_child(tl)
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
		if Store.cheapest_ids().has(str(link["id"])):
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
