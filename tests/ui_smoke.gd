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
	var fids: Array[String] = []
	for n: String in ["맛집", "공부", "여행"]:
		fids.append(str(store.add_folder(n)["id"]))
	for i: int in 20:
		store.add_link({
			"url": "https://example%d.com/post/%d" % [i, i],
			"title": "저장한 글 제목 %d 번째, 조금 길게 써서 두 줄이 넘어가는지도 확인해 봅니다" % i,
			"folder_id": fids[i % 3] if i % 4 != 0 else "",
			"tags": ["태그%d" % (i % 3), "한글"], "memo": "메모 %d" % i,
			"price": 3000 + i * 700 if i % 3 != 2 else 0, "amount_text": ["500g", "1kg", "200g x 3"][i % 3],
		})
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for tab: int in 4:
		(main.get("_buttons") as Array)[tab].pressed.emit()
		await process_frame
		await process_frame
		if tab == 2:
			var se: LineEdit = _find_edit(main)
			se.text = "태그1"
			se.text_changed.emit("태그1")
			await process_frame
			await process_frame
		root.get_texture().get_image().save_png("%s/tab%d.png" % [out_dir, tab])
	var fp: Node = (main.get("_pages") as Array)[1]
	fp.set("_detail", true)
	fp.set("_detail_id", fids[1])
	fp.call("_refresh")
	(main.get("_buttons") as Array)[1].pressed.emit()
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
	DirAccess.remove_absolute("user://smoke_data.json")
	quit(0)


func _find_edit(n: Node) -> LineEdit:
	if n is LineEdit:
		return n
	for c: Node in n.get_children():
		var r: LineEdit = _find_edit(c)
		if r != null:
			return r
	return null
