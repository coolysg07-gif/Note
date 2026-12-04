extends Node
## 자동 로드 "Dlg". 대화상자, 알림, 링크 추가/편집/메뉴를 한곳에서 처리한다.

var _toast_layer: CanvasLayer
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_action: Button
var _toast_cb: Callable
var _toast_tween: Tween

## 폴더 이모지 고르기에 보여 줄 기본 이모지.
const FOLDER_EMOJIS: Array[String] = [
	"🛒", "🍎", "🥛", "🍳", "🍰", "☕", "👕", "👟",
	"💄", "🏠", "🛋️", "🧸", "🎁", "📚", "💻", "📱",
	"🎮", "🎵", "🎬", "✈️", "🏖️", "🚗", "💪", "💊",
	"🐶", "🌱", "💰", "📌", "⭐", "❤️", "🔥", "📁",
]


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
	var trow: HBoxContainer = HBoxContainer.new()
	trow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trow.add_theme_constant_override("separation", 32)
	trow.add_child(_toast_label)
	_toast_action = Button.new()
	_toast_action.flat = true
	_toast_action.focus_mode = Control.FOCUS_NONE
	_toast_action.custom_minimum_size = Vector2(0, 96)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_toast_action.add_theme_color_override(c, Color("#A5B4FC"))
	_toast_action.pressed.connect(func() -> void:
		_toast_panel.modulate.a = 0.0
		_toast_panel.visible = false
		var cb: Callable = _toast_cb
		_toast_cb = Callable()
		if cb.is_valid():
			cb.call())
	trow.add_child(_toast_action)
	m.add_child(trow)
	_toast_panel.add_child(m)
	_toast_panel.modulate.a = 0.0
	_toast_panel.visible = false
	_toast_layer.add_child(_toast_panel)


# ---------- 기본 부품 ----------

## action_text를 주면 알림 안에 버튼(예: 되돌리기)이 생기고 조금 더 오래 보인다.
## on_expire: 버튼을 누르지 않고 알림이 사라질 때 실행한다.
func toast(msg: String, action_text: String = "", on_action: Callable = Callable(), on_expire: Callable = Callable()) -> void:
	# 이전 알림의 만료 처리를 먼저 끝낸다(되돌리기 기회가 지나감).
	if _toast_tween != null:
		_toast_tween.kill()
		_finish_toast()
	_toast_label.text = msg
	_toast_action.text = action_text
	_toast_action.visible = not action_text.is_empty()
	_toast_cb = on_action
	_toast_panel.set_meta("expire", on_expire)
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_STOP if _toast_action.visible else Control.MOUSE_FILTER_IGNORE
	_toast_panel.visible = true
	_toast_panel.reset_size()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	_toast_panel.position = Vector2((vp.x - _toast_panel.size.x) / 2.0, vp.y - 360.0)
	_toast_panel.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(4.0 if _toast_action.visible else 1.8)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(_finish_toast)


func _finish_toast() -> void:
	_toast_panel.visible = false
	var expire: Callable = _toast_panel.get_meta("expire", Callable())
	_toast_panel.set_meta("expire", Callable())
	if _toast_cb.is_valid() and expire.is_valid():
		expire.call()
	_toast_cb = Callable()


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
## header를 주면 항목 위에 붙인다(예: 표시 버튼 줄).
func actions(title: String, items: Array, header: Control = null) -> void:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	if header != null:
		box.add_child(header)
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


## list를 주면 "여러 개 선택"으로 그 목록의 선택 모드를 시작할 수 있다.
## 표시 버튼: 폴더 안에서 열었으면 그 폴더의 표시, 검색처럼 폴더 밖이면 링크가 담긴 폴더마다 따로 보여 준다.
func link_menu(link: Dictionary, list: LinkList = null) -> void:
	var id: String = str(link["id"])
	var title: String = str(link["title"]) if not str(link["title"]).is_empty() else UrlUtil.domain(str(link["url"]))
	var items: Array = [
		{"text": "브라우저로 열기", "icon": "open_external", "call": func() -> void: open_link(link)},
		{"text": "편집", "icon": "edit", "call": func() -> void: link_editor(link)},
		{"text": "폴더 변경", "icon": "folder", "call": func() -> void:
			pick_folders(link["folder_ids"], "담을 폴더", func(fids: Array) -> void:
				Store.set_link_folders(id, fids)
				toast("'%s'에 담았어요" % Store.link_folders_label(Store.get_link(id))))},
		{"text": "주소 복사", "icon": "clipboard", "call": func() -> void:
			DisplayServer.clipboard_set(str(link["url"]))
			toast("주소를 복사했어요")},
	]
	if list != null:
		items.append({"text": "여러 개 선택해서 정리", "icon": "check", "call": func() -> void: list.start_selecting(id)})
	items.append({"text": "삭제", "icon": "trash", "call": func() -> void: delete_with_undo(link)})
	# 표시는 누르는 즉시 켜고 끈다. 메뉴는 닫히지 않는다.
	var owners: Array = [list.context_folder] if list != null and list.has_context else Store._owners(link)
	var marks: Array = (link.get("marks", []) as Array).duplicate()
	var header: VBoxContainer = VBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	for fid: Variant in owners:
		if owners.size() > 1:
			header.add_child(UiKit.muted_label(Store.folder_label(str(fid)), 26))
		header.add_child(mark_row(marks, func(key: String, _on: bool) -> void: Store.toggle_mark(id, key), str(fid)))
	actions(title.left(30), items, header)


## 표시 켜고 끄기 버튼 묶음(한 줄에 5개, 넘치면 아래 줄). folder_id 폴더의 표시만 보여 준다.
## marks는 켜진 key 배열(이 함수가 직접 고친다). on_toggle(key, on)
func mark_row(marks: Array, on_toggle: Callable, folder_id: String) -> GridContainer:
	var row: GridContainer = GridContainer.new()
	row.columns = MarkFilter.PER_ROW
	row.add_theme_constant_override("h_separation", 10)
	row.add_theme_constant_override("v_separation", 10)
	for m: Dictionary in Store.folder_marks(folder_id):
		var key: String = m["key"]
		var b: Button = Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.text = "%s %s" % [m["emoji"], m["name"]]
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 28)
		b.custom_minimum_size = Vector2(0, 100)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var off: StyleBoxFlat = UiKit.box(Color("#F3F4F6"), 50)
		var on_sb: StyleBoxFlat = UiKit.box(UiKit.COLOR_SOFT, 50)
		on_sb.set_border_width_all(3)
		on_sb.border_color = UiKit.COLOR_ACCENT
		for st: String in ["normal", "hover", "focus"]:
			b.add_theme_stylebox_override(st, off)
		for st: String in ["pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, on_sb)
		b.set_pressed_no_signal(marks.has(key))
		b.toggled.connect(func(on: bool) -> void:
			if on and not marks.has(key):
				marks.append(key)
			elif not on:
				marks.erase(key)
			on_toggle.call(key, on))
		row.add_child(b)
	return row


## 지우고 "되돌리기"를 잠깐 보여 준다. 되돌리지 않으면 그때 썸네일 파일을 지운다.
func delete_with_undo(link: Dictionary) -> void:
	var copy: Dictionary = Store.get_link(str(link["id"])).duplicate(true)
	if copy.is_empty():
		return
	Store.delete_link(str(copy["id"]), true)
	toast("삭제했어요", "되돌리기",
		func() -> void:
			Store.restore_link(copy)
			toast("되돌렸어요"),
		func() -> void: Store.purge_thumb(str(copy["thumbnail_path"])))


## 여러 폴더 고르기. 고른 폴더는 색이 바뀌고 오른쪽에 ✓. 하나도 안 고르면 미분류.
## on_done(고른 폴더 id 배열)
func pick_folders(selected: Array, title: String, on_done: Callable) -> void:
	var chosen: Array = selected.duplicate()
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	var folders: Array[Dictionary] = Store.sorted_folders()
	if folders.is_empty():
		box.add_child(UiKit.muted_label("폴더가 없어요. 폴더 탭에서 '새 폴더'를 먼저 만들어 주세요.", 30))
	for f: Dictionary in folders:
		var fid: String = str(f["id"])
		var b: Button = UiKit.button("")
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		var off: StyleBoxFlat = UiKit.card()
		var on_sb: StyleBoxFlat = UiKit.box(UiKit.COLOR_SOFT, 24)
		on_sb.set_border_width_all(4)
		on_sb.border_color = UiKit.COLOR_ACCENT
		for st: String in ["normal", "hover", "focus"]:
			b.add_theme_stylebox_override(st, off)
		for st: String in ["pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, on_sb)
		for st: StyleBoxFlat in [off, on_sb]:
			st.content_margin_left = 28
			st.content_margin_right = 28
		var paint: Callable = func(on: bool) -> void:
			b.text = Store.folder_label(fid)
			b.icon = UiKit.icon("check") if on else null
			b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			for c: String in ["icon_normal_color", "icon_pressed_color", "icon_hover_color", "icon_hover_pressed_color", "icon_focus_color"]:
				b.add_theme_color_override(c, UiKit.COLOR_ACCENT)
		b.set_pressed_no_signal(chosen.has(fid))
		paint.call(chosen.has(fid))
		b.toggled.connect(func(on: bool) -> void:
			if on and not chosen.has(fid):
				chosen.append(fid)
			elif not on:
				chosen.erase(fid)
			paint.call(on))
		box.add_child(b)
	var note: Label = UiKit.muted_label("여러 폴더를 고를 수 있어요. 하나도 고르지 않으면 '미분류'예요.", 26)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(100, 0)
	box.add_child(note)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	scroll.custom_minimum_size = Vector2(0, minf(folders.size() * 132.0 + 90.0, 1000.0))
	_modal(title, scroll, "확인", func() -> bool:
		on_done.call(chosen)
		return true)


## 여러 링크의 폴더를 한 번에 바꾼다. 처음에는 모든 링크에 공통인 폴더가 골라져 있다.
func pick_folders_many(ids: Array, on_done: Callable) -> void:
	var common: Array = []
	var first: bool = true
	for id: Variant in ids:
		var fids: Array = Store.get_link(str(id)).get("folder_ids", [])
		if first:
			common = fids.duplicate()
			first = false
		else:
			common = common.filter(func(x: Variant) -> bool: return fids.has(x))
	pick_folders(common, "%d개를 담을 폴더" % ids.size(), func(fids: Array) -> void:
		Store.set_links_folders(ids, fids)
		var label: String = "미분류" if fids.is_empty() else ", ".join(PackedStringArray(fids.map(func(x: Variant) -> String: return Store.folder_label(str(x)))))
		toast("%d개를 '%s'에 담았어요" % [ids.size(), label])
		on_done.call())


## 오른쪽으로 밀었을 때. 설정이 특정 표시면 그 폴더에서 같은 표시를 켜고 끄고,
## 그 폴더에 그 표시가 없거나 설정이 "매번 고르기"면 그 폴더의 표시 중에서 고르게 한다.
func swipe_mark(link: Dictionary, folder_id: String) -> void:
	var s: Dictionary = Store.swipe_setting()
	if s["mode"] == "mark":
		var key: String = Store.find_mark(folder_id, str(s["emoji"]), str(s["name"]))
		if not key.is_empty():
			var on: bool = Store.toggle_mark(str(link["id"]), key)
			toast("%s %s %s" % [s["emoji"], s["name"], "표시했어요" if on else "표시를 뺐어요"])
			return
	pick_mark(link, folder_id)


## 표시 하나 고르기(누르면 켜고 끄고 바로 닫힌다).
func pick_mark(link: Dictionary, folder_id: String) -> void:
	var id: String = str(link["id"])
	var list: Array = Store.folder_marks(folder_id)
	if list.is_empty():
		toast("이 폴더에는 표시가 없어요. ✏️ 편집에서 만들어 주세요")
		return
	var items: Array = []
	var cur: Array = Store.get_link(id).get("marks", [])
	for m: Dictionary in list:
		var key: String = m["key"]
		var on: bool = cur.has(key)
		items.append({"text": "%s  %s%s" % [m["emoji"], m["name"], "   ✓ 켜짐" if on else ""], "call": func() -> void:
			var now_on: bool = Store.toggle_mark(id, key)
			toast("%s %s %s" % [m["emoji"], m["name"], "표시했어요" if now_on else "표시를 뺐어요"])})
	actions("어떤 표시로 바꿀까요?", items)


## 내 정보 > 오른쪽 스와이프: 매번 고르기 / 특정 표시만. 모든 폴더의 표시 종류를 스크롤 목록으로 보여 준다.
func swipe_settings() -> void:
	var cur: Dictionary = Store.swipe_setting()
	var opts: Array = [{"label": "🏷️ 매번 고르기 (기본)", "value": {"mode": "ask"}}]
	for k: Dictionary in Store.all_mark_kinds():
		opts.append({"label": "%s %s만" % [k["emoji"], k["name"]], "value": {"mode": "mark", "emoji": k["emoji"], "name": k["name"]}})
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	var holder: Array = []
	for o: Dictionary in opts:
		var v: Dictionary = o["value"]
		var active: bool = v["mode"] == cur["mode"] and (v["mode"] == "ask" or (v["emoji"] == cur.get("emoji") and v["name"] == cur.get("name")))
		var b: Button = UiKit.button(str(o["label"]))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		var sb: StyleBoxFlat = UiKit.box(UiKit.COLOR_SOFT, 24) if active else UiKit.card()
		if active:
			sb.set_border_width_all(4)
			sb.border_color = UiKit.COLOR_ACCENT
		sb.content_margin_left = 28
		for st: String in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		if active:
			UiKit.tint_icon(b, "check", UiKit.COLOR_ACCENT)
			b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.pressed.connect(func() -> void:
			Store.set_swipe_setting(v)
			toast("오른쪽 밀기: " + str(o["label"]))
			(holder[0] as Node).queue_free())
		box.add_child(b)
	var note: Label = UiKit.muted_label("특정 표시를 골랐는데 그 폴더에 같은 표시가 없으면, 그 폴더의 표시 중에서 고르게 해요.", 26)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(100, 0)
	box.add_child(note)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	scroll.custom_minimum_size = Vector2(0, minf(opts.size() * 130.0 + 90.0, 1000.0))
	holder.append(_modal("오른쪽으로 밀 때", scroll, "닫기", func() -> bool: return true, false))
## 이모지 + 이름 입력 묶음(폴더, 표시, 폴더 불러오기에서 같이 쓴다).
## 반환: {box, name_edit, state}. state["emoji"]가 고른 이모지. empty_icon: 안 골랐을 때 흐리게 보여 줄 모양.
func _emoji_name_form(name_text: String, emoji: String, empty_icon: String, allow_none: bool) -> Dictionary:
	var state: Dictionary = {"emoji": emoji}
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	var name_edit: LineEdit = UiKit.line_edit("이름", name_text)
	var preview: Label = Label.new()
	preview.add_theme_font_size_override("font_size", 64)
	preview.custom_minimum_size = Vector2(110, 0)
	preview.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var show_emoji: Callable = func() -> void:
		var has: bool = not str(state["emoji"]).is_empty()
		preview.text = state["emoji"] if has else empty_icon
		preview.modulate.a = 1.0 if has else 0.35
	show_emoji.call()
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	top.add_child(preview)
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_edit)
	box.add_child(top)
	box.add_child(UiKit.muted_label("이모지 (다시 누르면 빼요)" if allow_none else "이모지", 30))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for e: String in FOLDER_EMOJIS:
		var b: Button = Button.new()
		b.text = e
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 52)
		b.custom_minimum_size = Vector2(100, 100)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			state["emoji"] = "" if state["emoji"] == e and allow_none else e
			show_emoji.call())
		grid.add_child(b)
	box.add_child(grid)
	var custom: LineEdit = UiKit.line_edit("다른 이모지는 키보드로 입력")
	custom.text_changed.connect(func(t: String) -> void:
		var s: String = t.strip_edges()
		if not s.is_empty():
			state["emoji"] = s.left(8)  # 피부색, 국기처럼 여러 글자로 된 이모지도 담는다
			show_emoji.call())
	box.add_child(custom)
	return {"box": box, "name_edit": name_edit, "state": state}


## 폴더 만들기(id가 비었을 때) 또는 이름/이모지 바꾸기.
func folder_editor(id: String = "") -> void:
	var f: Dictionary = Store.get_folder(id) if not id.is_empty() else {}
	var form: Dictionary = _emoji_name_form(str(f.get("name", "")), str(f.get("emoji", "")), "📁", true)
	var name_edit: LineEdit = form["name_edit"]
	_modal("폴더 편집" if not f.is_empty() else "새 폴더", form["box"], "저장", func() -> bool:
		var n: String = name_edit.text.strip_edges()
		if n.is_empty():
			toast("이름을 입력해 주세요")
			return false
		if f.is_empty():
			Store.add_folder(n, str(form["state"]["emoji"]))
		else:
			Store.update_folder(id, n, str(form["state"]["emoji"]))
		return true)
	if f.is_empty():
		name_edit.grab_focus.call_deferred()


# ---------- 표시 관리 ----------

## 폴더의 표시 목록: 눌러서 고치기, 순서 바꾸기, 지우기, 새로 만들기. 표시는 폴더마다 따로다.
func mark_manager(folder_id: String) -> void:
	var marks: Array = Store.folder_marks(folder_id)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	var holder: Array = []
	var rebuild: Callable = func() -> void:
		(holder[0] as Node).queue_free()
		mark_manager.call_deferred(folder_id)
	var n: int = marks.size()
	for i: int in n:
		var m: Dictionary = marks[i]
		var key: String = m["key"]
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var b: Button = UiKit.button("%s  %s" % [m["emoji"], m["name"]], func() -> void:
			mark_editor(key, folder_id, rebuild))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		row.add_child(b)
		for pair: Array in [["▲", -1, i > 0], ["▼", 1, i < n - 1]]:
			var mv: Button = UiKit.button(pair[0], func() -> void:
				Store.move_mark(key, pair[1])
				rebuild.call())
			mv.custom_minimum_size = Vector2(100, UiKit.MIN_TOUCH)
			mv.disabled = not pair[2]
			row.add_child(mv)
		var del: Button = UiKit.button("", func() -> void:
			var cnt: int = Storage.filter_by_mark(Store.links, key).size()
			confirm("'%s %s' 표시를 지울까요?%s" % [m["emoji"], m["name"],
				("\n링크 %d개에서 이 표시가 빠져요." % cnt) if cnt > 0 else ""], func() -> void:
					Store.delete_mark(key)
					rebuild.call(), "삭제"))
		UiKit.tint_icon(del, "trash", Color("#DC2626"))
		del.custom_minimum_size = Vector2(110, UiKit.MIN_TOUCH)
		row.add_child(del)
		box.add_child(row)
	var add: Button = UiKit.icon_button("새 표시 만들기", "plus", func() -> void: mark_editor("", folder_id, rebuild))
	box.add_child(add)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	# 줄 높이(버튼 120 + 간격 12) × (표시 수 + 만들기 버튼), 너무 길면 스크롤
	scroll.custom_minimum_size = Vector2(0, minf((n + 1) * 132.0, 1100.0))
	holder.append(_modal("표시 관리 — %s" % Store.folder_label(folder_id), scroll, "닫기", func() -> bool: return true, false))


## 표시 하나 만들기(key가 비었을 때) 또는 고치기. on_done: 저장 뒤 실행.
func mark_editor(key: String, folder_id: String, on_done: Callable = Callable()) -> void:
	var m: Dictionary = Store.mark_info(key) if not key.is_empty() else {}
	var form: Dictionary = _emoji_name_form(str(m.get("name", "")), str(m.get("emoji", "🏷️")), "🏷️", false)
	var name_edit: LineEdit = form["name_edit"]
	_modal("표시 편집" if not m.is_empty() else "새 표시", form["box"], "저장", func() -> bool:
		var nm: String = name_edit.text.strip_edges()
		if nm.is_empty():
			toast("이름을 입력해 주세요")
			return false
		var em: String = str(form["state"]["emoji"])
		if em.is_empty():
			em = "🏷️"
		if m.is_empty():
			Store.add_mark(folder_id, em, nm)
		else:
			Store.update_mark(key, em, nm)
		if on_done.is_valid():
			on_done.call()
		return true)
	if m.is_empty():
		name_edit.grab_focus.call_deferred()


# ---------- 폴더 공유 ----------

## 안드로이드 공유 창(main.gd가 넣어 준다). 없으면 복사만 한다.
var share_node: Node = null
## 내가 방금 공유한 코드. 앱으로 돌아왔을 때 클립보드의 내 코드를 "불러올까요?"로 묻지 않게 한다.
var last_shared_code: String = ""


## 폴더를 공유 코드로 만들어 복사하고, 안드로이드에서는 공유 창(카톡 등)을 띄운다.
func share_folder(folder_id: String) -> void:
	var payload: Dictionary = Store.folder_share_payload(folder_id)
	var count: int = (payload["l"] as Array).size()
	if count == 0:
		toast("공유할 링크가 없어요")
		return
	var code: String = ShareCode.encode(payload)
	last_shared_code = code
	var label: String = Store.folder_label(folder_id)
	var text: String = "[LinkNote] '%s' 폴더 (링크 %d개)\n이 메시지를 길게 눌러 전체를 복사한 뒤 LinkNote를 열면 폴더를 추가할 수 있어요.\n\n%s" % [label, count, code]
	DisplayServer.clipboard_set(text)
	if share_node != null and share_node.has_method("share_text"):
		share_node.call("share_text", "폴더 공유", "LinkNote 폴더: %s" % label, text)
	else:
		info("공유 코드를 복사했어요", "'%s' 폴더 (링크 %d개)를 코드로 복사했어요.\n카톡 등에 붙여 넣어 보내 주세요.\n\n받은 사람은 메시지를 복사한 뒤 LinkNote를 열면 바로 불러올 수 있어요. (내 정보 > 공유받은 폴더 불러오기)" % [label, count])


## 공유 코드로 폴더를 불러온다. text에 코드가 있으면 바로 확인 단계로, 없으면 붙여넣기 창부터.
func import_folder(text: String = "") -> void:
	if ShareCode.find(text).is_empty():
		var edit: LineEdit = UiKit.line_edit("받은 메시지나 코드를 붙여 넣으세요")
		var clip: String = DisplayServer.clipboard_get()
		if not ShareCode.find(clip).is_empty():
			edit.text = ShareCode.find(clip)
		_modal("공유받은 폴더 불러오기", edit, "다음", func() -> bool:
			if ShareCode.find(edit.text).is_empty():
				toast("공유 코드를 찾지 못했어요")
				return false
			import_folder.call_deferred(edit.text)
			return true)
		return
	var r: Dictionary = ShareCode.decode(text)
	if not r["ok"]:
		info("불러오기 실패", str(r["error"]))
		return
	var data: Dictionary = r["data"]
	var f: Dictionary = data.get("f", {}) if data.get("f", {}) is Dictionary else {}
	var count: int = (data.get("l", []) as Array).size() if data.get("l", []) is Array else 0
	var orig: String = str(f.get("n", "공유받은 폴더"))
	# 같은 이름이 있으면 "이름 (2)"로 제안. 원하는 다른 제목으로 바꿀 수 있다.
	var form: Dictionary = _emoji_name_form(Store.unique_folder_name(orig), str(f.get("e", "")), "📁", true)
	var box: VBoxContainer = form["box"]
	var about: Label = UiKit.muted_label("'%s' 폴더 · 링크 %d개\n원하는 이름으로 바꿔서 추가할 수 있어요." % [orig, count], 30)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size = Vector2(100, 0)
	box.add_child(about)
	box.move_child(about, 0)
	var name_edit: LineEdit = form["name_edit"]
	_modal("폴더 추가", box, "추가", func() -> bool:
		var n: String = name_edit.text.strip_edges()
		if n.is_empty():
			toast("이름을 입력해 주세요")
			return false
		var res: Dictionary = Store.import_shared_folder(data, n, str(form["state"]["emoji"]))
		var msg: String = "'%s' 폴더에 링크 %d개를 추가했어요." % [Store.folder_label(str(res["folder"]["id"])), res["added"]]
		if int(res["existing"]) > 0:
			msg += "\n이미 저장돼 있던 링크 %d개도 이 폴더에 함께 담았어요." % res["existing"]
		info("불러왔어요", msg)
		_fill_previews(res["new_ids"])
		return true)


## 불러온 링크들의 썸네일을 차례로 가져온다(한꺼번에 요청하지 않게).
func _fill_previews(ids: Array) -> void:
	for id: Variant in ids:
		await _fill_preview(str(id), false)


## 앱을 켤 때 썸네일이 없는 링크를 한 번씩 다시 시도한다(인터넷 권한이 없던 때 저장한 링크 등).
## 같은 실행 중에는 다시 시도하지 않고, 한 번에 MAX_THUMB_RETRY개까지만 한다.
const MAX_THUMB_RETRY: int = 60
var thumb_retry_enabled: bool = true
var _thumb_tried: Dictionary = {}


func fill_missing_thumbnails() -> void:
	if not thumb_retry_enabled:
		return
	var ids: Array = []
	for l: Dictionary in Store.links:
		var p: String = str(l["thumbnail_path"])
		if (p.is_empty() or not FileAccess.file_exists(p)) and not _thumb_tried.has(l["id"]):
			ids.append(l["id"])
			_thumb_tried[l["id"]] = true
		if ids.size() >= MAX_THUMB_RETRY:
			break
	await _fill_previews(ids)


# ---------- 사진 ----------

## 폴더 안 + 버튼: 링크 추가 / 사진 추가.
func add_menu(folder_id: String, on_photos: Callable = Callable()) -> void:
	actions("무엇을 추가할까요?", [
		{"text": "링크 추가", "icon": "plus", "call": func() -> void: link_editor({}, "", folder_id)},
		{"text": "사진 추가 (사진첩에서)", "icon": "import", "call": func() -> void: add_photos(folder_id, on_photos)},
	])


## 사진첩(안드로이드) 또는 파일 창(PC)에서 여러 장을 골라 폴더에 넣는다. on_done: 넣은 뒤 실행.
func add_photos(folder_id: String, on_done: Callable = Callable()) -> void:
	var fd: FileDialog = FileDialog.new()
	fd.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.use_native_dialog = true
	fd.filters = PackedStringArray(["*.jpg, *.jpeg, *.png, *.webp ; 사진", "image/jpeg, image/png, image/webp ; 사진"])
	fd.title = "추가할 사진"
	var done: Callable = func(paths: PackedStringArray) -> void:
		fd.queue_free()
		_import_photos(folder_id, paths, on_done)
	fd.files_selected.connect(done)
	fd.file_selected.connect(func(p: String) -> void: done.call(PackedStringArray([p])))
	fd.canceled.connect(fd.queue_free)
	get_tree().root.add_child(fd)
	fd.popup_centered(Vector2i(900, 1200))


func _import_photos(folder_id: String, paths: PackedStringArray, on_done: Callable) -> void:
	var ok: int = 0
	var fail: int = 0
	for p: String in paths:
		var r: Dictionary = PhotoFiles.import_file(p, Store.new_photo_id())
		if r["ok"]:
			Store.add_photo(folder_id, r)
			ok += 1
		else:
			fail += 1
	if ok > 0:
		toast("사진 %d장을 넣었어요%s" % [ok, (" (%d장은 읽지 못했어요)" % fail) if fail > 0 else ""])
		if on_done.is_valid():
			on_done.call()
	elif fail > 0:
		toast("사진을 읽지 못했어요 (JPG, PNG, WebP만 돼요)")


## 사진 크게 보기. 좌우로 밀거나 ‹ › 로 넘기고, 가운데를 누르면 닫는다. 편집 기능은 없다.
func photo_viewer(list: Array[Dictionary], index: int) -> void:
	if list.is_empty():
		return
	var state: Dictionary = {"i": clampi(index, 0, list.size() - 1), "down": Vector2.ZERO, "pressing": false}
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 60
	var bg: ColorRect = ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var img: TextureRect = TextureRect.new()
	img.set_anchors_preset(Control.PRESET_FULL_RECT)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(img)
	var counter: Label = Label.new()
	counter.add_theme_font_size_override("font_size", 34)
	counter.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	counter.set_anchors_preset(Control.PRESET_CENTER_TOP)
	counter.position.y = 40
	counter.grow_horizontal = Control.GROW_DIRECTION_BOTH
	counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(counter)
	var show: Callable = func() -> void:
		var p: Dictionary = list[state["i"]]
		var full: Image = Image.load_from_file(str(p["path"])) if FileAccess.file_exists(str(p["path"])) else null
		img.texture = ImageTexture.create_from_image(full) if full != null and not full.is_empty() else null
		if img.texture == null:
			img.texture = UiKit.thumb_texture(str(p["thumb"]))
		counter.text = "%d / %d   (가운데를 누르면 닫혀요)" % [int(state["i"]) + 1, list.size()]
	var go: Callable = func(d: int) -> void:
		var j: int = int(state["i"]) + d
		if j >= 0 and j < list.size():
			state["i"] = j
			show.call()
	for pair: Array in [["‹", -1, Control.PRESET_CENTER_LEFT], ["›", 1, Control.PRESET_CENTER_RIGHT]]:
		var b: Button = Button.new()
		b.text = pair[0]
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 96)
		for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, Color(1, 1, 1, 0.7))
		b.custom_minimum_size = Vector2(140, 300)
		b.set_anchors_and_offsets_preset(pair[2])
		b.grow_horizontal = Control.GROW_DIRECTION_BEGIN if pair[1] > 0 else Control.GROW_DIRECTION_END
		b.grow_vertical = Control.GROW_DIRECTION_BOTH
		b.pressed.connect(func() -> void: go.call(pair[1]))
		bg.add_child(b)
	bg.gui_input.connect(func(e: InputEvent) -> void:
		var pos: Variant = null
		var pressed: bool = false
		if e is InputEventScreenTouch:
			pos = (e as InputEventScreenTouch).position
			pressed = (e as InputEventScreenTouch).pressed
		elif e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			pos = (e as InputEventMouseButton).position
			pressed = (e as InputEventMouseButton).pressed
		if pos == null:
			return
		if pressed:
			state["down"] = pos
			state["pressing"] = true
		elif state["pressing"]:
			state["pressing"] = false
			var dx: float = (pos as Vector2).x - (state["down"] as Vector2).x
			if absf(dx) > 120.0:
				go.call(1 if dx < 0 else -1)   # 왼쪽으로 밀면 다음 사진
			elif (pos as Vector2).distance_to(state["down"]) < 30.0:
				layer.queue_free())
	show.call()
	get_tree().root.add_child(layer)


## 사진 길게 누르기: 크게 보기 / 삭제.
func photo_menu(list: Array[Dictionary], index: int) -> void:
	var p: Dictionary = list[index]
	actions("사진", [
		{"text": "크게 보기", "icon": "open_external", "call": func() -> void: photo_viewer(list, index)},
		{"text": "삭제", "icon": "trash", "call": func() -> void:
			confirm("이 사진을 삭제할까요?\n앱 안에 넣어 둔 사진만 지워지고, 사진첩의 원본은 그대로예요.", func() -> void:
				Store.delete_photo(str(p["id"]))
				toast("사진을 삭제했어요"), "삭제")},
	])


## 링크 추가(link가 비어 있을 때) 또는 편집.
## hint: 공유받은 글 전체. 페이지를 못 읽는 쇼핑몰(쿠팡 등)이어도 제목과 용량을 여기서 채울 수 있다.
func link_editor(link: Dictionary = {}, prefill_url: String = "", folder_id: String = "", hint: String = "") -> void:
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
	var chosen_folders: Array = (link.get("folder_ids", []) as Array).duplicate() if editing \
		else ([] if folder_id.is_empty() else [folder_id])
	var folder_btn: Button = UiKit.button("")
	folder_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	folder_btn.clip_text = true
	folder_btn.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiKit.tint_icon(folder_btn, "folder", UiKit.COLOR_MUTED)

	# 주소 아래에 자동 채우기 진행 상황을 보여 준다.
	var status: Label = UiKit.muted_label("", 28)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(100, 0)
	status.add_theme_color_override("font_color", UiKit.COLOR_ACCENT)
	status.visible = false
	for pair: Array in [["주소", url_edit], [null, status], ["제목", title_edit], ["폴더 (여러 개 가능)", folder_btn]]:
		if pair[0] != null:
			box.add_child(UiKit.muted_label(pair[0], 30))
		box.add_child(pair[1])

	# 가격/용량/태그/메모는 접어 두고 화살표로 연다. 상점 주소이거나 이미 값이 있으면 펼쳐 둔다.
	var details: VBoxContainer = VBoxContainer.new()
	details.add_theme_constant_override("separation", 14)
	var marks: Array = (link.get("marks", []) as Array).duplicate()
	details.add_child(UiKit.muted_label("표시", 30))
	# 표시는 폴더마다 따로라, 고른 폴더(없으면 미분류)의 표시를 폴더별로 보여 준다.
	var marks_box: VBoxContainer = VBoxContainer.new()
	marks_box.add_theme_constant_override("separation", 8)
	details.add_child(marks_box)
	var refresh_folders: Callable = func() -> void:
		var names: PackedStringArray = PackedStringArray()
		for fid: Variant in chosen_folders:
			names.append(Store.folder_label(str(fid)))
		folder_btn.text = "미분류" if names.is_empty() else ", ".join(names)
		for c: Node in marks_box.get_children():
			c.queue_free()
		var owners: Array = chosen_folders if not chosen_folders.is_empty() else [""]
		for fid: Variant in owners:
			if owners.size() > 1:
				marks_box.add_child(UiKit.muted_label(Store.folder_label(str(fid)), 26))
			marks_box.add_child(mark_row(marks, func(_k: String, _on: bool) -> void: pass, str(fid)))
	refresh_folders.call()
	folder_btn.pressed.connect(func() -> void:
		pick_folders(chosen_folders, "담을 폴더", func(fids: Array) -> void:
			chosen_folders.clear()
			chosen_folders.append_array(fids)
			refresh_folders.call()))
	for pair: Array in [["가격", price_edit], ["용량/수량", amount_edit], ["태그", tags_edit], ["메모", memo_edit]]:
		details.add_child(UiKit.muted_label(pair[0], 30))
		details.add_child(pair[1])
	var toggle: Button = UiKit.button("")
	toggle.flat = true
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	toggle.add_theme_constant_override("icon_max_width", 48)
	for c: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color",
			"font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		toggle.add_theme_color_override(c, UiKit.COLOR_MUTED)
	var set_open: Callable = func(open: bool) -> void:
		details.visible = open
		toggle.icon = UiKit.chevron(open)
		toggle.text = "표시 · 가격 · 용량 · 태그 · 메모"
	toggle.pressed.connect(func() -> void: set_open.call(not details.visible))
	var has_extra: bool = old_price > 0 or not str(link.get("amount_text", "")).is_empty() or not marks.is_empty() \
		or not _tags_text(link).is_empty() or not str(link.get("memo", "")).is_empty()
	set_open.call(has_extra or UrlUtil.is_shop(UrlUtil.normalize(url_edit.text)))
	url_edit.text_changed.connect(func(t: String) -> void:
		if not details.visible and UrlUtil.is_shop(UrlUtil.normalize(t)):
			set_open.call(true))
	box.add_child(toggle)
	box.add_child(details)

	# 페이지에서 제목/가격/용량 자동 채우기. 사용자가 직접 고친 칸은 건드리지 않는다.
	var ctx: Dictionary = {
		"url": url_edit, "status": status, "set_open": set_open, "seq": 0, "last_url": "",
		"fields": {"title": title_edit, "price": price_edit, "amount": amount_edit},
		"filled": {"title": "", "price": "", "amount": ""},
	}
	var cleaned_hint: String = hint.replace(UrlUtil.extract(hint), " ").strip_edges()
	if not editing and not cleaned_hint.is_empty():
		_apply_fill(ctx, {"title": cleaned_hint.get_slice("\n", 0).strip_edges().left(120),
			"amount": PriceUtil.find_amount(cleaned_hint)}, false)
	var debounce: Timer = Timer.new()
	debounce.one_shot = true
	debounce.wait_time = 0.8
	box.add_child(debounce)
	debounce.timeout.connect(func() -> void:
		var u: String = UrlUtil.normalize(url_edit.text)
		if UrlUtil.is_valid(u) and u != str(ctx["last_url"]):
			_auto_fill(ctx, u, false))
	url_edit.text_changed.connect(func(_t: String) -> void: debounce.start())
	if editing:
		box.add_child(UiKit.button("페이지에서 다시 가져오기", func() -> void:
			var u: String = UrlUtil.normalize(url_edit.text)
			if UrlUtil.is_valid(u):
				_auto_fill(ctx, u, true)))
	elif UrlUtil.is_valid(UrlUtil.normalize(url_edit.text)):
		_auto_fill(ctx, UrlUtil.normalize(url_edit.text), false)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	# 접었을 때 빈 공간이 남지 않게 내용 높이에 맞추되, 1000을 넘으면 스크롤한다.
	var fit: Callable = func() -> void:
		scroll.custom_minimum_size = Vector2(0, minf(box.get_combined_minimum_size().y, 1000.0))
	box.minimum_size_changed.connect(fit)
	fit.call()
	_modal("링크 편집" if editing else "링크 추가", scroll, "저장", func() -> bool:
		var url: String = UrlUtil.normalize(url_edit.text)
		if not UrlUtil.is_valid(url):
			toast("올바른 링크가 아니에요")
			return false
		var dup: Dictionary = Store.find_link_by_url(url)
		if not dup.is_empty() and str(dup["id"]) != str(link.get("id", "")):
			toast("이미 저장된 링크예요 (%s)" % Store.link_folders_label(dup))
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
			"folder_ids": chosen_folders,
			"tags": Array(tags_edit.text.replace(",", " ").split(" ", false)),
			"memo": memo_edit.text.strip_edges(),
			"marks": marks,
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
	_modal("가격 비교 — %s" % Store.folder_label(folder_id), scroll, "닫기", func() -> bool: return true, false)


## 편집 창의 제목/가격/용량 칸을 페이지 정보로 채운다. 늦게 온 이전 요청의 결과는 버린다.
func _auto_fill(ctx: Dictionary, url: String, force: bool) -> void:
	ctx["seq"] = int(ctx["seq"]) + 1
	var my: int = ctx["seq"]
	ctx["last_url"] = url
	var status: Label = ctx["status"]
	status.text = "페이지에서 제목·가격·용량을 가져오는 중..."
	status.visible = true
	var info: Dictionary = await Preview.fetch_info(url)
	if not is_instance_valid(status) or int(ctx["seq"]) != my:
		return
	var got: Dictionary = {
		"title": str(info["title"]),
		"price": str(info["price"]) if int(info["price"]) > 0 else "",
		"amount": str(info["amount_text"]),
	}
	var done: PackedStringArray = _apply_fill(ctx, got, force)
	if info["blocked"]:
		status.text = "이 쇼핑몰은 앱이 페이지를 읽지 못하게 막아 두었어요. 가격·용량은 직접 입력해 주세요."
	elif not info["ok"]:
		status.text = "페이지 정보를 가져오지 못했어요."
	elif done.is_empty():
		status.text = "가격 정보는 페이지에서 찾지 못했어요." if UrlUtil.is_shop(url) and got["price"] == "" \
			else "페이지 내용과 이미 같아요."
	else:
		var missing: String = ""
		if UrlUtil.is_shop(url) and got["price"] == "":
			missing = " (가격은 찾지 못했어요)"
		status.text = "페이지에서 채웠어요: " + " · ".join(done) + missing


## got의 값으로 비어 있거나 전에 자동으로 채운 칸만 바꾼다. force면 직접 고친 칸도 바꾼다.
## 반환: 채운 항목 설명들. 가격/용량을 채우면 접힌 칸을 연다.
func _apply_fill(ctx: Dictionary, got: Dictionary, force: bool) -> PackedStringArray:
	var done: PackedStringArray = PackedStringArray()
	var fields: Dictionary = ctx["fields"]
	var filled: Dictionary = ctx["filled"]
	for key: String in ["title", "price", "amount"]:
		var value: String = str(got.get(key, ""))
		var edit: LineEdit = fields[key]
		if value.is_empty() or edit.text == value:
			continue
		var untouched: bool = edit.text.strip_edges().is_empty() or edit.text == str(filled[key])
		if not (force or untouched):
			continue
		edit.text = value
		filled[key] = value
		match key:
			"title":
				done.append("제목")
			"price":
				done.append("가격 " + PriceUtil.format_won(value.to_float()))
			"amount":
				done.append("용량 " + value)
	if not str(got.get("price", "")).is_empty() or not str(got.get("amount", "")).is_empty():
		(ctx["set_open"] as Callable).call(true)
	return done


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
