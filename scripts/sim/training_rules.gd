class_name TrainingRules
extends Resource
## 훈련소 계산에 쓰는 숫자. 값은 data/training.tres에서 바꾼다. 규칙은 docs/training.md

## 칸의 수. 한 칸에 한 명
@export var places: int = 1

@export_group("농부")
## 농부가 될 수 있는 병종
@export var kinds: Array[UnitData] = []
## 농부 한 명을 넣을 때 드는 금화와, 병사가 되기까지 걸리는 날
@export var farmer_gold: int = 0
@export var farmer_days: int = 1

@export_group("병사와 정예")
## 하루 훈련으로 얻는 경험치. 레벨과 상관없이 같다
@export var train_exp: float = 1.0
## 훈련이 끝나기 전에 웨이브에 나가면 받는 비율. 0.7 = 훈련으로 얻은 경험치의 70%
@export_range(0.0, 1.0) var battle_share: float = 1.0
