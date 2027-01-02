class_name BookButton
extends BaseButton
## 책처럼 생긴 창의 단추. 올리면 밝아지고, 누르면 조금 어두워지고, 못 누르면 어둡다. 모습이 다른 단추는 이것을 상속해 _draw_face()를 바꾼다.

const HOVER_SHADE: Color = Color(1.22, 1.22, 1.22)
const PRESSED_SHADE: Color = Color(0.88, 0.88, 0.88)
const OFF_SHADE: Color = Color(0.5, 0.5, 0.5)

@export var text: String = ""
## 닫기 단추처럼 빨갛게
@export var is_red: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	if not disabled:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _draw() -> void:
	match get_draw_mode():
		DRAW_HOVER:
			self_modulate = HOVER_SHADE
		DRAW_PRESSED, DRAW_HOVER_PRESSED:
			self_modulate = PRESSED_SHADE
		DRAW_DISABLED:
			self_modulate = _off_shade()
		_:
			self_modulate = Color.WHITE
	_draw_face()
	# 키보드로 골랐을 때만 둘레를 보인다
	if has_focus(true):
		draw_rect(Rect2(Vector2.ZERO, size).grow(3.0), BookArt.SHINE, false, 2.0)


func _off_shade() -> Color:
	return OFF_SHADE


func _draw_face() -> void:
	var box: Rect2 = Rect2(Vector2.ZERO, size)
	if is_red:
		BookArt.plate(self, box, Color("6e2426"), Color("963230"), BookArt.RED)
	else:
		BookArt.plate(self, box)
	BookArt.text(self, text, Vector2(0.0, 2.0), BookArt.PAPER, BookArt.BIG, HORIZONTAL_ALIGNMENT_CENTER, size.x)
