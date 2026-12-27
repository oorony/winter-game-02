class_name WallStrip
extends Control
## 성벽 11칸을 작게 그린 그림. 전장과 같은 모양이고, 칸을 누르면 고른다.

signal cell_pressed(cell: int)

const WALL_COLOR: Color = Color("8b8f98")
const GATE_COLOR: Color = Color("6b4526")
const PICKED_COLOR: Color = Color(1.0, 0.85, 0.2)
const REPAIR_COLOR: Color = Color("6fc3ff")

var _keeper: WallKeeper
var _picked: int = 0


func show_wall(keeper: WallKeeper, picked: int) -> void:
	_keeper = keeper
	_picked = picked
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		cell_pressed.emit(BattleWall.cell_at(click.position.x / _shrink()))


func _draw() -> void:
	if _keeper == null:
		return
	# 전장의 좌표 그대로 그리고, 통째로 줄여서 이 칸에 맞춘다
	draw_set_transform(Vector2(0.0, size.y / 2.0 - Field.WALL_Y * _shrink()), 0.0, Vector2.ONE * _shrink())
	for cell: int in Field.WALL_CELLS:
		var box: Rect2 = WallMarks.cell_rect(cell)
		draw_rect(box, GATE_COLOR if Field.is_gate_cell(cell) else WALL_COLOR)
		draw_rect(box, Color(0.0, 0.0, 0.0, 0.35), false, 4.0)
	WallMarks.draw(self, _keeper.wall)
	for cell: int in _keeper.repairing:
		draw_rect(_place_of(cell), Color(REPAIR_COLOR, 0.45))
	WallMarks.draw_hp(self, _keeper.wall)
	draw_rect(_place_of(_picked).grow(4.0), PICKED_COLOR, false, 8.0)


## 한 번에 고치는 자리. 성문은 3칸이 한 곳이다
func _place_of(cell: int) -> Rect2:
	if not Field.is_gate_cell(cell):
		return WallMarks.cell_rect(cell)
	return WallMarks.cell_rect(Field.GATE_FIRST_CELL).merge(WallMarks.cell_rect(Field.GATE_FIRST_CELL + Field.GATE_CELLS - 1))


func _shrink() -> float:
	return size.x / Field.SIZE.x
