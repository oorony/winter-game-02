extends TestCase
## 방어시설을 놓고 병사를 태우는 규칙 (이슈 #243, docs/defenses.md 1, 2, 6번)

const BALLISTA: DefenseData = preload("res://data/defenses/ballista.tres")
const CATAPULT: DefenseData = preload("res://data/defenses/catapult.tres")
const CANNON: DefenseData = preload("res://data/defenses/cannon.tres")
const OIL: DefenseData = preload("res://data/defenses/oil.tres")
const BARRICADE: DefenseData = preload("res://data/defenses/barricade.tres")
const SOLDIER: UnitData = preload("res://data/units/slasher.tres")
const ELITE: UnitData = preload("res://data/units/warrior.tres")


func _zone(kind: Combat.ZoneKind) -> Zone:
	var zone: Zone = Zone.new()
	zone.kind = kind
	return zone


## 구역 하나를 이 시설로 채워서 몇 개가 들어가는지 센다
func _fill(data: DefenseData, kind: Combat.ZoneKind) -> int:
	var zone: Zone = _zone(kind)
	for row: int in Zone.ROWS:
		for column: int in zone.columns():
			zone.place_defense(Defense.new(data), Vector2i(column, row))
	return zone.defenses.size()


func test_how_many_fit_on_a_wall_cell() -> void:
	var expected: Dictionary[DefenseData, int] = {BALLISTA: 2, CATAPULT: 2, CANNON: 4, OIL: 4, BARRICADE: 0}
	for data: DefenseData in expected:
		check(_fill(data, Combat.ZoneKind.WALL) == expected[data], "%s: 성벽 한 칸에 %d개" % [data.display_name, expected[data]])


func test_only_barricades_stand_on_the_ground() -> void:
	for kind: Combat.ZoneKind in [Combat.ZoneKind.GATE, Combat.ZoneKind.KEEP]:
		for data: DefenseData in [BALLISTA, CATAPULT, CANNON, OIL]:
			check(_fill(data, kind) == 0, "%s: 성벽 위에만 놓음" % data.display_name)
		check(_zone(kind).can_place_defense(BARRICADE, Vector2i.ZERO), "바리케이드는 성벽 앞과 본성 앞에 놓음")


func test_defenses_and_units_do_not_share_cells() -> void:
	var zone: Zone = _zone(Combat.ZoneKind.WALL)
	check(zone.place(SOLDIER, Vector2i(1, 1)) and not zone.place_defense(Defense.new(BALLISTA), Vector2i(0, 0)), "유닛이 있으면 못 놓음")
	var ballista: Defense = Defense.new(BALLISTA)
	check(zone.place_defense(ballista, Vector2i(2, 0)) and not zone.can_place(SOLDIER, Vector2i(3, 1)), "시설이 있는 칸에는 유닛을 못 놓음")
	check(not zone.place_defense(Defense.new(CANNON), Vector2i(3, 0)) and not zone.can_place_defense(CANNON, Vector2i(0, 2)), "시설끼리 겹치거나 구역 밖이면 못 놓음")
	check(zone.used_slots() == 5, "시설이 차지한 자리도 셈")
	for i: int in 3:
		zone.add(SOLDIER)
	check(zone.units.size() == 4 and not zone.can_add(SOLDIER), "저절로 채울 때 시설을 비켜 감")
	zone.clear()
	check(zone.defenses == [ballista] and zone.units.is_empty(), "유닛을 치워도 시설은 남음")


func test_moving_inside_a_zone() -> void:
	var zone: Zone = _zone(Combat.ZoneKind.WALL)
	var ballista: Defense = Defense.new(BALLISTA)
	zone.place_defense(ballista, Vector2i(0, 0))
	check(zone.place_defense(ballista, Vector2i(1, 0)) and zone.defenses.size() == 1 and zone.defense_cells == [Vector2i(1, 0)], "자기 자리와 겹쳐도 옮겨짐")
	check(not zone.place_defense(ballista, Vector2i(3, 0)) and zone.defense_cells == [Vector2i(1, 0)], "못 놓는 자리면 그대로")
	zone.remove_defense(ballista)
	check(zone.defenses.is_empty() and zone.defense_cells.is_empty(), "치움")


func test_six_barricades_in_a_battle() -> void:
	var zones: Array[Zone] = [_zone(Combat.ZoneKind.GATE), _zone(Combat.ZoneKind.KEEP)]
	for i: int in 6:
		check(Defense.has_room_for(BARRICADE, zones), "%d개째는 놓을 수 있음" % (i + 1))
		zones[i % 2].place_defense(Defense.new(BARRICADE), Vector2i(i * 2, 0))
	check(not Defense.has_room_for(BARRICADE, zones) and Defense.has_room_for(BALLISTA, zones), "두 구역을 합쳐 6개까지이고, 다른 시설은 자리만 있으면 됨")


func test_a_common_soldier_runs_it() -> void:
	var ballista: Defense = Defense.new(BALLISTA)
	check(not ballista.is_working(), "사람이 없으면 움직이지 않음")
	check(not ballista.board(ELITE) and ballista.crew == null, "정예는 탈 수 없음")
	check(ballista.board(SOLDIER) and ballista.is_working() and not ballista.board(SOLDIER), "일반 병사 한 명만 탐")
	check(ballista.leave() == SOLDIER and ballista.crew == null, "내릴 수 있음")
	var barricade: Defense = Defense.new(BARRICADE)
	check(barricade.is_working() and not barricade.can_board(SOLDIER), "바리케이드에는 타지 않음")


func test_what_is_left_after_a_battle() -> void:
	for data: DefenseData in [BALLISTA, CATAPULT, CANNON, OIL, BARRICADE]:
		var defense: Defense = Defense.new(data)
		check(defense.is_kept(), "%s: 쓰지 않으면 남음" % data.display_name)
		defense.is_used = true
		check(defense.is_kept() == (data not in [OIL, BARRICADE]), "%s: 1회용만 쓰면 사라짐" % data.display_name)
		defense.is_used = false
		defense.hp = 0.0
		check(not defense.is_kept(), "%s: 부서지면 사라짐" % data.display_name)
