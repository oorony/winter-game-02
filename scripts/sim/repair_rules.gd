class_name RepairRules
extends Resource
## 성벽 한 칸을 고치는 데 드는 날과 금화. 값은 data/repair.tres에서 바꾼다. 성문은 3칸을 한 번에 고친다.

## 정한 날 안에 고치는 데 필요한 사람. 모자라면 그만큼 오래 걸린다
@export var full_crew: int = 1

@export_group("금이 간 칸")
@export var cracked_days: int = 1
## 체력을 거의 다 잃었을 때의 금화. 덜 다쳤으면 비율대로 줄어든다
@export var cracked_gold: int = 0

@export_group("부서진 칸")
@export var broken_days: int = 1
@export var broken_gold: int = 0

@export_group("무너진 칸")
@export var collapsed_days: int = 1
@export var collapsed_gold: int = 0

@export_group("성문")
## 성문을 고치는 금화의 배율. 날은 그대로다
@export var gate_gold_rate: float = 1.0


## 사람이 다 찼을 때 고치는 데 걸리는 날. 멀쩡하면 0
func days_for(wall: BattleWall, cell: int) -> int:
	match wall.state_of(cell):
		BattleWall.State.BROKEN:
			return broken_days
		BattleWall.State.COLLAPSED:
			return collapsed_days
	return cracked_days if wall.hp_ratio(cell) < 1.0 else 0


## 고치는 데 드는 금화. 멀쩡하면 0
func gold_for(wall: BattleWall, cell: int) -> int:
	var gold: float = cracked_gold * (1.0 - wall.hp_ratio(cell))
	match wall.state_of(cell):
		BattleWall.State.BROKEN:
			gold = broken_gold
		BattleWall.State.COLLAPSED:
			gold = collapsed_gold
	return ceili(gold * (gate_gold_rate if Field.is_gate_cell(cell) else 1.0))
