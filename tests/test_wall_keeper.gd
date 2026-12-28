extends TestCase
## 웨이브 사이의 성벽 수리 (이슈 #49): 한 곳에 건설소 사람 한 명, 금화, 여러 곳을 함께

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


func test_lists_damaged_cells_once() -> void:
	check(_keeper([]).damaged_cells().is_empty(), "멀쩡하면 고칠 곳이 없음")
	check(_keeper([1, 5, 9]).damaged_cells() == [1, 4, 9], "성문 3칸은 한 곳으로 셈")


func test_worse_damage_takes_longer() -> void:
	check(0 < RULES.cracked_days and RULES.cracked_days < RULES.broken_days and RULES.broken_days < RULES.collapsed_days, "많이 상할수록 오래 걸림")


func test_one_worker_for_each_place() -> void:
	var keeper: WallKeeper = _keeper([1, 2, 5])
	var state: RunState = RunState.new(load("res://data/run_rules.tres"), 500.0, 1, VILLAGE)
	state.begin_prep()
	var gold: int = state.village.gold
	var carpenters: int = 2
	for cell: int in [1, 2]:
		state.jobs.append(keeper.start_repair(cell, carpenters - keeper.busy_workers(), state.village))
	check(keeper.busy_workers() == 2 and state.village.gold == gold - RULES.broken_gold * 2, "두 명이 두 곳을 함께 고치고 금화를 곳마다 씀")
	check(keeper.start_repair(5, carpenters - keeper.busy_workers(), state.village) == null and state.village.gold == gold - RULES.broken_gold * 2, "쉬는 사람이 없으면 시작하지 못하고 금화도 그대로")
	check(keeper.damaged_cells() == [4], "고치는 중인 칸은 고를 수 없음")
	for i: int in RULES.broken_days - 1:
		state.end_day()
	check(keeper.wall.state_of(1) == BROKEN, "다 될 때까지는 구멍인 채로")
	state.end_day()
	check(keeper.wall.state_of(1) == WHOLE and keeper.wall.state_of(2) == WHOLE and keeper.wall.state_of(5) == BROKEN, "맡은 칸만 같은 날 고쳐짐")
	check(keeper.busy_workers() == 0 and keeper.can_repair(5, carpenters, 1000), "끝나면 다른 곳을 고칠 수 있음")


func test_cannot_start_without_reason() -> void:
	var keeper: WallKeeper = _keeper([1, 5])
	var village: Village = Village.new(VILLAGE)
	check(keeper.start_repair(0, 4, village) == null, "멀쩡한 칸은 못 고침")
	village.gold = RULES.broken_gold - 1
	check(keeper.start_repair(1, 4, village) == null and village.gold == RULES.broken_gold - 1 and keeper.busy_workers() == 0, "금화가 모자라면 못 고침")
	village.gold = 1000
	check(keeper.start_repair(4, 4, village) != null and keeper.start_repair(6, 4, village) == null and keeper.busy_workers() == 1, "성문은 3칸이 한 곳이라 두 번 시작하지 못함")


func test_wood_and_stone_instead_of_gold() -> void:
	var keeper: WallKeeper = _keeper([1, 2])
	var village: Village = Village.new(VILLAGE)
	village.gold = 0
	village.wood = 3
	village.stone = 0
	var cost: int = RULES.goods_for(keeper.wall, 1)
	check(cost == RULES.broken_gold * RULES.goods_per_gold and cost == 2, "부서진 칸은 금화 2 대신 재료 2 (docs/gold.md)")
	check(keeper.start_repair(1, 4, village) == null, "금화가 없으면 금화로는 못 고침")
	check(keeper.start_repair(1, 0, village, true) == null and village.goods() == 3, "재료가 있어도 쉬는 사람이 있어야 함")
	check(keeper.start_repair(1, 4, village, true) != null and village.goods() == 3 - cost and village.gold == 0, "한 가지만 있어도 재료로 고치고 금화는 그대로")
	check(keeper.start_repair(2, 3, village, true) == null and village.goods() == 3 - cost and keeper.busy_workers() == 1, "재료가 모자라면 못 고침")


func test_spends_what_there_is_more_of() -> void:
	var village: Village = Village.new(VILLAGE)
	village.wood = 5
	village.stone = 2
	village.spend_goods(4)
	check(village.wood == 1 and village.stone == 2, "많은 쪽부터 써서 고르게 남음")


func test_repair_goes_on_through_a_wave() -> void:
	var keeper: WallKeeper = _keeper([5])
	var job: DayJob = keeper.start_repair(6, 1, Village.new(VILLAGE))
	check(job != null and keeper.repairing == [Field.GATE_FIRST_CELL] and job.title == "성문 수리", "성문은 어느 칸을 골라도 같은 곳")
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1, keeper.wall)
	check(sim.wall.state_of(5) == BROKEN, "못 고친 칸은 구멍인 채로 웨이브 시작")
	sim.wall.damage(0, INF)
	keeper.after_battle(sim.wall)
	job.finished.emit()
	check([4, 5, 6].all(func(cell: int) -> bool: return keeper.wall.state_of(cell) == WHOLE), "웨이브가 지나도 지금 성벽을 고침")
	check(keeper.wall.state_of(0) == BROKEN, "새로 부서진 곳은 그대로")
