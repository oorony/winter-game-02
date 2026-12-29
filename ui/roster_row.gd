class_name RosterRow
extends BaseButton
## 병력 명부의 왼쪽에 한 줄로 서는 유닛: 무기 그림, 이름, 레벨, 하는 일, 체력. 누르면 pressed가 나온다.

const NAME_SIZE: int = 32
const NOTE_SIZE: int = 16
const HEIGHT: float = 84.0
const BACK_COLOR: Color = Color(0.0, 0.0, 0.0, 0.35)

var soldier: Soldier
## 지금 하는 일. 예: "정찰 중"
var doing: String
var is_picked: bool = false


func _init(new_soldier: Soldier, new_doing: String) -> void:
	soldier = new_soldier
	doing = new_doing
	custom_minimum_size = Vector2(0.0, HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _draw() -> void:
	var unit: UnitData = soldier.unit
	var font: Font = get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), BACK_COLOR.lightened(0.25) if is_hovered() or is_picked else BACK_COLOR)
	draw_picture(self, unit, Rect2(6.0, 6.0, HEIGHT - 12.0, HEIGHT - 12.0))
	var left: float = HEIGHT + 6.0
	draw_string(font, Vector2(left, 36.0), unit.display_name, HORIZONTAL_ALIGNMENT_LEFT, size.x - left - 90.0, NAME_SIZE, TrainingCard.GRADE_COLORS[unit.grade])
	draw_string(font, Vector2(0.0, 36.0), "Lv %d" % soldier.level, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 10.0, NAME_SIZE, Color.WHITE)
	draw_string(font, Vector2(left, 58.0), doing, HORIZONTAL_ALIGNMENT_LEFT, size.x - left - 10.0, NOTE_SIZE, UnitInfo.WORD_COLOR)
	var bar: Rect2 = Rect2(left, 66.0, size.x - left - 10.0, 8.0)
	draw_rect(bar, Color(0.0, 0.0, 0.0, 0.7))
	bar.size.x *= soldier.hp / unit.stats.max_hp
	draw_rect(bar, UnitInfo.NUMBER_COLORS["체력"] if soldier.health() >= 50 else TrainingCard.REMOVE_COLOR)
	if is_picked:
		draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2.0), TrainingCard.PICKED_COLOR, false, 3.0)


## 유닛의 그림. 진짜 그림이 생기면 이것을 바꾼다
static func draw_picture(canvas: CanvasItem, unit: UnitData, box: Rect2) -> void:
	canvas.draw_rect(box, unit.color)
	canvas.draw_rect(box, TrainingCard.GRADE_COLORS[unit.grade] if unit.is_elite else TrainingCard.INK, false, 3.0)
	TrainingCard.draw_weapon(canvas, unit, box.grow(-box.size.x * 0.1))
