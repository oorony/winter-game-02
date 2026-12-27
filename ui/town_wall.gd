class_name TownWall
extends Control
## 마을 위쪽을 반원으로 둘러싼 성벽 11칸. 전투에서 부서진 모습 그대로 보이고, 다친 칸을 누르면 cell_pressed가 나온다.
## 칸마다의 그림은 전장의 WallMarks를 돌려서 쓴다.

signal cell_pressed(cell: int)

## 반원의 가운데와 반지름. 그 아래로는 성벽이 양옆으로 곧게 내려온다
const CENTER: Vector2 = Vector2(640.0, 700.0)
const RADIUS: float = 580.0
const THICKNESS: float = 46.0
const FONT_SIZE: int = 22
const WALL_COLOR: Color = Color("8b8f98")
const GATE_COLOR: Color = Color("6b4526")
const HOVER_COLOR: Color = Color(1.0, 0.85, 0.2)
const REPAIR_COLOR: Color = Color("6fc3ff")

var _keeper: WallKeeper
var _hovered: int = -1


func _ready() -> void:
	mouse_exited.connect(_hover.bind(-1))


func show_wall(keeper: WallKeeper) -> void:
	_keeper = keeper
	queue_redraw()


## 이 자리의 성벽 칸. 성문은 언제나 첫 칸이고, 성벽이 아니면 -1
static func cell_at(point: Vector2) -> int:
	var from_center: Vector2 = point - CENTER
	if from_center.y >= 0.0 or absf(from_center.length() - RADIUS) > THICKNESS / 2.0:
		return -1
	var cell: int = clampi(floori((from_center.angle() + PI) / _cell_angle()), 0, Field.WALL_CELLS - 1)
	return Field.GATE_FIRST_CELL if Field.is_gate_cell(cell) else cell


## 칸의 가운데 자리
static func place_of(cell: int) -> Vector2:
	return CENTER + Vector2.from_angle(_middle_angle(cell)) * RADIUS


## 고칠 곳에서만 마우스를 받고, 나머지는 마을로 넘긴다.
func _has_point(point: Vector2) -> bool:
	return _keeper != null and cell_at(point) in _keeper.damaged_cells()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover(cell_at((event as InputEventMouseMotion).position))
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		cell_pressed.emit(cell_at(click.position))
		accept_event()


func _hover(cell: int) -> void:
	if cell != _hovered:
		_hovered = cell
		queue_redraw()


func _draw() -> void:
	if _keeper == null:
		return
	for left: float in [CENTER.x - RADIUS, CENTER.x + RADIUS]:
		var side: Rect2 = Rect2(left - THICKNESS / 2.0, CENTER.y, THICKNESS, size.y - CENTER.y)
		draw_rect(side, WALL_COLOR)
		draw_rect(side, WALL_COLOR.darkened(0.4), false, 3.0)
	# 전장의 네모난 칸을 돌리고 줄여서 반원 위에 놓는다
	var shrink: Vector2 = Vector2(RADIUS * _cell_angle() / Field.wall_cell_width(), THICKNESS / WallMarks.THICKNESS)
	for cell: int in Field.WALL_CELLS:
		var box: Rect2 = WallMarks.cell_rect(cell)
		draw_set_transform_matrix(Transform2D(_middle_angle(cell) + PI / 2.0, shrink, 0.0, place_of(cell)) * Transform2D(0.0, -box.get_center()))
		draw_rect(box, GATE_COLOR if Field.is_gate_cell(cell) else WALL_COLOR)
		draw_rect(box, Color(0.0, 0.0, 0.0, 0.35), false, 4.0)
		WallMarks.draw_cell(self, _keeper.wall, cell)
		var first: int = Field.GATE_FIRST_CELL if Field.is_gate_cell(cell) else cell
		if first in _keeper.repairing:
			draw_rect(box, Color(REPAIR_COLOR, 0.45))
		elif first == _hovered:
			draw_rect(box, Color(HOVER_COLOR, 0.5))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for cell: int in _keeper.damaged_cells():
		_draw_mark(cell, "!", HOVER_COLOR)
	for cell: int in _keeper.repairing:
		_draw_mark(cell, "수리 중", REPAIR_COLOR)


## 성벽 바로 안쪽에 적는 말. 성문은 세 칸의 가운데에 적는다
func _draw_mark(cell: int, text: String, color: Color) -> void:
	var middle: int = cell + Field.GATE_CELLS / 2 if Field.is_gate_cell(cell) else cell
	var at: Vector2 = place_of(middle) + (CENTER - place_of(middle)).normalized() * 48.0
	if text.length() == 1:
		draw_circle(at, 15.0, Color.BLACK)
		draw_circle(at, 13.0, color)
		draw_string(get_theme_default_font(), at + Vector2(-20.0, 8.0), text, HORIZONTAL_ALIGNMENT_CENTER, 40.0, FONT_SIZE, Color.BLACK)
		return
	draw_string_outline(get_theme_default_font(), at + Vector2(-60.0, 8.0), text, HORIZONTAL_ALIGNMENT_CENTER, 120.0, FONT_SIZE, 6, Color.BLACK)
	draw_string(get_theme_default_font(), at + Vector2(-60.0, 8.0), text, HORIZONTAL_ALIGNMENT_CENTER, 120.0, FONT_SIZE, color)


static func _cell_angle() -> float:
	return PI / Field.WALL_CELLS


static func _middle_angle(cell: int) -> float:
	return PI + (cell + 0.5) * _cell_angle()
