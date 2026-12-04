extends SceneTree
## 실행: Godot --headless --path . --script res://tests/test_storage.gd

var _fail: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok  ", msg)
	else:
		print("  FAIL ", msg)
		_fail += 1


func _init() -> void:
	var path: String = "user://test_data.json"
	var bak: String = "user://test_backup.json"
	for p: String in [path, path + ".tmp", bak]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

	var s: Storage = Storage.new()
	s.data_path = path
	s.load_data()
	_check(s.links.is_empty() and s.folders.is_empty(), "빈 상태로 시작")

	# 폴더
	var f1: Dictionary = s.add_folder("맛집")
	var f2: Dictionary = s.add_folder("공부")
	_check(s.folders.size() == 2, "폴더 2개 추가")
	s.rename_folder(f2["id"], "개발 공부")
	_check(s.folder_name(f2["id"]) == "개발 공부", "폴더 이름 바꾸기")

	# 링크
	var a: Dictionary = s.add_link({"url": "https://example.com/a", "title": "첫 글", "folder_id": f1["id"], "tags": ["#여행", "서울", "서울"], "memo": "주말에 가보기"})
	var b: Dictionary = s.add_link({"url": "https://www.youtube.com/watch?v=1", "title": "영상 강의"})
	_check(s.links.size() == 2 and s.links[0]["id"] == b["id"], "링크 추가, 최신이 앞")
	_check(a["tags"] == ["여행", "서울"], "태그 정리(# 제거, 중복 제거)")
	s.update_link(b["id"], {"title": "영상 강의 2", "memo": "메모", "tags": ["공부"]})
	_check(s.get_link(b["id"])["title"] == "영상 강의 2", "링크 수정")
	s.set_link_folders(b["id"], [f2["id"]])
	_check(s.links_in_folder(f2["id"]).size() == 1, "링크 이동")
	_check(not s.find_link_by_url("HTTPS://EXAMPLE.com/a/").is_empty(), "중복 URL 찾기")

	# 검색
	_check(s.search("서울").size() == 1, "태그로 검색")
	_check(s.search("주말").size() == 1, "메모로 검색")
	_check(s.search("강의").size() == 1, "제목 부분 일치 검색")
	_check(s.search("youtube").size() == 1, "URL 검색")
	_check(s.search("없는말").is_empty(), "결과 없음")

	# 재시작 후 유지
	var s2: Storage = Storage.new()
	s2.data_path = path
	s2.load_data()
	_check(s2.links.size() == 2 and s2.folders.size() == 2, "재시작 후 유지")
	_check(s2.get_link(a["id"])["tags"] == ["여행", "서울"], "재시작 후 태그 유지")
	_check(not FileAccess.file_exists(path + ".tmp"), "임시 파일이 남지 않음")

	# 백업 / 복원
	_check(s2.export_to(bak) == OK, "내보내기")
	for p: String in [path, path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	var s3: Storage = Storage.new()
	s3.data_path = path
	s3.load_data()
	_check(s3.links.is_empty(), "데이터 삭제됨")
	var r: Dictionary = s3.import_from(bak, true)
	_check(r["ok"] and s3.links.size() == 2 and s3.folders.size() == 2, "병합으로 복원")
	var r2: Dictionary = s3.import_from(bak, true)
	_check(r2["links"] == 0, "같은 파일을 또 병합해도 중복 없음")
	s3.add_link({"url": "https://extra.com/x", "title": "추가"})
	s3.import_from(bak, false)
	_check(s3.links.size() == 2, "덮어쓰기는 현재 데이터를 대체")
	_check(not s3.import_from("user://nope.json", true)["ok"], "없는 파일은 오류")

	# 폴더 삭제 시 링크는 미분류
	s3.delete_folder(f1["id"])
	_check(s3.get_link(a["id"])["folder_ids"] == [] and s3.links.size() == 2, "폴더 삭제 시 링크는 미분류로")
	s3.delete_link(a["id"])
	_check(s3.links.size() == 1, "링크 삭제")

	# 여러 폴더에 담기
	var s4: Storage = Storage.new()
	s4.data_path = path
	s4.load_data()
	var fruit: Dictionary = s4.add_folder("과일", "🍎")
	var food: Dictionary = s4.add_folder("음식", "🍳")
	_check(s4.folder_label(fruit["id"]) == "🍎 과일" and s4.folder_label("") == "미분류", "폴더 이모지 표시")
	var ap: Dictionary = s4.add_link({"url": "https://m.com/apple", "title": "사과", "folder_ids": [fruit["id"], food["id"], "없는폴더", fruit["id"]]})
	_check(ap["folder_ids"] == [fruit["id"], food["id"]], "여러 폴더 (모르는/중복 폴더 제거)")
	_check(s4.links_in_folder(fruit["id"]).size() == 1 and s4.links_in_folder(food["id"]).size() == 1 and s4.links_in_folder("").is_empty(), "두 폴더 모두에 보임, 미분류엔 없음")
	_check(s4.link_folders_label(ap) == "🍎 과일, 🍳 음식", "담긴 폴더 이름들")

	# 폴더마다 따로인 표시
	var fm: Array = s4.folder_marks(fruit["id"])
	var gm: Array = s4.folder_marks(food["id"])
	_check(fm.size() == 4 and gm.size() == 4 and fm[0]["key"] != gm[0]["key"], "새 폴더는 기본 표시 4개를 따로 가짐")
	var ripe: Dictionary = s4.add_mark(fruit["id"], "🟢", "익음")
	_check(s4.folder_marks(fruit["id"]).size() == 5 and s4.folder_marks(food["id"]).size() == 4, "표시 추가는 그 폴더에만")
	s4.toggle_mark(ap["id"], ripe["key"])
	s4.toggle_mark(ap["id"], gm[0]["key"])
	_check(s4.marks_text(s4.get_link(ap["id"]), fruit["id"]) == "🟢" and s4.marks_text(s4.get_link(ap["id"]), food["id"]) == "❤️", "폴더별 표시 글자")
	_check(s4.marks_text(s4.get_link(ap["id"])) == "🟢 ❤️", "폴더 밖에서는 전부")
	_check(s4.links_with_kind("❤️", "찜").size() == 1 and s4.links_with_kind("🟢", "익음").size() == 1, "표시 종류로 모아 보기")
	_check(s4.all_mark_kinds().size() == 5, "표시 종류(같은 이모지+이름은 하나로): %d" % s4.all_mark_kinds().size())
	_check(s4.search("익음").size() == 1, "표시 이름으로 검색")
	s4.set_link_folders(ap["id"], [food["id"]])
	_check(s4.get_link(ap["id"])["marks"] == [gm[0]["key"]], "폴더에서 빼면 그 폴더 표시도 빠짐")
	_check(not s4.toggle_mark(ap["id"], gm[0]["key"]) and s4.get_link(ap["id"])["marks"].is_empty(), "표시 끄기")
	s4.toggle_mark(ap["id"], ripe["key"])
	_check(s4.get_link(ap["id"])["marks"].is_empty(), "담기지 않은 폴더의 표시는 붙지 않음")
	s4.update_mark(gm[1]["key"], "🛍️", "샀음")
	_check(s4.mark_info(gm[1]["key"])["name"] == "샀음" and s4.folder_marks(fruit["id"])[1]["name"] == "구매함", "표시 고치기는 그 폴더만")
	s4.move_mark(ripe["key"], -1)
	_check(s4.folder_marks(fruit["id"])[3]["key"] == ripe["key"], "표시 순서 바꾸기")
	s4.delete_mark(ripe["key"])
	_check(s4.mark_info(ripe["key"]).is_empty() and s4.folder_marks(fruit["id"]).size() == 4, "표시 지우기")

	# 여러 개 정리, 되돌리기
	var x1: Dictionary = s4.add_link({"url": "https://m.com/1", "tags": ["우유", "🎁"]})
	var x2: Dictionary = s4.add_link({"url": "https://m.com/2", "tags": ["우유"]})
	var tags: Array[Dictionary] = s4.all_tags()
	_check(tags[0]["tag"] == "우유" and tags[0]["count"] == 2, "많이 쓴 태그 먼저")
	s4.set_links_folders([x1["id"], x2["id"]], [fruit["id"], food["id"]])
	_check(s4.links_in_folder(fruit["id"]).size() == 2 and s4.links_in_folder(food["id"]).size() == 3, "여러 개를 여러 폴더에")
	s4.toggle_mark(x1["id"], fm[0]["key"])
	var saved: Dictionary = s4.get_link(x1["id"]).duplicate(true)
	s4.delete_link(x1["id"], true)
	s4.restore_link(saved)
	_check(s4.get_link(x1["id"])["marks"] == [fm[0]["key"]] and s4.links_in_folder(fruit["id"]).size() == 2, "삭제 되돌리기")
	s4.delete_folder(fruit["id"])
	_check(s4.get_link(x1["id"])["folder_ids"] == [food["id"]] and s4.get_link(x1["id"])["marks"].is_empty(), "폴더 삭제: 다른 폴더엔 남고 그 폴더 표시는 빠짐")
	_check(s4.delete_links([x1["id"], x2["id"], "없음"]) == 2, "여러 개 삭제")

	# 설정, 사진
	_check(s4.swipe_setting()["mode"] == "ask", "오른쪽 밀기 기본은 매번 고르기")
	s4.set_swipe_setting({"mode": "mark", "emoji": "✅", "name": "구매함"})
	_check(s4.find_mark(food["id"], "✅", "구매함").is_empty() and not s4.find_mark("", "✅", "구매함").is_empty(), "설정한 표시를 폴더에서 찾기(없으면 빈 값)")
	var png: String = "user://test_photo.png"
	var im: Image = Image.create(800, 600, false, Image.FORMAT_RGB8)
	im.fill(Color.ORANGE)
	im.save_png(png)
	var pr: Dictionary = PhotoFiles.import_file(png, s4.new_photo_id())
	_check(pr["ok"] and FileAccess.file_exists(pr["path"]) and FileAccess.file_exists(pr["thumb"]) and pr["w"] == 800, "사진 복사 + 작은 사진 만들기")
	var thumb_img: Image = Image.load_from_file(pr["thumb"])
	_check(thumb_img.get_height() == 360, "작은 사진은 짧은 변 360")
	_check(not PhotoFiles.import_file("user://nope.png", "x")["ok"], "없는 파일은 실패")
	var ph: Dictionary = s4.add_photo(food["id"], pr)
	_check(s4.photos_in_folder(food["id"]).size() == 1, "폴더에 사진 추가")
	var s5: Storage = Storage.new()
	s5.data_path = path
	s5.load_data()
	_check(s5.photos.size() == 1 and s5.swipe_setting()["name"] == "구매함" and s5.folder_marks(food["id"])[1]["name"] == "샀음", "재시작 후 사진/설정/표시 유지")
	_check(s5.export_to(bak) == OK and not FileAccess.get_file_as_string(bak).contains("\"photos\""), "백업 파일엔 사진 없음")
	s5.delete_photo(ph["id"])
	_check(s5.photos.is_empty() and not FileAccess.file_exists(pr["path"]) and not FileAccess.file_exists(pr["thumb"]), "사진 삭제 시 파일도 삭제")
	DirAccess.remove_absolute(png)

	# 예전(버전 1) 데이터 옮기기
	var v1: Dictionary = {"version": 1,
		"marks": [{"key": "like", "emoji": "❤️", "name": "찜"}, {"key": "bought", "emoji": "✅", "name": "구매함"}, {"key": "m9", "emoji": "🍜", "name": "맛집"}],
		"folders": [{"id": "F1", "name": "장보기", "emoji": "🛒", "order": 0}, {"id": "F2", "name": "여행", "order": 1}],
		"links": [{"id": "L1", "url": "https://a.com/1", "folder_id": "F1", "marks": ["like", "m9"]},
			{"id": "L2", "url": "https://a.com/2", "folder_id": "", "marks": ["bought"]}]}
	var fv: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	fv.store_string(JSON.stringify(v1))
	fv.close()
	var s6: Storage = Storage.new()
	s6.data_path = path
	s6.load_data()
	_check(s6.folder_marks("F1").size() == 3 and s6.folder_marks("F2").size() == 3 and s6.folder_marks("").size() == 3, "예전 표시는 모든 폴더와 미분류에 복사")
	_check(s6.get_link("L1")["folder_ids"] == ["F1"] and s6.get_link("L2")["folder_ids"] == [], "folder_id → folder_ids")
	_check(s6.marks_text(s6.get_link("L1")) == "❤️ 🍜" and s6.marks_text(s6.get_link("L2")) == "✅", "링크 표시 유지")
	s6.delete_mark(s6.folder_marks("F2")[0]["key"])
	_check(s6.marks_text(s6.get_link("L1")) == "❤️ 🍜", "다른 폴더 표시를 지워도 영향 없음")
	var bk: FileAccess = FileAccess.open(bak, FileAccess.WRITE)
	bk.store_string(JSON.stringify(v1))
	bk.close()
	var s6b: Storage = Storage.new()
	s6b.data_path = "user://test_v1b.json"
	var rr: Dictionary = s6b.import_from(bak, false)
	_check(rr["ok"] and s6b.links.size() == 2 and s6b.marks_text(s6b.get_link("L1")) == "❤️ 🍜", "예전 백업 파일도 불러오기")
	DirAccess.remove_absolute("user://test_v1b.json")

	# 폴더 공유 코드
	var s7: Storage = Storage.new()
	s7.data_path = path
	s7.load_data()
	var sf: Dictionary = s7.add_folder("캠핑", "🏕️")
	var cmk: Dictionary = s7.add_mark(sf["id"], "🔥", "필수")
	var heart: String = s7.find_mark(sf["id"], "❤️", "찜")
	s7.add_link({"url": "https://camp.com/a", "title": "텐트", "folder_ids": [sf["id"]], "price": 120000, "amount_text": "1개",
		"tags": ["캠핑"], "marks": [cmk["key"], heart], "memo": "가을에"})
	s7.add_link({"url": "https://camp.com/b", "title": "의자 🪑", "folder_ids": [sf["id"]]})
	var code: String = ShareCode.encode(s7.folder_share_payload(sf["id"]))
	_check(code.begins_with("LN1.") and not code.contains("텐트") and not code.contains("camp.com"), "코드는 내용을 그대로 드러내지 않음")
	var msg: String = "[LinkNote] 폴더\n복사해서 쓰세요\n\n" + code + "\n"
	var dec: Dictionary = ShareCode.decode(msg)
	_check(dec["ok"] and (dec["data"]["l"] as Array).size() == 2, "메시지 전체를 붙여 넣어도 풀림")
	_check(not ShareCode.decode(code.left(code.length() - 6))["ok"], "잘린 코드는 거부")
	_check(not ShareCode.decode("LN1." + "A".repeat(64))["ok"], "엉뚱한 코드는 거부")
	print("  코드 길이(링크 2개): %d자" % code.length())

	# 다른 사람 기기라고 치고 불러오기
	var other_path: String = "user://test_other.json"
	if FileAccess.file_exists(other_path):
		DirAccess.remove_absolute(other_path)
	var o: Storage = Storage.new()
	o.data_path = other_path
	o.load_data()
	var mine: Dictionary = o.add_folder("캠핑")
	o.add_link({"url": "https://camp.com/b", "title": "이미 있던 의자", "folder_ids": [mine["id"]]})
	_check(o.unique_folder_name("캠핑") == "캠핑 (2)", "같은 이름 폴더는 (2) 제안")
	var res: Dictionary = o.import_shared_folder(dec["data"], "우리 캠핑", "⛺")
	var nf: String = res["folder"]["id"]
	_check(res["added"] == 1 and res["existing"] == 1, "새 링크 추가, 이미 있는 주소는 새 폴더에도 담음")
	_check(o.find_link_by_url("https://camp.com/b")["folder_ids"] == [mine["id"], nf], "이미 있던 링크는 두 폴더에")
	var imported: Dictionary = o.get_link(str(res["new_ids"][0]))
	_check(imported["title"] == "텐트" and imported["price"] == 120000 and imported["tags"] == ["캠핑"], "링크 내용 유지")
	_check(o.folder_label(imported["folder_ids"][0]) == "⛺ 우리 캠핑", "다른 제목/이모지로 불러오기")
	_check(o.folder_marks(nf).size() == 5 and o.marks_text(imported, nf) == "❤️ 🔥", "보낸 사람 폴더의 표시를 그대로: " + o.marks_text(imported, nf))
	DirAccess.remove_absolute(other_path)

	# URL 도구
	_check(UrlUtil.is_valid("https://example.com/a?b=1"), "URL 형식 통과")
	_check(not UrlUtil.is_valid("그냥 글자"), "URL 형식 거부")
	_check(UrlUtil.normalize("www.naver.com") == "https://www.naver.com", "스킴 보정")
	_check(UrlUtil.domain("https://www.Naver.com:8080/a") == "naver.com", "도메인 추출")
	_check(UrlUtil.extract("보세요 https://a.com/x?y=1 끝") == "https://a.com/x?y=1", "텍스트에서 URL 추출")

	for p: String in [path, path + ".tmp", bak]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	print("실패: %d" % _fail)
	quit(1 if _fail > 0 else 0)
