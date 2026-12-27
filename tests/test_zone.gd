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
	for expected: Array in [[Combat.ZoneKind.WALL, 8], [Combat.ZoneKind.GATE, 132], [Combat.ZoneKind.KEEP, 40]]:
		var zone: Zone = _zone(expected[0])
		while zone.add(_unit(1)):
			pass
		check(zone.units.size() == expected[1], "일반 유닛이 %d명까지 들어감" % expected[1])


func test_elite_takes_four_slots() -> void:
	var zone: Zone = _zone(Combat.ZoneKind.WALL)
	for cell: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)]:
		zone.place(_unit(1), cell)
	check(not zone.can_add(_unit(4)), "남은 3자리에 정예는 못 들어감")
	zone.remove_at(4)
	check(zone.add(_unit(4)) and zone.used_slots() == 8, "남은 4자리에는 들어감")


## 정예부터 넣으면 자리 수만 맞아도 모두 들어가고, 서로 겹치지 않는다.
func test_mixed_units_never_overlap() -> void:
	for kind: Combat.ZoneKind in Zone.COLUMNS:
		for elites: int in Zone.COLUMNS[kind] / 2 + 1:
			var zone: Zone = _zone(kind)
			var normals: int = zone.capacity() - elites * 4
			for i: int in elites:
				zone.add(_unit(4))
			for i: int in normals:
				zone.add(_unit(1))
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


func test_place_uses_the_wanted_cell() -> void:
	var zone: Zone = _zone(Combat.ZoneKind.GATE)
	check(zone.place(_unit(1), Vector2i(0, 1)) and zone.place(_unit(4), Vector2i(64, 0)), "양 끝 칸에도 놓을 수 있음")
	check(zone.spots() == [Vector2(105.0, 215.0), Vector2(750.0, 210.0)], "놓은 칸에 그대로 섬")
	check(zone.unit_at(Vector2i(65, 1)) == 1 and zone.unit_at(Vector2i(63, 0)) == -1, "정예는 네 칸 어디를 눌러도 찾음")
	check(not zone.place(_unit(1), Vector2i(65, 1)) and not zone.place(_unit(4), Vector2i(63, 0)), "겹치면 못 놓음")
	check(not zone.place(_unit(4), Vector2i(65, 0)) and not zone.place(_unit(1), Vector2i(0, 2)) and not zone.place(_unit(1), Zone.NO_CELL), "구역 밖에는 못 놓음")
	check(zone.can_place(_unit(4), Vector2i(63, 0), 1), "옮길 때는 자기 자신과 겹쳐도 됨")
	check(zone.units.size() == 2 and zone.cells.size() == 2, "못 놓으면 그대로")


func test_add_gathers_in_the_middle() -> void:
	var zone: Zone = _zone(Combat.ZoneKind.GATE)
	for i: int in 30:
		zone.add(_unit(1))
	var columns: Array = zone.cells.map(func(cell: Vector2i) -> int: return cell.x)
	check(zone.cells[0].x in [32, 33] and zone.cells[0].y == 0, "가운데 앞줄부터")
	check(columns.max() - columns.min() < 29 and zone.cells.any(func(cell: Vector2i) -> bool: return cell.y == 1), "옆으로 너무 퍼지기 전에 뒷줄도 채움")
