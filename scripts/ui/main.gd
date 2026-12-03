extends Control
## 앱 뼈대: 하단 탭 3개(폴더, 검색, 내 정보)와 클립보드 URL 제안.

const TAB_NAMES: Array[String] = ["폴더", "검색", "내 정보"]
const TAB_ICONS: Array[String] = ["folder", "search", "user"]

var _pages: Array[Control] = []
var _buttons: Array[Button] = []
var _page_holder: Control
var _last_offered: String = ""


func _ready() -> void:
	var safe: MarginContainer = MarginContainer.new()
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	var area: Rect2i = DisplayServer.get_display_safe_area()
	var win: Vector2i = DisplayServer.window_get_size()
	# 노치 등 안전 영역은 모바일에서만 반영한다.
	if OS.has_feature("mobile") and area.size.x > 0 and win.x > 0:
		var factor: float = size.x / float(win.x)
		safe.add_theme_constant_override("margin_top", int(area.position.y * factor))
		safe.add_theme_constant_override("margin_bottom", int((win.y - area.end.y) * factor))
	add_child(safe)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	safe.add_child(root)

	_page_holder = Control.new()
	_page_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_page_holder)

	var bar_bg: PanelContainer = PanelContainer.new()
	var bar_style: StyleBoxFlat = StyleBoxFlat.new()
	bar_style.bg_color = Color.WHITE
	bar_style.border_width_top = 2
	bar_style.border_color = UiKit.COLOR_BORDER
	bar_bg.add_theme_stylebox_override("panel", bar_style)
	root.add_child(bar_bg)
	var bar: HBoxContainer = HBoxContainer.new()
	bar.custom_minimum_size = Vector2(0, 168)
	bar.add_theme_constant_override("separation", 0)
	bar_bg.add_child(bar)

	var page_nodes: Array[Control] = [FoldersPage.new(), SearchPage.new(), ProfilePage.new()]
	for i: int in TAB_NAMES.size():
		_page_holder.add_child(page_nodes[i])
		_pages.append(page_nodes[i])
		var btn: Button = Button.new()
		btn.text = TAB_NAMES[i]
		btn.toggle_mode = true
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width", 64)
		btn.add_theme_constant_override("h_separation", 4)
		btn.add_theme_font_size_override("font_size", 28)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_select.bind(i))
		bar.add_child(btn)
		_buttons.append(btn)

	_select(0)
	_setup_share_target()
	_offer_clipboard.call_deferred()
	Dlg.fill_missing_thumbnails.call_deferred()


## 다른 앱의 공유 버튼 목록에 이 앱이 나타나게 하고, 받은 링크를 저장 창으로 연결한다. (안드로이드)
func _setup_share_target() -> void:
	if not OS.has_feature("android"):
		return
	var share: Share = Share.new()
	add_child(share)
	share.share_received.connect(_on_share_received)
	share.set_share_target(true)
	Dlg.share_node = share   # 폴더 공유 때 공유 창을 띄우는 데 쓴다


func _on_share_received(data: ReceivedSharedData) -> void:
	var text: String = data.get_text() if data.has_text() else ""
	# 카톡에서 폴더 공유 메시지를 이 앱으로 보낸 경우
	var code: String = ShareCode.find(text)
	if not code.is_empty():
		_last_offered = code
		_select(0)
		Dlg.import_folder(code)
		return
	var url: String = UrlUtil.extract(text)
	if url.is_empty() or not UrlUtil.is_valid(url):
		Dlg.toast("공유받은 내용에 링크가 없어요")
		return
	_last_offered = url
	_select(0)
	var dup: Dictionary = Store.find_link_by_url(url)
	if not dup.is_empty():
		Dlg.toast("이미 저장된 링크예요 (%s)" % Store.folder_label(str(dup["folder_id"])))
		return
	Dlg.link_editor({}, url, "", text)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_offer_clipboard.call_deferred()


func _select(index: int) -> void:
	for i: int in _pages.size():
		_pages[i].visible = i == index
		var active: bool = i == index
		_buttons[i].set_pressed_no_signal(active)
		_buttons[i].icon = UiKit.tab_icon(TAB_ICONS[i], active)
		var col: Color = UiKit.COLOR_ACCENT if active else UiKit.COLOR_MUTED
		for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			_buttons[i].add_theme_color_override(c, col)
		for c: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
			_buttons[i].add_theme_color_override(c, Color.WHITE)


## 클립보드에 아직 저장하지 않은 URL이 있으면 저장을 제안한다. 같은 주소는 한 번만 묻는다.
func _offer_clipboard() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var clip: String = DisplayServer.clipboard_get()
	# 폴더 공유 코드가 있으면 불러오기를 제안한다(내가 방금 공유한 코드는 빼고).
	var code: String = ShareCode.find(clip)
	if not code.is_empty():
		if code == _last_offered or code == Dlg.last_shared_code:
			return
		_last_offered = code
		Dlg.confirm("클립보드에 공유받은 폴더 코드가 있어요.\n폴더로 추가할까요?", func() -> void: Dlg.import_folder(code), "불러오기")
		return
	var url: String = UrlUtil.extract(clip)
	if url.is_empty() or not UrlUtil.is_valid(url) or url == _last_offered:
		return
	if not Store.find_link_by_url(url).is_empty():
		return
	_last_offered = url
	Dlg.confirm("클립보드에 링크가 있어요.\n붙여넣어 저장할까요?\n\n%s" % url.left(80),
		func() -> void: Dlg.link_editor({}, url), "저장")
