class_name BattleWall
extends RefCounted
## 성벽 11칸 (planning.md 5번 "부서지는 성벽"). 칸 번호는 왼쪽부터 0번이다.
## 화면은 state_of()와 hp_ratio()를 읽기만 한다. 전투가 끝난 뒤의 성벽을 다음 전투에 넘기면 피해가 이어진다.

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


## 똑같은 상태의 새 성벽. 한쪽을 부숴도 다른 쪽은 그대로다.
func copy() -> BattleWall:
	var other: BattleWall = BattleWall.new(_config)
	other._states = _states.duplicate()
	other._hp = _hp.duplicate()
	return other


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


## 전투 밖에서 최대 체력의 share만큼 깎는다. 부서지지는 않고 least(비율)만큼은 남는다. 이미 그보다 적으면 그대로다.
func weaken(cell: int, share: float, least: float) -> void:
	var index: int = _hp_index(cell)
	_hp[index] = minf(_hp[index], maxf(_hp[index] - _max_hp(cell) * share, _max_hp(cell) * least))


## 양옆까지 나란히 3칸이 부서진 칸을 무너뜨리고, 이번에 무너진 칸들을 돌려준다. 성문은 무너지지 않는다.
func collapse() -> Array[int]:
	var fallen: Array[int] = []
	for cell: int in range(1, Field.WALL_CELLS - 1):
		if _states[cell] == State.BROKEN and not Field.is_gate_cell(cell) and is_open(cell - 1) and is_open(cell + 1):
			_states[cell] = State.COLLAPSED
			fallen.append(cell)
	return fallen


## 칸을 멀쩡하게 고친다. 성문은 3칸을 한꺼번에 고친다.
func repair(cell: int) -> void:
	var index: int = _hp_index(cell)
	_hp[index] = _max_hp(index)
	for other: int in Field.WALL_CELLS:
		if _hp_index(other) == index:
			_states[other] = State.WHOLE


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
