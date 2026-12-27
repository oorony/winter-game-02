class_name RunRules
extends Resource
## 한 판의 흐름에 쓰는 숫자. 값은 data/run_rules.tres에서 바꾼다.

## 웨이브 하나를 준비하는 날 수
@export var prep_days: int = 1

@export_group("아군")
## 일반 병사의 병종. 새 병사는 병종마다 돌아가며 온다
@export var melee: Array[UnitData] = []
@export var ranged: Array[UnitData] = []
@export var start_melee: int = 0
@export var start_ranged: int = 0
## 웨이브를 막을 때마다 새로 오는 일반 유닛. 버전 2에서 훈련이 생기면 없앤다
@export var reinforce_melee: int = 0
@export var reinforce_ranged: int = 0

## 한 명씩 차례로 합류하는 정예. 첫 명은 처음부터 있다. 버전 2에서 여관이 생기면 없앤다
@export var elites: Array[UnitData] = []
## 다음 정예가 합류하기까지의 웨이브 수. 2면 1, 3, 5웨이브
@export var elite_every: int = 1

## 정찰에서 찾을 수 있는 설계도
@export var blueprints: Array[ItemData] = []
## 건설소에서 지을 수 있는 건물
@export var build_plans: Array[BuildPlan] = []

@export_group("적")
## 나올 수 있는 적. 웨이브마다 이 가운데 하나만 무작위로 나온다.
## count는 1웨이브에 나올 수. 어느 종류가 나와도 비슷하게 어렵도록 종류마다 다르게 둔다
@export var enemies: Array[WaveEntry] = []
## 웨이브마다 늘어나는 적의 수. 1웨이브 수에 대한 비율
@export var count_growth: float = 0.0
## 적이 너무 많아져 느려지지 않게 막는 수. 그 뒤로는 체력과 공격력만 늘어난다
@export var max_count: int = 1
## 웨이브마다 늘어나는 체력과 공격력의 비율. 0.05 = 처음의 5%씩
@export var power_growth: float = 0.0

@export_group("강한 적")
## 이 웨이브마다 강한 적이 나온다
@export var boss_every: int = 5
## 강한 적 하나의 힘. 1웨이브에 나올 무리 전체를 더한 것에 대한 비율이라, 어느 종류든 비슷하게 어렵다
@export var boss_hp_share: float = 0.0
@export var boss_ad_share: float = 0.0
