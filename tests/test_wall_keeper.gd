extends TestCase
## 웨이브 사이의 성벽 수리 (이슈 #49): 목공소 인원, 금화, 한 번에 한 곳

const CONFIG: BattleConfig = preload("res://data/battle.tres")
const RULES: RepairRules = preload("res://data/repair.tres")
const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const WHOLE: BattleWall.State = BattleWall.State.WHOLE
const BROKEN: BattleWall.State = BattleWall.State.BROKEN


## broken 칸이 부서진 채 웨이브를 막은 뒤
func _keeper(broken: Array[int]) -> WallKeeper:
	var keeper: WallKeeper = WallKeeper.new(RULES, CONFIG)
	var battle_wall: BattleWall = keeper.wall.copy()
	for cell: int in broken:
		battle_wall.damage(cell, INF)
	keeper.after_battle(battle_wall)
	return keeper


func test_full_crew_matches_the_building() -> void:
	check(RULES.full_crew == VILLAGE.workers_per_building, "목공소가 다 차면 정한 날에 고침")


func test_lists_damaged_cells_once() -> void:
	check(_keeper([]).damaged_cells().is_empty(), "멀쩡하면 고칠 곳이 없음")
	check(_keeper([1, 5, 9]).damaged_cells() == [1, 4, 9], "성문 3칸은 한 곳으로 셈")


func test_fewer_workers_take_longer() -> void:
	var keeper: WallKeeper = _keeper([1])
	check(keeper.days_for(1, RULES.full_crew) == RULES.broken_days, "다 차면 정한 날")
	check(keeper.days_for(1, 1) == RULES.broken_days * RULES.full_crew, "혼자면 그만큼 오래")
	check(keeper.days_for(1, RULES.full_crew + 3) == RULES.broken_days, "더 많아도 빨라지지는 않음")
	check(not keeper.can_repair(1, 0, 1000), "사람이 없으면 못 고침")


func test_repair_costs_gold_and_takes_days() -> void:
	var keeper: WallKeeper = _keeper([1, 2])
	var state: RunState = RunState.new(load("res://data/run_rules.tres"), 500.0, 1, VILLAGE)
	state.begin_prep()
	var gold: int = state.village.gold
	state.jobs.append(keeper.start_repair(1, RULES.full_crew, state.village))
	check(state.village.gold == gold - RULES.broken_gold, "시작할 때 금화를 씀")
	check(keeper.repairing == 1 and keeper.start_repair(2, RULES.full_crew, state.village) == null and state.village.gold == gold - RULES.broken_gold, "고치는 동안 다른 곳은 못 고치고 금화도 그대로")
	for i: int in RULES.broken_days - 1:
		state.end_day()
	check(keeper.wall.state_of(1) == BROKEN, "다 될 때까지는 구멍인 채로")
	state.end_day()
	check(keeper.wall.state_of(1) == WHOLE and keeper.wall.state_of(2) == BROKEN, "고른 칸만 고쳐짐")
	check(keeper.repairing == -1 and keeper.can_repair(2, 1, 1000), "끝나면 다음 곳을 고칠 수 있음")


func test_cannot_start_without_reason() -> void:
	var keeper: WallKeeper = _keeper([1])
	var village: Village = Village.new(VILLAGE)
	check(keeper.start_repair(0, RULES.full_crew, village) == null, "멀쩡한 칸은 못 고침")
	village.gold = RULES.broken_gold - 1
	check(keeper.start_repair(1, RULES.full_crew, village) == null and village.gold == RULES.broken_gold - 1 and keeper.repairing == -1, "금화가 모자라면 못 고침")


func test_repair_goes_on_through_a_wave() -> void:
	var keeper: WallKeeper = _keeper([5])
	var job: DayJob = keeper.start_repair(6, 1, Village.new(VILLAGE))
	check(job != null and keeper.repairing == Field.GATE_FIRST_CELL and job.title == "성문 수리", "성문은 어느 칸을 골라도 같은 곳")
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1, keeper.wall)
	check(sim.wall.state_of(5) == BROKEN, "못 고친 칸은 구멍인 채로 웨이브 시작")
	sim.wall.damage(0, INF)
	keeper.after_battle(sim.wall)
	job.finished.emit()
	check([4, 5, 6].all(func(cell: int) -> bool: return keeper.wall.state_of(cell) == WHOLE), "웨이브가 지나도 지금 성벽을 고침")
	check(keeper.wall.state_of(0) == BROKEN, "새로 부서진 곳은 그대로")
