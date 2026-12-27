class_name WorkerSlot
extends BaseButton
## 건물에서 일하는 사람 한 칸. 비어 있으면 더하기, 있으면 사람을 그린다. 누구를 보낼지 고르는 카드로도 쓴다.

const FONT_SIZE: int = 22
const SLOT_SIZE: Vector2 = Vector2(130.0, 170.0)
const SKIN_COLOR: Color = Color("e8c39a")
const CLOTH_COLOR: Color = Color("a8703f")
## 기술자가 쓰는 노란 모자
const HAT_COLOR: Color = Color("f2c230")

var is_filled: bool = false
var is_busy: bool = false
var _title: String = "빈 자리"
var _note: String = ""
var _cloth: Color = CLOTH_COLOR
var _has_hat: bool = false


## one이 있으면 그 사람을, 없고 title이 있으면 고를 수 있는 사람을, 둘 다 없으면 빈 자리를 그린다. skill은 레벨을 보일 기술
func _init(one: Crafter, title: String = "", note: String = "", cloth: Color = CLOTH_COLOR, skill: Crafter.Skill = Crafter.Skill.BUILD) -> void:
	is_filled = one != null or not title.is_empty()
	custom_minimum_size = SLOT_SIZE
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if one == null:
		if is_filled:
			_title = title
			_note = note
			_cloth = cloth
		return
	is_busy = one.is_busy()
	_has_hat = one.is_trained
	_title = "농부" if one.is_helper() else "기술 Lv %d" % one.level(skill)
	if one.unit != null:
		_title = "%s Lv %d" % [one.unit.display_name, one.level(skill)]
		_cloth = one.unit.color
	_note = "일하는 중" if is_busy else "쉬는 중"


func _draw() -> void:
	var box: Rect2 = Rect2(Vector2.ONE, size - Vector2.ONE * 2.0)
	draw_rect(box, Color(0.36, 0.28, 0.2) if is_filled else Color(0.0, 0.0, 0.0, 0.35))
	draw_rect(box, Color(1.0, 0.85, 0.2) if is_hovered() and not disabled else Color(1.0, 1.0, 1.0, 0.25), false, 3.0)
	var middle: Vector2 = Vector2(size.x / 2.0, 46.0)
	if is_filled:
		draw_rect(Rect2(middle + Vector2(-24.0, 14.0), Vector2(48.0, 40.0)), _cloth)
		draw_circle(middle, 18.0, SKIN_COLOR)
		if _has_hat:
			draw_rect(Rect2(middle + Vector2(-13.0, -26.0), Vector2(26.0, 14.0)), HAT_COLOR)
			draw_rect(Rect2(middle + Vector2(-22.0, -14.0), Vector2(44.0, 5.0)), HAT_COLOR)
	else:
		draw_rect(Rect2(middle - Vector2(20.0, 4.0), Vector2(40.0, 8.0)), Color(1.0, 1.0, 1.0, 0.6))
		draw_rect(Rect2(middle - Vector2(4.0, 20.0), Vector2(8.0, 40.0)), Color(1.0, 1.0, 1.0, 0.6))
	for line: Array in [[_title, 126.0], [_note, 154.0]]:
		draw_string(get_theme_default_font(), Vector2(0.0, line[1]), line[0], HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE, Color(0.6, 0.6, 0.6) if disabled else Color.WHITE)
