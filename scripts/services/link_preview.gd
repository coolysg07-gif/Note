class_name LinkPreview
extends Node
## 링크 미리보기(제목, 사이트명, 썸네일)를 가져온다. 실패해도 예외 없이 ok=false로 돌려준다.

const UA: String = "Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36"
const THUMB_DIR: String = "user://thumbs"
const TIMEOUT_SEC: float = 10.0
const MAX_HTML: int = 3 * 1024 * 1024
const MAX_IMAGE: int = 8 * 1024 * 1024
const THUMB_WIDTH: int = 480


## 반환: {ok, title, site_name, thumbnail_path}. link_id는 썸네일 파일 이름에 쓴다.
func fetch(url: String, link_id: String) -> Dictionary:
	var result: Dictionary = {"ok": false, "title": "", "site_name": "", "thumbnail_path": ""}
	var meta: Dictionary = {}
	if _is_youtube(url):
		meta = await _fetch_youtube(url)
	if str(meta.get("title", "")).is_empty():
		var page: Dictionary = await _fetch_page(url)
		for k: String in page:
			if str(meta.get(k, "")).is_empty():
				meta[k] = page[k]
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
	return {
		"title": title,
		"site_name": str(props.get("og:site_name", "")),
		"image": absolute_url(image, page_url),
	}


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
		return {}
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
	return {"ok": res[0] == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300, "body": res[3]}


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
