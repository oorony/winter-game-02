class_name Zone
extends RefCounted
## 배치 구역 하나. 배치 화면이 채우고, 전투(BattleSim)가 읽는다.

const CAPACITY: int = 20

var kind: Combat.ZoneKind = Combat.ZoneKind.WALL
## 전장에서 이 구역이 차지하는 곳
var rect: Rect2 = Rect2()
## 배치된 유닛. 같은 종류가 여러 명이면 여러 번 들어간다
var units: Array[UnitData] = []


func used_slots() -> int:
	var total: int = 0
	for unit: UnitData in units:
		total += unit.slot_cost
	return total


func can_add(unit: UnitData) -> bool:
	return used_slots() + unit.slot_cost <= CAPACITY


## 자리가 모자라면 넣지 않고 false를 돌려준다.
func add(unit: UnitData) -> bool:
	if not can_add(unit):
		return false
	units.append(unit)
	return true


## 유닛마다 설 자리. units와 같은 순서다. 구역 가로 폭에 고르게 한 줄로 세우고, 자리를 많이 쓰는 유닛은 그만큼 넓게 선다.
func spots() -> Array[Vector2]:
	var result: Array[Vector2] = []
	var total: float = used_slots()
	var filled: float = 0.0
	for unit: UnitData in units:
		var ratio: float = (filled + unit.slot_cost / 2.0) / total
		filled += unit.slot_cost
		result.append(Vector2(rect.position.x + rect.size.x * ratio, rect.get_center().y))
	return result
