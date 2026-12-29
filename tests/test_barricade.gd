extends TestCase
## 바리케이드의 전투 계산 (이슈 #243, docs/defenses.md 1, 2, 4번)

const BARRICADE: DefenseData = preload("res://data/defenses/barricade.tres")
const BALLISTA: DefenseData = preload("res://data/defenses/ballista.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const GOLEM: UnitData = preload("res://data/enemies/golem.tres")
const MELEE: UnitData = preload("res://data/units/melee.tres")
const STEP: float = BattleSim.TICK


func _zone(kind: Combat.ZoneKind, rect: Rect2) -> Zone:
	var zone: Zone = Zone.new()
	zone.kind = kind
	zone.rect = rect
	return zone


## 성벽 앞 구역의 가운데에 바리케이드 하나
func _front() -> Zone:
	var zone: Zone = _zone(Combat.ZoneKind.GATE, Rect2(0.0, 600.0, 1600.0, 80.0))
	zone.place_defense(Defense.new(BARRICADE), Vector2i(32, 0))
	return zone


func _sim(zones: Array[Zone]) -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup(zones, WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": SKELETON, "order": 0})
	return sim


func _run(sim: BattleSim, seconds: float) -> void:
	for i: int in roundi(seconds / STEP):
		sim.step()


## 바리케이드가 부서질 때까지 걸린 시간 (초). 첫 번째로 맞은 때부터 센다
func _time_to_break(sim: BattleSim) -> float:
	var wood: BattleUnit = sim.barricades[0]
	var hit_at: int = -1
	for i: int in 1200:
		sim.step()
		if hit_at < 0 and wood.hp < wood.start_hp:
			hit_at = i
		if wood.hp <= 0.0:
			return (i - hit_at) * STEP
	return INF


func test_stands_where_it_was_placed() -> void:
	var zone: Zone = _front()
	zone.add(MELEE)
	var sim: BattleSim = _sim([zone])
	check(sim.units[0].data == MELEE and sim.units.size() == 2 and sim.barricades == [sim.units[1]], "배치한 유닛이 먼저이고 바리케이드는 그 뒤")
	var wood: BattleUnit = sim.barricades[0]
	check(wood.position == zone.rect.position + Vector2(33.0, 0.5) * zone.slot_size() and wood.hp == 200.0 and wood.data.stats.armor == 30.0, "놓은 자리에 체력 200, 방어력 30")
	_run(sim, 3.0)
	check(wood.position == wood.home and not wood.is_walking, "움직이지 않음")


func test_holds_two_skeletons() -> void:
	var sim: BattleSim = _sim([_front()])
	var wood: BattleUnit = sim.barricades[0]
	for i: int in 5:
		sim._add_unit(SKELETON, true, wood.position + Vector2(-60.0 + 30.0 * i, -80.0))
	var most: int = 0
	for i: int in 100:
		sim.step()
		most = maxi(most, wood.blocking)
	check(most == 2, "두 마리까지 붙잡음 (%d)" % most)
	var passed: int = sim.units.filter(func(unit: BattleUnit) -> bool: return unit.is_enemy and unit.blocked_by == 0 and unit.position.y > wood.position.y + 50.0).size()
	check(passed == 3, "나머지는 옆으로 지나감 (%d)" % passed)
	check(wood.position == wood.home, "밀리지 않음")


func test_lasts_about_as_planned() -> void:
	for wave: Array in [[SKELETON, 2], [GOLEM, 1]]:
		var sim: BattleSim = _sim([_front()])
		for i: int in wave[1]:
			sim._add_unit(wave[0], true, sim.barricades[0].position + Vector2(-15.0 + 30.0 * i, -80.0))
		var seconds: float = _time_to_break(sim)
		check(absf(seconds - 13.0) <= 3.0, "%s %d마리를 13초쯤 버팀 (%.1f초)" % [wave[0].display_name, wave[1], seconds])


func test_golem_stops_to_break_it() -> void:
	var sim: BattleSim = _sim([_front()])
	var wood: BattleUnit = sim.barricades[0]
	var golem: BattleUnit = sim._add_unit(GOLEM, true, wood.position + Vector2(5.0, -120.0))
	_run(sim, 8.0)
	var spot: Vector2 = golem.position
	check(wood.hp < wood.start_hp and spot.y < wood.position.y, "앞에서 멈춰 때림")
	check(golem.blocked_by == 0 and wood.blocking == 0, "저지 수는 쓰지 않음")
	_run(sim, 1.0)
	check(golem.position == spot, "부술 때까지 멈춰 있음")
	_run(sim, 25.0)
	check(wood.hp <= 0.0 and golem.position.y > wood.position.y, "부수고 나면 다시 감")
	check(sim.barricades == [wood] and wood not in sim.units, "부서진 것도 기록에 남음")


func test_golem_ignores_one_beside_its_way() -> void:
	var sim: BattleSim = _sim([_front()])
	var wood: BattleUnit = sim.barricades[0]
	var golem: BattleUnit = sim._add_unit(GOLEM, true, wood.position + Vector2(60.0, -120.0))
	_run(sim, 8.0)
	check(golem.position.y > wood.position.y + 50.0 and wood.hp == wood.start_hp, "비켜 서 있으면 그냥 지나감")


func test_golem_stops_before_the_keep() -> void:
	var zone: Zone = _zone(Combat.ZoneKind.KEEP, Rect2(560.0, 1420.0, 480.0, 80.0))
	zone.place_defense(Defense.new(BARRICADE), Vector2i(9, 0))
	var sim: BattleSim = _sim([zone])
	var golem: BattleUnit = sim._add_unit(GOLEM, true, sim.barricades[0].position + Vector2(0.0, -150.0))
	_run(sim, 10.0)
	check(golem.position.y < sim.barricades[0].position.y and sim.barricades[0].hp < 200.0, "성벽 안에서도 멈춰 부숨")


func test_enemies_do_not_chase_it() -> void:
	var zone: Zone = _zone(Combat.ZoneKind.KEEP, Rect2(560.0, 1420.0, 480.0, 80.0))
	zone.place_defense(Defense.new(BARRICADE), Vector2i(0, 0))
	var sim: BattleSim = _sim([zone])
	var skeleton: BattleUnit = sim._add_unit(SKELETON, true, sim.barricades[0].position + Vector2(200.0, -100.0))
	_run(sim, 2.0)
	check(skeleton.target_uid == 0 and skeleton.targets_keep, "알아채는 거리 안이어도 유닛처럼 쫓지 않고 왕의 건물로 감")


func test_a_full_row_does_not_stop_the_battle() -> void:
	var zone: Zone = _zone(Combat.ZoneKind.KEEP, Rect2(560.0, 1420.0, 480.0, 80.0))
	for i: int in 6:
		zone.place_defense(Defense.new(BARRICADE), Vector2i(4 + i * 2, 0))
	var sim: BattleSim = _sim([zone])
	for i: int in 20:
		sim._add_unit(SKELETON, true, Vector2(620.0 + (i % 10) * 36.0, 1300.0 + (i / 10) * 30.0))
	_run(sim, 90.0)
	check(sim.was_keep_hit, "여섯 개를 나란히 세워도 적이 갇히지 않고 왕의 건물에 닿음")


func test_what_is_left_after_the_battle() -> void:
	var zone: Zone = _zone(Combat.ZoneKind.GATE, Rect2(0.0, 600.0, 1600.0, 80.0))
	var tower: Zone = _zone(Combat.ZoneKind.WALL, Rect2(Field.wall_cell_width(), 960.0, Field.wall_cell_width(), 80.0))
	var forge: Forge = Forge.new(load("res://data/forge.tres"), Village.new(RunFlow.VILLAGE), [], [])
	for i: int in 2:
		forge.defenses.append(Defense.new(BARRICADE))
		zone.place_defense(forge.defenses[i], Vector2i(10 + i * 40, 0))
	forge.defenses.append(Defense.new(BALLISTA))
	tower.place_defense(forge.defenses[2], Vector2i.ZERO)
	var sim: BattleSim = _sim([zone, tower])
	sim._add_unit(SKELETON, true, sim.barricades[0].position + Vector2(0.0, -40.0))
	_run(sim, 3.0)
	check(sim.barricades.size() == 2 and forge.defenses[0].hp == 200.0, "전투는 놓은 시설을 바꾸지 않음")
	var hit: Defense = forge.defenses[0]
	var whole: Defense = forge.defenses[1]
	var ballista: Defense = forge.defenses[2]
	check(forge.finish_battle(sim, [zone, tower]) == [hit] and zone.defenses == [whole] and tower.defenses == [ballista], "맞은 바리케이드만 창고와 구역에서 사라짐")
	for cell: int in 3:
		sim.wall.damage(cell, 10000.0)
	sim.wall.collapse()
	check(forge.finish_battle(sim, [zone, tower]) == [ballista] and tower.defenses.is_empty() and forge.defenses == [whole], "밑의 성벽 칸이 무너지면 시설을 잃음")
