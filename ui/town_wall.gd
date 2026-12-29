class_name TownWall
extends Control
## 정면 성벽의 부서진 모습과 고칠 곳. 성벽 그림은 땅 그림에 있고, 전투는 정면에서만 하므로 옆 성벽은 언제나 멀쩡하다.
## 전투에서 부서진 모습 그대로 보이고(전장의 WallMarks를 줄여서 쓴다), 다친 칸을 누르면 cell_pressed가 나온다.

signal cell_pressed(cell: int)

const FONT_SIZE: int = 24
## 전장의 성벽 그림을 위아래로 쌓는 수
const ROWS: int = 3
const MARK_RADIUS: float = 18.0
const HOVER_COLOR: Color = Color(1.0, 0.85, 0.2)
const REPAIR_COLOR: Color = Color("6fc3ff")

## 느낌표와 망치를 그리는 곳. 망루에 가려지지 않게 맨 위에 둔다
@export var signs: Control

var _keeper: WallKeeper
var _hovered: int = -1


func _ready() -> void:
	mouse_exited.connect(_hover.bind(-1))
	signs.draw.connect(_draw_signs)


func show_wall(keeper: WallKeeper) -> void:
	_keeper = keeper
	queue_redraw()
	signs.queue_redraw()


## 정면 성벽의 네모: 윗면부터 아랫단까지
static func front_rect() -> Rect2:
	var wall: Dictionary = TownLayout.data["front_wall"]
	var from: Vector2 = Vector2(wall["left"], wall["floor_top"])
	var to: Vector2 = Vector2(wall["left"] + wall["cell_width"] * wall["cells"], wall["base"])
	return Rect2(from * Town.DOT, (to - from) * Town.DOT)


## 이 자리의 정면 성벽 칸. 성문은 언제나 첫 칸이고, 정면 성벽이 아니면 -1
static func cell_at(point: Vector2) -> int:
	var front: Rect2 = front_rect()
	if not front.has_point(point):
		return -1
	var cell: int = mini(int((point.x - front.position.x) / _cell_width()), Field.WALL_CELLS - 1)
	return Field.GATE_FIRST_CELL if Field.is_gate_cell(cell) else cell


## 칸의 가운데 자리
static func place_of(cell: int) -> Vector2:
	var front: Rect2 = front_rect()
	return Vector2(front.position.x + (cell + 0.5) * _cell_width(), front.get_center().y)


## 고칠 곳에서만 마우스를 받고, 나머지는 마을로 넘긴다.
func _has_point(point: Vector2) -> bool:
	return _damaged_at(point) != -1


## 이 자리에서 고칠 칸. 없으면 -1
func _damaged_at(point: Vector2) -> int:
	var cell: int = cell_at(point)
	return cell if _keeper != null and cell in _keeper.damaged_cells() else -1


## 칸의 가운데. 성문은 세 칸의 가운데
static func middle_of(cell: int) -> Vector2:
	@warning_ignore("integer_division")
	return place_of(Field.GATE_FIRST_CELL + Field.GATE_CELLS / 2 if Field.is_gate_cell(cell) else cell)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover(_damaged_at((event as InputEventMouseMotion).position))
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		cell_pressed.emit(_damaged_at(click.position))
		accept_event()


func _hover(cell: int) -> void:
	if cell != _hovered:
		_hovered = cell
		queue_redraw()


func _draw() -> void:
	if _keeper == null:
		return
	var front: Rect2 = front_rect()
	# 전장의 성벽은 위에서 본 모습이라 낮다. 늘리지 않고 위아래로 ROWS번 쌓아서 높은 벽을 채운다
	var row_height: float = front.size.y / ROWS
	var shrink: Vector2 = Vector2(_cell_width() / Field.wall_cell_width(), row_height / WallMarks.THICKNESS)
	for row: int in ROWS:
		draw_set_transform(front.position + Vector2(0.0, row * row_height) - WallMarks.cell_rect(0).position * shrink, 0.0, shrink)
		for cell: int in Field.WALL_CELLS:
			WallMarks.draw_cell(self, _keeper.wall, cell)
	draw_set_transform(Vector2.ZERO)
	for cell: int in Field.WALL_CELLS:
		var box: Rect2 = Rect2(front.position + Vector2(cell * _cell_width(), 0.0), Vector2(_cell_width(), front.size.y))
		if _keeper.wall.state_of(cell) == BattleWall.State.BROKEN:
			# 구멍의 가운데에는 조각이 없게 비운다
			var is_gate: bool = Field.is_gate_cell(cell)
			var hole: Rect2 = box.grow_individual(0.0, -row_height / 2.0, 0.0, -row_height / 2.0)
			if not is_gate or cell == Field.GATE_FIRST_CELL:
				hole = hole.grow_side(SIDE_LEFT, -WallMarks.EDGE * shrink.x)
			if not is_gate or cell == Field.GATE_FIRST_CELL + Field.GATE_CELLS - 1:
				hole = hole.grow_side(SIDE_RIGHT, -WallMarks.EDGE * shrink.x)
			draw_rect(hole, WallMarks.HOLE_COLOR)
		var first: int = Field.GATE_FIRST_CELL if Field.is_gate_cell(cell) else cell
		if first in _keeper.repairing:
			draw_rect(box, Color(REPAIR_COLOR, 0.35))
		elif first == _hovered:
			draw_rect(box, Color(HOVER_COLOR, 0.4))


func _draw_signs() -> void:
	if _keeper == null:
		return
	for cell: int in _keeper.damaged_cells():
		_draw_mark(cell, false)
	for cell: int in _keeper.repairing:
		_draw_mark(cell, true)


## 고칠 곳은 노란 느낌표, 고치는 중이면 파란 망치. 성문은 세 칸의 가운데에 하나만 둔다
func _draw_mark(cell: int, is_repairing: bool) -> void:
	var at: Vector2 = middle_of(cell)
	signs.draw_circle(at, MARK_RADIUS, Color.BLACK)
	signs.draw_circle(at, MARK_RADIUS - 2.0, REPAIR_COLOR if is_repairing else HOVER_COLOR)
	if is_repairing:
		signs.draw_line(at + Vector2(-6.0, 8.0), at + Vector2(3.0, -3.0), Color.BLACK, 3.0)
		signs.draw_line(at + Vector2(-2.0, -7.0), at + Vector2(7.0, 2.0), Color.BLACK, 6.0)
		return
	signs.draw_string(get_theme_default_font(), at + Vector2(-20.0, 9.0), "!", HORIZONTAL_ALIGNMENT_CENTER, 40.0, FONT_SIZE, Color.BLACK)


static func _cell_width() -> float:
	return front_rect().size.x / Field.WALL_CELLS
