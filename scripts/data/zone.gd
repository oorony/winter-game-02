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
