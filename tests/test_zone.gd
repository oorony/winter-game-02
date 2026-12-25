extends TestCase
## 배치 구역의 자리 계산


func _unit(cost: int) -> UnitData:
	var unit: UnitData = UnitData.new()
	unit.slot_cost = cost
	return unit


func test_normal_units_fill_twenty_slots() -> void:
	var zone: Zone = Zone.new()
	for i: int in 20:
		check(zone.add(_unit(1)), "%d번째 일반 유닛이 들어감" % (i + 1))
	check(not zone.add(_unit(1)), "21번째는 들어가지 않음")
	check(zone.units.size() == 20, "가득 찬 뒤 그대로 20명")


func test_elite_takes_more_slots() -> void:
	var zone: Zone = Zone.new()
	check(zone.add(_unit(10)) and zone.add(_unit(6)), "10자리와 6자리 정예가 함께 들어감")
	check(not zone.can_add(_unit(6)), "남은 4자리에 6자리 정예는 못 들어감")
	check(zone.add(_unit(4)), "남은 4자리에 4자리 정예는 들어감")
	check(zone.used_slots() == Zone.CAPACITY, "20자리를 정확히 채움")
