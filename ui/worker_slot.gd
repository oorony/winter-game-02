class_name WorkerSlot
extends BaseButton
## 건물에 배정한 사람 한 칸. 비어 있으면 더하기, 있으면 사람을 그린다.

const FONT_SIZE: int = 22
const SLOT_SIZE: Vector2 = Vector2(130.0, 150.0)
const SKIN_COLOR: Color = Color("e8c39a")
const CLOTH_COLOR: Color = Color("a8703f")

var is_filled: bool = false
var is_busy: bool = false


func _init(new_filled: bool, new_busy: bool) -> void:
	is_filled = new_filled
	is_busy = new_busy
	custom_minimum_size = SLOT_SIZE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _draw() -> void:
	var box: Rect2 = Rect2(Vector2.ONE, size - Vector2.ONE * 2.0)
	draw_rect(box, Color(0.36, 0.28, 0.2) if is_filled else Color(0.0, 0.0, 0.0, 0.35))
	draw_rect(box, Color(1.0, 0.85, 0.2) if is_hovered() and not disabled else Color(1.0, 1.0, 1.0, 0.25), false, 3.0)
	var middle: Vector2 = Vector2(size.x / 2.0, 54.0)
	if is_filled:
		draw_rect(Rect2(middle + Vector2(-24.0, 14.0), Vector2(48.0, 40.0)), CLOTH_COLOR)
		draw_circle(middle, 18.0, SKIN_COLOR)
	else:
		draw_rect(Rect2(middle - Vector2(20.0, 4.0), Vector2(40.0, 8.0)), Color(1.0, 1.0, 1.0, 0.6))
		draw_rect(Rect2(middle - Vector2(4.0, 20.0), Vector2(8.0, 40.0)), Color(1.0, 1.0, 1.0, 0.6))
	var text: String = "빈 자리"
	if is_filled:
		text = "일하는 중" if is_busy else "쉬는 중"
	draw_string(get_theme_default_font(), Vector2(0.0, size.y - 14.0), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE, Color.WHITE)
