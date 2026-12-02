extends SceneTree
## 실제 네트워크로 미리보기를 확인한다. 인터넷이 필요하다.

const URLS: Array[String] = [
	"https://www.youtube.com/watch?v=dQw4w9WgXcQ",
	"https://blog.naver.com/naver_diary/223000000000",
	"https://en.wikipedia.org/wiki/Godot_(game_engine)",
	"https://news.naver.com/",
]


func _initialize() -> void:
	var p: LinkPreview = LinkPreview.new()
	root.add_child(p)
	await process_frame
	var i: int = 0
	for u: String in URLS:
		i += 1
		var r: Dictionary = await p.fetch(u, "live_test_%d" % i)
		print("%s\n   ok=%s title=%s site=%s thumb=%s" % [u, r["ok"], r["title"], r["site_name"], r["thumbnail_path"]])
		if not str(r["thumbnail_path"]).is_empty():
			DirAccess.remove_absolute(r["thumbnail_path"])
	# 오프라인/잘못된 주소에서도 예외 없이 끝나는지
	var bad: Dictionary = await p.fetch("https://no-such-host.invalid/", "live_bad")
	print("offline ok=%s" % bad["ok"])
	quit(0)
