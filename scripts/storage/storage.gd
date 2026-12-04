class_name Storage
extends Node
## 모든 화면이 쓰는 저장소. 지금은 JSON 파일, 나중에 SQLite로 바꿀 때 이 클래스만 교체한다.
##
## 구조(버전 2)
## - 폴더마다 자기 표시 목록(marks)을 가진다. 미분류의 표시는 uncat_marks.
## - 링크는 여러 폴더에 담길 수 있다(folder_ids). 비어 있으면 미분류.
## - 링크의 marks에는 표시 key만 저장한다. key는 전체에서 겹치지 않는다.
## - 사진(photos)은 폴더 하나에 속하고, 파일은 user://photos에 둔다.

signal changed

const FORMAT_VERSION: int = 2
## 새 폴더가 처음 갖는 표시. 폴더마다 바꾸고 더할 수 있다.
const DEFAULT_MARKS: Array[Dictionary] = [
	{"emoji": "❤️", "name": "찜"},
	{"emoji": "✅", "name": "구매함"},
	{"emoji": "⏰", "name": "나중에"},
	{"emoji": "⭐", "name": "중요"},
]
## 버전 1(표시가 하나의 목록이던 때)의 기본 key.
const _V1_DEFAULT_KEYS: Array[String] = ["like", "bought", "later", "star"]

var data_path: String = "user://data.json"
var folders: Array[Dictionary] = []
var links: Array[Dictionary] = []
var photos: Array[Dictionary] = []
var uncat_marks: Array = []
## swipe_right: {"mode": "ask"} 또는 {"mode": "mark", "emoji", "name"}. photo_cols: 3 또는 5
var settings: Dictionary = {}
var _seq: int = 0


func _ready() -> void:
	load_data()


# ---------- 불러오기 / 저장 ----------

func load_data() -> void:
	folders.clear()
	links.clear()
	photos.clear()
	uncat_marks = _default_marks()
	settings = {}
	var parsed: Variant = _read_json(data_path)
	if not (parsed is Dictionary):
		parsed = _read_json(data_path + ".tmp")
	if parsed is Dictionary:
		var d: Dictionary = _migrate(parsed)
		uncat_marks = _clean_mark_defs(d.get("uncat_marks", []))
		if d.get("settings", null) is Dictionary:
			settings = d["settings"]
		_load_folders(d.get("folders", []), false)
		_load_links(d.get("links", []), false)
		_load_photos(d.get("photos", []))
		_sort_links()


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func to_dict() -> Dictionary:
	return {"version": FORMAT_VERSION, "uncat_marks": uncat_marks, "settings": settings,
		"folders": folders, "links": links, "photos": photos}


## 임시 파일에 먼저 쓴 뒤 교체한다.
func save() -> bool:
	var tmp: String = data_path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("저장 실패: %s" % tmp)
		return false
	f.store_string(JSON.stringify(to_dict(), "\t"))
	f.flush()
	f.close()
	if FileAccess.file_exists(data_path):
		DirAccess.remove_absolute(data_path)
	return DirAccess.rename_absolute(tmp, data_path) == OK


func _commit() -> void:
	save()
	changed.emit()


func _new_id() -> String:
	_seq += 1
	return "%d%03d%04d" % [int(Time.get_unix_time_from_system() * 1000.0), _seq % 1000, randi() % 10000]


func _now() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)


## 버전 1 데이터를 버전 2 모양으로 바꾼다.
## 하나였던 표시 목록을 폴더마다 복사하고(key는 "옛key@폴더"), 링크의 folder_id를 folder_ids로 바꾼다.
func _migrate(d: Dictionary) -> Dictionary:
	if int(d.get("version", 1)) >= 2:
		return d
	var old_marks: Array = []
	if d.get("marks", null) is Array:
		old_marks = d["marks"]
	else:
		for i: int in DEFAULT_MARKS.size():
			old_marks.append({"key": _V1_DEFAULT_KEYS[i], "emoji": DEFAULT_MARKS[i]["emoji"], "name": DEFAULT_MARKS[i]["name"]})
	var copy_for: Callable = func(owner: String) -> Array:
		var out: Array = []
		for m: Variant in old_marks:
			if m is Dictionary:
				out.append({"key": "%s@%s" % [m.get("key", ""), owner], "emoji": m.get("emoji", "🏷️"), "name": m.get("name", "표시")})
		return out
	var out_folders: Array = []
	for f: Variant in d.get("folders", []):
		if f is Dictionary:
			var nf: Dictionary = (f as Dictionary).duplicate(true)
			nf["marks"] = copy_for.call(str(nf.get("id", "")))
			out_folders.append(nf)
	var out_links: Array = []
	for l: Variant in d.get("links", []):
		if not (l is Dictionary):
			continue
		var nl: Dictionary = (l as Dictionary).duplicate(true)
		var fid: String = str(nl.get("folder_id", ""))
		nl["folder_ids"] = [] if fid.is_empty() else [fid]
		nl.erase("folder_id")
		var owner: String = fid if not fid.is_empty() else "_"
		var mk: Array = []
		for k: Variant in nl.get("marks", []):
			mk.append("%s@%s" % [k, owner])
		nl["marks"] = mk
		out_links.append(nl)
	return {"version": 2, "uncat_marks": copy_for.call("_"), "folders": out_folders, "links": out_links,
		"photos": [], "settings": d.get("settings", {})}


# ---------- 폴더 ----------

func _default_marks() -> Array:
	var out: Array = []
	for m: Dictionary in DEFAULT_MARKS:
		out.append({"key": "k" + _new_id(), "emoji": m["emoji"], "name": m["name"]})
	return out


func add_folder(folder_name: String, emoji: String = "", marks: Variant = null) -> Dictionary:
	var order: int = 0
	for f: Dictionary in folders:
		order = maxi(order, int(f["order"]) + 1)
	var folder: Dictionary = {
		"id": _new_id(), "name": folder_name.strip_edges(), "emoji": emoji.strip_edges(),
		"order": order, "created_at": _now(),
		"marks": _default_marks() if marks == null else marks,
	}
	folders.append(folder)
	_commit()
	return folder


func get_folder(id: String) -> Dictionary:
	for f: Dictionary in folders:
		if f["id"] == id:
			return f
	return {}


func folder_name(id: String) -> String:
	if id.is_empty():
		return "미분류"
	var f: Dictionary = get_folder(id)
	return str(f.get("name", "미분류"))


## 화면 표시용 이름: 이모지가 있으면 앞에 붙인다. 예: "🛒 장보기"
func folder_label(id: String) -> String:
	var e: String = str(get_folder(id).get("emoji", "")) if not id.is_empty() else ""
	return folder_name(id) if e.is_empty() else "%s %s" % [e, folder_name(id)]


## 링크가 담긴 폴더들의 이름. 예: "🍎 과일, 🍳 음식" / "미분류"
func link_folders_label(link: Dictionary) -> String:
	var ids: Array = link.get("folder_ids", [])
	if ids.is_empty():
		return "미분류"
	var out: PackedStringArray = PackedStringArray()
	for id: Variant in ids:
		out.append(folder_label(str(id)))
	return ", ".join(out)


func rename_folder(id: String, new_name: String) -> bool:
	var f: Dictionary = get_folder(id)
	if f.is_empty() or new_name.strip_edges().is_empty():
		return false
	f["name"] = new_name.strip_edges()
	_commit()
	return true


func update_folder(id: String, new_name: String, emoji: String) -> bool:
	var f: Dictionary = get_folder(id)
	if f.is_empty() or new_name.strip_edges().is_empty():
		return false
	f["name"] = new_name.strip_edges()
	f["emoji"] = emoji.strip_edges()
	_commit()
	return true


## 폴더를 지운다. 링크는 지우지 않고 이 폴더에서만 뺀다(다른 폴더가 없으면 미분류).
## 이 폴더의 표시도 링크에서 빠진다. 사진은 미분류로 옮긴다.
func delete_folder(id: String) -> bool:
	var f: Dictionary = get_folder(id)
	if f.is_empty():
		return false
	var keys: Array = []
	for m: Dictionary in f.get("marks", []):
		keys.append(m["key"])
	folders.erase(f)
	for l: Dictionary in links:
		(l["folder_ids"] as Array).erase(id)
		for k: Variant in keys:
			(l["marks"] as Array).erase(k)
	for p: Dictionary in photos:
		if p["folder_id"] == id:
			p["folder_id"] = ""
	_commit()
	return true


func sorted_folders() -> Array[Dictionary]:
	var out: Array[Dictionary] = folders.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["order"]) < int(b["order"]))
	return out


func link_count(folder_id: String) -> int:
	return links_in_folder(folder_id).size()


func links_in_folder(folder_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l: Dictionary in links:
		var ids: Array = l["folder_ids"]
		if (folder_id.is_empty() and ids.is_empty()) or (not folder_id.is_empty() and ids.has(folder_id)):
			out.append(l)
	return out


## 같은 이름의 폴더가 있으면 "이름 (2)"처럼 겹치지 않는 이름을 만든다.
func unique_folder_name(base: String) -> String:
	var names: Dictionary = {}
	for f: Dictionary in folders:
		names[str(f["name"])] = true
	if not names.has(base):
		return base
	var n: int = 2
	while names.has("%s (%d)" % [base, n]):
		n += 1
	return "%s (%d)" % [base, n]


# ---------- 표시 (폴더마다 따로) ----------

## 폴더의 표시 목록(실제 배열). 빈 id는 미분류.
func folder_marks(folder_id: String) -> Array:
	if folder_id.is_empty():
		return uncat_marks
	var f: Dictionary = get_folder(folder_id)
	if f.is_empty():
		return []
	return f["marks"]


func mark_info(key: String) -> Dictionary:
	for m: Dictionary in uncat_marks:
		if m["key"] == key:
			return m
	for f: Dictionary in folders:
		for m: Dictionary in f["marks"]:
			if m["key"] == key:
				return m
	return {}


func mark_in_folder(folder_id: String, key: String) -> bool:
	for m: Dictionary in folder_marks(folder_id):
		if m["key"] == key:
			return true
	return false


## 그 폴더에서 이모지와 이름이 같은 표시의 key. 없으면 빈 문자열.
func find_mark(folder_id: String, emoji: String, mark_name: String) -> String:
	for m: Dictionary in folder_marks(folder_id):
		if m["emoji"] == emoji and m["name"] == mark_name:
			return m["key"]
	return ""


## 링크에 붙은 표시들의 이모지. folder_id를 주면 그 폴더의 표시만. 예: "❤️ ✅"
func marks_text(link: Dictionary, folder_id: Variant = null) -> String:
	var out: PackedStringArray = PackedStringArray()
	var lists: Array = []
	if folder_id != null:
		lists.append(folder_marks(str(folder_id)))
	else:
		for fid: String in _owners(link):
			lists.append(folder_marks(fid))
	for list: Array in lists:
		for m: Dictionary in list:
			if (link.get("marks", []) as Array).has(m["key"]) and not out.has(str(m["emoji"])):
				out.append(str(m["emoji"]))
	return " ".join(out)


## 링크의 표시가 속할 수 있는 폴더들(담긴 폴더, 없으면 미분류).
func _owners(link: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id: Variant in link.get("folder_ids", []):
		out.append(str(id))
	if out.is_empty():
		out.append("")
	return out


## 모든 폴더에 있는 표시 종류(이모지+이름이 같으면 하나로). 스와이프 설정에 쓴다.
func all_mark_kinds() -> Array[Dictionary]:
	var seen: Dictionary = {}
	var out: Array[Dictionary] = []
	var lists: Array = [uncat_marks]
	for f: Dictionary in sorted_folders():
		lists.append(f["marks"])
	for list: Array in lists:
		for m: Dictionary in list:
			var k: String = "%s|%s" % [m["emoji"], m["name"]]
			if not seen.has(k):
				seen[k] = true
				out.append({"emoji": m["emoji"], "name": m["name"]})
	return out


## 폴더와 상관없이 이 종류(이모지+이름)의 표시가 붙은 링크. 검색 탭의 이모지 목록에 쓴다.
func links_with_kind(emoji: String, mark_name: String) -> Array[Dictionary]:
	var keys: Dictionary = {}
	var lists: Array = [uncat_marks]
	for f: Dictionary in folders:
		lists.append(f["marks"])
	for list: Array in lists:
		for m: Dictionary in list:
			if m["emoji"] == emoji and m["name"] == mark_name:
				keys[m["key"]] = true
	var out: Array[Dictionary] = []
	for l: Dictionary in links:
		for k: Variant in l["marks"]:
			if keys.has(k):
				out.append(l)
				break
	return out


func add_mark(folder_id: String, emoji: String, mark_name: String) -> Dictionary:
	var m: Dictionary = {"key": "k" + _new_id(), "emoji": emoji.strip_edges(), "name": mark_name.strip_edges()}
	folder_marks(folder_id).append(m)
	_commit()
	return m


func update_mark(key: String, emoji: String, mark_name: String) -> bool:
	var m: Dictionary = mark_info(key)
	if m.is_empty():
		return false
	m["emoji"] = emoji.strip_edges()
	m["name"] = mark_name.strip_edges()
	_commit()
	return true


func _list_of(key: String) -> Array:
	for m: Dictionary in uncat_marks:
		if m["key"] == key:
			return uncat_marks
	for f: Dictionary in folders:
		for m: Dictionary in f["marks"]:
			if m["key"] == key:
				return f["marks"]
	return []


## 표시를 지우고 모든 링크에서도 뺀다.
func delete_mark(key: String) -> bool:
	var list: Array = _list_of(key)
	if list.is_empty():
		return false
	list.erase(mark_info(key))
	for l: Dictionary in links:
		(l["marks"] as Array).erase(key)
	_commit()
	return true


## 표시 순서를 한 칸 옮긴다. dir: -1(앞으로) / 1(뒤로)
func move_mark(key: String, dir: int) -> void:
	var list: Array = _list_of(key)
	var m: Dictionary = mark_info(key)
	var i: int = list.find(m)
	var j: int = i + dir
	if i < 0 or j < 0 or j >= list.size():
		return
	list[i] = list[j]
	list[j] = m
	_commit()


## 표시를 켜거나 끈다. 반환: 켜졌으면 true.
func toggle_mark(id: String, key: String) -> bool:
	var l: Dictionary = get_link(id)
	if l.is_empty():
		return false
	var cur: Array = (l["marks"] as Array).duplicate()
	var on: bool = not cur.has(key)
	if on:
		cur.append(key)
	else:
		cur.erase(key)
	l["marks"] = _clean_marks(cur, l["folder_ids"])
	_commit()
	return on


## links 중 key 표시가 붙은 것만.
static func filter_by_mark(src: Array[Dictionary], key: String) -> Array[Dictionary]:
	if key.is_empty():
		return src
	var out: Array[Dictionary] = []
	for l: Dictionary in src:
		if (l["marks"] as Array).has(key):
			out.append(l)
	return out


# ---------- 설정 ----------

## 오른쪽으로 밀 때: {"mode": "ask"}(매번 고르기) 또는 {"mode": "mark", "emoji", "name"}
func swipe_setting() -> Dictionary:
	var s: Variant = settings.get("swipe_right", null)
	if s is Dictionary and str(s.get("mode", "")) == "mark":
		return s
	return {"mode": "ask"}


func set_swipe_setting(s: Dictionary) -> void:
	settings["swipe_right"] = s
	_commit()


func photo_columns() -> int:
	return 5 if int(settings.get("photo_cols", 3)) == 5 else 3


func set_photo_columns(n: int) -> void:
	settings["photo_cols"] = n
	_commit()


# ---------- 링크 ----------

func add_link(fields: Dictionary) -> Dictionary:
	var link: Dictionary = _clean_link(fields, true)
	links.push_front(link)
	_commit()
	return link


func get_link(id: String) -> Dictionary:
	for l: Dictionary in links:
		if l["id"] == id:
			return l
	return {}


func update_link(id: String, fields: Dictionary) -> bool:
	var l: Dictionary = get_link(id)
	if l.is_empty():
		return false
	for key: String in ["url", "title", "site_name", "thumbnail_path", "memo", "amount_text"]:
		if fields.has(key):
			l[key] = str(fields[key])
	if fields.has("price"):
		l["price"] = maxi(int(fields["price"]), 0)
	if fields.has("tags"):
		l["tags"] = _clean_tags(fields["tags"])
	if fields.has("folder_ids"):
		l["folder_ids"] = _clean_folder_ids(fields["folder_ids"])
	l["marks"] = _clean_marks(fields.get("marks", l["marks"]), l["folder_ids"])
	_commit()
	return true


## 링크가 담길 폴더들을 바꾼다. 빠진 폴더의 표시는 링크에서도 빠진다.
func set_link_folders(id: String, folder_ids: Array) -> bool:
	return update_link(id, {"folder_ids": folder_ids})


func set_links_folders(ids: Array, folder_ids: Array) -> void:
	var clean: Array = _clean_folder_ids(folder_ids)
	for id: Variant in ids:
		var l: Dictionary = get_link(str(id))
		if not l.is_empty():
			l["folder_ids"] = clean.duplicate()
			l["marks"] = _clean_marks(l["marks"], l["folder_ids"])
	_commit()


## keep_thumb: 되돌리기를 위해 썸네일 파일을 남겨 둔다(나중에 purge_thumb로 지운다).
func delete_link(id: String, keep_thumb: bool = false) -> bool:
	var l: Dictionary = get_link(id)
	if l.is_empty():
		return false
	if not keep_thumb:
		purge_thumb(str(l["thumbnail_path"]))
	links.erase(l)
	_commit()
	return true


func delete_links(ids: Array) -> int:
	var n: int = 0
	for id: Variant in ids:
		var l: Dictionary = get_link(str(id))
		if l.is_empty():
			continue
		purge_thumb(str(l["thumbnail_path"]))
		links.erase(l)
		n += 1
	if n > 0:
		_commit()
	return n


## 지운 링크를 그대로 되살린다(되돌리기).
func restore_link(link: Dictionary) -> void:
	if link.is_empty() or not get_link(str(link["id"])).is_empty():
		return
	links.append(_clean_link(link, false))
	_sort_links()
	_commit()


func purge_thumb(path: String) -> void:
	if not path.is_empty() and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func find_link_by_url(url: String) -> Dictionary:
	var key: String = UrlUtil.dedupe_key(url)
	for l: Dictionary in links:
		if UrlUtil.dedupe_key(str(l["url"])) == key:
			return l
	return {}


## 쓰인 태그와 횟수, 많이 쓴 순서. 반환: [{tag, count}]
func all_tags() -> Array[Dictionary]:
	var counts: Dictionary = {}
	for l: Dictionary in links:
		for t: Variant in l["tags"]:
			counts[str(t)] = int(counts.get(str(t), 0)) + 1
	var out: Array[Dictionary] = []
	for t: String in counts:
		out.append({"tag": t, "count": counts[t]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["count"] != b["count"]:
			return a["count"] > b["count"]
		return str(a["tag"]) < str(b["tag"]))
	return out


## 제목, 메모, 태그, URL, 사이트명, 표시에서 부분 일치 검색. 공백으로 나눈 단어가 모두 들어 있어야 한다.
func search(query: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var words: PackedStringArray = query.strip_edges().to_lower().split(" ", false)
	if words.is_empty():
		return out
	for l: Dictionary in links:
		var tags: PackedStringArray = PackedStringArray()
		for t: Variant in l["tags"]:
			tags.append(str(t))
		var mark_words: PackedStringArray = PackedStringArray()
		for k: Variant in l["marks"]:
			var mi: Dictionary = mark_info(str(k))
			if not mi.is_empty():
				mark_words.append("%s %s" % [mi["emoji"], mi["name"]])
		var hay: String = "\n".join(PackedStringArray([
			str(l["title"]), str(l["memo"]), " ".join(tags), str(l["url"]), str(l["site_name"]), " ".join(mark_words)
		])).to_lower()
		var ok: bool = true
		for w: String in words:
			if not hay.contains(w.trim_prefix("#")):
				ok = false
				break
		if ok:
			out.append(l)
	return out


## 폴더 안에서 단위별로 가장 싼 링크 id 모음. 같은 단위 상품이 2개 이상일 때만. 미분류는 비교하지 않는다.
func cheapest_ids(folder_id: String) -> Dictionary:
	var out: Dictionary = {}
	if folder_id.is_empty():
		return out
	for g: Dictionary in PriceUtil.groups(links_in_folder(folder_id)):
		var items: Array = g["items"]
		if items.size() < 2:
			continue
		var lowest: float = float(items[0]["value"])
		for it: Dictionary in items:
			if PriceUtil.is_lowest(float(it["value"]), lowest):
				out[str((it["link"] as Dictionary)["id"])] = true
	return out


# ---------- 사진 ----------

## 폴더의 사진, 최근에 넣은 것이 앞.
func photos_in_folder(folder_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in photos:
		if p["folder_id"] == folder_id:
			out.append(p)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["created_at"]) > int(b["created_at"]))
	return out


## 파일은 PhotoFiles가 만들어 두고, 여기서는 기록만 한다.
func add_photo(folder_id: String, info: Dictionary) -> Dictionary:
	var p: Dictionary = {
		"id": str(info.get("id", _new_id())), "folder_id": folder_id,
		"path": str(info["path"]), "thumb": str(info["thumb"]),
		"w": int(info.get("w", 0)), "h": int(info.get("h", 0)),
		"created_at": int(info.get("created_at", _now())),
	}
	photos.append(p)
	_commit()
	return p


func new_photo_id() -> String:
	return _new_id()


func delete_photo(id: String) -> bool:
	for p: Dictionary in photos:
		if p["id"] == id:
			purge_thumb(str(p["path"]))
			purge_thumb(str(p["thumb"]))
			photos.erase(p)
			_commit()
			return true
	return false


# ---------- 폴더 공유 ----------

## 공유 코드에 담을 폴더 내용: 폴더 이름/이모지, 그 폴더의 표시, 링크. 사진과 썸네일 파일은 빼고
## (받는 쪽에서 썸네일을 다시 가져온다), 빈 값은 생략해 짧게 만든다.
func folder_share_payload(folder_id: String) -> Dictionary:
	var own: Dictionary = {}
	var out_marks: Array = []
	for m: Dictionary in folder_marks(folder_id):
		own[m["key"]] = true
		out_marks.append({"k": m["key"], "e": m["emoji"], "n": m["name"]})
	var out_links: Array = []
	for l: Dictionary in links_in_folder(folder_id):
		var e: Dictionary = {"u": l["url"]}
		for pair: Array in [["t", "title"], ["s", "site_name"], ["me", "memo"], ["a", "amount_text"]]:
			if not str(l[pair[1]]).is_empty():
				e[pair[0]] = l[pair[1]]
		if int(l["price"]) > 0:
			e["p"] = int(l["price"])
		if not (l["tags"] as Array).is_empty():
			e["tg"] = l["tags"]
		var mk: Array = []
		for k: Variant in l["marks"]:
			if own.has(k):
				mk.append(k)
		if not mk.is_empty():
			e["mk"] = mk
		out_links.append(e)
	var f: Dictionary = get_folder(folder_id)
	return {
		"v": 1,
		"f": {"n": str(f.get("name", "미분류")), "e": str(f.get("emoji", ""))},
		"m": out_marks,
		"l": out_links,
	}


## 공유받은 폴더를 새 폴더로 추가한다. 폴더의 표시는 보낸 사람 것을 그대로 쓴다.
## 이미 저장된 주소는 새로 만들지 않고 그 링크를 새 폴더에도 담는다.
## 반환: {folder, added, existing, new_ids}
func import_shared_folder(data: Dictionary, folder_name: String, emoji: String) -> Dictionary:
	var key_map: Dictionary = {}
	var fmarks: Array = []
	for raw: Variant in data.get("m", []):
		if not (raw is Dictionary):
			continue
		var nk: String = "k" + _new_id()
		fmarks.append({"key": nk, "emoji": str(raw.get("e", "🏷️")), "name": str(raw.get("n", "표시"))})
		key_map[str(raw.get("k", ""))] = nk
	if fmarks.is_empty():
		fmarks = _default_marks()
	var order: int = 0
	for f: Dictionary in folders:
		order = maxi(order, int(f["order"]) + 1)
	var folder: Dictionary = {"id": _new_id(), "name": folder_name.strip_edges(), "emoji": emoji.strip_edges(),
		"order": order, "created_at": _now(), "marks": fmarks}
	folders.append(folder)
	var fid: String = folder["id"]
	var added: int = 0
	var existing: int = 0
	var new_ids: Array = []
	var now: int = _now()
	var raw_links: Array = data.get("l", []) if data.get("l", []) is Array else []
	for i: int in raw_links.size():
		var e: Variant = raw_links[i]
		if not (e is Dictionary):
			continue
		var url: String = str(e.get("u", ""))
		if not UrlUtil.is_valid(url):
			continue
		var mk: Array = []
		for k: Variant in e.get("mk", []):
			if key_map.has(str(k)):
				mk.append(key_map[str(k)])
		var old: Dictionary = find_link_by_url(url)
		if not old.is_empty():
			if not (old["folder_ids"] as Array).has(fid):
				(old["folder_ids"] as Array).append(fid)
			old["marks"] = _clean_marks((old["marks"] as Array) + mk, old["folder_ids"])
			existing += 1
			continue
		var link: Dictionary = _clean_link({
			"folder_ids": [fid], "url": url, "title": e.get("t", ""), "site_name": e.get("s", ""),
			"memo": e.get("me", ""), "price": e.get("p", 0), "amount_text": e.get("a", ""),
			"tags": e.get("tg", []), "marks": mk,
			"created_at": now - i,   # 보낸 사람 목록 순서(최신이 앞)를 유지
		}, true)
		links.append(link)
		new_ids.append(link["id"])
		added += 1
	_sort_links()
	_commit()
	return {"folder": folder, "added": added, "existing": existing, "new_ids": new_ids}


# ---------- 정리 ----------

func _clean_tags(raw: Variant) -> Array:
	var tags: Array = []
	if raw is Array:
		for t: Variant in raw:
			var s: String = str(t).strip_edges().trim_prefix("#")
			if not s.is_empty() and not tags.has(s):
				tags.append(s)
	return tags


func _clean_folder_ids(raw: Variant) -> Array:
	var out: Array = []
	if raw is Array:
		for id: Variant in raw:
			var s: String = str(id)
			if not s.is_empty() and not get_folder(s).is_empty() and not out.has(s):
				out.append(s)
	return out


## 링크가 담긴 폴더(없으면 미분류)의 표시만, 표시 목록 순서로 남긴다.
func _clean_marks(raw: Variant, folder_ids: Array) -> Array:
	var out: Array = []
	if not (raw is Array):
		return out
	var owners: Array = folder_ids if not folder_ids.is_empty() else [""]
	for fid: Variant in owners:
		for m: Dictionary in folder_marks(str(fid)):
			if (raw as Array).has(m["key"]) and not out.has(m["key"]):
				out.append(m["key"])
	return out


func _clean_mark_defs(raw: Variant) -> Array:
	var out: Array = []
	if raw is Array:
		for m: Variant in raw:
			if m is Dictionary and not str(m.get("key", "")).is_empty():
				out.append({"key": str(m["key"]), "emoji": str(m.get("emoji", "🏷️")), "name": str(m.get("name", "표시"))})
	return out


func _clean_link(d: Dictionary, make_new: bool) -> Dictionary:
	var id: String = _new_id() if make_new else str(d.get("id", ""))
	var raw_ids: Variant = d.get("folder_ids", null)
	if not (raw_ids is Array):
		var one: String = str(d.get("folder_id", ""))   # 예전 모양(폴더 하나)도 받는다
		raw_ids = [] if one.is_empty() else [one]
	var fids: Array = _clean_folder_ids(raw_ids)
	return {
		"id": id,
		"folder_ids": fids,
		"url": str(d.get("url", "")),
		"title": str(d.get("title", "")),
		"site_name": str(d.get("site_name", "")),
		"thumbnail_path": str(d.get("thumbnail_path", "")),
		"memo": str(d.get("memo", "")),
		"price": maxi(int(d.get("price", 0)), 0),
		"amount_text": str(d.get("amount_text", "")),
		"tags": _clean_tags(d.get("tags", [])),
		"marks": _clean_marks(d.get("marks", []), fids),
		"created_at": int(d.get("created_at", _now())),
	}


func _load_folders(raw: Variant, skip_existing: bool) -> int:
	var added: int = 0
	if not (raw is Array):
		return 0
	for item: Variant in raw:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var id: String = str(d.get("id", ""))
		if id.is_empty() or (skip_existing and not get_folder(id).is_empty()):
			continue
		var fm: Array = _clean_mark_defs(d.get("marks", null)) if d.get("marks", null) is Array else _default_marks()
		folders.append({
			"id": id, "name": str(d.get("name", "폴더")), "emoji": str(d.get("emoji", "")),
			"order": int(d.get("order", folders.size())),
			"created_at": int(d.get("created_at", _now())),
			"marks": fm,
		})
		added += 1
	return added


func _load_links(raw: Variant, skip_existing: bool) -> int:
	var added: int = 0
	if not (raw is Array):
		return 0
	for item: Variant in raw:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var id: String = str(d.get("id", ""))
		var url: String = str(d.get("url", ""))
		if url.is_empty() or id.is_empty():
			continue
		if skip_existing and (not get_link(id).is_empty() or not find_link_by_url(url).is_empty()):
			continue
		links.append(_clean_link(d, false))
		added += 1
	return added


func _load_photos(raw: Variant) -> void:
	if not (raw is Array):
		return
	for item: Variant in raw:
		if not (item is Dictionary) or str(item.get("path", "")).is_empty():
			continue
		var fid: String = str(item.get("folder_id", ""))
		if not fid.is_empty() and get_folder(fid).is_empty():
			fid = ""
		photos.append({
			"id": str(item.get("id", _new_id())), "folder_id": fid,
			"path": str(item["path"]), "thumb": str(item.get("thumb", item["path"])),
			"w": int(item.get("w", 0)), "h": int(item.get("h", 0)),
			"created_at": int(item.get("created_at", _now())),
		})


func _sort_links() -> void:
	links.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["created_at"]) != int(b["created_at"]):
			return int(a["created_at"]) > int(b["created_at"])
		return str(a["id"]) > str(b["id"]))


# ---------- 백업 ----------

## 사진 파일은 기기 안에만 있어 백업 파일에 넣지 않는다.
func export_to(path: String) -> Error:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	var d: Dictionary = to_dict()
	d.erase("photos")
	d["exported_at"] = Time.get_datetime_string_from_system(false, true)
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
	return OK


## 백업 파일을 반영한다. merge가 false면 현재 링크와 폴더를 모두 바꾼다(사진 기록은 남긴다).
func import_from(path: String, merge: bool) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "파일을 찾을 수 없어요"}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return {"ok": false, "error": "올바른 백업 파일이 아니에요"}
	var d: Dictionary = parsed
	if not (d.get("links", null) is Array or d.get("folders", null) is Array):
		return {"ok": false, "error": "올바른 백업 파일이 아니에요"}
	d = _migrate(d)
	if not merge:
		folders.clear()
		links.clear()
		uncat_marks = _clean_mark_defs(d.get("uncat_marks", []))
	else:
		for m: Dictionary in _clean_mark_defs(d.get("uncat_marks", [])):
			if mark_info(m["key"]).is_empty():
				uncat_marks.append(m)
	var nf: int = _load_folders(d.get("folders", []), true)
	var nl: int = _load_links(d.get("links", []), true)
	for p: Dictionary in photos:   # 덮어쓰기로 폴더가 사라졌으면 사진은 미분류로
		if not str(p["folder_id"]).is_empty() and get_folder(str(p["folder_id"])).is_empty():
			p["folder_id"] = ""
	_sort_links()
	_commit()
	return {"ok": true, "folders": nf, "links": nl}
