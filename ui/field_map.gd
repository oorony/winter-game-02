class_name FieldMap
extends Control
## 본성 아래 양옆의 밭. 단계마다 색이 다르고, 내일 자랄 밭과 시들 밭에 화살표를 붙인다.
## 그림은 임시로 코드에서 그린다. 에셋이 정해지면 바꾼다.

const FONT_SIZE: int = 22
const FIELD_SIZE: Vector2 = Vector2(66.0, 46.0)
## 밭과 밭 사이의 간격 (왼쪽 위에서 왼쪽 위까지)
const STEP: Vector2 = Vector2(76.0, 76.0)
const COLUMNS: int = 5
const ROWS: int = 6
## 마을 끝에서 떨어진 거리
const MARGIN: Vector2 = Vector2(110.0, 860.0)
const UP_COLOR: Color = Color("9dff8a")
const DOWN_COLOR: Color = Color("ff8a75")

## 1단계부터: 흙, 새싹, 초록, 이삭, 황금빛
@export var level_colors: Array[Color] = [Color("6b4a2f"), Color("77803a"), Color("3f9a3c"), Color("b5b03c"), Color("f2c230")]

var _village: Village


func show_village(village: Village) -> void:
	_village = village
	queue_redraw()


func _draw() -> void:
	if _village == null:
		return
	var room: int = COLUMNS * ROWS * 2
	for i: int in mini(_village.field_count(), room):
		_draw_field(i, _place_of(i))
	var bottom: float = MARGIN.y + ROWS * STEP.y + 20.0
	_draw_arrow(Vector2(MARGIN.x + 8.0, bottom - 8.0), true)
	_draw_text(Vector2(MARGIN.x + 24.0, bottom), "4명이 차면 자람".replace("4", str(_village.rules.farmers_per_field)))
	_draw_arrow(Vector2(MARGIN.x + 8.0, bottom + 24.0), false)
	_draw_text(Vector2(MARGIN.x + 24.0, bottom + 32.0), "비면 시듦")
	if _village.field_count() > room:
		_draw_text(Vector2(size.x - 170.0, bottom), "그 밖에 %d곳" % (_village.field_count() - room))


## 왼쪽을 다 채우면 오른쪽에 그린다.
func _place_of(index: int) -> Vector2:
	var side: int = index / (COLUMNS * ROWS)
	var left: float = MARGIN.x if side == 0 else size.x - MARGIN.x - STEP.x * (COLUMNS - 1) - FIELD_SIZE.x
	var place: int = index % (COLUMNS * ROWS)
	return Vector2(left + place % COLUMNS * STEP.x, MARGIN.y + place / COLUMNS * STEP.y)


func _draw_field(index: int, at: Vector2) -> void:
	var level: int = _village.field_level(index)
	var color: Color = level_colors[mini(level, level_colors.size()) - 1]
	var box: Rect2 = Rect2(at, FIELD_SIZE)
	draw_rect(box, color)
	for i: int in 3:
		var y: float = at.y + 9.0 + i * 14.0
		draw_line(Vector2(at.x, y), Vector2(box.end.x, y), color.darkened(0.25), 3.0)
	draw_rect(box, color.darkened(0.5), false, 2.0)
	_draw_text(at + Vector2(10.0, 31.0), str(level))
	var change: int = _village.field_change(index)
	if change != 0:
		_draw_arrow(at + Vector2(48.0, 23.0), change > 0)
	for i: int in _village.rules.farmers_per_field:
		var is_here: bool = i < _village.farmers_in(index)
		draw_rect(Rect2(at + Vector2(8.0 + i * 13.0, 51.0), Vector2(9.0, 9.0)), Color.WHITE if is_here else Color(0.0, 0.0, 0.0, 0.45))


func _draw_arrow(center: Vector2, is_up: bool) -> void:
	var tall: float = -8.0 if is_up else 8.0
	var shape: PackedVector2Array = [center + Vector2(0.0, tall), center + Vector2(9.0, -tall), center + Vector2(-9.0, -tall)]
	draw_colored_polygon(shape, UP_COLOR if is_up else DOWN_COLOR)
	shape.append(shape[0])
	draw_polyline(shape, Color.BLACK, 2.0)


func _draw_text(at: Vector2, text: String) -> void:
	var font: Font = get_theme_default_font()
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 6, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE)
