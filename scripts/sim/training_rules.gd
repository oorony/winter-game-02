class_name TrainingRules
extends Resource
## 훈련소 계산에 쓰는 숫자. 값은 data/training.tres에서 바꾼다. 규칙은 docs/training.md

## 인구를 훈련해 만들 수 있는 병종
@export var kinds: Array[UnitData] = []
## 하루에 훈련할 수 있는 수. 정예는 차지하는 자리만큼(4명)으로 센다
@export var daily_limit: int = 1

@export_group("드는 것")
## 금화 1로 하루에 병사로 만들 수 있는 인구. 4면 1~4명은 금화 1, 5~8명은 2
@export var recruits_per_gold: int = 1
## 다시 훈련하는 유닛이 그날 더 먹는 식량
@export var extra_food: int = 0

@export_group("경험치")
## 1레벨이 하루 훈련으로 얻는 양
@export var train_exp: float = 0.0
## 레벨이 하나 높을 때마다 얻는 양에 곱하는 값
@export var level_rate: float = 1.0

@export_group("교관")
@export var max_teachers: int = 0
## 교관 한 명이 늘려 주는 경험치의 비율. 0.1 = 10%. 여러 명이면 더한다
@export var normal_teacher: float = 0.0
@export var elite_teacher: float = 0.0
## 교관의 레벨이 1보다 하나 높을 때마다 더 늘어나는 비율
@export var teacher_level: float = 0.0

@export_group("부상")
## 다시 훈련하는 유닛이 하루에 다칠 확률과, 다쳤을 때 줄어드는 체력 (최대 체력의 비율)
@export_range(0.0, 1.0) var hurt_chance: float = 0.0
@export_range(0.0, 1.0) var hurt_share: float = 0.0


## 하루에 인구 count명을 병사로 만드는 금화
func gold_for(count: int) -> int:
	return ceili(float(count) / recruits_per_gold)


func exp_for(level: int) -> float:
	return train_exp * pow(level_rate, level - 1)


func bonus_of(teacher: Soldier) -> float:
	return (elite_teacher if teacher.unit.is_elite else normal_teacher) + teacher_level * (teacher.level - 1)
