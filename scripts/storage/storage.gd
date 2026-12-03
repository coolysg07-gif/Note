class_name Storage
extends Node
## 모든 화면이 쓰는 저장소. 지금은 JSON 파일, 나중에 SQLite로 바꿀 때 이 클래스만 교체한다.

signal changed

const FORMAT_VERSION: int = 1
## 처음 설치했을 때의 표시. 사용자가 바꾸고 더할 수 있고, 링크에는 key만 저장한다.
const DEFAULT_MARKS: Array[Dictionary] = [
	{"key": "like", "emoji": "❤️", "name": "찜"},
	{"key": "bought", "emoji": "✅", "name": "구매함"},
	{"key": "later", "emoji": "⏰", "name": "나중에"},
	{"key": "star", "emoji": "⭐", "name": "중요"},
]

var data_path: String = "user://data.json"
var folders: Array[Dictionary] = []
var links: Array[Dictionary] = []
## 표시 목록 [{key, emoji, name}]. 순서대로 보여 준다.
var marks: Array[Dictionary] = []
var _seq: int = 0


func _ready() -> void:
	load_data()


# ---------- 불러오기 / 저장 ----------

func load_data() -> void:
	folders.clear()
	links.clear()
	marks = DEFAULT_MARKS.duplicate(true)
	var parsed: Variant = _read_json(data_path)
	if not (parsed is Dictionary):
		parsed = _read_json(data_path + ".tmp")
	if parsed is Dictionary:
		var d: Dictionary = parsed
		if d.get("marks", null) is Array:
			marks.clear()
			_merge_marks(d["marks"])
		_load_folders(d.get("folders", []), false)
		_load_links(d.get("links", []), false)
		_sort_links()


## 표시 정의를 더한다. 이미 있는 key는 건너뛴다. 반환: 더한 개수.
func _merge_marks(raw: Variant) -> int:
	var n: int = 0
	if not (raw is Array):
		return 0
	for item: Variant in raw:
		if not (item is Dictionary):
			continue
		var key: String = str(item.get("key", ""))
		if key.is_empty() or not mark_info(key).is_empty():
			continue
		marks.append({"key": key, "emoji": str(item.get("emoji", "🏷️")), "name": str(item.get("name", "표시"))})
		n += 1
	return n


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func to_dict() -> Dictionary:
	return {"version": FORMAT_VERSION, "marks": marks, "folders": folders, "links": links}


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


# ---------- 폴더 ----------

func add_folder(folder_name: String, emoji: String = "") -> Dictionary:
	var order: int = 0
	for f: Dictionary in folders:
		order = maxi(order, int(f["order"]) + 1)
	var folder: Dictionary = {
		"id": _new_id(), "name": folder_name.strip_edges(), "emoji": emoji.strip_edges(),
		"order": order, "created_at": _now()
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


## 폴더를 지운다. 안에 있던 링크는 지우지 않고 "미분류"로 옮긴다.
func delete_folder(id: String) -> bool:
	var f: Dictionary = get_folder(id)
	if f.is_empty():
		return false
	folders.erase(f)
	for l: Dictionary in links:
		if l["folder_id"] == id:
			l["folder_id"] = ""
	_commit()
	return true


func sorted_folders() -> Array[Dictionary]:
	var out: Array[Dictionary] = folders.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["order"]) < int(b["order"]))
	return out


func link_count(folder_id: String) -> int:
	var n: int = 0
	for l: Dictionary in links:
		if l["folder_id"] == folder_id:
			n += 1
	return n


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
	for key: String in ["folder_id", "url", "title", "site_name", "thumbnail_path", "memo", "amount_text"]:
		if fields.has(key):
			l[key] = str(fields[key])
	if fields.has("price"):
		l["price"] = maxi(int(fields["price"]), 0)
	if fields.has("tags"):
		l["tags"] = _clean_tags(fields["tags"])
	if fields.has("marks"):
		l["marks"] = _clean_marks(fields["marks"])
	_commit()
	return true


func move_link(id: String, folder_id: String) -> bool:
	return update_link(id, {"folder_id": folder_id})


func move_links(ids: Array, folder_id: String) -> void:
	for id: Variant in ids:
		var l: Dictionary = get_link(str(id))
		if not l.is_empty():
			l["folder_id"] = folder_id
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
	l["marks"] = _clean_marks(cur)
	_commit()
	return on


func mark_info(key: String) -> Dictionary:
	for m: Dictionary in marks:
		if m["key"] == key:
			return m
	return {}


## 링크에 붙은 표시들의 이모지. 예: "❤️ ✅"
func marks_text(link: Dictionary) -> String:
	var out: PackedStringArray = PackedStringArray()
	for m: Dictionary in marks:
		if (link.get("marks", []) as Array).has(m["key"]):
			out.append(str(m["emoji"]))
	return " ".join(out)


func add_mark(emoji: String, mark_name: String) -> Dictionary:
	var m: Dictionary = {"key": "m" + _new_id(), "emoji": emoji.strip_edges(), "name": mark_name.strip_edges()}
	marks.append(m)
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


## 표시를 지우고 모든 링크에서도 뺀다.
func delete_mark(key: String) -> bool:
	var m: Dictionary = mark_info(key)
	if m.is_empty():
		return false
	marks.erase(m)
	for l: Dictionary in links:
		(l["marks"] as Array).erase(key)
	_commit()
	return true


## 표시 순서를 한 칸 옮긴다. dir: -1(앞으로) / 1(뒤로)
func move_mark(key: String, dir: int) -> void:
	var m: Dictionary = mark_info(key)
	var i: int = marks.find(m)
	var j: int = i + dir
	if i < 0 or j < 0 or j >= marks.size():
		return
	marks[i] = marks[j]
	marks[j] = m
	_commit()


# ---------- 폴더 공유 ----------

## 공유 코드에 담을 폴더 내용. 썸네일 파일은 빼고(받는 쪽에서 다시 가져온다), 빈 값은 생략해 짧게 만든다.
func folder_share_payload(folder_id: String) -> Dictionary:
	var used: Dictionary = {}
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
		if not (l["marks"] as Array).is_empty():
			e["mk"] = l["marks"]
			for k: Variant in l["marks"]:
				used[str(k)] = true
		out_links.append(e)
	var out_marks: Array = []
	for m: Dictionary in marks:
		if used.has(m["key"]):
			out_marks.append({"k": m["key"], "e": m["emoji"], "n": m["name"]})
	var f: Dictionary = get_folder(folder_id)
	return {
		"v": 1,
		"f": {"n": str(f.get("name", "미분류")), "e": str(f.get("emoji", ""))},
		"m": out_marks,
		"l": out_links,
	}


## 공유받은 폴더를 새 폴더로 추가한다. 이미 저장된 주소는 건너뛴다(그 링크는 원래 폴더에 그대로 둔다).
## 표시는 이름과 이모지가 같은 것이 있으면 그것을 쓰고, 없으면 새로 만든다.
## 반환: {folder, added, skipped, new_ids}
func import_shared_folder(data: Dictionary, folder_name: String, emoji: String) -> Dictionary:
	var key_map: Dictionary = {}
	for raw: Variant in data.get("m", []):
		if not (raw is Dictionary):
			continue
		var em: String = str(raw.get("e", ""))
		var nm: String = str(raw.get("n", ""))
		var found: String = ""
		for m: Dictionary in marks:
			if m["emoji"] == em and m["name"] == nm:
				found = m["key"]
				break
		if found.is_empty():
			found = "m" + _new_id()
			marks.append({"key": found, "emoji": em, "name": nm})
		key_map[str(raw.get("k", ""))] = found
	var order: int = 0
	for f: Dictionary in folders:
		order = maxi(order, int(f["order"]) + 1)
	var folder: Dictionary = {"id": _new_id(), "name": folder_name.strip_edges(), "emoji": emoji.strip_edges(),
		"order": order, "created_at": _now()}
	folders.append(folder)
	var added: int = 0
	var skipped: int = 0
	var new_ids: Array = []
	var now: int = _now()
	var raw_links: Array = data.get("l", []) if data.get("l", []) is Array else []
	for i: int in raw_links.size():
		var e: Variant = raw_links[i]
		if not (e is Dictionary):
			continue
		var url: String = str(e.get("u", ""))
		if not UrlUtil.is_valid(url) or not find_link_by_url(url).is_empty():
			skipped += 1
			continue
		var mk: Array = []
		for k: Variant in e.get("mk", []):
			if key_map.has(str(k)):
				mk.append(key_map[str(k)])
		var link: Dictionary = _clean_link({
			"folder_id": folder["id"], "url": url, "title": e.get("t", ""), "site_name": e.get("s", ""),
			"memo": e.get("me", ""), "price": e.get("p", 0), "amount_text": e.get("a", ""),
			"tags": e.get("tg", []), "marks": mk,
			"created_at": now - i,   # 보낸 사람 목록 순서(최신이 앞)를 유지
		}, true)
		links.append(link)
		new_ids.append(link["id"])
		added += 1
	_sort_links()
	_commit()
	return {"folder": folder, "added": added, "skipped": skipped, "new_ids": new_ids}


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


## links 중 key 표시가 붙은 것만.
static func filter_by_mark(src: Array[Dictionary], key: String) -> Array[Dictionary]:
	if key.is_empty():
		return src
	var out: Array[Dictionary] = []
	for l: Dictionary in src:
		if (l["marks"] as Array).has(key):
			out.append(l)
	return out


func links_with_mark(key: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l: Dictionary in links:
		if (l["marks"] as Array).has(key):
			out.append(l)
	return out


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
	var l: Dictionary = _clean_link(link, false)
	if not str(l["folder_id"]).is_empty() and get_folder(str(l["folder_id"])).is_empty():
		l["folder_id"] = ""
	links.append(l)
	_sort_links()
	_commit()


func purge_thumb(path: String) -> void:
	if not path.is_empty() and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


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


func find_link_by_url(url: String) -> Dictionary:
	var key: String = UrlUtil.dedupe_key(url)
	for l: Dictionary in links:
		if UrlUtil.dedupe_key(str(l["url"])) == key:
			return l
	return {}


func links_in_folder(folder_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l: Dictionary in links:
		if l["folder_id"] == folder_id:
			out.append(l)
	return out


## 제목, 메모, 태그, URL, 사이트명에서 부분 일치 검색. 공백으로 나눈 단어가 모두 들어 있어야 한다.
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


## 폴더별, 단위별로 가장 싼 링크 id 모음. 같은 단위 상품이 2개 이상일 때만 표시한다. 미분류 폴더는 비교하지 않는다.
func cheapest_ids() -> Dictionary:
	var out: Dictionary = {}
	for f: Dictionary in folders:
		for g: Dictionary in PriceUtil.groups(links_in_folder(str(f["id"]))):
			var items: Array = g["items"]
			if items.size() < 2:
				continue
			var lowest: float = float(items[0]["value"])
			for it: Dictionary in items:
				if PriceUtil.is_lowest(float(it["value"]), lowest):
					out[str((it["link"] as Dictionary)["id"])] = true
	return out


# ---------- 정리 ----------

func _clean_tags(raw: Variant) -> Array:
	var tags: Array = []
	if raw is Array:
		for t: Variant in raw:
			var s: String = str(t).strip_edges().trim_prefix("#")
			if not s.is_empty() and not tags.has(s):
				tags.append(s)
	return tags


func _clean_marks(raw: Variant) -> Array:
	var out: Array = []
	if raw is Array:
		for m: Dictionary in marks:   # 표시 목록 순서로 정리하고 모르는 값은 버린다
			if (raw as Array).has(m["key"]):
				out.append(m["key"])
	return out


func _clean_link(d: Dictionary, make_new: bool) -> Dictionary:
	var id: String = _new_id() if make_new else str(d.get("id", ""))
	return {
		"id": id,
		"folder_id": str(d.get("folder_id", "")),
		"url": str(d.get("url", "")),
		"title": str(d.get("title", "")),
		"site_name": str(d.get("site_name", "")),
		"thumbnail_path": str(d.get("thumbnail_path", "")),
		"memo": str(d.get("memo", "")),
		"price": maxi(int(d.get("price", 0)), 0),
		"amount_text": str(d.get("amount_text", "")),
		"tags": _clean_tags(d.get("tags", [])),
		"marks": _clean_marks(d.get("marks", [])),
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
		folders.append({
			"id": id, "name": str(d.get("name", "폴더")), "emoji": str(d.get("emoji", "")),
			"order": int(d.get("order", folders.size())),
			"created_at": int(d.get("created_at", _now())),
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
		var link: Dictionary = _clean_link(d, false)
		var fid: String = link["folder_id"]
		if not fid.is_empty() and get_folder(fid).is_empty():
			link["folder_id"] = ""
		links.append(link)
		added += 1
	return added


func _sort_links() -> void:
	links.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["created_at"]) != int(b["created_at"]):
			return int(a["created_at"]) > int(b["created_at"])
		return str(a["id"]) > str(b["id"]))


# ---------- 백업 ----------

func export_to(path: String) -> Error:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	var d: Dictionary = to_dict()
	d["exported_at"] = Time.get_datetime_string_from_system(false, true)
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
	return OK


## 백업 파일을 반영한다. merge가 false면 현재 데이터를 모두 바꾼다.
func import_from(path: String, merge: bool) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "파일을 찾을 수 없어요"}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return {"ok": false, "error": "올바른 백업 파일이 아니에요"}
	var d: Dictionary = parsed
	if not (d.get("links", null) is Array or d.get("folders", null) is Array):
		return {"ok": false, "error": "올바른 백업 파일이 아니에요"}
	if not merge:
		folders.clear()
		links.clear()
		if d.get("marks", null) is Array:
			marks.clear()
	_merge_marks(d.get("marks", []))   # 예전 백업에는 표시 목록이 없다 → 지금 목록 유지
	var nf: int = _load_folders(d.get("folders", []), true)
	var nl: int = _load_links(d.get("links", []), true)
	_sort_links()
	_commit()
	return {"ok": true, "folders": nf, "links": nl}
