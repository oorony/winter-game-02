extends TestCase
## 부서지는 성벽 (planning.md 5번). 숫자는 data/battle.tres에서 읽어서, 조정해도 규칙만 검사한다.

const CONFIG: BattleConfig = preload("res://data/battle.tres")
const MELEE: UnitData = preload("res://data/units/melee.tres")
const RANGED: UnitData = preload("res://data/units/ranged.tres")
const RAIDER: UnitData = preload("res://data/enemies/raider.tres")
const WALL_FRONT: float = Field.WALL_Y - 30.0


func _cell_center(cell: int) -> float:
	return Field.wall_cell_width() * (cell + 0.5)


## 성벽 한 칸에 유닛을 세운다.
func _wall_zone(cell: int, unit: UnitData, count: int) -> Zone:
	var zone: Zone = Zone.new()
	zone.rect = Rect2(Field.wall_cell_width() * cell, Field.WALL_Y - 40.0, Field.wall_cell_width(), 80.0)
	for i: int in count:
		zone.add(unit)
	return zone


## 적 한 명이 원하는 자리에 있는 전투. 공격하지 않는 아군만 둔다.
func _sim(zones: Array[Zone], enemy_spot: Vector2, random_seed: int = 1) -> BattleSim:
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy = RAIDER
	var wave: WaveData = WaveData.new()
	wave.entries = [entry]
	var sim: BattleSim = BattleSim.new()
	sim.setup(zones, wave, random_seed)
	sim.step()
	_enemy(sim).position = enemy_spot
	return sim


func _enemy(sim: BattleSim) -> BattleUnit:
	return sim.units.filter(func(unit: BattleUnit) -> bool: return unit.is_enemy)[0]


func _break(sim: BattleSim, cells: Array[int]) -> void:
	for cell: int in cells:
		sim.wall.damage(cell, INF)


func _cells(sim: BattleSim, type: StringName) -> Array:
	return sim.events.filter(func(event: Dictionary) -> bool: return event["type"] == type) \
		.map(func(event: Dictionary) -> int: return event["cell"])


## 공격하지 않는 유닛
func _harmless(unit: UnitData) -> UnitData:
	var copy: UnitData = unit.duplicate()
	copy.skills = []
	return copy


func test_normal_cell_breaks_alone() -> void:
	var wall: BattleWall = BattleWall.new(CONFIG)
	check(wall.damage(2, CONFIG.wall_cell_hp / 2.0).is_empty(), "체력이 남으면 안 부서짐")
	check_near(wall.hp_ratio(2), 0.5, 0.001, "남은 체력의 비율")
	check(wall.damage(2, CONFIG.wall_cell_hp / 2.0) == [2], "체력이 다하면 그 칸만 부서짐")
	check(wall.is_open(2) and not wall.is_open(1) and wall.hp_ratio(1) == 1.0, "옆 칸은 그대로")
	check(wall.damage(2, 1.0).is_empty(), "이미 부서진 칸은 다시 부서지지 않음")


func test_gate_cells_share_hp() -> void:
	var wall: BattleWall = BattleWall.new(CONFIG)
	for cell: int in [4, 5]:
		check(wall.damage(cell, CONFIG.wall_cell_hp * 0.7).is_empty(), "성문은 일반 칸보다 튼튼함")
	check_near(wall.hp_ratio(6), wall.hp_ratio(4), 0.001, "세 칸의 체력이 같음")
	check(wall.damage(6, CONFIG.wall_cell_hp * (CONFIG.gate_hp_rate - 1.4) + 1.0) == [4, 5, 6], "세 칸이 한꺼번에 부서짐")


func test_middle_of_three_broken_cells_collapses() -> void:
	var wall: BattleWall = BattleWall.new(CONFIG)
	wall.damage(0, INF)
	wall.damage(1, INF)
	check(wall.collapse().is_empty(), "나란히 2칸으로는 안 무너짐")
	wall.damage(2, INF)
	check(wall.collapse() == [1] and wall.state_of(1) == BattleWall.State.COLLAPSED, "3칸이면 가운데가 무너짐")
	check(wall.state_of(0) == BattleWall.State.BROKEN and wall.state_of(2) == BattleWall.State.BROKEN, "양옆은 구멍만")
	check(wall.collapse().is_empty(), "한 번만 무너짐")


func test_broken_gate_counts_but_never_collapses() -> void:
	var wall: BattleWall = BattleWall.new(CONFIG)
	wall.damage(4, INF)
	check(wall.collapse().is_empty(), "성문만 부서지면 아무 데도 안 무너짐")
	wall.damage(2, INF)
	wall.damage(3, INF)
	check(wall.collapse() == [3], "성문 옆 칸은 무너짐")


func test_enemy_attacks_wall_not_units_on_it() -> void:
	var sim: BattleSim = _sim([_wall_zone(2, _harmless(MELEE), 8)], Vector2(_cell_center(2), WALL_FRONT))
	for i: int in 40:
		sim.step()
	check(sim.wall.hp_ratio(2) < 1.0 and sim.wall.hp_ratio(1) == 1.0, "앞에 있는 칸을 공격")
	check(sim.units.all(func(unit: BattleUnit) -> bool: return unit.hp == unit.data.stats.max_hp), "성벽 위 유닛은 안 다침")


func test_wall_breaks_and_enemy_comes_in() -> void:
	var sim: BattleSim = _sim([], Vector2(_cell_center(8), WALL_FRONT))
	var broken: Array = []
	while _enemy(sim).position.y <= Field.WALL_Y and sim.result == Combat.Result.RUNNING:
		sim.step()
		broken.append_array(_cells(sim, &"wall_break"))
	check(broken == [8], "wall_break 이벤트가 한 번")
	check(BattleWall.cell_at(_enemy(sim).position.x) == 8, "부순 구멍으로 들어옴")


func test_enemy_uses_nearby_hole() -> void:
	# 2번 칸에 난 구멍까지의 거리
	for distance: float in [RAIDER.hole_sight - 5.0, RAIDER.hole_sight + 5.0]:
		var hole: float = Field.wall_cell_width() * 2.0 + CONFIG.gap_margin
		var sim: BattleSim = _sim([], Vector2(hole - distance, WALL_FRONT))
		_break(sim, [2])
		sim.step()
		check((sim.wall.hp_ratio(1) == 1.0) == (distance < RAIDER.hole_sight), "구멍이 가까우면 그리로 가고 멀면 앞을 부숨 (거리 %d)" % distance)


func test_enemy_at_edge_of_open_cell_gets_in() -> void:
	var sim: BattleSim = _sim([], Vector2(Field.wall_cell_width() * 2.0 + 1.0, WALL_FRONT))
	_enemy(sim).data = RAIDER.duplicate()
	_enemy(sim).data.hole_sight = 0.0
	_break(sim, [2])
	for i: int in 200:
		sim.step()
	check(_enemy(sim).position.y > Field.WALL_Y, "부서진 칸의 가장자리에 서 있어도 들어옴")


## 성벽을 지나는 데 걸린 step 수
func _steps_to_cross(cell: int) -> int:
	var sim: BattleSim = _sim([], Vector2(_cell_center(cell), WALL_FRONT))
	_break(sim, [cell])
	var steps: int = 0
	while _enemy(sim).position.y < Field.WALL_Y + CONFIG.wall_contact_inside and steps < 1000:
		sim.step()
		steps += 1
	return steps


func test_hole_is_slow_but_broken_gate_is_not() -> void:
	var normal: float = (CONFIG.wall_contact + CONFIG.wall_contact_inside) / (RAIDER.stats.move_speed * BattleSim.TICK)
	check(absf(_steps_to_cross(5) - normal) <= 2.0, "부서진 성문은 제 빠르기로 지나감")
	check(absf(_steps_to_cross(1) - normal / CONFIG.hole_speed_rate) <= 4.0, "구멍은 느리게 지나감")


func test_allies_pass_whole_gate() -> void:
	var gate: Zone = Zone.new()
	gate.kind = Combat.ZoneKind.GATE
	gate.rect = Rect2(560.0, 800.0, 480.0, 80.0)
	gate.add(MELEE)
	var sim: BattleSim = _sim([gate], Vector2(800.0, 1050.0))
	for i: int in 100:
		_enemy(sim).position = Vector2(800.0, 1050.0)
		sim.step()
	check(sim.units[0].position.y > Field.WALL_Y and not sim.wall.is_open(5), "아군은 멀쩡한 성문을 지나감")


## 1번 칸을 무너뜨린 직후의 전투. 1번 칸 유닛들의 체력은 hp_ratio만큼 남아 있다.
func _collapse(hp_ratio: float, random_seed: int) -> BattleSim:
	var sim: BattleSim = _sim([_wall_zone(1, _harmless(RANGED), 8), _wall_zone(2, _harmless(RANGED), 1)], Vector2(1500.0, 200.0), random_seed)
	for unit: BattleUnit in sim.units:
		unit.hp = unit.data.stats.max_hp * hp_ratio
	_break(sim, [0, 1, 2])
	sim.step()
	return sim


func test_units_fall_when_cell_collapses() -> void:
	var died: int = 0
	var fallen: int = 0
	for random_seed: int in 50:
		var sim: BattleSim = _collapse(1.0, random_seed)
		if random_seed == 0:
			check(_cells(sim, &"wall_collapse") == [1], "wall_collapse 이벤트")
			check(sim.units.any(func(unit: BattleUnit) -> bool: return unit.on_wall and unit.uid == 9), "부서지기만 한 옆 칸 유닛은 그대로")
		var survivors: Array[BattleUnit] = sim.units.filter(func(unit: BattleUnit) -> bool: return unit.uid <= 8)
		died += 8 - survivors.size()
		for unit: BattleUnit in survivors:
			var ratio: float = unit.hp / unit.data.stats.max_hp
			if not unit.on_wall and unit.position.y > Field.WALL_Y and ratio >= CONFIG.fall_hp_min and ratio <= CONFIG.fall_hp_max:
				fallen += 1
	check(died + fallen == 400, "죽거나, 크게 다쳐 성벽 안쪽 아래로 떨어짐")
	check_near(died / 400.0, CONFIG.fall_death_chance, 0.05, "정해진 확률만큼 죽음")


func test_hurt_units_die_when_cell_collapses() -> void:
	var sim: BattleSim = _collapse(CONFIG.fall_death_hp, 1)
	check(sim.units.all(func(unit: BattleUnit) -> bool: return unit.uid > 8), "체력이 절반 이하면 모두 죽음")


func test_enemy_attacks_fallen_unit() -> void:
	var sim: BattleSim = _collapse(1.0, 1)
	var fallen: BattleUnit = sim.units.filter(func(unit: BattleUnit) -> bool: return not unit.is_enemy and not unit.on_wall)[0]
	_enemy(sim).position = fallen.position
	var before: float = fallen.hp
	sim.step()
	check(fallen.hp < before, "떨어진 유닛은 공격받음")


func test_collapse_is_same_for_same_seed() -> void:
	var results: Array = [3, 3, 4].map(func(random_seed: int) -> Array:
		return _collapse(1.0, random_seed).units.map(func(unit: BattleUnit) -> float: return unit.hp))
	check(results[0] == results[1] and results[0] != results[2], "같은 seed면 누가 얼마나 다치는지도 같음")


## 이슈 #249: 막는 두께가 그림의 성벽과 맞는지
func test_enemies_turn_only_after_leaving_the_picture_of_the_wall() -> void:
	var foot: float = float(TownLayout.data["front_wall"]["base"]) * Town.DOT
	check(FieldSpot.of(Vector2(0.0, Field.WALL_Y + CONFIG.wall_contact_inside)).y > foot, "막는 두께가 그림의 성벽 밑까지")
	# 왕의 건물에서 먼 구멍이라 나오자마자 옆으로 가고 싶어 한다
	var sim: BattleSim = _sim([], Vector2(_cell_center(0), WALL_FRONT))
	_break(sim, [0])
	var enemy: BattleUnit = _enemy(sim)
	var door: float = enemy.position.x
	while is_equal_approx(enemy.position.x, door) and sim.result == Combat.Result.RUNNING:
		sim.step()
	check(FieldSpot.of(enemy.position).y > foot, "성벽 그림을 벗어난 뒤에 옆으로 감")


func test_crossing_a_hole_takes_about_as_long_as_before() -> void:
	# 두께가 60이고 빠르기가 0.3배일 때
	var before: float = 60.0 / 0.3
	check_near((CONFIG.wall_contact + CONFIG.wall_contact_inside) / CONFIG.hole_speed_rate, before, 5.0, "구멍을 지나는 시간은 그대로")
