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
	# 쇼핑몰: 가격/용량 자동 채우기 (쿠팡은 막혀 있어 blocked=true가 정상)
	for u: String in ["https://www.kurly.com/goods/1000085388", "https://www.29cm.co.kr/products/3440675",
			"https://www.musinsa.com/products/4381237", "https://www.coupang.com/vp/products/7335597976"]:
		var info: Dictionary = await p.fetch_info(u)
		print("%s\n   ok=%s blocked=%s title=%s price=%s amount=%s" % [u, info["ok"], info["blocked"], info["title"], info["price"], info["amount_text"]])
	# 오프라인/잘못된 주소에서도 예외 없이 끝나는지
	var bad: Dictionary = await p.fetch("https://no-such-host.invalid/", "live_bad")
	print("offline ok=%s" % bad["ok"])
	quit(0)
