extends SceneTree
## 네트워크 없이 메타 태그 파싱만 검증한다.

var _fail: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok  ", msg)
	else:
		print("  FAIL ", msg)
		_fail += 1


func _init() -> void:
	var html: String = """<html><head><title>대체 제목</title>
<meta property="og:title" content="제목 &amp; &quot;따옴표&quot; &#39;끝&#39;">
<meta content="네이버 블로그" property="og:site_name"/>
<meta property='og:image' content='/img/a.jpg'>
</head></html>"""
	var m: Dictionary = LinkPreview.parse_meta(html, "https://m.blog.naver.com/x/1")
	_check(m["title"] == "제목 & \"따옴표\" '끝'", "og:title + 엔티티 해석: " + str(m["title"]))
	_check(m["site_name"] == "네이버 블로그", "og:site_name (속성 순서 반대)")
	_check(m["image"] == "https://m.blog.naver.com/img/a.jpg", "상대 이미지 주소 보정")
	var m2: Dictionary = LinkPreview.parse_meta("<title> 그냥 제목 </title>")
	_check(m2["title"] == "그냥 제목", "og 없으면 title 태그")
	print("실패: %d" % _fail)
	quit(1 if _fail > 0 else 0)
