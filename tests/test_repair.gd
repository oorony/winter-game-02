extends TestCase
## 성벽 피해가 이어지고 수리하기 (이슈 #49)

const CONFIG: BattleConfig = preload("res://data/battle.tres")
const RULES: RepairRules = preload("res://data/repair.tres")
const RANGED: UnitData = preload("res://data/units/ranged.tres")
const WHOLE: BattleWall.State = BattleWall.State.WHOLE
const BROKEN: BattleWall.State = BattleWall.State.BROKEN
const COLLAPSED: BattleWall.State = BattleWall.State.COLLAPSED


## 0번은 금이 가고, 7~9번은 부서져 가운데(8번)가 무너진 성벽
func _hurt_wall() -> BattleWall:
	var wall: BattleWall = BattleWall.new(CONFIG)
	wall.damage(0, CONFIG.wall_cell_hp / 2.0)
	for cell: int in [7, 8, 9]:
		wall.damage(cell, INF)
	wall.collapse()
	return wall


func _wall_zone(cell: int) -> Zone:
	var zone: Zone = Zone.new()
	zone.rect = Rect2(Field.wall_cell_width() * cell, Field.WALL_Y - 40.0, Field.wall_cell_width(), 80.0)
	zone.add(RANGED)
	return zone


func test_damage_carries_over() -> void:
	var old: BattleWall = _hurt_wall()
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1, old)
	check(is_equal_approx(sim.wall.hp_ratio(0), 0.5) and sim.wall.state_of(7) == BROKEN and sim.wall.state_of(8) == COLLAPSED and sim.wall.state_of(1) == WHOLE, "앞 전투의 상태로 시작함")
	sim.step()
	check(sim.events.is_empty(), "이미 부서진 칸이 다시 부서졌다고 알리지 않음")
	sim.wall.damage(1, INF)
	check(old.state_of(1) == WHOLE, "전투 중의 피해가 넘겨준 성벽을 바꾸지 않음")
	sim.setup([], WaveData.new(), 1)
	check(sim.wall.hp_ratio(0) == 1.0 and sim.wall.state_of(8) == WHOLE, "넘기지 않으면 멀쩡하게 시작함")


func test_old_holes_count_for_collapse() -> void:
	var old: BattleWall = BattleWall.new(CONFIG)
	old.damage(0, INF)
	old.damage(1, INF)
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1, old)
	sim.wall.damage(2, INF)
	check(sim.wall.collapse() == [1], "앞 전투의 구멍까지 나란히 3칸이면 무너짐")


func test_no_one_stands_on_a_collapsed_cell() -> void:
	var sim: BattleSim = BattleSim.new()
	sim.setup([_wall_zone(7), _wall_zone(8)], WaveData.new(), 1, _hurt_wall())
	check(sim.units[0].on_wall and sim.units[0].position.y < Field.WALL_Y + CONFIG.wall_contact, "부서지기만 한 칸 위에는 설 수 있음")
	var below: BattleUnit = sim.units[1]
	check(not below.on_wall and below.position.y > Field.WALL_Y and below.home == below.position, "무너진 칸에 놓은 유닛은 아래에서 시작함")
	check(below.hp == RANGED.stats.max_hp, "떨어진 것이 아니므로 다치지 않음")


func test_repair_makes_it_whole() -> void:
	var wall: BattleWall = _hurt_wall()
	wall.repair(8)
	check(wall.state_of(8) == WHOLE and wall.hp_ratio(8) == 1.0, "무너진 칸이 멀쩡해짐")
	check(wall.state_of(7) == BROKEN and wall.state_of(9) == BROKEN and wall.hp_ratio(0) < 1.0, "다른 칸은 그대로")
	check(wall.damage(8, CONFIG.wall_cell_hp / 2.0).is_empty(), "고친 칸은 다시 버팀")
	for hit: float in [CONFIG.wall_cell_hp * CONFIG.gate_hp_rate / 2.0, INF]:
		wall.damage(5, hit)
		wall.repair(6)
		check([4, 5, 6].all(func(cell: int) -> bool: return wall.state_of(cell) == WHOLE and wall.hp_ratio(cell) == 1.0), "성문은 한 번에 모두 고쳐짐")


func test_worse_damage_costs_more() -> void:
	var wall: BattleWall = _hurt_wall()
	check(RULES.days_for(wall, 1) == 0 and RULES.gold_for(wall, 1) == 0, "멀쩡하면 고칠 것이 없음")
	check(RULES.gold_for(wall, 0) == ceili(RULES.cracked_gold / 2.0), "금이 간 만큼만 금화를 씀")
	var gold: Array = [0, 7, 8].map(func(cell: int) -> int: return RULES.gold_for(wall, cell))
	var days: Array = [0, 7, 8].map(func(cell: int) -> int: return RULES.days_for(wall, cell))
	check(0 < gold[0] and gold[0] < gold[1] and gold[1] < gold[2], "심하게 부서질수록 금화가 많이 듦")
	check(0 < days[0] and days[0] < days[1] and days[1] < days[2], "심하게 부서질수록 오래 걸림")
	wall.damage(4, INF)
	check(RULES.gold_for(wall, 6) == ceili(RULES.broken_gold * RULES.gate_gold_rate), "성문은 더 비쌈")


func test_repair_as_a_day_job() -> void:
	var state: RunState = RunState.new(load("res://data/run_rules.tres"), 500.0)
	state.begin_prep()
	var wall: BattleWall = _hurt_wall()
	var job: DayJob = DayJob.new("성벽 수리", RULES.days_for(wall, 7))
	job.finished.connect(wall.repair.bind(7))
	state.jobs.append(job)
	for i: int in RULES.broken_days - 1:
		state.end_day()
	check(wall.state_of(7) == BROKEN, "다 고치기 전에는 구멍인 채로")
	state.end_day()
	check(wall.state_of(7) == WHOLE, "정한 날이 지나면 고쳐짐")
