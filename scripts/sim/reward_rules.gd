class_name RewardRules
extends Resource
## 웨이브를 막으면 받는 보상의 숫자. 값은 data/rewards.tres에서 바꾼다.

## 적의 id -> 보상
@export var by_enemy: Dictionary[StringName, RewardData] = {}
## 웨이브마다 늘어나는 이주민의 비율. 0.2 = 처음의 20%씩
@export var people_growth: float = 0.0
## 이만큼의 웨이브를 막을 때마다 금화 보상이 1씩 늘어난다
@export var waves_per_gold: int = 1
## 보상으로 나올 수 있는 아이템
@export var items: Array[ItemData] = []
