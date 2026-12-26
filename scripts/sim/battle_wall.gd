class_name BattleWall
extends RefCounted
## 전투 중인 성벽 11칸 (planning.md 5번 "부서지는 성벽"). 칸 번호는 왼쪽부터 0번이다.
## 화면은 state_of()와 hp_ratio()를 읽기만 한다.

## WHOLE = 멀쩡함, BROKEN = 부서져서 구멍이 남, COLLAPSED = 무너짐
enum State { WHOLE, BROKEN, COLLAPSED }

var _config: BattleConfig
var _states: Array[State] = []
## 칸마다 남은 체력. 성문 3칸은 첫 칸의 체력을 함께 쓴다
var _hp: Array[float] = []


func _init(config: BattleConfig) -> void:
	_config = config
	for cell: int in Field.WALL_CELLS:
		_states.append(State.WHOLE)
		_hp.append(_max_hp(cell))


## 이 x가 몇 번 칸인지
static func cell_at(x: float) -> int:
	return clampi(floori(x / Field.wall_cell_width()), 0, Field.WALL_CELLS - 1)


func state_of(cell: int) -> State:
	return _states[cell]


## 남은 체력의 비율. 1 = 멀쩡함, 0 = 부서짐
func hp_ratio(cell: int) -> float:
	return _hp[_hp_index(cell)] / _max_hp(cell)


func is_open(cell: int) -> bool:
	return _states[cell] != State.WHOLE


## 체력을 깎고, 이번에 부서진 칸들을 돌려준다. 성문은 3칸이 한꺼번에 부서진다.
func damage(cell: int, amount: float) -> Array[int]:
	var broken: Array[int] = []
	if is_open(cell):
		return broken
	var index: int = _hp_index(cell)
	_hp[index] = maxf(_hp[index] - amount, 0.0)
	if _hp[index] > 0.0:
		return broken
	for other: int in Field.WALL_CELLS:
		if _hp_index(other) == index:
			_states[other] = State.BROKEN
			broken.append(other)
	return broken


## 양옆까지 나란히 3칸이 부서진 칸을 무너뜨리고, 이번에 무너진 칸들을 돌려준다. 성문은 무너지지 않는다.
func collapse() -> Array[int]:
	var fallen: Array[int] = []
	for cell: int in range(1, Field.WALL_CELLS - 1):
		if _states[cell] == State.BROKEN and not Field.is_gate_cell(cell) and is_open(cell - 1) and is_open(cell + 1):
			_states[cell] = State.COLLAPSED
			fallen.append(cell)
	return fallen


## 지나갈 수 있는 가장 가까운 자리의 x. 지나갈 곳이 없으면 INF.
## through_gate: 멀쩡한 성문도 지나갈 수 있는지 (아군)
func nearest_gap(x: float, through_gate: bool) -> float:
	var nearest: float = INF
	for cell: int in Field.WALL_CELLS:
		if not is_open(cell) and not (through_gate and Field.is_gate_cell(cell)):
			continue
		var left: float = Field.wall_cell_width() * cell
		var spot: float = clampf(x, left + _config.gap_margin, left + Field.wall_cell_width() - _config.gap_margin)
		if absf(spot - x) < absf(nearest - x):
			nearest = spot
	return nearest


func _hp_index(cell: int) -> int:
	return Field.GATE_FIRST_CELL if Field.is_gate_cell(cell) else cell


func _max_hp(cell: int) -> float:
	return _config.wall_cell_hp * (_config.gate_hp_rate if Field.is_gate_cell(cell) else 1.0)
