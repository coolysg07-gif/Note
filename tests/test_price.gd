extends SceneTree

var _fail: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok  ", msg)
	else:
		print("  FAIL ", msg)
		_fail += 1


func _init() -> void:
	var a: Dictionary = PriceUtil.parse_amount("500g")
	_check(a["ok"] and a["group"] == "g" and is_equal_approx(a["qty"], 500.0), "500g")
	a = PriceUtil.parse_amount("1.5L")
	_check(a["group"] == "ml" and is_equal_approx(a["qty"], 1500.0), "1.5L → 1500ml")
	a = PriceUtil.parse_amount("2kg")
	_check(a["group"] == "g" and is_equal_approx(a["qty"], 2000.0), "2kg → 2000g")
	a = PriceUtil.parse_amount("200g x 3")
	_check(is_equal_approx(a["qty"], 600.0), "200g x 3 → 600g")
	a = PriceUtil.parse_amount("12개입")
	_check(a["group"] == "개" and is_equal_approx(a["qty"], 12.0), "12개입")
	a = PriceUtil.parse_amount("")
	_check(a["ok"] and a["group"] == "개" and is_equal_approx(a["qty"], 1.0), "빈 값은 1개")
	_check(not PriceUtil.parse_amount("많이")["ok"], "이해 못하는 값은 오류")
	_check(not PriceUtil.parse_amount("0g")["ok"], "0은 오류")

	var l1: Dictionary = {"id": "1", "price": 12900, "amount_text": "500g"}   # 100g당 2580
	var l2: Dictionary = {"id": "2", "price": 4500, "amount_text": "200g"}    # 100g당 2250
	var l3: Dictionary = {"id": "3", "price": 9900, "amount_text": "1kg"}     # 100g당 990
	var l4: Dictionary = {"id": "4", "price": 3000, "amount_text": "1L"}
	var l5: Dictionary = {"id": "5", "price": 0, "amount_text": "100g"}
	_check(is_equal_approx(PriceUtil.unit_price(l1)["value"], 2580.0), "환산가 2580")
	_check(not PriceUtil.unit_price(l5)["ok"], "가격 없으면 제외")
	var gs: Array = PriceUtil.groups([l1, l2, l3, l4, l5])
	_check(gs.size() == 2 and gs[0]["group"] == "g" and gs[1]["group"] == "ml", "단위별로 묶임")
	_check((gs[0]["items"][0]["link"] as Dictionary)["id"] == "3", "100g당 최저는 1kg 상품")
	_check(PriceUtil.format_won(12900) == "12,900원" and PriceUtil.format_won(2580.4) == "2,580원", "원 표시")

	_check(UrlUtil.is_shop("https://www.coupang.com/vp/products/123"), "쿠팡은 상점")
	_check(UrlUtil.is_shop("https://m.smartstore.naver.com/abc/products/1"), "스마트스토어 하위 도메인")
	_check(UrlUtil.is_shop("https://myshop.co.kr/product/detail.html?product_no=12"), "자체몰 상품 경로")
	_check(not UrlUtil.is_shop("https://www.youtube.com/watch?v=abc"), "유튜브는 상점 아님")
	_check(not UrlUtil.is_shop("https://blog.naver.com/someone/123"), "블로그는 상점 아님")
	_check(not UrlUtil.is_shop("https://notcoupang.com/"), "비슷한 이름 도메인은 아님")

	# 저장소: 가격 유지 + 최저가 표시
	var s: Storage = Storage.new()
	s.data_path = "user://test_price.json"
	var f: Dictionary = s.add_folder("참치")
	var f2: Dictionary = s.add_folder("다른")
	var x: Dictionary = s.add_link({"url": "https://a.com/1", "folder_id": f["id"], "price": 12900, "amount_text": "500g"})
	var y: Dictionary = s.add_link({"url": "https://a.com/2", "folder_id": f["id"], "price": 4500, "amount_text": "200g"})
	var z: Dictionary = s.add_link({"url": "https://a.com/3", "folder_id": f2["id"], "price": 100, "amount_text": "100g"})
	var c: Dictionary = s.cheapest_ids(f["id"])
	c.merge(s.cheapest_ids(f2["id"]))
	_check(c.has(y["id"]) and not c.has(x["id"]), "같은 폴더에서 더 싼 쪽에만 최저가")
	_check(not c.has(z["id"]), "혼자 있는 상품은 표시 안 함")
	var s2: Storage = Storage.new()
	s2.data_path = "user://test_price.json"
	s2.load_data()
	_check(int(s2.get_link(x["id"])["price"]) == 12900 and s2.get_link(x["id"])["amount_text"] == "500g", "재시작 후 가격 유지")
	for p: String in ["user://test_price.json", "user://test_price.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	print("실패: %d" % _fail)
	quit(1 if _fail > 0 else 0)
