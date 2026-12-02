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
