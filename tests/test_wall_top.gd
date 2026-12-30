extends TestCase
## 성벽 위에서도 움직이며 싸우기 (이슈 #299, docs/combat.md 4번)

const GARGOYLE: UnitData = preload("res://data/enemies/gargoyle.tres")
const MELEE: UnitData = preload("res://data/units/melee.tres")
const RANGED: UnitData = preload("res://data/units/ranged.tres")
const BALLISTA: DefenseData = preload("res://data/defenses/ballista.tres")
const AIR: Combat.Place = Combat.Place.AIR
const WALL: Combat.Place = Combat.Place.WALL


func _sim() -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": GARGOYLE, "order": 0})
	return sim


func _on_wall(sim: BattleSim, unit: UnitData, x: float, y: float = 0.0) -> BattleUnit:
	var one: BattleUnit = sim._add_unit(_tough(unit), unit == GARGOYLE, Vector2(x, Field.WALL_Y + y))
	one.place = WALL
	return one


func _tough(unit: UnitData) -> UnitData:
	var copy: UnitData = unit.duplicate()
	copy.stats = unit.stats.duplicate()
	copy.stats.max_hp = 100000.0
	return copy


func _run(sim: BattleSim, seconds: float) -> void:
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()


func test_melee_goes_to_the_gargoyle_and_comes_back() -> void:
	var sim: BattleSim = _sim()
	var guard: BattleUnit = _on_wall(sim, MELEE, 400.0, -20.0)
	# 사이에 선 우리 궁수들을 지나간다
	var archers: Array[BattleUnit] = []
	for x: float in [450.0, 490.0]:
		for y: float in [-20.0, 20.0]:
			archers.append(_on_wall(sim, RANGED, x, y))
			archers[-1].data.hits = 0
			archers[-1].data.hits_from_wall = 0
	var gargoyle: BattleUnit = _on_wall(sim, GARGOYLE, 560.0)
	gargoyle.data.stats.move_speed = 0.0
	_run(sim, 6.0)
	check(gargoyle.hp < gargoyle.start_hp and guard.position.x > 500.0 and guard.on_wall, "성벽 위를 걸어가 가고일을 때림 (%.0f)" % guard.position.x)
	check(archers.all(func(archer: BattleUnit) -> bool: return archer.position == archer.home), "지나가는 동안 궁수는 제자리에 있음")
	gargoyle.hp = 0.0
	_run(sim, 6.0)
	check(guard.position == guard.home and guard.on_wall, "끝나면 제자리로 돌아옴")


func test_soldiers_are_not_lured_away() -> void:
	var sim: BattleSim = _sim()
	var guard: BattleUnit = _on_wall(sim, MELEE, 200.0)
	var gargoyle: BattleUnit = _on_wall(sim, GARGOYLE, 420.0)
	gargoyle.data.hits = 0
	gargoyle.data.behavior = null
	for i: int in 400:
		sim.step()
		gargoyle.place = WALL
		gargoyle.position = Vector2(420.0 + i, Field.WALL_Y)
	check(guard.position == guard.home, "제자리에서 멀어진 적은 더 쫓지 않고 돌아옴 (%.0f)" % guard.position.x)
	var shooter: BattleUnit = _on_wall(sim, RANGED, 900.0)
	_on_wall(sim, GARGOYLE, 1050.0).data.stats.move_speed = 0.0
	_run(sim, 3.0)
	check(shooter.position == shooter.home, "원거리는 제자리에서 쏨")


func test_the_gargoyle_hunts_along_the_wall() -> void:
	var sim: BattleSim = _sim()
	var near: BattleUnit = _on_wall(sim, RANGED, 300.0)
	var far: BattleUnit = _on_wall(sim, RANGED, 480.0)
	var gargoyle: BattleUnit = sim._add_unit(_tough(GARGOYLE), true, Vector2(300.0, 900.0))
	_run(sim, 4.0)
	check(gargoyle.on_wall and near.hp < near.start_hp and far.hp == far.start_hp, "가까운 병사부터 싸움")
	near.hp = 0.0
	_run(sim, 6.0)
	check(gargoyle.on_wall and gargoyle.position.x > 400.0 and far.hp < far.start_hp, "쓰러뜨리면 성벽 위를 걸어 다음 병사에게 감")
	far.hp = 0.0
	_run(sim, 0.2)
	check(gargoyle.place == AIR, "더 싸울 상대가 없으면 날아감")


func test_a_fallen_cell_cannot_be_crossed() -> void:
	var sim: BattleSim = _sim()
	var width: float = Field.wall_cell_width()
	var guard: BattleUnit = _on_wall(sim, MELEE, width * 1.9)
	var archer: BattleUnit = _on_wall(sim, RANGED, width * 1.8)
	archer.data.hits = 0
	archer.data.hits_from_wall = 0
	# 셋이 나란히 부서지면 가운데가 무너진다
	for cell: int in [1, 2, 3]:
		sim.wall.damage(cell, INF)
	sim.wall.collapse()
	check(range(5).map(func(cell: int) -> bool: return sim.wall.state_of(cell) == BattleWall.State.COLLAPSED) == [false, false, true, false, false], "사이의 칸이 무너짐")
	var gargoyle: BattleUnit = _on_wall(sim, GARGOYLE, width * 3.1)
	guard.data.notice_range = 1000.0
	gargoyle.data.behavior = null
	_run(sim, 4.0)
	check(guard.position == guard.home and guard.on_wall, "무너진 칸 건너편의 적에게는 가지 않음")
	# 가고일에게 밀리지 않게 치우고 본다
	gargoyle.hp = 0.0
	archer.position.x = width * 3.5
	_run(sim, 3.0)
	check(is_equal_approx(archer.position.x, width * 3.5), "제자리가 건너편이면 그 자리에 남음")


func test_the_crew_stays_on_its_defense() -> void:
	var sim: BattleSim = BattleSim.new()
	var zone: Zone = Zone.new()
	zone.rect = Rect2(Field.wall_cell_width() * 5.0, 960.0, Field.wall_cell_width(), 80.0)
	var ballista: Defense = Defense.new(BALLISTA)
	ballista.board(MELEE)
	zone.place_defense(ballista, Vector2i.ZERO)
	sim.setup([zone], WaveData.new(), 1)
	sim._spawns.append({"time": 10000.0, "enemy": GARGOYLE, "order": 0})
	var crew: BattleUnit = sim.crews[ballista]
	var gargoyle: BattleUnit = _on_wall(sim, GARGOYLE, crew.position.x + 100.0)
	_run(sim, 4.0)
	check(crew.position == crew.home and sim.defenses[0].hp < sim.defenses[0].start_hp, "탄 병사는 내려오지 않고, 가고일은 시설까지 와서 침")
	check(gargoyle.position.distance_to(crew.position) > gargoyle.data.body_radius, "시설과 겹치지 않음")
