class_name WallArt
extends RefCounted
## 정면 성벽이 다친 모습의 규칙: 칸마다 어떤 그림을 잘라 쓰는지, 망루가 언제 부서지는지. BattleWall을 읽기만 한다.
## 그림은 모두 자리표의 wall_art.rect에 놓이고, 단위는 도트다.

const WHOLE: StringName = &"whole"
const HOLE: StringName = &"hole"
const DOWN: StringName = &"down"
## 무너진 칸의 끝에 쓰는, 잘린 벽의 단면
const DOWN_EDGE: StringName = &"down_edge"
const HP_BACK_COLOR: Color = Color(0.0, 0.0, 0.0, 0.7)
const HP_COLOR: Color = Color("ffb52e")
## 마을에서 쓰는 그림. 멀쩡한 성벽은 땅 그림에 있다
const PICTURES: Dictionary[StringName, Texture2D] = {
	&"crack1": preload("res://assets/art/town/wall_crack1.png"),
	&"crack2": preload("res://assets/art/town/wall_crack2.png"),
	&"crack3": preload("res://assets/art/town/wall_crack3.png"),
	HOLE: preload("res://assets/art/town/wall_hole.png"),
	DOWN: preload("res://assets/art/town/wall_down.png"),
	DOWN_EDGE: preload("res://assets/art/town/wall_down_edge.png"),
}


## 칸의 모습. 다치면 남은 체력의 3분의 1마다 금이 한 단계씩 늘어난다
static func look_of(wall: BattleWall, cell: int) -> StringName:
	match wall.state_of(cell):
		BattleWall.State.BROKEN:
			return HOLE
		BattleWall.State.COLLAPSED:
			return DOWN
	var ratio: float = wall.hp_ratio(cell)
	if ratio >= 1.0:
		return WHOLE
	return &"crack1" if ratio > 2.0 / 3.0 else &"crack2" if ratio > 1.0 / 3.0 else &"crack3"


static func looks_of(wall: BattleWall) -> Array[StringName]:
	var looks: Array[StringName] = []
	for cell: int in Field.WALL_CELLS:
		looks.append(look_of(wall, cell))
	return looks


## 성벽 그림 안에서 이 칸이 차지하는 네모
static func cell_box(cell: int) -> Rect2:
	var width: float = TownLayout.data["front_wall"]["cell_width"]
	var left: float = roundf(cell * width)
	return Rect2(left, 0.0, roundf((cell + 1) * width) - left, TownLayout.to_rect(TownLayout.data["wall_art"]["rect"]).size.y)


## 성벽 그림의 왼쪽 위 (마을의 자리, px)
static func corner() -> Vector2:
	return TownLayout.to_rect(TownLayout.data["wall_art"]["rect"]).position * Town.DOT


## 이 칸의 윗길부터 아랫단까지 (마을의 자리, px)
static func cell_rect(cell: int) -> Rect2:
	var wall: Dictionary = TownLayout.data["front_wall"]
	var box: Rect2 = cell_box(cell)
	return Rect2(corner().x + box.position.x * Town.DOT, wall["floor_top"] * Town.DOT, box.size.x * Town.DOT, (wall["base"] - wall["floor_top"]) * Town.DOT)


## 다친 칸의 아랫단에 남은 체력을 보여준다. 성문은 3칸이 한 줄을 함께 쓴다. 유닛과 집에 가려지지 않게 나중에 부른다.
static func draw_hp(canvas: CanvasItem, wall: BattleWall) -> void:
	for cell: int in Field.WALL_CELLS:
		var ratio: float = wall.hp_ratio(cell)
		if wall.is_open(cell) or ratio >= 1.0 or (Field.is_gate_cell(cell) and cell != Field.GATE_FIRST_CELL):
			continue
		var box: Rect2 = cell_rect(cell)
		if Field.is_gate_cell(cell):
			box = box.merge(cell_rect(cell + Field.GATE_CELLS - 1))
		var bar: Rect2 = Rect2(box.position.x + 8.0, box.end.y - 14.0, box.size.x - 16.0, 10.0)
		canvas.draw_rect(bar, HP_BACK_COLOR)
		bar.size.x *= ratio
		canvas.draw_rect(bar.grow(-2.0), HP_COLOR)


## 차례로 그릴 조각: [어떤 그림에서, 어느 네모를]. 무너진 칸은 옆 칸이 서 있는 쪽 끝을 단면으로 바꾼다.
## 조각끼리는 겹치지 않는다. 겹치면 전장에서 옅어질 때 그곳만 진하게 남는다
static func pieces(looks: Array[StringName]) -> Array[Array]:
	var edge: float = TownLayout.data["wall_art"]["edge"]
	var found: Array[Array] = []
	for cell: int in looks.size():
		var box: Rect2 = cell_box(cell)
		var rest: Rect2 = box
		if looks[cell] == DOWN and (cell == 0 or looks[cell - 1] != DOWN):
			found.append([DOWN_EDGE, Rect2(box.position, Vector2(edge, box.size.y))])
			rest = rest.grow_side(SIDE_LEFT, -edge)
		if looks[cell] == DOWN and (cell == looks.size() - 1 or looks[cell + 1] != DOWN):
			found.append([DOWN_EDGE, Rect2(box.end.x - edge, 0.0, edge, box.size.y)])
			rest = rest.grow_side(SIDE_RIGHT, -edge)
		found.append([looks[cell], rest])
	return found


## pictures에 없는 모습은 그리지 않는다. at은 성벽 그림의 왼쪽 위(px)
static func draw(canvas: CanvasItem, looks: Array[StringName], pictures: Dictionary[StringName, Texture2D], at: Vector2) -> void:
	for piece: Array in pieces(looks):
		if piece[0] in pictures:
			draw_box(canvas, pictures[piece[0]], piece[1], at)


static func draw_box(canvas: CanvasItem, picture: Texture2D, box: Rect2, at: Vector2) -> void:
	canvas.draw_texture_rect_region(picture, Rect2(at + box.position * Town.DOT, box.size * Town.DOT), box)


## 망루 그림의 이름 뒤에 붙는 말. 양옆 칸이 모두 무너지면 망루도 없어지므로 "gone"
static func tower_suffix(looks: Array[StringName], tower: int) -> String:
	var cells: Array = TownLayout.data["wall_art"]["tower_cells"][tower]
	var is_left_down: bool = looks[int(cells[0])] == DOWN
	var is_right_down: bool = looks[int(cells[1])] == DOWN
	if is_left_down and is_right_down:
		return "gone"
	return "_broken_l" if is_left_down else "_broken_r" if is_right_down else ""
