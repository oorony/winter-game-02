extends TestCase
## 배치 구역의 자리 계산: 몇 명이 들어가고, 두 줄로 겹치지 않게 서는지

const MELEE: UnitData = preload("res://data/units/melee.tres")
const RANGED: UnitData = preload("res://data/units/ranged.tres")


func _unit(cost: int) -> UnitData:
	var unit: UnitData = UnitData.new()
	unit.slot_cost = cost
	return unit


## 한 자리가 가로 10, 세로 10인 구역
func _zone(kind: Combat.ZoneKind) -> Zone:
	var zone: Zone = Zone.new()
	zone.kind = kind
	zone.rect = Rect2(100.0, 200.0, zone.columns() * 10.0, 20.0)
	return zone


func test_each_kind_has_its_own_capacity() -> void:
	for expected: Array in [[Combat.ZoneKind.WALL, 8], [Combat.ZoneKind.GATE, 40], [Combat.ZoneKind.KEEP, 20]]:
		var zone: Zone = _zone(expected[0])
		while zone.add(_unit(1)):
			pass
		check(zone.units.size() == expected[1], "일반 유닛이 %d명까지 들어감" % expected[1])


func test_elite_takes_four_slots() -> void:
	var zone: Zone = _zone(Combat.ZoneKind.WALL)
	for i: int in 5:
		zone.add(_unit(1))
	check(not zone.can_add(_unit(4)), "남은 3자리에 정예는 못 들어감")
	zone.units.pop_back()
	check(zone.add(_unit(4)) and zone.used_slots() == 8, "남은 4자리에는 들어감")


## 어떤 순서로 섞어 넣어도 구역 안에서 서로 겹치지 않는다.
func test_mixed_units_never_overlap() -> void:
	for kind: Combat.ZoneKind in Zone.COLUMNS:
		for elites: int in Zone.COLUMNS[kind] / 2 + 1:
			var zone: Zone = _zone(kind)
			var normals: int = zone.capacity() - elites * 4
			for i: int in maxi(normals, elites):
				if i < normals:
					zone.add(_unit(1))
				if i < elites:
					zone.add(_unit(4))
			check(zone.units.size() == normals + elites, "자리 수만 맞으면 모두 들어감")
			check(_fits(zone), "%s 구역, 정예 %d명과 일반 %d명이 겹치지 않음" % [Combat.ZoneKind.find_key(kind), elites, normals])


func _fits(zone: Zone) -> bool:
	var boxes: Array[Rect2] = []
	var spots: Array[Vector2] = zone.spots()
	for i: int in spots.size():
		var size: Vector2 = Vector2.ONE * (20.0 if zone.units[i].slot_cost > 1 else 10.0)
		# 맞닿은 것은 겹친 것이 아니므로 아주 조금 줄인다
		var box: Rect2 = Rect2(spots[i] - size / 2.0, size).grow(-0.01)
		if not zone.rect.encloses(box) or boxes.any(func(other: Rect2) -> bool: return other.intersects(box)):
			return false
		boxes.append(box)
	return true


func test_melee_stands_in_front_row() -> void:
	var zone: Zone = _zone(Combat.ZoneKind.WALL)
	for unit: UnitData in [RANGED, RANGED, RANGED, RANGED, MELEE, MELEE]:
		zone.add(unit)
	var spots: Array[Vector2] = zone.spots()
	check(spots[4].y == 205.0 and spots[5].y == 205.0, "나중에 놓아도 근접은 앞줄")
	check(spots.filter(func(spot: Vector2) -> bool: return spot.y == 215.0).size() == 2, "밀려난 원거리는 뒷줄")


func test_few_units_gather_in_the_middle() -> void:
	var zone: Zone = _zone(Combat.ZoneKind.GATE)
	zone.add(_unit(1))
	zone.add(_unit(1))
	check(zone.spots() == [Vector2(195.0, 205.0), Vector2(205.0, 205.0)], "두 명이면 가운데 앞줄에 나란히")
	check(_zone(Combat.ZoneKind.GATE).spots().is_empty(), "아무도 없으면 자리도 없음")
