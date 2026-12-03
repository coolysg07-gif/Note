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

	# 컬리 형태: @graph 안의 Product, 용량은 추가 속성에 있다.
	var kurly: String = """<meta property="og:title" content="[브랜드] 김치우동 (2인분) - 마켓컬리">
<script type="application/ld+json">{"@context":"https://schema.org","@graph":[{"@type":"Organization","name":"컬리"},
{"@type":"Product","name":"[브랜드] 김치우동 (2인분)","additionalProperty":[{"@type":"PropertyValue","name":"판매단위","value":"1개"},
{"@type":"PropertyValue","name":"중량/용량","value":"862g"}],"offers":{"@type":"Offer","price":10720,"priceCurrency":"KRW"}}]}</script>"""
	var k: Dictionary = LinkPreview.parse_meta(kurly)
	_check(k["title"] == "[브랜드] 김치우동 (2인분)", "JSON-LD 상품명이 제목: " + str(k["title"]))
	_check(k["price"] == 10720, "JSON-LD 가격: " + str(k["price"]))
	_check(k["amount_text"] == "862g", "추가 속성의 중량/용량: " + str(k["amount_text"]))

	# 무신사 형태: 메타 태그 가격, 용량은 상품명에서.
	var mus: String = """<meta property="og:title" content="생수 2L x 6 - 무신사">
<meta property="product:price:amount" content="8900"><meta property="product:price:currency" content="KRW">"""
	var mm: Dictionary = LinkPreview.parse_meta(mus)
	_check(mm["price"] == 8900 and mm["amount_text"] == "2L x 6", "메타 가격 + 제목 용량: %s / %s" % [mm["price"], mm["amount_text"]])

	# 여러 옵션이면 가장 싼 값, 원화가 아니면 버린다.
	var multi: String = """<script type="application/ld+json">{"@type":["Product"],"name":"A","offers":[{"price":"12,000","priceCurrency":"KRW"},{"price":"9900"}]}</script>"""
	_check(LinkPreview.parse_meta(multi)["price"] == 9900, "옵션 중 최저가")
	var usd: String = """<script type="application/ld+json">{"@type":"Product","name":"B","offers":{"price":19.99,"priceCurrency":"USD"}}</script>"""
	_check(LinkPreview.parse_meta(usd)["price"] == 0, "달러 가격은 버림")
	_check(LinkPreview.parse_meta("<script type=\"application/ld+json\">{broken</script><title>x</title>")["price"] == 0, "깨진 JSON-LD도 오류 없이")

	_check(PriceUtil.find_amount("닭가슴살 100g 30팩") == "100g x 30", "용량 + 개수")
	_check(PriceUtil.find_amount("물티슈 70매 x 10") == "70매 x 10", "매수 x 묶음")
	_check(PriceUtil.find_amount("1,000ml 생수") == "1000ml", "천 단위 쉼표")
	_check(PriceUtil.find_amount("홍삼 3개월분 2인분") == "", "개월/인분은 용량 아님")
	print("실패: %d" % _fail)
	quit(1 if _fail > 0 else 0)
