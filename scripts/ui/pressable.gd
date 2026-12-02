class_name Pressable
extends PanelContainer
## 누르기와 길게 누르기를 구분하는 카드. 스크롤 중에는 누르기로 처리하지 않는다.

signal tapped
signal long_pressed

const LONG_SEC: float = 0.5
const MOVE_TOLERANCE: float = 24.0

var _down: bool = false
var _fired: bool = false
var _start: Vector2 = Vector2.ZERO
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


func _gui_input(event: InputEvent) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_down = true
			_fired = false
			_start = mb.position
			_timer.start()
		else:
			_timer.stop()
			if _down and not _fired:
				tapped.emit()
			_down = false
		return
	var mm: InputEventMouseMotion = event as InputEventMouseMotion
	if mm != null and _down and mm.position.distance_to(_start) > MOVE_TOLERANCE:
		_down = false
		_timer.stop()
