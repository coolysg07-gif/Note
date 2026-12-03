class_name LinkPreview
extends Node
## 링크 미리보기(제목, 사이트명, 썸네일)를 가져온다. 실패해도 예외 없이 ok=false로 돌려준다.

const UA: String = "Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36"
const THUMB_DIR: String = "user://thumbs"
const TIMEOUT_SEC: float = 10.0
const MAX_HTML: int = 3 * 1024 * 1024
const MAX_IMAGE: int = 8 * 1024 * 1024
const THUMB_WIDTH: int = 480


const CACHE_SEC: float = 300.0

var _cache: Dictionary = {}  # url → {at, info}


## 페이지 정보만 가져온다(썸네일 저장 없음). 링크 편집 창에서 칸을 미리 채울 때 쓴다.
## 반환: {ok, blocked, title, site_name, image, price, amount_text}
## blocked: 사이트가 앱의 요청을 막았다(403 등). price는 원 단위 정수, 모르면 0.
func fetch_info(url: String) -> Dictionary:
	var now: float = Time.get_ticks_msec() / 1000.0
	var hit: Dictionary = _cache.get(url, {})
	if not hit.is_empty() and now - float(hit["at"]) < CACHE_SEC:
		return hit["info"]
	var meta: Dictionary = {}
	if _is_youtube(url):
		meta = await _fetch_youtube(url)
	var blocked: bool = false
	if str(meta.get("title", "")).is_empty():
		var page: Dictionary = await _fetch_page(url)
		blocked = page.get("blocked", false)
		for k: String in page:
			if str(meta.get(k, "")).is_empty():
				meta[k] = page[k]
	var info: Dictionary = {
		"title": str(meta.get("title", "")),
		"site_name": str(meta.get("site_name", "")),
		"image": str(meta.get("image", "")),
		"price": int(meta.get("price", 0)),
		"amount_text": str(meta.get("amount_text", "")),
		"blocked": blocked,
	}
	info["ok"] = not (str(info["title"]).is_empty() and str(info["image"]).is_empty())
	if info["ok"]:
		_cache[url] = {"at": now, "info": info}
	return info


## 반환: {ok, title, site_name, thumbnail_path}. link_id는 썸네일 파일 이름에 쓴다.
func fetch(url: String, link_id: String) -> Dictionary:
	var result: Dictionary = {"ok": false, "title": "", "site_name": "", "thumbnail_path": ""}
	var meta: Dictionary = await fetch_info(url)
	result["title"] = str(meta.get("title", ""))
	result["site_name"] = str(meta.get("site_name", ""))
	var image_url: String = str(meta.get("image", ""))
	if not image_url.is_empty():
		result["thumbnail_path"] = await _save_thumb(image_url, link_id)
	result["ok"] = not (str(result["title"]).is_empty() and str(result["thumbnail_path"]).is_empty())
	return result


# ---------- 파싱 (네트워크 없이 테스트 가능) ----------

## HTML에서 og 메타 태그를 읽는다. 반환: {title, site_name, image}
static func parse_meta(html: String, page_url: String = "") -> Dictionary:
	var props: Dictionary = {}
	var tag_re: RegEx = RegEx.new()
	tag_re.compile("(?is)<meta\\s[^>]*>")
	var attr_re: RegEx = RegEx.new()
	attr_re.compile("(?is)([a-zA-Z:_-]+)\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)')")
	for m: RegExMatch in tag_re.search_all(html):
		var attrs: Dictionary = {}
		for a: RegExMatch in attr_re.search_all(m.get_string()):
			var val: String = a.get_string(2) if a.get_string(2) != "" else a.get_string(3)
			attrs[a.get_string(1).to_lower()] = val
		var key: String = str(attrs.get("property", attrs.get("name", ""))).to_lower()
		if not key.is_empty() and attrs.has("content") and not props.has(key):
			props[key] = decode_entities(str(attrs["content"])).strip_edges()
	var title: String = str(props.get("og:title", props.get("twitter:title", "")))
	if title.is_empty():
		var t_re: RegEx = RegEx.new()
		t_re.compile("(?is)<title[^>]*>(.*?)</title>")
		var tm: RegExMatch = t_re.search(html)
		if tm != null:
			title = decode_entities(tm.get_string(1)).strip_edges()
	var image: String = str(props.get("og:image", props.get("twitter:image", "")))
	var result: Dictionary = {
		"title": title,
		"site_name": str(props.get("og:site_name", "")),
		"image": absolute_url(image, page_url),
		"price": 0,
		"amount_text": "",
	}
	_parse_product(html, props, result)
	return result


## 상품 페이지의 이름, 가격, 용량을 result에 채운다.
## 가격: JSON-LD Product의 offers → product:price:amount 같은 메타 태그 → itemprop="price" 순서.
## 원화가 아닌 가격은 버린다(환산 비교가 원 단위라서).
static func _parse_product(html: String, props: Dictionary, result: Dictionary) -> void:
	var product: Dictionary = {}
	var ld_re: RegEx = RegEx.new()
	ld_re.compile("(?is)<script[^>]*application/ld\\+json[^>]*>(.*?)</script>")
	for m: RegExMatch in ld_re.search_all(html):
		product = _find_product(JSON.parse_string(m.get_string(1).strip_edges()))
		if not product.is_empty():
			break
	var price: int = 0
	var amount_sources: Array[String] = []
	if not product.is_empty():
		var name: String = decode_entities(str(product.get("name", ""))).strip_edges()
		if not name.is_empty():
			result["title"] = name
		price = _offer_price(product.get("offers", null))
		var extra: Variant = product.get("additionalProperty", [])
		if extra is Array:
			for p: Variant in extra:
				if not (p is Dictionary):
					continue
				var pname: String = str(p.get("name", ""))
				if pname.contains("용량") or pname.contains("중량") or pname.contains("수량"):
					amount_sources.append(str(p.get("value", "")))
	if price <= 0:
		var cur: String = str(props.get("product:price:currency", props.get("og:price:currency", "KRW"))).to_upper()
		if cur == "KRW" or cur.is_empty():
			for k: String in ["product:sale_price:amount", "product:price:amount", "og:price:amount"]:
				price = _to_won(props.get(k, ""))
				if price > 0:
					break
	if price <= 0:
		var ip_re: RegEx = RegEx.new()
		ip_re.compile("(?is)itemprop\\s*=\\s*[\"']price[\"'][^>]*content\\s*=\\s*[\"']([0-9.,]+)[\"']")
		var im: RegExMatch = ip_re.search(html)
		if im != null:
			price = _to_won(im.get_string(1))
	result["price"] = price
	amount_sources.append(str(result["title"]))
	for s: String in amount_sources:
		var a: String = PriceUtil.find_amount(s)
		if not a.is_empty():
			result["amount_text"] = a
			break


## JSON-LD 안에서 @type이 Product인 객체를 찾는다(@graph, 배열 안까지).
static func _find_product(v: Variant) -> Dictionary:
	if v is Array:
		for item: Variant in v:
			var found: Dictionary = _find_product(item)
			if not found.is_empty():
				return found
	elif v is Dictionary:
		var d: Dictionary = v
		var t: Variant = d.get("@type", "")
		if (t is String and t == "Product") or (t is Array and (t as Array).has("Product")):
			return d
		if d.has("@graph"):
			return _find_product(d["@graph"])
	return {}


## offers(객체 하나 또는 배열)에서 가장 싼 원화 가격.
static func _offer_price(offers: Variant) -> int:
	var list: Array = offers if offers is Array else [offers]
	var best: int = 0
	for o: Variant in list:
		if not (o is Dictionary):
			continue
		var cur: String = str(o.get("priceCurrency", "KRW")).to_upper()
		if cur != "KRW" and not cur.is_empty():
			continue
		var p: int = _to_won(o.get("price", o.get("lowPrice", "")))
		if p > 0 and (best == 0 or p < best):
			best = p
	return best


static func _to_won(v: Variant) -> int:
	var s: String = str(v).replace(",", "").strip_edges()
	if s.is_empty() or not s.is_valid_float():
		return 0
	return maxi(int(roundf(s.to_float())), 0)


static func absolute_url(u: String, base: String) -> String:
	if u.is_empty() or u.begins_with("http://") or u.begins_with("https://"):
		return u
	if u.begins_with("//"):
		return "https:" + u
	if u.begins_with("/") and not base.is_empty():
		return UrlUtil.origin(base) + u
	return ""


static func decode_entities(s: String) -> String:
	var out: String = s
	var num_re: RegEx = RegEx.new()
	num_re.compile("&#(x[0-9a-fA-F]+|\\d+);")
	for m: RegExMatch in num_re.search_all(s):
		var code: String = m.get_string(1)
		var cp: int = code.substr(1).hex_to_int() if code.begins_with("x") else code.to_int()
		if cp > 0:
			out = out.replace(m.get_string(), String.chr(cp))
	for pair: Array in [["&quot;", "\""], ["&apos;", "'"], ["&lt;", "<"], ["&gt;", ">"], ["&nbsp;", " "], ["&amp;", "&"]]:
		out = out.replace(pair[0], pair[1])
	return out


# ---------- 네트워크 ----------

func _is_youtube(url: String) -> bool:
	var d: String = UrlUtil.domain(url)
	return d == "youtube.com" or d == "m.youtube.com" or d == "youtu.be" or d.ends_with(".youtube.com")


func _fetch_youtube(url: String) -> Dictionary:
	var api: String = "https://www.youtube.com/oembed?url=%s&format=json" % url.uri_encode()
	var r: Dictionary = await _request(api, 256 * 1024)
	if not r["ok"]:
		return {}
	var parsed: Variant = JSON.parse_string((r["body"] as PackedByteArray).get_string_from_utf8())
	if not (parsed is Dictionary):
		return {}
	var d: Dictionary = parsed
	return {
		"title": str(d.get("title", "")),
		"site_name": "YouTube",
		"image": str(d.get("thumbnail_url", "")),
	}


func _fetch_page(url: String) -> Dictionary:
	var target: String = url
	# 네이버 블로그 PC 주소는 iframe이라 메타 태그가 없다. 모바일 주소를 쓴다.
	if UrlUtil.domain(url) == "blog.naver.com":
		target = url.replace("://blog.naver.com", "://m.blog.naver.com").replace("://www.blog.naver.com", "://m.blog.naver.com")
	var r: Dictionary = await _request(target, MAX_HTML)
	if not r["ok"]:
		return {"blocked": int(r.get("code", 0)) in [401, 403, 429]}
	var html: String = (r["body"] as PackedByteArray).get_string_from_utf8()
	return parse_meta(html, target)


func _request(url: String, limit: int) -> Dictionary:
	var http: HTTPRequest = HTTPRequest.new()
	http.timeout = TIMEOUT_SEC
	http.body_size_limit = limit
	add_child(http)
	var headers: PackedStringArray = PackedStringArray(["User-Agent: " + UA, "Accept-Language: ko-KR,ko;q=0.9,en;q=0.8"])
	if http.request(url, headers) != OK:
		http.queue_free()
		return {"ok": false}
	var res: Array = await http.request_completed
	http.queue_free()
	var code: int = res[1]
	return {"ok": res[0] == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300, "body": res[3], "code": code}


func _save_thumb(image_url: String, link_id: String) -> String:
	var r: Dictionary = await _request(image_url, MAX_IMAGE)
	if not r["ok"]:
		return ""
	var bytes: PackedByteArray = r["body"]
	if bytes.size() < 16:
		return ""
	var img: Image = Image.new()
	var err: Error = ERR_FILE_UNRECOGNIZED
	if bytes[0] == 0xFF:
		err = img.load_jpg_from_buffer(bytes)
	elif bytes[0] == 0x89:
		err = img.load_png_from_buffer(bytes)
	elif bytes[0] == 0x52:
		err = img.load_webp_from_buffer(bytes)
	if err != OK or img.is_empty():
		return ""
	if img.get_width() > THUMB_WIDTH:
		var h: int = int(float(img.get_height()) * THUMB_WIDTH / img.get_width())
		img.resize(THUMB_WIDTH, maxi(h, 1), Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGB8)
	DirAccess.make_dir_recursive_absolute(THUMB_DIR)
	var path: String = "%s/%s.jpg" % [THUMB_DIR, link_id]
	if img.save_jpg(path, 0.85) != OK:
		return ""
	return path
