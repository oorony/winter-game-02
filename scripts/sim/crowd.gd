class_name Crowd
extends RefCounted
## 같은 곳에 있는 유닛끼리 서로 겹치지 않게 한다. 공중의 유닛은 지상의 유닛 위를 지나간다. 모든 유닛끼리 견주면 느려서, 전장을 칸으로 나눠 옆 칸의 유닛만 본다.
## 성벽 위는 좁아서 우리 유닛끼리는 서로 지나가고, 적과만 부딪힌다. 시설에 탄 병사는 시설과 한 몸이라 세지 않는다.

## 한 step 동안 움직이는 거리의 여유 (px). 칸은 step을 시작할 때 한 번만 나누기 때문이다
const MARGIN: float = 16.0
## 이만큼 겹친 것은 닿은 것으로 본다 (px). 작은 계산 오차 때문에 멈추지 않게 한다
const TOUCH: float = 0.01

var _cells: Dictionary[Vector2i, Array] = {}
var _cell_size: float = MARGIN


## step을 시작할 때 부른다.
func gather(units: Array[BattleUnit]) -> void:
	_cells.clear()
	var widest: float = 0.0
	for unit: BattleUnit in units:
		widest = maxf(widest, unit.data.body_radius)
	_cell_size = widest * 2.0 + MARGIN
	for unit: BattleUnit in units:
		if (unit.on_wall and unit.covered_by != 0) or unit.data.body_radius <= 0.0:
			continue
		var cell: Vector2i = _cell_of(unit)
		if not _cells.has(cell):
			_cells[cell] = []
		_cells[cell].append(unit)


## 닿을 수 있을 만큼 가까운 유닛
func around(unit: BattleUnit) -> Array[BattleUnit]:
	var found: Array[BattleUnit] = []
	if unit.data.body_radius <= 0.0:
		return found
	var center: Vector2i = _cell_of(unit)
	for y: int in range(center.y - 1, center.y + 2):
		for x: int in range(center.x - 1, center.x + 2):
			for other: BattleUnit in _cells.get(Vector2i(x, y), []):
				if other != unit and other.place == unit.place and not (unit.on_wall and not unit.is_enemy and not other.is_enemy):
					found.append(other)
	return found


## spot에 서도 others와 겹치지 않는지. 이미 겹쳐 있으면 더 가까워지지만 않으면 된다.
static func is_free(unit: BattleUnit, spot: Vector2, others: Array[BattleUnit]) -> bool:
	for other: BattleUnit in others:
		var distance: float = spot.distance_to(other.position)
		if distance < _space(unit, other) - TOUCH and distance < unit.position.distance_to(other.position):
			return false
	return true


## 지금 겹쳐 있는 둘씩. 나온 순서대로라서 같은 전투면 언제나 같다.
func overlaps(units: Array[BattleUnit]) -> Array[Array]:
	var pairs: Array[Array] = []
	for unit: BattleUnit in units:
		if unit.on_wall and unit.covered_by != 0:
			continue
		for other: BattleUnit in around(unit):
			if unit.uid < other.uid and unit.position.distance_to(other.position) < _space(unit, other) - TOUCH:
				var pair: Array[BattleUnit] = [unit, other]
				pairs.append(pair)
	return pairs


## a에서 b 쪽으로, 겹친 만큼의 길이
static func push_between(a: BattleUnit, b: BattleUnit) -> Vector2:
	var way: Vector2 = a.position.direction_to(b.position)
	# 완전히 같은 자리면 번호로 방향을 정한다
	if way == Vector2.ZERO:
		way = Vector2.from_angle(a.uid * 2.4 + b.uid)
	return way * maxf(_space(a, b) - a.position.distance_to(b.position), 0.0)


static func _space(a: BattleUnit, b: BattleUnit) -> float:
	return a.data.body_radius + b.data.body_radius


func _cell_of(unit: BattleUnit) -> Vector2i:
	return Vector2i((unit.position / _cell_size).floor())
