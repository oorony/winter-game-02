class_name TownWall
extends Control
## 정면 성벽의 부서진 모습과 고칠 곳. 멀쩡한 성벽은 땅 그림에 있고, 다친 칸만 WallArt가 덮어 그린다. 전투는 정면에서만 하므로 옆 성벽은 언제나 멀쩡하다.
## 다친 칸을 누르면 cell_pressed가 나온다.

signal cell_pressed(cell: int)

const HOVER_COLOR: Color = Color(1.0, 0.85, 0.2)
const SCAFFOLD: Texture2D = preload("res://assets/art/town/wall_repair.png")
const ALERT: Texture2D = preload("res://assets/art/town/icon_alert.png")
const REPAIR: Texture2D = preload("res://assets/art/town/icon_repair.png")

## 비계, 느낌표, 망치를 그리는 곳. 망루에 가려지지 않게 맨 위에 둔다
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
	WallArt.draw(self, WallArt.looks_of(_keeper.wall), WallArt.PICTURES, _art_corner())
	if _hovered != -1:
		var last: int = _hovered + Field.GATE_CELLS - 1 if Field.is_gate_cell(_hovered) else _hovered
		var front: Rect2 = front_rect()
		draw_rect(Rect2(front.position.x + _hovered * _cell_width(), front.position.y, (last - _hovered + 1) * _cell_width(), front.size.y), Color(HOVER_COLOR, 0.4))


## 고칠 곳은 느낌표, 고치는 중이면 비계와 망치. 성문은 세 칸의 가운데에 하나만 둔다
func _draw_signs() -> void:
	if _keeper == null:
		return
	for cell: int in Field.WALL_CELLS:
		if (Field.GATE_FIRST_CELL if Field.is_gate_cell(cell) else cell) in _keeper.repairing:
			WallArt.draw_box(signs, SCAFFOLD, WallArt.cell_box(cell), _art_corner())
	for cell: int in _keeper.damaged_cells():
		signs.draw_texture_rect(ALERT, TownArt.icon_rect(middle_of(cell)), false)
	for cell: int in _keeper.repairing:
		signs.draw_texture_rect(REPAIR, TownArt.icon_rect(middle_of(cell)), false)


## 성벽 그림의 왼쪽 위
static func _art_corner() -> Vector2:
	return TownLayout.to_rect(TownLayout.data["wall_art"]["rect"]).position * Town.DOT


static func _cell_width() -> float:
	return front_rect().size.x / Field.WALL_CELLS
