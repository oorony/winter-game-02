class_name WallMarks
extends RefCounted
## 부서지는 성벽을 네모로 그린다. BattleWall을 읽기만 한다.
## 멀쩡한 칸은 다친 만큼 금과 체력 줄이 생기고, 부서지면 어두운 구멍, 무너지면 돌무더기가 된다.

const THICKNESS: float = 80.0
const CRACK_COLOR: Color = Color("2e2a28")
const HOLE_COLOR: Color = Color("1d1917")
const RUBBLE_GROUND_COLOR: Color = Color("5b5249")
const STONE_COLOR: Color = Color("a3a7b0")
const PLANK_COLOR: Color = Color("9a6a3c")
const HP_BACK_COLOR: Color = Color(0.0, 0.0, 0.0, 0.7)
const HP_COLOR: Color = Color("ffb52e")
## 부서진 칸의 양 끝에 남는 벽의 폭
const EDGE: float = 14.0
## 금: 칸 안에서의 자리와 크기 (0~1). 체력이 줄수록 앞에서부터 하나씩 나타난다
const CRACKS: Array[Rect2] = [
	Rect2(0.20, 0.00, 0.04, 0.35), Rect2(0.20, 0.31, 0.14, 0.07), Rect2(0.31, 0.31, 0.04, 0.35),
	Rect2(0.70, 0.45, 0.04, 0.55), Rect2(0.58, 0.45, 0.14, 0.07), Rect2(0.58, 0.15, 0.04, 0.35),
	Rect2(0.44, 0.60, 0.04, 0.40), Rect2(0.44, 0.60, 0.14, 0.07), Rect2(0.82, 0.00, 0.04, 0.40),
	Rect2(0.82, 0.35, 0.12, 0.07), Rect2(0.08, 0.55, 0.04, 0.45), Rect2(0.08, 0.55, 0.12, 0.07),
]
## 조각: 칸 안에서의 가운데 자리 (0~1)와 크기 (px)
const PIECES: Array[Vector3] = [
	Vector3(0.18, 0.22, 20.0), Vector3(0.42, 0.12, 13.0), Vector3(0.66, 0.28, 24.0), Vector3(0.88, 0.16, 15.0),
	Vector3(0.10, 0.62, 15.0), Vector3(0.34, 0.55, 26.0), Vector3(0.58, 0.72, 17.0), Vector3(0.84, 0.62, 21.0),
	Vector3(0.24, 0.90, 14.0), Vector3(0.72, 0.94, 13.0),
]


static func cell_rect(cell: int) -> Rect2:
	var width: float = Field.wall_cell_width()
	return Rect2(width * cell, Field.WALL_Y - THICKNESS / 2.0, width, THICKNESS)


## 다친 정도에 맞는 금의 수. 조금이라도 다치면 하나는 보인다.
static func crack_count(hp_ratio: float) -> int:
	return ceili((1.0 - hp_ratio) * CRACKS.size())


## 유닛보다 먼저 불러서, 성벽 위에 남은 유닛이 구멍에 가려지지 않게 한다.
static func draw(canvas: CanvasItem, wall: BattleWall) -> void:
	for cell: int in Field.WALL_CELLS:
		draw_cell(canvas, wall, cell)


## 한 칸만 그린다. 마을에서는 칸마다 돌려서 그린다
static func draw_cell(canvas: CanvasItem, wall: BattleWall, cell: int) -> void:
	match wall.state_of(cell):
		BattleWall.State.WHOLE:
			_draw_cracks(canvas, cell, wall.hp_ratio(cell))
		BattleWall.State.BROKEN:
			_draw_hole(canvas, cell)
		BattleWall.State.COLLAPSED:
			canvas.draw_rect(cell_rect(cell), RUBBLE_GROUND_COLOR)
			_draw_pieces(canvas, cell, PIECES, STONE_COLOR)


static func _draw_cracks(canvas: CanvasItem, cell: int, hp_ratio: float) -> void:
	var box: Rect2 = cell_rect(cell)
	for crack: Rect2 in CRACKS.slice(0, crack_count(hp_ratio)):
		canvas.draw_rect(Rect2(box.position + crack.position * box.size, crack.size * box.size), CRACK_COLOR)


## 성문은 3칸이 한 구멍이므로 양 끝에만 벽을 남긴다.
static func _draw_hole(canvas: CanvasItem, cell: int) -> void:
	var gate: bool = Field.is_gate_cell(cell)
	var hole: Rect2 = cell_rect(cell)
	if not gate or cell == Field.GATE_FIRST_CELL:
		hole = hole.grow_side(SIDE_LEFT, -EDGE)
	if not gate or cell == Field.GATE_FIRST_CELL + Field.GATE_CELLS - 1:
		hole = hole.grow_side(SIDE_RIGHT, -EDGE)
	canvas.draw_rect(hole, HOLE_COLOR)
	# 앞뒤 가장자리에만 조각을 몇 개 둔다
	_draw_pieces(canvas, cell, [PIECES[1], PIECES[3], PIECES[8], PIECES[9]], PLANK_COLOR if gate else STONE_COLOR)


static func _draw_pieces(canvas: CanvasItem, cell: int, pieces: Array[Vector3], color: Color) -> void:
	var box: Rect2 = cell_rect(cell)
	for piece: Vector3 in pieces:
		var size: Vector2 = Vector2(piece.z, piece.z * 0.8)
		var at: Rect2 = Rect2(box.position + Vector2(piece.x, piece.y) * box.size - size / 2.0, size)
		canvas.draw_rect(at.grow(2.0), CRACK_COLOR)
		canvas.draw_rect(at, color)


## 다친 칸의 앞쪽 끝에 남은 체력을 보여준다. 성문은 3칸이 한 줄을 함께 쓴다.
## 성벽에 붙은 적에게 가려지지 않게 유닛보다 나중에 부른다.
static func draw_hp(canvas: CanvasItem, wall: BattleWall) -> void:
	for cell: int in Field.WALL_CELLS:
		var ratio: float = wall.hp_ratio(cell)
		if wall.is_open(cell) or ratio >= 1.0 or (Field.is_gate_cell(cell) and cell != Field.GATE_FIRST_CELL):
			continue
		var bar: Rect2 = cell_rect(cell)
		if Field.is_gate_cell(cell):
			bar.size.x *= Field.GATE_CELLS
		bar = Rect2(bar.position + Vector2(8.0, -14.0), Vector2(bar.size.x - 16.0, 10.0))
		canvas.draw_rect(bar, HP_BACK_COLOR)
		bar.size.x *= ratio
		canvas.draw_rect(bar.grow(-2.0), HP_COLOR)
