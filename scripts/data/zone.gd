class_name Zone
extends RefCounted
## 배치 구역 하나. 배치 화면이 채우고, 전투(BattleSim)가 읽는다.
## 자리는 앞뒤 두 줄이다. 일반 유닛은 한 자리, 정예는 가로 2 x 세로 2로 네 자리를 쓴다.

const ROWS: int = 2
## 구역 종류마다 한 줄에 몇 자리인지
const COLUMNS: Dictionary[Combat.ZoneKind, int] = {
	Combat.ZoneKind.WALL: 4,
	Combat.ZoneKind.GATE: 20,
	Combat.ZoneKind.KEEP: 10,
}

var kind: Combat.ZoneKind = Combat.ZoneKind.WALL
## 전장에서 이 구역이 차지하는 곳
var rect: Rect2 = Rect2()
## 배치된 유닛. 같은 종류가 여러 명이면 여러 번 들어간다
var units: Array[UnitData] = []


func columns() -> int:
	return COLUMNS[kind]


func capacity() -> int:
	return columns() * ROWS


func used_slots() -> int:
	var total: int = 0
	for unit: UnitData in units:
		total += unit.slot_cost
	return total


## 정예를 먼저 세우고 나머지를 채우므로, 자리 수만 맞으면 언제나 들어간다.
func can_add(unit: UnitData) -> bool:
	return used_slots() + unit.slot_cost <= capacity()


## 자리가 모자라면 넣지 않고 false를 돌려준다.
func add(unit: UnitData) -> bool:
	if not can_add(unit):
		return false
	units.append(unit)
	return true


## 한 자리의 크기
func slot_size() -> Vector2:
	return rect.size / Vector2(columns(), ROWS)


## 유닛마다 설 자리(가운데). units와 같은 순서다.
## 왼쪽에 정예, 그 옆에 일반 유닛을 세우고 전체를 구역 가운데로 모은다.
## 일반 유닛은 사거리가 짧은 순서로 앞줄부터 채운다. 뒷줄의 근접은 성벽에 붙은 적에게 닿지 않기 때문이다.
func spots() -> Array[Vector2]:
	var order: Array = range(units.size()).filter(func(i: int) -> bool: return not _is_big(units[i]))
	order.sort_custom(func(a: int, b: int) -> bool:
		var reach_a: float = _reach(units[a])
		var reach_b: float = _reach(units[b])
		return a < b if reach_a == reach_b else reach_a < reach_b)
	var elites: int = units.size() - order.size()
	var front: int = mini(order.size(), columns() - elites * 2)
	@warning_ignore("integer_division")
	var start: int = (columns() - elites * 2 - front) / 2
	var result: Array[Vector2] = []
	var elite_index: int = 0
	for i: int in units.size():
		var slot: Vector2
		if _is_big(units[i]):
			slot = Vector2(start + elite_index * 2 + 1.0, ROWS / 2.0)
			elite_index += 1
		else:
			var normal_index: int = order.find(i)
			@warning_ignore("integer_division")
			var row: int = normal_index / front
			slot = Vector2(start + elites * 2 + normal_index % front + 0.5, row + 0.5)
		result.append(rect.position + slot * slot_size())
	return result


func _is_big(unit: UnitData) -> bool:
	return unit.slot_cost > 1


## 가장 먼 기술의 사거리
func _reach(unit: UnitData) -> float:
	return unit.skills.reduce(func(longest: float, skill: SkillData) -> float: return maxf(longest, skill.attack_range), 0.0)
