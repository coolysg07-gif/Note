class_name PhotoFiles
extends RefCounted
## 사진첩에서 고른 사진을 앱 안에 복사한다. 원본은 그대로 두고(글씨가 많은 스크린샷도 선명하게),
## 목록에 보여 줄 작은 사진을 따로 만든다. 편집 기능은 없다.

const DIR: String = "user://photos"
const THUMB_SIZE: int = 360


## 반환: {ok, path, thumb, w, h} 또는 {ok: false, error}
static func import_file(src: String, id: String) -> Dictionary:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(src)
	if bytes.size() < 16:
		return {"ok": false, "error": "사진을 읽지 못했어요"}
	var img: Image = Image.new()
	var ext: String = ""
	var err: Error = ERR_FILE_UNRECOGNIZED
	if bytes[0] == 0xFF and bytes[1] == 0xD8:
		ext = "jpg"
		err = img.load_jpg_from_buffer(bytes)
	elif bytes[0] == 0x89 and bytes[1] == 0x50:
		ext = "png"
		err = img.load_png_from_buffer(bytes)
	elif bytes.slice(0, 4).get_string_from_ascii() == "RIFF" and bytes.slice(8, 12).get_string_from_ascii() == "WEBP":
		ext = "webp"
		err = img.load_webp_from_buffer(bytes)
	elif bytes[0] == 0x42 and bytes[1] == 0x4D:
		ext = "bmp"
		err = img.load_bmp_from_buffer(bytes)
	if err != OK or img.is_empty():
		return {"ok": false, "error": "지원하지 않는 사진 형식이에요 (JPG, PNG, WebP만 돼요)"}
	DirAccess.make_dir_recursive_absolute(DIR)
	var path: String = "%s/%s.%s" % [DIR, id, ext]
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "error": "사진을 저장하지 못했어요"}
	f.store_buffer(bytes)
	f.close()
	var w: int = img.get_width()
	var h: int = img.get_height()
	var thumb: Image = img.duplicate()
	var scale: float = float(THUMB_SIZE) / float(mini(w, h))
	if scale < 1.0:
		thumb.resize(maxi(int(w * scale), 1), maxi(int(h * scale), 1), Image.INTERPOLATE_BILINEAR)
	thumb.convert(Image.FORMAT_RGB8)
	var thumb_path: String = "%s/%s_t.jpg" % [DIR, id]
	if thumb.save_jpg(thumb_path, 0.85) != OK:
		thumb_path = path
	return {"ok": true, "path": path, "thumb": thumb_path, "w": w, "h": h}
