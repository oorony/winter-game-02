class_name RewardRules
extends Resource
## 웨이브를 막으면 받는 보상의 숫자. 값은 data/rewards.tres에서 바꾼다.

## 적의 id -> 보상
@export var by_enemy: Dictionary[StringName, RewardData] = {}
## 웨이브마다 늘어나는 금화와 이주민의 비율. 0.2 = 처음의 20%씩
@export var growth: float = 0.0
## 보상으로 나올 수 있는 아이템
@export var items: Array[ItemData] = []
