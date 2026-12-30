class_name RepairRules
extends Resource
## 성벽 한 칸을 고치는 데 드는 날과 금화, 또는 재료. 값은 data/repair.tres에서 바꾼다. 성문은 3칸을 한 번에 고친다.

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

@export_group("방어시설")
@export var defense_days: int = 1

@export_group("재료로 고치기")
## 금화 1 대신 드는 나무와 돌의 수. 둘을 어떻게 섞어도 된다
@export var goods_per_gold: int = 1


## 한 명이 고치는 데 걸리는 날. 멀쩡하면 0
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


## 금화 대신 낼 때 드는 나무와 돌을 더한 수
func goods_for(wall: BattleWall, cell: int) -> int:
	return gold_for(wall, cell) * goods_per_gold


## 방어시설을 고치는 데 드는 금화. 만들 때 든 금화에 잃은 체력의 비율을 곱한다. 멀쩡하면 0
func defense_gold_for(defense: Defense) -> int:
	return ceili(defense.data.gold * (1.0 - defense.hp / defense.data.max_hp))


## 금화 대신 낼 때 드는 나무와 돌을 더한 수
func defense_goods_for(defense: Defense) -> int:
	return defense_gold_for(defense) * goods_per_gold
