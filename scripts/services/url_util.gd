class_name UrlUtil
extends RefCounted
## URL 확인과 정리용 함수 모음.


static func normalize(raw: String) -> String:
	var s: String = raw.strip_edges()
	if s.is_empty():
		return ""
	if not s.contains("://"):
		s = "https://" + s
	return s


static func is_valid(url: String) -> bool:
	var re: RegEx = RegEx.new()
	re.compile("(?i)^https?://[^\\s/?#@]+\\.[^\\s/?#.]{2,}(:\\d+)?([/?#]\\S*)?$")
	return re.search(url) != null


## 텍스트 안에서 http(s) 주소 하나를 찾는다. 없으면 빈 문자열.
static func extract(text: String) -> String:
	var re: RegEx = RegEx.new()
	re.compile("(?i)https?://[^\\s<>\"]+")
	var m: RegExMatch = re.search(text)
	return m.get_string() if m != null else ""


static func domain(url: String) -> String:
	var s: String = url
	var idx: int = s.find("://")
	if idx >= 0:
		s = s.substr(idx + 3)
	for sep: String in ["/", "?", "#"]:
		var i: int = s.find(sep)
		if i >= 0:
			s = s.substr(0, i)
	var colon: int = s.rfind(":")
	if colon >= 0:
		s = s.substr(0, colon)
	s = s.to_lower()
	if s.begins_with("www."):
		s = s.substr(4)
	return s


## 쇼핑몰 도메인. 뒤쪽이 일치하면(하위 도메인 포함) 상점으로 본다.
const SHOP_DOMAINS: Array[String] = [
	"coupang.com", "smartstore.naver.com", "brand.naver.com", "shopping.naver.com",
	"11st.co.kr", "gmarket.co.kr", "auction.co.kr", "ssg.com", "lotteon.com",
	"kurly.com", "musinsa.com", "oliveyoung.co.kr", "29cm.co.kr", "wemakeprice.com",
	"tmon.co.kr", "interpark.com", "hmall.com", "gsshop.com", "cjonstyle.com",
	"emart.com", "homeplus.co.kr", "danawa.com", "enuri.com", "ably.co.kr", "zigzag.kr",
	"idus.com", "yes24.com", "aladin.co.kr", "kyobobook.co.kr", "ohou.se",
	"amazon.com", "amazon.co.jp", "aliexpress.com", "temu.com", "ebay.com", "iherb.com",
	"rakuten.co.jp", "taobao.com",
]
## 상품 상세 페이지에 흔한 경로. 자체 쇼핑몰(카페24 등)도 잡기 위해 쓴다.
const SHOP_PATHS: Array[String] = ["/product/", "/products/", "/goods/", "/item/", "/items/", "/shop/", "/dp/"]


## 상점(상품) 페이지로 보이는 주소인지 추측한다.
static func is_shop(url: String) -> bool:
	var d: String = domain(url)
	if d.is_empty():
		return false
	for s: String in SHOP_DOMAINS:
		if d == s or d.ends_with("." + s):
			return true
	var path: String = url.substr(origin(url).length()).to_lower()
	for p: String in SHOP_PATHS:
		if path.contains(p):
			return true
	return path.contains("goodsno=") or path.contains("product_no=")


static func origin(url: String) -> String:
	var idx: int = url.find("://")
	if idx < 0:
		return ""
	var rest: String = url.substr(idx + 3)
	var end: int = rest.length()
	for sep: String in ["/", "?", "#"]:
		var i: int = rest.find(sep)
		if i >= 0:
			end = mini(end, i)
	return url.substr(0, idx + 3) + rest.substr(0, end)


## 중복 비교용 키: 주소 앞부분은 소문자로, 조각(#)과 끝 슬래시는 뺀다.
static func dedupe_key(url: String) -> String:
	var s: String = url.strip_edges()
	var h: int = s.find("#")
	if h >= 0:
		s = s.substr(0, h)
	while s.ends_with("/"):
		s = s.substr(0, s.length() - 1)
	if not s.contains("://"):
		return s.to_lower()
	var o: String = origin(s)
	return o.to_lower() + s.substr(o.length())
