class_name UiKit
extends RefCounted
## 화면에서 공통으로 쓰는 색, 스타일, 작은 위젯 생성 함수.

const COLOR_ACCENT: Color = Color("#4F46E5")
const COLOR_CARD: Color = Color("#FFFFFF")
const COLOR_BORDER: Color = Color("#E5E7EB")
const COLOR_MUTED: Color = Color("#6B7280")
const COLOR_TEXT: Color = Color("#111827")
const COLOR_SOFT: Color = Color("#EEF2FF")
const ICON_DIR: String = "res://assets/ui/"
const MIN_TOUCH: int = 120  # 1080 기준 화면에서 약 48dp 이상

static var _tex_cache: Dictionary = {}


static func box(color: Color, radius: int = 24) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	return sb


static func icon(name: String) -> Texture2D:
	return load("%sicons/%s.png" % [ICON_DIR, name]) as Texture2D


static func tab_icon(name: String, active: bool) -> Texture2D:
	return load("%stab_icons/tab_%s_%s.png" % [ICON_DIR, name, "on" if active else "off"]) as Texture2D


static func card() -> StyleBoxFlat:
	var sb: StyleBoxFlat = box(COLOR_CARD)
	sb.set_border_width_all(2)
	sb.border_color = COLOR_BORDER
	return sb


## 흰색 아이콘을 원하는 색으로 칠해서 버튼에 넣는다.
static func tint_icon(b: Button, icon_name: String, color: Color) -> void:
	b.icon = icon(icon_name)
	for c: String in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(c, color)


static func icon_button(text: String, icon_name: String, cb: Callable = Callable()) -> Button:
	var b: Button = button(text, cb)
	tint_icon(b, icon_name, COLOR_TEXT)
	return b


static func button(text: String, cb: Callable = Callable()) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, MIN_TOUCH)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


static func header(text: String) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 56)
	l.custom_minimum_size = Vector2(0, 140)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


static func line_edit(placeholder: String, text: String = "") -> LineEdit:
	var e: LineEdit = LineEdit.new()
	e.placeholder_text = placeholder
	e.text = text
	e.custom_minimum_size = Vector2(0, MIN_TOUCH)
	e.clear_button_enabled = true
	ImeGuard.attach(e)
	return e


static func muted_label(text: String, size: int = 28) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", COLOR_MUTED)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func fab(cb: Callable) -> Button:
	var b: Button = Button.new()
	tint_icon(b, "plus", Color.WHITE)
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 80)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(state, box(COLOR_ACCENT if state != "pressed" else Color("#4338CA"), 80))
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	b.offset_left = -208
	b.offset_top = -208
	b.offset_right = -48
	b.offset_bottom = -48
	b.pressed.connect(cb)
	return b


static func thumb_texture(path: String) -> Texture2D:
	if path.is_empty() or not FileAccess.file_exists(path):
		return null
	var key: String = "%s@%d" % [path, FileAccess.get_modified_time(path)]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var img: Image = Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func format_date(msec: int) -> String:
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(msec / 1000 + bias)
	return "%04d.%02d.%02d" % [d["year"], d["month"], d["day"]]
