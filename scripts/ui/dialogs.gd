extends Node
## 자동 로드 "Dlg". 대화상자, 알림, 링크 추가/편집/메뉴를 한곳에서 처리한다.

var _toast_layer: CanvasLayer
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween


func _ready() -> void:
	_toast_layer = CanvasLayer.new()
	_toast_layer.layer = 100
	add_child(_toast_layer)
	_toast_panel = PanelContainer.new()
	_toast_panel.add_theme_stylebox_override("panel", UiKit.box(Color(0.1, 0.1, 0.12, 0.95), 40))
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label = Label.new()
	_toast_label.add_theme_color_override("font_color", Color.WHITE)
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m: MarginContainer = MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for s: String in ["left", "right"]:
		m.add_theme_constant_override("margin_" + s, 40)
	for s: String in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 24)
	m.add_child(_toast_label)
	_toast_panel.add_child(m)
	_toast_panel.modulate.a = 0.0
	_toast_layer.add_child(_toast_panel)


# ---------- 기본 부품 ----------

func toast(msg: String) -> void:
	_toast_label.text = msg
	_toast_panel.reset_size()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	_toast_panel.position = Vector2((vp.x - _toast_panel.size.x) / 2.0, vp.y - 360.0)
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_panel.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.8)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.4)


func _message(text: String) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(860, 0)
	return l


func confirm(text: String, on_ok: Callable, ok_text: String = "확인") -> void:
	_modal("확인", _message(text), ok_text, func() -> bool:
		on_ok.call()
		return true)


func info(title: String, text: String) -> void:
	_modal(title, _message(text), "확인", func() -> bool: return true, false)


## 항목: [{"text": String, "icon": String(선택), "call": Callable}, ...]. 항목을 누르면 닫고 실행한다.
func actions(title: String, items: Array) -> void:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	var holder: Array = []
	for it: Dictionary in items:
		var b: Button = UiKit.button(str(it["text"]))
		if it.has("icon"):
			UiKit.tint_icon(b, str(it["icon"]), UiKit.COLOR_TEXT)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var cb: Callable = it["call"]
		b.pressed.connect(func() -> void:
			(holder[0] as Node).queue_free()
			cb.call_deferred())
		box.add_child(b)
	holder.append(_modal(title, box, "닫기", func() -> bool: return true, false))


## 직접 만든 입력창. AcceptDialog의 엔터 처리가 한글 조합 중인 글자를 자르는 문제를 피한다.
## on_ok는 닫아도 되면 true를 돌려준다. 반환: 입력창 레이어(닫으려면 queue_free).
func _modal(title: String, content: Control, ok_text: String, on_ok: Callable, show_cancel: bool = true) -> CanvasLayer:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 50
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.067, 0.094, 0.153, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(960, 0)
	panel.add_theme_stylebox_override("panel", UiKit.card())
	center.add_child(panel)
	var m: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 36)
	panel.add_child(m)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	m.add_child(col)
	var t: Label = Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 44)
	col.add_child(t)
	col.add_child(content)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	# 버튼이 포커스를 가져가면 입력창의 한글 조합이 끊기므로 포커스를 받지 않게 한다.
	var cancel: Button = UiKit.button("취소", layer.queue_free)
	cancel.focus_mode = Control.FOCUS_NONE
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if show_cancel:
		row.add_child(cancel)
	else:
		cancel.free()
	var ok: Button = UiKit.button(ok_text, func() -> void:
		ImeGuard.flush_all(content)
		if on_ok.call():
			layer.queue_free())
	ok.focus_mode = Control.FOCUS_NONE
	ok.add_theme_stylebox_override("normal", UiKit.box(UiKit.COLOR_ACCENT))
	ok.add_theme_stylebox_override("hover", UiKit.box(UiKit.COLOR_ACCENT))
	ok.add_theme_stylebox_override("pressed", UiKit.box(Color("#4338CA")))
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		ok.add_theme_color_override(c, Color.WHITE)
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(ok)
	col.add_child(row)
	add_child(layer)
	return layer


func text_input(title: String, initial: String, on_ok: Callable) -> void:
	var edit: LineEdit = UiKit.line_edit("이름", initial)
	_modal(title, edit, "확인", func() -> bool:
		var t: String = edit.text.strip_edges()
		if t.is_empty():
			toast("이름을 입력해 주세요")
			return false
		on_ok.call(t)
		return true)
	edit.grab_focus.call_deferred()
	edit.select_all.call_deferred()


# ---------- 링크 ----------

func open_link(link: Dictionary) -> void:
	OS.shell_open(str(link["url"]))


func link_menu(link: Dictionary) -> void:
	var id: String = str(link["id"])
	var title: String = str(link["title"]) if not str(link["title"]).is_empty() else UrlUtil.domain(str(link["url"]))
	actions(title.left(30), [
		{"text": "브라우저로 열기", "icon": "open_external", "call": func() -> void: open_link(link)},
		{"text": "편집", "icon": "edit", "call": func() -> void: link_editor(link)},
		{"text": "폴더 이동", "icon": "folder", "call": func() -> void: pick_folder(id)},
		{"text": "주소 복사", "icon": "clipboard", "call": func() -> void:
			DisplayServer.clipboard_set(str(link["url"]))
			toast("주소를 복사했어요")},
		{"text": "삭제", "icon": "trash", "call": func() -> void:
			confirm("이 링크를 삭제할까요?", func() -> void:
				Store.delete_link(id)
				toast("삭제했어요"), "삭제")},
	])


func pick_folder(link_id: String) -> void:
	var items: Array = [{"text": "미분류", "icon": "folder", "call": func() -> void: Store.move_link(link_id, "")}]
	for f: Dictionary in Store.sorted_folders():
		var fid: String = str(f["id"])
		items.append({"text": str(f["name"]), "icon": "folder", "call": func() -> void: Store.move_link(link_id, fid)})
	actions("폴더 선택", items)


## 링크 추가(link가 비어 있을 때) 또는 편집.
func link_editor(link: Dictionary = {}, prefill_url: String = "", folder_id: String = "") -> void:
	var editing: bool = not link.is_empty()
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)

	var url_edit: LineEdit = UiKit.line_edit("example.com (https:// 는 생략 가능)", str(link.get("url", prefill_url)))
	var title_edit: LineEdit = UiKit.line_edit("제목 (비워 두면 자동으로 채워요)", str(link.get("title", "")))
	var old_price: int = int(link.get("price", 0))
	var price_edit: LineEdit = UiKit.line_edit("가격 (원, 가격을 비교할 때만)", str(old_price) if old_price > 0 else "")
	price_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	var amount_edit: LineEdit = UiKit.line_edit("용량/수량 (예: 500g, 1.5L, 12개, 200g x 3)", str(link.get("amount_text", "")))
	var tags_edit: LineEdit = UiKit.line_edit("태그 (띄어쓰기로 구분)", _tags_text(link))
	var memo_edit: LineEdit = UiKit.line_edit("한 줄 메모", str(link.get("memo", "")))
	var folder_opt: OptionButton = OptionButton.new()
	folder_opt.custom_minimum_size = Vector2(0, UiKit.MIN_TOUCH)
	var folder_ids: Array[String] = [""]
	folder_opt.add_item("미분류")
	var current_folder: String = str(link.get("folder_id", folder_id))
	for f: Dictionary in Store.sorted_folders():
		folder_ids.append(str(f["id"]))
		folder_opt.add_item(str(f["name"]))
	folder_opt.select(maxi(folder_ids.find(current_folder), 0))

	for pair: Array in [["주소", url_edit], ["제목", title_edit], ["폴더", folder_opt], ["가격", price_edit], ["용량/수량", amount_edit], ["태그", tags_edit], ["메모", memo_edit]]:
		box.add_child(UiKit.muted_label(pair[0], 30))
		box.add_child(pair[1])
	if editing:
		box.add_child(UiKit.button("미리보기 다시 가져오기", func() -> void:
			toast("가져오는 중...")
			_fill_preview(str(link["id"]), true)))

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 1000)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	_modal("링크 편집" if editing else "링크 추가", scroll, "저장", func() -> bool:
		var url: String = UrlUtil.normalize(url_edit.text)
		if not UrlUtil.is_valid(url):
			toast("올바른 링크가 아니에요")
			return false
		var dup: Dictionary = Store.find_link_by_url(url)
		if not dup.is_empty() and str(dup["id"]) != str(link.get("id", "")):
			toast("이미 저장된 링크예요 (%s)" % Store.folder_name(str(dup["folder_id"])))
			return false
		var price_text: String = price_edit.text.replace(",", "").replace("원", "").strip_edges()
		if not price_text.is_empty() and not (price_text.is_valid_int() and price_text.to_int() >= 0):
			toast("가격은 숫자로 입력해 주세요")
			return false
		if not PriceUtil.parse_amount(amount_edit.text)["ok"]:
			toast("용량/수량을 읽지 못했어요 (예: 500g, 1.5L, 12개)")
			return false
		var fields: Dictionary = {
			"price": price_text.to_int() if not price_text.is_empty() else 0,
			"amount_text": amount_edit.text.strip_edges(),
			"url": url, "title": title_edit.text.strip_edges(),
			"folder_id": folder_ids[folder_opt.selected],
			"tags": Array(tags_edit.text.replace(",", " ").split(" ", false)),
			"memo": memo_edit.text.strip_edges(),
		}
		if editing:
			Store.update_link(str(link["id"]), fields)
			toast("수정했어요")
		else:
			var created: Dictionary = Store.add_link(fields)
			toast("저장했어요")
			_fill_preview(str(created["id"]), false)
		return true)


## 폴더 안에서 같은 단위끼리 환산가를 비교해 보여 준다.
func price_compare(folder_id: String) -> void:
	var groups: Array = PriceUtil.groups(Store.links_in_folder(folder_id))
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if groups.is_empty():
		col.add_child(UiKit.muted_label("가격을 입력한 링크가 없어요.\n링크 편집에서 가격과 용량/수량을 넣어 주세요.", 32))
	for g: Dictionary in groups:
		var items: Array = g["items"]
		var head: Label = Label.new()
		head.text = "%s 가격 순위" % g["label"]
		head.add_theme_font_size_override("font_size", 40)
		col.add_child(head)
		var lowest: float = float(items[0]["value"])
		var rank: int = 0
		for it: Dictionary in items:
			rank += 1
			var link: Dictionary = it["link"]
			var value: float = float(it["value"])
			var is_low: bool = PriceUtil.is_lowest(value, lowest) and items.size() > 1
			var card: PanelContainer = PanelContainer.new()
			card.add_theme_stylebox_override("panel", UiKit.box(Color("#DCFCE7") if is_low else UiKit.COLOR_SOFT, 20))
			var m: MarginContainer = MarginContainer.new()
			for side: String in ["left", "right", "top", "bottom"]:
				m.add_theme_constant_override("margin_" + side, 20)
			card.add_child(m)
			var v: VBoxContainer = VBoxContainer.new()
			m.add_child(v)
			var title: String = str(link["title"]) if not str(link["title"]).is_empty() else UrlUtil.domain(str(link["url"]))
			var t: Label = Label.new()
			t.text = "%d. %s" % [rank, title]
			t.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
			t.max_lines_visible = 2
			t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			t.custom_minimum_size = Vector2(100, 0)
			v.add_child(t)
			var amount: String = str(link["amount_text"])
			var detail: String = "%s%s → %s %s" % [
				PriceUtil.format_won(float(int(link["price"]))),
				(" · " + amount) if not amount.is_empty() else "",
				g["label"], PriceUtil.format_won(value)]
			var d: Label = UiKit.muted_label(detail, 32)
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d.custom_minimum_size = Vector2(100, 0)
			v.add_child(d)
			if items.size() > 1:
				var note: Label = Label.new()
				note.add_theme_font_size_override("font_size", 30)
				if is_low:
					note.text = "최저가"
					note.add_theme_color_override("font_color", Color("#166534"))
				else:
					note.text = "최저가보다 %d%% 비싸요" % int(roundf((value / lowest - 1.0) * 100.0))
					note.add_theme_color_override("font_color", Color("#B91C1C"))
				v.add_child(note)
			col.add_child(card)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 900)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(col)
	_modal("가격 비교 — %s" % Store.folder_name(folder_id), scroll, "닫기", func() -> bool: return true, false)


func _tags_text(link: Dictionary) -> String:
	var out: PackedStringArray = PackedStringArray()
	for t: Variant in link.get("tags", []):
		out.append(str(t))
	return " ".join(out)


## 저장 직후 백그라운드로 미리보기를 채운다. 실패해도 저장은 유지된다.
func _fill_preview(link_id: String, notify: bool) -> void:
	var l: Dictionary = Store.get_link(link_id)
	if l.is_empty():
		return
	var p: Dictionary = await Preview.fetch(str(l["url"]), link_id)
	var cur: Dictionary = Store.get_link(link_id)
	if cur.is_empty():
		return
	if p["ok"]:
		var upd: Dictionary = {"site_name": p["site_name"]}
		if str(cur["title"]).is_empty() or notify:
			if not str(p["title"]).is_empty():
				upd["title"] = p["title"]
		if not str(p["thumbnail_path"]).is_empty():
			upd["thumbnail_path"] = p["thumbnail_path"]
		Store.update_link(link_id, upd)
		if notify:
			toast("미리보기를 채웠어요")
	elif notify:
		toast("미리보기를 가져오지 못했어요")
