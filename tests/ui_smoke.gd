extends SceneTree
## 링크 20개, 폴더 3개로 모든 탭을 그려 보고 스크린샷을 남긴다. (창이 잠깐 뜬다)
## 사용: Godot --path . --script res://tests/ui_smoke.gd -- <스크린샷 폴더>

func _initialize() -> void:
	var out_dir: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://shots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	await process_frame
	var store: Storage = root.get_node("Store")
	store.data_path = "user://smoke_data.json"
	store.load_data()
	store.folders.clear()
	store.links.clear()
	store.photos.clear()
	store.settings = {}
	store.uncat_marks = store._default_marks()
	var fids: Array[String] = []
	for pair: Array in [["맛집", "🍰"], ["공부", "📚"], ["여행", ""]]:
		fids.append(str(store.add_folder(pair[0], pair[1])["id"]))
	store.add_mark(fids[0], "🍜", "맛집후보")
	store.add_mark(fids[0], "🎁", "선물용")
	for i: int in 20:
		var fl: Array = [] if i % 4 == 0 else ([fids[i % 3], fids[(i + 1) % 3]] if i % 5 == 1 else [fids[i % 3]])
		var owner: String = "" if fl.is_empty() else str(fl[0])
		var mk: Array = []
		for nm: String in [["찜"], ["구매함"], [], ["나중에", "중요"]][i % 4]:
			for m: Dictionary in store.folder_marks(owner):
				if m["name"] == nm:
					mk.append(m["key"])
		store.add_link({
			"url": "https://example%d.com/post/%d" % [i, i],
			"title": "저장한 글 제목 %d 번째, 조금 길게 써서 두 줄이 넘어가는지도 확인해 봅니다" % i,
			"folder_ids": fl,
			"tags": ["태그%d" % (i % 3), "한글"] + (["🎁선물"] if i % 5 == 0 else []), "memo": "메모 %d" % i,
			"marks": mk,
			"price": 3000 + i * 700 if i % 3 != 2 else 0, "amount_text": ["500g", "1kg", "200g x 3"][i % 3],
		})
	# 사진 7장(가짜 스크린샷)
	for i: int in 7:
		var im: Image = Image.create(540 + i * 40, 1100, false, Image.FORMAT_RGB8)
		im.fill(Color.from_hsv(i / 7.0, 0.5, 0.9))
		im.fill_rect(Rect2i(40, 100, 300, 80), Color.WHITE)
		var src: String = "user://smoke_src_%d.png" % i
		im.save_png(src)
		var r: Dictionary = PhotoFiles.import_file(src, store.new_photo_id())
		store.add_photo(fids[0], r)
		DirAccess.remove_absolute(src)
	root.get_node("Dlg").set("thumb_retry_enabled", false)   # 테스트 중에는 썸네일을 받으러 나가지 않는다
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var tabs: Array = main.get("_buttons")
	for tab: int in tabs.size():
		tabs[tab].pressed.emit()
		await process_frame
		await process_frame
		if tab == 1:
			var se: LineEdit = _find_edit(main)
			se.text = "태그1"
			se.text_changed.emit("태그1")
			await process_frame
			await process_frame
		root.get_texture().get_image().save_png("%s/tab%d.png" % [out_dir, tab])
	var fp: Node = (main.get("_pages") as Array)[0]
	fp.set("_detail", true)
	fp.set("_detail_id", fids[1])
	fp.call("_refresh")
	tabs[0].pressed.emit()
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s/detail.png" % out_dir)
	root.get_node("Dlg").price_compare(fids[1])
	await process_frame
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s/compare.png" % out_dir)
	root.get_node("Dlg").link_editor({"id": "x", "url": "https://a.com", "price": 5000, "amount_text": "500g"})
	await process_frame
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s/editor.png" % out_dir)
	# 상점이 아닌 새 링크: 아래 칸이 접혀 있어야 한다.
	root.get_node("Dlg").link_editor({}, "https://blog.naver.com/someone/1")
	await process_frame
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s/editor_collapsed.png" % out_dir)
	# 공유받은 글에 상품명이 있으면 페이지를 못 읽어도 제목과 용량이 채워진다.
	root.get_node("Dlg").link_editor({}, "https://shop.invalid/product/1", "",
		"곰곰 무농약 우유 900ml x 2개\nhttps://shop.invalid/product/1")
	for i: int in 8:
		await process_frame
	root.get_texture().get_image().save_png("%s/editor_hint.png" % out_dir)

	# 폴더 이모지 고르기
	_close_modals()
	root.get_node("Dlg").folder_editor(fids[0])
	await _frames(4)
	root.get_texture().get_image().save_png("%s/folder_editor.png" % out_dir)
	# 폴더 안 + 길게 누르기 메뉴(그 폴더의 표시 버튼 줄)
	_close_modals()
	fp.set("_detail_id", fids[0])
	fp.call("_refresh")
	await _frames(3)
	root.get_texture().get_image().save_png("%s/folder_links.png" % out_dir)
	var hl: Node = fp.get("_scroll")
	var first: Dictionary = store.links_in_folder(fids[0])[0]
	root.get_node("Dlg").link_menu(first, hl)
	await _frames(4)
	root.get_texture().get_image().save_png("%s/link_menu.png" % out_dir)
	# 폴더 변경(여러 폴더 고르기)
	_close_modals()
	root.get_node("Dlg").pick_folders([fids[0], fids[2]], "담을 폴더", func(_x: Array) -> void: pass)
	await _frames(4)
	root.get_texture().get_image().save_png("%s/pick_folders.png" % out_dir)
	# 오른쪽 밀기: 매번 고르기
	_close_modals()
	root.get_node("Dlg").swipe_mark(first, fids[0])
	await _frames(4)
	root.get_texture().get_image().save_png("%s/swipe_pick.png" % out_dir)
	# 오른쪽 밀기 설정
	_close_modals()
	root.get_node("Dlg").swipe_settings()
	await _frames(4)
	root.get_texture().get_image().save_png("%s/swipe_settings.png" % out_dir)
	_close_modals()
	store.set_swipe_setting({"mode": "mark", "emoji": "🍜", "name": "맛집후보"})
	var before_marks: int = (store.get_link(str(first["id"]))["marks"] as Array).size()
	root.get_node("Dlg").swipe_mark(first, fids[0])
	print("swipe mark setting: %s" % ((store.get_link(str(first["id"]))["marks"] as Array).size() == before_marks + 1))
	store.set_swipe_setting({"mode": "ask"})
	await _frames(2)
	hl = fp.get("_scroll")
	# 선택 모드
	_close_modals()
	hl.start_selecting(str(store.links[0]["id"]))
	(hl.get("selected") as Dictionary)[str(store.links[2]["id"])] = true
	hl.set_links(store.links_in_folder(fids[0]))
	hl.selection_changed.emit()
	await _frames(4)
	root.get_texture().get_image().save_png("%s/selecting.png" % out_dir)
	hl.stop_selecting()
	# 스와이프 도중 모습(왼쪽으로 40% 민 상태)
	await _frames(2)
	var card: Control = _find_pressable(hl)
	card.set("_dx", -card.size.x * 0.4)
	card.set("_armed", true)
	card.position.x -= card.size.x * 0.4
	card.queue_redraw()
	await _frames(2)
	root.get_texture().get_image().save_png("%s/swipe.png" % out_dir)
	# 스와이프로 지우고 되돌리기
	var before: int = store.links.size()
	card.emit_signal("swiped", -1)
	await _frames(2)
	var deleted_ok: bool = store.links.size() == before - 1
	root.get_texture().get_image().save_png("%s/undo_toast.png" % out_dir)
	(root.get_node("Dlg").get("_toast_action") as Button).pressed.emit()
	await _frames(2)
	print("swipe delete: %s, undo: %s" % [deleted_ok, store.links.size() == before])
	# 표시 필터
	fp.set("_mark_filter", store.find_mark(fids[0], "❤️", "찜"))
	fp.call("_refresh")
	await _frames(3)
	root.get_texture().get_image().save_png("%s/folder_filter.png" % out_dir)
	# 표시 관리
	_close_modals()
	root.get_node("Dlg").mark_manager(fids[0])
	await _frames(4)
	root.get_texture().get_image().save_png("%s/mark_manager.png" % out_dir)
	# 폴더 공유 코드 → 불러오기 창
	_close_modals()
	var code: String = ShareCode.encode(store.folder_share_payload(fids[1]))
	root.get_node("Dlg").import_folder("[LinkNote] 폴더\n" + code)
	await _frames(4)
	root.get_texture().get_image().save_png("%s/import_folder.png" % out_dir)
	_close_modals()
	# 사진 칸(3칸, 5칸)과 크게 보기
	_close_modals()
	fp.set("_mark_filter", "")
	fp.set("_tab", "photos")
	fp.call("_refresh")
	await _frames(3)
	root.get_texture().get_image().save_png("%s/photos3.png" % out_dir)
	store.set_photo_columns(5)
	await _frames(3)
	root.get_texture().get_image().save_png("%s/photos5.png" % out_dir)
	root.get_node("Dlg").photo_viewer(store.photos_in_folder(fids[0]), 1)
	await _frames(3)
	root.get_texture().get_image().save_png("%s/photo_viewer.png" % out_dir)
	for c: Node in root.get_children():
		if c is CanvasLayer and (c as CanvasLayer).layer == 60:
			c.queue_free()
	# 검색 탭: 표시(이모지) 눌러 모아 보기
	tabs[1].pressed.emit()
	var sp: Node = (main.get("_pages") as Array)[1]
	var se2: LineEdit = _find_edit(sp)
	se2.text = ""
	sp.set("_kind", {"emoji": "❤️", "name": "찜"})
	sp.call("_refresh")
	await _frames(3)
	root.get_texture().get_image().save_png("%s/search_kind.png" % out_dir)
	print("kind links: %d" % store.links_with_kind("❤️", "찜").size())
	tabs[2].pressed.emit()
	await _frames(3)
	root.get_texture().get_image().save_png("%s/profile.png" % out_dir)
	for p: Dictionary in store.photos.duplicate():
		store.delete_photo(str(p["id"]))
	DirAccess.remove_absolute("user://smoke_data.json")
	quit(0)


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


func _close_modals() -> void:
	for c: Node in root.get_node("Dlg").get_children():
		if c is CanvasLayer and (c as CanvasLayer).layer == 50:
			c.queue_free()


func _find_pressable(n: Node) -> Control:
	if n.has_signal("swiped"):
		return n
	for c: Node in n.get_children():
		var r: Control = _find_pressable(c)
		if r != null:
			return r
	return null


func _find_edit(n: Node) -> LineEdit:
	if n is LineEdit:
		return n
	for c: Node in n.get_children():
		var r: LineEdit = _find_edit(c)
		if r != null:
			return r
	return null
