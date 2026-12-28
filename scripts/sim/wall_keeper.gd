class_name WallKeeper
extends RefCounted
## 웨이브 사이에 성벽을 이어 주고 수리를 맡는다. 화면은 없다.
## 한 곳에 건설소 사람 한 명이 붙는다. 쉬는 사람과 금화나 재료가 있으면 여러 곳을 함께 고친다.

## 지금 성벽. 전투를 시작할 때 BattleSim.setup()에 넘긴다
var wall: BattleWall
var rules: RepairRules
## 고치는 중인 칸. 성문은 언제나 첫 칸 번호다
var repairing: Array[int] = []


func _init(new_rules: RepairRules, battle: BattleConfig) -> void:
	rules = new_rules
	wall = BattleWall.new(battle)


## 웨이브를 막은 뒤 부른다. 하던 수리는 이어지고, 다 되면 새로 다친 것까지 고친다.
func after_battle(battle_wall: BattleWall) -> void:
	wall = battle_wall.copy()


## 수리하느라 바쁜 사람 수. 건설도 같은 사람들이 하므로, 쉬는 사람을 셀 때 뺀다
func busy_workers() -> int:
	return repairing.size()


## 새로 고칠 수 있는 칸. 고치는 중인 칸은 빠지고, 성문은 첫 칸만 들어 있다
func damaged_cells() -> Array[int]:
	var cells: Array[int] = []
	for cell: int in Field.WALL_CELLS:
		if _first_cell(cell) == cell and _needs_repair(cell):
			cells.append(cell)
	return cells


## idle_workers는 건설소 사람 가운데 지금 아무 일도 하지 않는 사람 수
func can_repair(cell: int, idle_workers: int, gold: int) -> bool:
	return idle_workers > 0 and _needs_repair(cell) and gold >= rules.gold_for(wall, cell)


## 금화 대신 나무와 돌로 고칠 수 있는지
func can_repair_with_goods(cell: int, idle_workers: int, village: Village) -> bool:
	return idle_workers > 0 and _needs_repair(cell) and village.goods() >= rules.goods_for(wall, cell)


## 금화나 재료를 쓰고 수리를 시작한다. 돌려준 일을 RunState.jobs에 넣는다. 시작할 수 없으면 아무것도 바꾸지 않고 null.
func start_repair(cell: int, idle_workers: int, village: Village, with_goods: bool = false) -> DayJob:
	if not (can_repair_with_goods(cell, idle_workers, village) if with_goods else can_repair(cell, idle_workers, village.gold)):
		return null
	var first: int = _first_cell(cell)
	var job: DayJob = DayJob.new("성문 수리" if Field.is_gate_cell(cell) else "성벽 수리", rules.days_for(wall, cell), DayJob.Kind.REPAIR, first)
	job.finished.connect(_finish.bind(first))
	repairing.append(first)
	if with_goods:
		village.spend_goods(rules.goods_for(wall, cell))
	else:
		village.gold -= rules.gold_for(wall, cell)
	village.changed.emit()
	return job


## 시작할 때의 성벽이 아니라 지금 성벽을 고친다. 수리하는 동안 웨이브가 지나갈 수 있기 때문이다.
func _finish(cell: int) -> void:
	wall.repair(cell)
	repairing.erase(cell)


func _needs_repair(cell: int) -> bool:
	return _first_cell(cell) not in repairing and rules.days_for(wall, cell) > 0


func _first_cell(cell: int) -> int:
	return Field.GATE_FIRST_CELL if Field.is_gate_cell(cell) else cell
