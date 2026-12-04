class_name ProfilePage
extends Control
## 내 정보: 백업(내보내기, 불러오기), 언어, 앱 정보.

const BACKUP_DIR: String = "user://backup"

var _stats: Label
var _swipe_now: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var m: MarginContainer = MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 32)
	m.add_theme_constant_override("margin_right", 32)
	add_child(m)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	m.add_child(col)
	col.add_child(UiKit.header("내 정보"))

	col.add_child(UiKit.muted_label("백업", 32))
	col.add_child(UiKit.icon_button("백업 파일로 내보내기", "export", _export))
	col.add_child(UiKit.icon_button("불러오기", "import", func() -> void:
		Dlg.actions("무엇을 불러올까요?", [
			{"text": "공유받은 폴더 불러오기 (코드)", "icon": "folder", "call": func() -> void: Dlg.import_folder()},
			{"text": "백업 파일 불러오기", "icon": "import", "call": _import},
		])))
	col.add_child(UiKit.muted_label("정리", 32))
	col.add_child(UiKit.icon_button("오른쪽으로 밀 때 (표시 바꾸기)", "tag", Dlg.swipe_settings))
	_swipe_now = UiKit.muted_label("", 28)
	col.add_child(_swipe_now)
	var mnote: Label = UiKit.muted_label("표시(❤️ 찜, ✅ 구매함 …)는 폴더마다 따로예요. 폴더 안의 ✏️ 편집에서 바꿔요.", 26)
	mnote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(mnote)
	col.add_child(UiKit.muted_label("언어", 32))
	col.add_child(UiKit.button("한국어"))
	col.add_child(UiKit.muted_label("앱 정보", 32))
	var ver: String = str(ProjectSettings.get_setting("application/config/version", "0.1.0"))
	var ver_l: Label = Label.new()
	ver_l.text = "LinkNote %s" % ver
	col.add_child(ver_l)
	_stats = UiKit.muted_label("", 30)
	col.add_child(_stats)
	var note: Label = UiKit.muted_label("모든 데이터는 이 기기에만 저장돼요. 링크 미리보기를 가져올 때만 해당 사이트에 직접 접속해요.", 28)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(note)
	Store.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	_stats.text = "링크 %d개 · 폴더 %d개 · 사진 %d장" % [Store.links.size(), Store.folders.size(), Store.photos.size()]
	var s: Dictionary = Store.swipe_setting()
	_swipe_now.text = "지금: " + ("매번 고르기 (기본)" if s["mode"] == "ask" else "%s %s만" % [s["emoji"], s["name"]])


func _export() -> void:
	DirAccess.make_dir_recursive_absolute(BACKUP_DIR)
	var t: Dictionary = Time.get_datetime_dict_from_system()
	var path: String = "%s/linknote-%04d%02d%02d-%02d%02d%02d.json" % [BACKUP_DIR, t["year"], t["month"], t["day"], t["hour"], t["minute"], t["second"]]
	var err: Error = Store.export_to(path)
	if err != OK:
		Dlg.info("내보내기 실패", "파일을 저장하지 못했어요. (%s)" % error_string(err))
		return
	Dlg.info("내보냈어요", "링크 %d개, 폴더 %d개를 저장했어요.\n사진은 기기 안에만 있어서 백업 파일에는 들어가지 않아요.\n\n%s" % [Store.links.size(), Store.folders.size(), ProjectSettings.globalize_path(path)])


func _import() -> void:
	DirAccess.make_dir_recursive_absolute(BACKUP_DIR)
	var fd: FileDialog = FileDialog.new()
	fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.use_native_dialog = true
	fd.filters = PackedStringArray(["*.json ; 백업 파일"])
	fd.current_dir = ProjectSettings.globalize_path(BACKUP_DIR)
	fd.title = "불러올 백업 파일"
	fd.file_selected.connect(_on_file)
	fd.canceled.connect(fd.queue_free)
	fd.file_selected.connect(func(_p: String) -> void: fd.queue_free())
	add_child(fd)
	fd.popup_centered(Vector2i(900, 1200))


func _on_file(path: String) -> void:
	Dlg.actions("어떻게 불러올까요?", [
		{"text": "현재 데이터와 합치기", "call": func() -> void: _apply(path, true)},
		{"text": "현재 데이터를 지우고 덮어쓰기", "call": func() -> void:
			Dlg.confirm("현재 저장된 링크와 폴더가 모두 사라지고 백업 파일 내용으로 바뀝니다. 계속할까요?", func() -> void: _apply(path, false), "덮어쓰기")},
	])


func _apply(path: String, merge: bool) -> void:
	var r: Dictionary = Store.import_from(path, merge)
	if r["ok"]:
		Dlg.info("불러왔어요", "링크 %d개, 폴더 %d개를 반영했어요." % [r["links"], r["folders"]])
	else:
		Dlg.info("불러오기 실패", str(r["error"]))
