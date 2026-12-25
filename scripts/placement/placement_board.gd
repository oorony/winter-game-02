class_name PlacementBoard
extends RefCounted
## 누가 어디에 있는지만 관리한다. 화면은 이것을 보고 다시 그린다.
## 자리를 가리킬 때 null은 대기 목록을 뜻한다.

signal changed

var waiting: Array[UnitData] = []
var zones: Array[Zone] = []


## 자리가 모자라거나 from에 그 유닛이 없으면 아무것도 바꾸지 않고 false.
func move(unit: UnitData, from: Zone, to: Zone) -> bool:
	var source: Array[UnitData] = waiting if from == null else from.units
	if from == to or not source.has(unit) or not has_room(unit, to):
		return false
	source.erase(unit)
	if to == null:
		waiting.append(unit)
	else:
		to.add(unit)
	changed.emit()
	return true


func has_room(unit: UnitData, to: Zone) -> bool:
	return to == null or to.can_add(unit)


func placed_count() -> int:
	var total: int = 0
	for zone: Zone in zones:
		total += zone.units.size()
	return total


## 대기 유닛을 종류별로 묶는다. 처음 나온 순서를 지킨다. UnitData -> 몇 명
func waiting_groups() -> Dictionary[UnitData, int]:
	var groups: Dictionary[UnitData, int] = {}
	for unit: UnitData in waiting:
		groups[unit] = groups.get(unit, 0) + 1
	return groups
