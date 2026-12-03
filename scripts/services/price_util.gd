class_name PriceUtil
extends RefCounted
## 가격 환산과 비교. 무게는 100g당, 부피는 100ml당, 개수는 1개당으로 환산한다.

const GROUP_LABELS: Dictionary = {"g": "100g당", "ml": "100ml당", "개": "1개당"}
const GROUP_ORDER: Array[String] = ["g", "ml", "개"]
const _UNIT_RE: String = "^([0-9]*\\.?[0-9]+)\\s*(kg|ml|g|l|리터|개입|개|입|매|롤|병|캔|팩|봉|ea)?\\s*(?:[x*×]\\s*([0-9]+)\\s*(?:개입|개|입|팩|봉|병|캔|ea)?)?$"


## 용량/수량 글자를 읽는다. 예: "500g", "1.5L", "12개", "200g x 3". 비어 있으면 1개로 본다.
## 반환: {ok, group("g"|"ml"|"개"), qty}
static func parse_amount(text: String) -> Dictionary:
	var t: String = text.strip_edges().to_lower().replace(",", "")
	if t.is_empty():
		return {"ok": true, "group": "개", "qty": 1.0}
	var re: RegEx = RegEx.new()
	re.compile(_UNIT_RE)
	var m: RegExMatch = re.search(t)
	if m == null:
		return {"ok": false}
	var n: float = m.get_string(1).to_float()
	var unit: String = m.get_string(2)
	var mult: float = m.get_string(3).to_float() if m.get_string(3) != "" else 1.0
	var group: String = "개"
	var factor: float = 1.0
	match unit:
		"g":
			group = "g"
		"kg":
			group = "g"
			factor = 1000.0
		"ml":
			group = "ml"
		"l", "리터":
			group = "ml"
			factor = 1000.0
	var qty: float = n * factor * mult
	if qty <= 0.0:
		return {"ok": false}
	return {"ok": true, "group": group, "qty": qty}


## 상품명 같은 긴 글에서 용량/수량을 찾아 parse_amount가 읽는 형태로 돌려준다. 없으면 빈 문자열.
## 예: "초콜릿 믹스 195g" → "195g", "닭가슴살 100g 30팩" → "100g x 30", "물티슈 70매" → "70매"
static func find_amount(text: String) -> String:
	var t: String = text.to_lower()
	var comma: RegEx = RegEx.new()
	comma.compile("(\\d),(\\d{3})")
	t = comma.sub(t, "$1$2", true)
	var counts: String = "개입|개|입|팩|봉|병|캔|ea"
	var wv: RegEx = RegEx.new()
	wv.compile("(?<![0-9.a-z])([0-9]*\\.?[0-9]+)\\s*(kg|ml|g|l|리터)(?![a-z가-힣])(?:\\s*(?:[x×*]\\s*([0-9]+)\\s*(?:%s)?|,?\\s*([0-9]+)\\s*(?:%s)(?![가-힣])))?" % [counts, counts])
	var m: RegExMatch = wv.search(t)
	if m != null:
		var unit: String = m.get_string(2)
		var out: String = m.get_string(1) + ("L" if unit == "l" else unit)
		var mult: String = m.get_string(3) if m.get_string(3) != "" else m.get_string(4)
		if mult != "" and mult.to_int() > 1:
			out += " x " + mult
		return out if parse_amount(out)["ok"] else ""
	var cnt: RegEx = RegEx.new()
	cnt.compile("(?<![0-9.a-z])([0-9]+)\\s*(개입|개|입|매|롤|팩|봉|병|캔)(?![가-힣])(?:\\s*[x×*]\\s*([0-9]+)\\s*(?:%s)?)?" % counts)
	m = cnt.search(t)
	if m != null:
		var out2: String = m.get_string(1) + m.get_string(2)
		if m.get_string(3) != "" and m.get_string(3).to_int() > 1:
			out2 += " x " + m.get_string(3)
		return out2 if parse_amount(out2)["ok"] else ""
	return ""


## 링크 하나의 환산가. 반환: {ok, group, value, label}. 가격이 없으면 ok=false.
static func unit_price(link: Dictionary) -> Dictionary:
	var price: int = int(link.get("price", 0))
	if price <= 0:
		return {"ok": false}
	var a: Dictionary = parse_amount(str(link.get("amount_text", "")))
	if not a["ok"]:
		return {"ok": false}
	var group: String = a["group"]
	var scale: float = 1.0 if group == "개" else 100.0
	return {"ok": true, "group": group, "value": float(price) / float(a["qty"]) * scale, "label": GROUP_LABELS[group]}


## 링크들을 단위별로 묶어 환산가가 싼 순서로 정렬한다.
## 반환: [{group, label, items: [{link, value}]}]
static func groups(links: Array) -> Array:
	var by_group: Dictionary = {}
	for l: Variant in links:
		var link: Dictionary = l
		var up: Dictionary = unit_price(link)
		if not up["ok"]:
			continue
		var g: String = up["group"]
		if not by_group.has(g):
			by_group[g] = []
		(by_group[g] as Array).append({"link": link, "value": up["value"]})
	var out: Array = []
	for g: String in GROUP_ORDER:
		if not by_group.has(g):
			continue
		var items: Array = by_group[g]
		items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["value"]) < float(b["value"]))
		out.append({"group": g, "label": GROUP_LABELS[g], "items": items})
	return out


static func format_won(v: float) -> String:
	if v < 100.0 and absf(v - roundf(v)) > 0.001:
		return "%s원" % String.num(v, 1)
	var s: String = str(int(roundf(v)))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out + "원"


## 최저가와 같은 값(동률 포함)인지.
static func is_lowest(value: float, lowest: float) -> bool:
	return absf(value - lowest) < 0.005
