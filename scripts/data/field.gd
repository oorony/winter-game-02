class_name Field
extends RefCounted
## 전장 좌표. 계산(BattleSim)과 화면이 같은 값을 쓰도록 여기에만 둔다.
## y가 작을수록 위쪽(적진)이다.

const SIZE: Vector2 = Vector2(1600.0, 2200.0)
## 적이 나타나는 높이
const SPAWN_Y: float = 100.0
const WALL_Y: float = 1000.0
## 성문 가운데의 x
const GATE_X: float = 800.0
## 왕이 있는 주요 건물이 땅에 닿은 자리. 적은 여기에 닿아 건물을 때리고, 함락되면 패배. 그림은 여기서 위로 1620까지 서 있다
const KEEP_BASE: Rect2 = Rect2(605.0, 1960.0, 390.0, 120.0)
## 왕의 건물 자리의 가운데
const KEEP: Vector2 = Vector2(800.0, 2020.0)
## 성벽을 나눈 칸 수. 왼쪽부터 0번이다
const WALL_CELLS: int = 11
## 성문이 차지하는 칸: 4, 5, 6번
const GATE_FIRST_CELL: int = 4
const GATE_CELLS: int = 3


static func wall_cell_width() -> float:
	return SIZE.x / WALL_CELLS


## 왕의 건물에서 이 자리에 가장 가까운 곳
static func nearest_keep_spot(position: Vector2) -> Vector2:
	return position.clamp(KEEP_BASE.position, KEEP_BASE.end)


static func is_gate_cell(cell: int) -> bool:
	return cell >= GATE_FIRST_CELL and cell < GATE_FIRST_CELL + GATE_CELLS
