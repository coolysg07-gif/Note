class_name Pressable
extends PanelContainer
## 누르기와 길게 누르기를 구분하는 카드. 스크롤 중에는 누르기로 처리하지 않는다.
## swipe_left/right_text를 정하면 옆으로 밀기도 된다: 카드가 손가락을 따라 움직이고,
## 뒤에 색 배경과 글자가 드러나며, 폭의 SWIPE_RATIO 넘게 밀고 놓으면 swiped를 알린다.

signal tapped
signal long_pressed
signal swiped(direction: int)  # -1: 왼쪽, 1: 오른쪽

const LONG_SEC: float = 0.5
const MOVE_TOLERANCE: float = 24.0
const SWIPE_RATIO: float = 0.3

var swipe_left_text: String = ""
var swipe_left_color: Color = Color("#DC2626")
var swipe_right_text: String = ""
var swipe_right_color: Color = Color("#16A34A")

var _down: bool = false
var _fired: bool = false
var _start: Vector2 = Vector2.ZERO   # 화면 좌표
var _swiping: bool = false
var _dx: float = 0.0
var _armed: bool = false   # 놓으면 실행되는 거리까지 밀었는지(진동은 넘을 때 한 번)
var _base_x: float = 0.0
var _timer: Timer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = LONG_SEC
	_timer.timeout.connect(_on_long)
	add_child(_timer)


func _on_long() -> void:
	if _down:
		_fired = true
		long_pressed.emit()


func _can_swipe(dir: int) -> bool:
	return not (swipe_left_text if dir < 0 else swipe_right_text).is_empty()


func _gui_input(event: InputEvent) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_down = true
			_fired = false
			_swiping = false
			_start = mb.global_position
			_base_x = position.x
			_timer.start()
		else:
			_timer.stop()
			if _swiping:
				_end_swipe()
				accept_event()
			elif _down and not _fired:
				tapped.emit()
			_down = false
		return
	var mm: InputEventMouseMotion = event as InputEventMouseMotion
	if mm == null:
		return
	var d: Vector2 = mm.global_position - _start
	if _swiping:
		_dx = d.x if _can_swipe(signi(int(d.x))) else 0.0
		position.x = _base_x + _dx
		var armed: bool = absf(_dx) > size.x * SWIPE_RATIO
		if armed and not _armed:
			Input.vibrate_handheld(25)
		_armed = armed
		queue_redraw()
		accept_event()   # 옆으로 미는 동안에는 목록이 위아래로 흔들리지 않게
		return
	if _down and d.length() > MOVE_TOLERANCE:
		_down = false
		_timer.stop()
		# 옆으로 더 많이 움직였으면 밀기 시작
		if absf(d.x) > absf(d.y) * 1.5 and _can_swipe(signi(int(d.x))):
			_swiping = true
			_armed = false
			accept_event()


func _end_swipe() -> void:
	_swiping = false
	var dir: int = signi(int(_dx))
	var tw: Tween = create_tween()
	if _armed and dir != 0:
		tw.tween_property(self, "position:x", _base_x + dir * size.x * 1.1, 0.15)
		tw.tween_callback(func() -> void: swiped.emit(dir))
		# 목록이 다시 그려지지 않는 경우(예: 표시만 바뀜)를 위해 제자리로 돌린다
		tw.tween_property(self, "position:x", _base_x, 0.0).set_delay(0.05)
	else:
		tw.tween_property(self, "position:x", _base_x, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_dx = 0.0
		_armed = false
		queue_redraw())


## 밀어서 드러난 자리에 색 배경과 글자를 그린다(카드 영역 밖에 그린다).
func _draw() -> void:
	if absf(_dx) < 1.0:
		return
	var left: bool = _dx < 0.0
	var w: float = absf(_dx)
	var rect: Rect2 = Rect2(size.x if left else -w, 0, w, size.y)
	var col: Color = swipe_left_color if left else swipe_right_color
	col.a = 1.0 if _armed else 0.55
	var sb: StyleBoxFlat = UiKit.box(col, 24)
	draw_style_box(sb, rect)
	var font: Font = get_theme_default_font()
	var fs: int = 34
	var text: String = swipe_left_text if left else swipe_right_text
	var tw: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if w < tw + 48:
		return
	var y: float = size.y / 2.0 + font.get_ascent(fs) / 2.0 - 4.0
	# 글자는 카드 쪽 가장자리에 붙인다.
	var x: float = rect.position.x + 32.0 if left else rect.end.x - tw - 32.0
	draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
