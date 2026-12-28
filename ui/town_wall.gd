class_name TownWall
extends Control
## 마을 위쪽을 둘러싼 성벽. 전투는 정면에서만 하므로 정면의 11칸만 부서지고, 옆 성벽은 언제나 멀쩡하다.
## 정면은 전투에서 부서진 모습 그대로 보이고(전장의 WallMarks를 줄여서 쓴다), 다친 칸을 누르면 cell_pressed가 나온다.

signal cell_pressed(cell: int)

## 반원의 가운데와 반지름. 그 아래로는 성벽이 양옆으로 곧게 내려온다
const CENTER: Vector2 = Vector2(640.0, 700.0)
const RADIUS: float = 580.0
const THICKNESS: float = 46.0
## 전투에서 확대해 보여주는 곧은 정면의 폭
const FRONT_WIDTH: float = 640.0
const FONT_SIZE: int = 22
const MARK_RADIUS: float = 15.0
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


## 곧은 정면 성벽의 네모. 양 끝이 둥근 옆 성벽과 이어진다
static func front_rect() -> Rect2:
	var y: float = CENTER.y - sqrt(RADIUS * RADIUS - FRONT_WIDTH * FRONT_WIDTH / 4.0)
	return Rect2(CENTER.x - FRONT_WIDTH / 2.0, y - THICKNESS / 2.0, FRONT_WIDTH, THICKNESS)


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


## 이 자리에서 고칠 칸. 성벽 돌과 그 아래의 "!" 모두 된다. 없으면 -1
func _damaged_at(point: Vector2) -> int:
	if _keeper == null:
		return -1
	for cell: int in _keeper.damaged_cells():
		if cell_at(point) == cell or point.distance_to(_mark_place(cell)) <= MARK_RADIUS:
			return cell
	return -1


## 칸의 가운데. 성문은 세 칸의 가운데
static func middle_of(cell: int) -> Vector2:
	@warning_ignore("integer_division")
	return place_of(Field.GATE_FIRST_CELL + Field.GATE_CELLS / 2 if Field.is_gate_cell(cell) else cell)


## "!"의 자리
static func _mark_place(cell: int) -> Vector2:
	return middle_of(cell) + Vector2(0.0, 44.0)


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
	_draw_sides()
	# 전장의 성벽을 정면의 폭에 맞게 줄여서 그린다
	var shrink: Vector2 = Vector2(_cell_width() / Field.wall_cell_width(), THICKNESS / WallMarks.THICKNESS)
	draw_set_transform(front_rect().position - WallMarks.cell_rect(0).position * shrink, 0.0, shrink)
	for cell: int in Field.WALL_CELLS:
		var box: Rect2 = WallMarks.cell_rect(cell)
		draw_rect(box, GATE_COLOR if Field.is_gate_cell(cell) else WALL_COLOR)
		draw_rect(box, Color(0.0, 0.0, 0.0, 0.35), false, 4.0)
		WallMarks.draw_cell(self, _keeper.wall, cell)
		var first: int = Field.GATE_FIRST_CELL if Field.is_gate_cell(cell) else cell
		if first in _keeper.repairing:
			draw_rect(box, Color(REPAIR_COLOR, 0.45))
		elif first == _hovered:
			draw_rect(box, Color(HOVER_COLOR, 0.5))
	draw_set_transform(Vector2.ZERO)
	# 정면과 옆 성벽이 만나는 곳의 망루
	for x: float in [front_rect().position.x, front_rect().end.x]:
		var tower: Rect2 = Rect2(Vector2(x, front_rect().get_center().y), Vector2.ZERO).grow(THICKNESS * 0.7)
		tower.position.x += signf(x - CENTER.x) * THICKNESS * 0.7
		draw_rect(tower, WALL_COLOR.lightened(0.1))
		draw_rect(tower, WALL_COLOR.darkened(0.4), false, 3.0)
	for cell: int in _keeper.damaged_cells():
		_draw_mark(cell, false)
	for cell: int in _keeper.repairing:
		_draw_mark(cell, true)


## 전투가 없는 옆 성벽. 정면의 양 끝에서 둥글게 내려와 아래로 곧게 이어진다
func _draw_sides() -> void:
	var front_end: Vector2 = Vector2(front_rect().end.x, front_rect().get_center().y) - CENTER
	for side: float in [-1.0, 1.0]:
		var straight: Rect2 = Rect2(CENTER.x + side * RADIUS - THICKNESS / 2.0, CENTER.y, THICKNESS, size.y - CENTER.y)
		draw_rect(straight, WALL_COLOR)
		var start: float = 0.0 if side > 0.0 else -PI
		var end: float = front_end.angle() if side > 0.0 else -PI - front_end.angle()
		draw_arc(CENTER, RADIUS, start, end, 48, WALL_COLOR, THICKNESS)
		for edge: float in [-THICKNESS / 2.0, THICKNESS / 2.0]:
			draw_arc(CENTER, RADIUS + edge, start, end, 48, WALL_COLOR.darkened(0.4), 3.0)
			var x: float = CENTER.x + side * RADIUS + edge
			draw_line(Vector2(x, CENTER.y), Vector2(x, size.y), WALL_COLOR.darkened(0.4), 3.0)


## 성벽 바로 안쪽의 표시: 고칠 곳은 노란 느낌표, 고치는 중이면 파란 망치. 성문은 세 칸의 가운데에 하나만 둔다
func _draw_mark(cell: int, is_repairing: bool) -> void:
	var at: Vector2 = _mark_place(cell)
	draw_circle(at, MARK_RADIUS, Color.BLACK)
	draw_circle(at, 13.0, REPAIR_COLOR if is_repairing else HOVER_COLOR)
	if is_repairing:
		draw_line(at + Vector2(-6.0, 8.0), at + Vector2(3.0, -3.0), Color.BLACK, 3.0)
		draw_line(at + Vector2(-2.0, -7.0), at + Vector2(7.0, 2.0), Color.BLACK, 6.0)
		return
	draw_string(get_theme_default_font(), at + Vector2(-20.0, 8.0), "!", HORIZONTAL_ALIGNMENT_CENTER, 40.0, FONT_SIZE, Color.BLACK)


static func _cell_width() -> float:
	return FRONT_WIDTH / Field.WALL_CELLS
