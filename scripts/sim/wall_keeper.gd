class_name WallKeeper
extends RefCounted
## 웨이브 사이에 성벽을 이어 주고 수리를 맡는다. 화면은 없다.
## 목공소 사람들은 한 번에 한 곳만 고친다. 그래서 어느 칸부터 고칠지 골라야 한다.

## 지금 성벽. 전투를 시작할 때 BattleSim.setup()에 넘긴다
var wall: BattleWall
var rules: RepairRules
## 고치는 중인 칸. 없으면 -1. 성문은 언제나 첫 칸 번호다
var repairing: int = -1


func _init(new_rules: RepairRules, battle: BattleConfig) -> void:
	rules = new_rules
	wall = BattleWall.new(battle)


## 웨이브를 막은 뒤 부른다. 하던 수리는 이어지고, 다 되면 새로 다친 것까지 고친다.
func after_battle(battle_wall: BattleWall) -> void:
	wall = battle_wall.copy()


## 고칠 수 있는 칸. 성문은 첫 칸만 들어 있다
func damaged_cells() -> Array[int]:
	var cells: Array[int] = []
	for cell: int in Field.WALL_CELLS:
		if _first_cell(cell) == cell and rules.days_for(wall, cell) > 0:
			cells.append(cell)
	return cells


## 이 인원으로 고치는 데 걸리는 날. 사람이 적을수록 오래 걸린다. 멀쩡하거나 사람이 없으면 0
func days_for(cell: int, workers: int) -> int:
	if workers <= 0:
		return 0
	return ceili(float(rules.days_for(wall, cell) * rules.full_crew) / mini(workers, rules.full_crew))


func can_repair(cell: int, workers: int, gold: int) -> bool:
	return repairing < 0 and days_for(cell, workers) > 0 and gold >= rules.gold_for(wall, cell)


## 금화를 쓰고 수리를 시작한다. 돌려준 일을 RunState.jobs에 넣는다. 시작할 수 없으면 아무것도 바꾸지 않고 null.
func start_repair(cell: int, workers: int, village: Village) -> DayJob:
	if not can_repair(cell, workers, village.gold):
		return null
	var job: DayJob = DayJob.new("성문 수리" if Field.is_gate_cell(cell) else "성벽 수리", days_for(cell, workers))
	job.finished.connect(_finish)
	repairing = _first_cell(cell)
	village.gold -= rules.gold_for(wall, cell)
	village.changed.emit()
	return job


## 시작할 때의 성벽이 아니라 지금 성벽을 고친다. 수리하는 동안 웨이브가 지나갈 수 있기 때문이다.
func _finish() -> void:
	wall.repair(repairing)
	repairing = -1


func _first_cell(cell: int) -> int:
	return Field.GATE_FIRST_CELL if Field.is_gate_cell(cell) else cell
