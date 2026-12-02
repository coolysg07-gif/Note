class_name Storage
extends Node
## 모든 화면이 쓰는 저장소. 지금은 JSON 파일, 나중에 SQLite로 바꿀 때 이 클래스만 교체한다.

signal changed

const FORMAT_VERSION: int = 1

var data_path: String = "user://data.json"
var folders: Array[Dictionary] = []
var links: Array[Dictionary] = []
var _seq: int = 0


func _ready() -> void:
	load_data()


# ---------- 불러오기 / 저장 ----------

func load_data() -> void:
	folders.clear()
	links.clear()
	var parsed: Variant = _read_json(data_path)
	if not (parsed is Dictionary):
		parsed = _read_json(data_path + ".tmp")
	if parsed is Dictionary:
		var d: Dictionary = parsed
		_load_folders(d.get("folders", []), false)
		_load_links(d.get("links", []), false)
		_sort_links()


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func to_dict() -> Dictionary:
	return {"version": FORMAT_VERSION, "folders": folders, "links": links}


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

func add_folder(folder_name: String) -> Dictionary:
	var order: int = 0
	for f: Dictionary in folders:
		order = maxi(order, int(f["order"]) + 1)
	var folder: Dictionary = {
		"id": _new_id(), "name": folder_name.strip_edges(), "order": order, "created_at": _now()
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


func rename_folder(id: String, new_name: String) -> bool:
	var f: Dictionary = get_folder(id)
	if f.is_empty() or new_name.strip_edges().is_empty():
		return false
	f["name"] = new_name.strip_edges()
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
	_commit()
	return true


func move_link(id: String, folder_id: String) -> bool:
	return update_link(id, {"folder_id": folder_id})


func delete_link(id: String) -> bool:
	var l: Dictionary = get_link(id)
	if l.is_empty():
		return false
	var thumb: String = str(l["thumbnail_path"])
	if not thumb.is_empty() and FileAccess.file_exists(thumb):
		DirAccess.remove_absolute(thumb)
	links.erase(l)
	_commit()
	return true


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
		var hay: String = "\n".join(PackedStringArray([
			str(l["title"]), str(l["memo"]), " ".join(tags), str(l["url"]), str(l["site_name"])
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
			"id": id, "name": str(d.get("name", "폴더")),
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
	var nf: int = _load_folders(d.get("folders", []), true)
	var nl: int = _load_links(d.get("links", []), true)
	_sort_links()
	_commit()
	return {"ok": true, "folders": nf, "links": nl}
