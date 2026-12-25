class_name RunRules
extends Resource
## 한 판의 흐름에 쓰는 숫자. 값은 data/run_rules.tres에서 바꾼다.

@export_group("아군")
@export var melee: UnitData
@export var ranged: UnitData
@export var start_melee: int = 0
@export var start_ranged: int = 0
## 웨이브를 막을 때마다 새로 오는 일반 유닛. 버전 2에서 훈련이 생기면 없앤다
@export var reinforce_melee: int = 0
@export var reinforce_ranged: int = 0

@export_group("적")
@export var enemy: UnitData
@export var first_count: int = 1
## 웨이브마다 늘어나는 적의 수
@export var count_growth: int = 0
## 적이 너무 많아져 느려지지 않게 막는 수. 그 뒤로는 체력과 공격력만 늘어난다
@export var max_count: int = 1
## 웨이브마다 늘어나는 체력과 공격력의 비율. 0.05 = 처음의 5%씩
@export var power_growth: float = 0.0
@export var spawn_interval: float = 0.5

@export_group("강한 적")
## 이 웨이브마다 강한 적이 나온다
@export var boss_every: int = 5
@export var boss_hp_rate: float = 1.0
@export var boss_ad_rate: float = 1.0
