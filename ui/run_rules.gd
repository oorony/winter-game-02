class_name RunRules
extends Resource
## 한 판의 흐름에 쓰는 숫자. 값은 data/run_rules.tres에서 바꾼다.

## 웨이브 하나를 준비하는 날 수
@export var prep_days: int = 1

@export_group("아군")
## 처음부터 있는 일반 병사. 병종마다 고르게 나눈다
@export var melee: Array[UnitData] = []
@export var ranged: Array[UnitData] = []
@export var start_melee: int = 0
@export var start_ranged: int = 0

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

@export_group("몰아치고 쉬기")
## 웨이브를 나눠서 내보내는 비율. 앞에서부터 선발대, 본대, 마지막. 합이 1이어야 한다
@export var rush_shares: Array[float] = []
## 한 무리가 다 나온 뒤 다음 무리까지 쉬는 시간 (초)
@export var rest_time: float = 0.0
## 무리 안에서 적이 나오는 간격의 비율. 1보다 작으면 더 빽빽하게 몰려온다
@export var rush_interval_rate: float = 1.0

@export_group("섞여서 온 적")
## 이 웨이브부터, 강한 적이 없는 웨이브에 이 확률로 두 유형이 섞여 나온다
@export var mix_from: int = 1
@export_range(0.0, 1.0) var mix_chance: float = 0.0
## 먼저 고른 유형의 비율. 유형마다 혼자 나올 때의 수에 곱하므로, 전체의 세기는 한 종류만 나올 때와 비슷하다
@export_range(0.0, 1.0) var mix_share: float = 0.5

@export_group("강한 적")
## 이 웨이브마다 강한 적이 나온다
@export var boss_every: int = 5
## 강한 적 하나의 힘. 1웨이브에 나올 무리 전체를 더한 것에 대한 비율이라, 어느 종류든 비슷하게 어렵다
@export var boss_hp_share: float = 0.0
@export var boss_ad_share: float = 0.0
## 강한 적이 차지하는 저지 수
@export var boss_block_cost: int = 1
