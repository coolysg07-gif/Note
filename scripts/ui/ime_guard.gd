class_name ImeGuard
extends Node
## 한글 조합 중인 마지막 글자가 포커스를 잃을 때 사라지는 문제를 막는다.
## 조합 중인 글자를 매 프레임 기억해 두었다가, 확정되지 않은 채 포커스가 떠나면 직접 넣어 준다.

var _edit: LineEdit
var _pending: String = ""
var _text_at: String = ""
var _caret: int = 0


static func attach(edit: LineEdit) -> void:
	var g: ImeGuard = ImeGuard.new()
	g._edit = edit
	edit.add_child(g)
	edit.focus_exited.connect(g._on_focus_lost)


## 조합 중인 글자가 있으면 지금 확정한다. 입력창 안의 모든 LineEdit에 쓴다.
static func flush_all(root: Node) -> void:
	if root is LineEdit:
		var e: LineEdit = root
		if e.has_ime_text():
			e.apply_ime()
	for c: Node in root.get_children():
		flush_all(c)


func _process(_delta: float) -> void:
	if _edit == null or not _edit.has_focus():
		return
	var ime: String = DisplayServer.ime_get_text()
	if ime != "":
		_pending = ime
		_text_at = _edit.text
		_caret = _edit.caret_column
	else:
		_pending = ""


func _on_focus_lost() -> void:
	if _pending != "" and _edit.text == _text_at:
		var pos: int = clampi(_caret, 0, _edit.text.length())
		_edit.text = _edit.text.insert(pos, _pending)
		_edit.caret_column = pos + _pending.length()
		_edit.text_changed.emit(_edit.text)
	_pending = ""
