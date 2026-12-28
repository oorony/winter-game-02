class_name Flock
extends RefCounted
## 무리의 정렬과 결합. 유닛끼리 하나씩 견주면 느려서, 전장을 칸으로 나눠 칸마다 더한 값만 쓴다. 옆 칸까지가 옆의 동료다.

## 칸 하나에 모인 동료의 합
class Sum:
	var position: Vector2 = Vector2.ZERO
	var heading: Vector2 = Vector2.ZERO
	var count: int = 0

var _cell_size: float
## 무리 이름 -> 칸(x, y, 있는 곳) -> 합
var _packs: Dictionary[StringName, Dictionary] = {}
## 이번 step에 합에 들어간 유닛의 uid -> 그때의 자리
var _counted: Dictionary[int, Vector2] = {}


func _init(cell_size: float) -> void:
	_cell_size = cell_size


## step을 시작할 때 부른다. walkers: 싸우지 않고 걷고 있는 유닛. 멈춰서 싸우는 동료에게 끌려가지 않게 한다
func gather(walkers: Array[BattleUnit]) -> void:
	_packs.clear()
	_counted.clear()
	for unit: BattleUnit in walkers:
		var cells: Dictionary = _packs.get_or_add(pack_of(unit), {})
		var sum: Sum = cells.get_or_add(_cell_of(unit, unit.position), Sum.new())
		sum.position += unit.position
		sum.heading += unit.heading
		sum.count += 1
		_counted[unit.uid] = unit.position


## 동료와 같은 쪽으로 가려는 힘과, 동료 가운데로 모이려는 힘을 더한 것. 옆에 동료가 없으면 0
func pull(unit: BattleUnit) -> Vector2:
	var cells: Dictionary = _packs.get(pack_of(unit), {})
	var total: Sum = Sum.new()
	var at: Vector2 = _counted.get(unit.uid, unit.position)
	var center: Vector3i = _cell_of(unit, at)
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			var sum: Sum = cells.get(center + Vector3i(x, y, 0))
			if sum != null:
				total.position += sum.position
				total.heading += sum.heading
				total.count += sum.count
	if unit.uid in _counted:
		total.position -= at
		total.heading -= unit.heading
		total.count -= 1
	if total.count <= 0:
		return Vector2.ZERO
	var to_middle: Vector2 = (total.position / total.count - at) / _cell_size
	return total.heading / total.count * unit.data.behavior.align + to_middle.limit_length(1.0) * unit.data.behavior.cohere


static func pack_of(unit: BattleUnit) -> StringName:
	var parts: Behavior = unit.data.behavior
	return unit.data.id if parts == null or parts.pack == &"" else parts.pack


func _cell_of(unit: BattleUnit, spot: Vector2) -> Vector3i:
	return Vector3i(floori(spot.x / _cell_size), floori(spot.y / _cell_size), unit.place)
