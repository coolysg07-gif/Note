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
	s.move_link(b["id"], f2["id"])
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
	_check(s3.get_link(a["id"])["folder_id"] == "" and s3.links.size() == 2, "폴더 삭제 시 링크는 미분류로")
	s3.delete_link(a["id"])
	_check(s3.links.size() == 1, "링크 삭제")

	# 폴더 이모지, 표시, 여러 개 정리, 되돌리기
	var s4: Storage = Storage.new()
	s4.data_path = path
	s4.load_data()
	var fe: Dictionary = s4.add_folder("장보기", "🛒")
	_check(s4.folder_label(fe["id"]) == "🛒 장보기" and s4.folder_label("") == "미분류", "폴더 이모지 표시")
	s4.update_folder(fe["id"], "마트", "🥛")
	_check(s4.folder_label(fe["id"]) == "🥛 마트", "폴더 이름/이모지 바꾸기")
	var x1: Dictionary = s4.add_link({"url": "https://m.com/1", "tags": ["우유", "🎁"], "marks": ["bought", "없는표시", "like"]})
	var x2: Dictionary = s4.add_link({"url": "https://m.com/2", "tags": ["우유"]})
	_check(x1["marks"] == ["like", "bought"], "표시 정리(순서 고정, 모르는 값 제거)")
	_check(s4.toggle_mark(x2["id"], "later") and s4.links_with_mark("later").size() == 1, "표시 켜기")
	_check(not s4.toggle_mark(x2["id"], "later") and s4.links_with_mark("later").is_empty(), "표시 끄기")
	_check(s4.search("구매함").size() == 1 and s4.search("🎁").size() == 1, "표시 이름, 이모지 태그로 검색")
	_check(s4.marks_text(x1) == "❤️ ✅", "표시 이모지 글자")
	var tags: Array[Dictionary] = s4.all_tags()
	_check(tags[0]["tag"] == "우유" and tags[0]["count"] == 2, "많이 쓴 태그 먼저")
	s4.move_links([x1["id"], x2["id"]], fe["id"])
	_check(s4.links_in_folder(fe["id"]).size() == 2, "여러 개 이동")
	var saved: Dictionary = s4.get_link(x1["id"]).duplicate(true)
	s4.delete_link(x1["id"], true)
	s4.restore_link(saved)
	_check(s4.get_link(x1["id"])["marks"] == ["like", "bought"] and s4.links_in_folder(fe["id"]).size() == 2, "삭제 되돌리기")
	_check(s4.delete_links([x1["id"], x2["id"], "없음"]) == 2 and s4.links_in_folder(fe["id"]).is_empty(), "여러 개 삭제")
	var s5: Storage = Storage.new()
	s5.data_path = path
	s5.load_data()
	_check(s5.folder_label(fe["id"]) == "🥛 마트", "재시작 후 폴더 이모지 유지")

	# 표시 직접 만들기
	var s6: Storage = Storage.new()
	s6.data_path = path
	s6.load_data()
	var mk: Dictionary = s6.add_mark("🍜", "맛집후보")
	_check(s6.marks.size() == 5 and s6.mark_info(mk["key"])["name"] == "맛집후보", "표시 추가")
	s6.update_mark("like", "💖", "좋아요")
	_check(s6.mark_info("like")["emoji"] == "💖", "표시 고치기")
	var y1: Dictionary = s6.add_link({"url": "https://y.com/1", "marks": ["bought", mk["key"]]})
	s6.move_mark(mk["key"], -1)
	_check(s6.marks[3]["key"] == mk["key"], "표시 순서 바꾸기")
	s6.delete_mark("bought")
	_check(s6.mark_info("bought").is_empty() and s6.get_link(y1["id"])["marks"] == [mk["key"]], "표시 지우면 링크에서도 빠짐")
	var s7: Storage = Storage.new()
	s7.data_path = path
	s7.load_data()
	_check(s7.marks.size() == 4 and s7.mark_info("like")["name"] == "좋아요", "재시작 후 표시 목록 유지")

	# 폴더 공유 코드
	var sf: Dictionary = s7.add_folder("캠핑", "🏕️")
	s7.add_link({"url": "https://camp.com/a", "title": "텐트", "folder_id": sf["id"], "price": 120000, "amount_text": "1개",
		"tags": ["캠핑"], "marks": [mk["key"], "like"], "memo": "가을에"})
	s7.add_link({"url": "https://camp.com/b", "title": "의자 🪑", "folder_id": sf["id"]})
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
	o.add_folder("캠핑")
	o.add_link({"url": "https://camp.com/b", "title": "이미 있던 의자"})
	_check(o.unique_folder_name("캠핑") == "캠핑 (2)", "같은 이름 폴더는 (2) 제안")
	var res: Dictionary = o.import_shared_folder(dec["data"], "우리 캠핑", "⛺")
	_check(res["added"] == 1 and res["skipped"] == 1, "새 링크만 추가, 이미 있는 주소는 건너뜀")
	var imported: Dictionary = o.get_link(str(res["new_ids"][0]))
	_check(imported["title"] == "텐트" and imported["price"] == 120000 and imported["tags"] == ["캠핑"], "링크 내용 유지")
	_check(o.folder_label(imported["folder_id"]) == "⛺ 우리 캠핑", "다른 제목/이모지로 불러오기")
	var names: PackedStringArray = PackedStringArray()
	for k: Variant in imported["marks"]:
		names.append(str(o.mark_info(str(k))["name"]))
	_check(names.has("좋아요") and names.has("맛집후보"), "보낸 사람 표시가 받는 쪽에 생김: " + ", ".join(names))
	_check(o.marks.size() == 6, "기본 4개 + 새 표시 2개")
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
