class_name ShareCode
extends RefCounted
## 폴더 공유 코드. 서버 없이 글자로 주고받는다(카톡 등).
## 내용(JSON) → 압축 → AES-256-CBC 암호화 → base64url → "LN1." 접두어.
## 열쇠가 앱 안에 있으므로 "그냥 봐서는 읽을 수 없게" 하는 수준이다. 앱을 분석하면 풀 수 있다.
## 앞 4바이트 확인값으로 잘린 코드나 다른 글자를 걸러 낸다.

const PREFIX: String = "LN1."
const _SECRET: String = "LinkNote/folder-share/v1/7c1e9a52-4b8f-4d0e-9f3a-2e6d1c5b8a04"
const MAX_DECOMPRESSED: int = 4 * 1024 * 1024


static func _key() -> PackedByteArray:
	var h: HashingContext = HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(_SECRET.to_utf8_buffer())
	return h.finish()


static func _sha4(data: PackedByteArray) -> PackedByteArray:
	var h: HashingContext = HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(data)
	return h.finish().slice(0, 4)


static func encode(payload: Dictionary) -> String:
	var plain: PackedByteArray = JSON.stringify(payload).to_utf8_buffer()
	var packed: PackedByteArray = _sha4(plain) + plain.compress(FileAccess.COMPRESSION_DEFLATE)
	# PKCS7 채우기(AES는 16바이트 단위)
	var pad: int = 16 - packed.size() % 16
	for i: int in pad:
		packed.append(pad)
	var iv: PackedByteArray = Crypto.new().generate_random_bytes(16)
	var aes: AESContext = AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, _key(), iv)
	var enc: PackedByteArray = aes.update(packed)
	aes.finish()
	var b64: String = Marshalls.raw_to_base64(iv + enc)
	return PREFIX + b64.replace("+", "-").replace("/", "_").replace("=", "")


## 글 안에서 코드를 찾는다(카톡 메시지 전체를 붙여 넣어도 된다). 없으면 빈 문자열.
static func find(text: String) -> String:
	var re: RegEx = RegEx.new()
	re.compile("LN1\\.[A-Za-z0-9_-]{24,}")
	var m: RegExMatch = re.search(text)
	return m.get_string() if m != null else ""


## 반환: {ok, data} 또는 {ok: false, error}
static func decode(text: String) -> Dictionary:
	var code: String = find(text)
	if code.is_empty():
		return {"ok": false, "error": "공유 코드를 찾지 못했어요"}
	var b64: String = code.substr(PREFIX.length()).replace("-", "+").replace("_", "/")
	while b64.length() % 4 != 0:
		b64 += "="
	var raw: PackedByteArray = Marshalls.base64_to_raw(b64)
	if raw.size() < 32 or (raw.size() - 16) % 16 != 0:
		return {"ok": false, "error": "코드가 잘렸거나 올바르지 않아요"}
	var aes: AESContext = AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, _key(), raw.slice(0, 16))
	var dec: PackedByteArray = aes.update(raw.slice(16))
	aes.finish()
	var pad: int = dec[dec.size() - 1]
	if pad < 1 or pad > 16 or pad > dec.size():
		return {"ok": false, "error": "코드가 잘렸거나 올바르지 않아요"}
	dec = dec.slice(0, dec.size() - pad)
	if dec.size() < 5:
		return {"ok": false, "error": "코드가 잘렸거나 올바르지 않아요"}
	var plain: PackedByteArray = dec.slice(4).decompress_dynamic(MAX_DECOMPRESSED, FileAccess.COMPRESSION_DEFLATE)
	if plain.is_empty() or _sha4(plain) != dec.slice(0, 4):
		return {"ok": false, "error": "코드가 잘렸거나 올바르지 않아요"}
	var parsed: Variant = JSON.parse_string(plain.get_string_from_utf8())
	if not (parsed is Dictionary) or int((parsed as Dictionary).get("v", 0)) != 1:
		return {"ok": false, "error": "이 앱 버전에서 읽을 수 없는 코드예요"}
	return {"ok": true, "data": parsed}
