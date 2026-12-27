class_name ScoutRules
extends Resource
## 정찰 계산에 쓰는 숫자. 값은 data/scout.tres에서 바꾼다. 위험도마다 다른 값은 [낮음, 높음] 순서다.

@export var max_days: int = 1

@export_group("부대")
## 한 번에 보낼 수 있는 수. 정예도 한 명으로 센다
@export var max_squad: int = 1
## 유닛 한 명의 힘. 부대의 힘은 모두 더한 값이다
@export var normal_strength: float = 1.0
@export var elite_strength: float = 1.0
## 레벨이 하나 오를 때마다 늘어나는 힘. 레벨 1일 때의 힘에 대한 비율이다
@export var strength_per_level: float = 0.0
## 이만큼 힘이 있어야 가장 안전하다
@export var needed_strength: Array[float] = [1.0, 1.0]

@export_group("죽을 위험")
## 한 명이 죽을 확률. 부대의 힘이 0에 가까울수록 weak_death, 충분하면 strong_death
@export var weak_death: Array[float] = [0.0, 0.0]
@export var strong_death: Array[float] = [0.0, 0.0]
## 죽을 확률이 이보다 낮으면 안전함, risky_death보다 낮으면 위험함, 그 이상은 매우 위험함
@export var safe_death: float = 0.0
@export var risky_death: float = 0.0

@export_group("신뢰도")
## 신뢰 점수(0~1)에 더하는 값. 기간과 힘은 다 채웠을 때의 값이고, 모자라면 비율대로 줄어든다
@export var trust_of_danger: Array[float] = [0.0, 0.0]
@export var trust_of_days: float = 0.0
@export var trust_of_strength: float = 0.0
## 정보마다 점수가 이 폭만큼 위아래로 흔들린다
@export var trust_spread: float = 0.0
## 점수가 이 값 이상이면 확실함 / 아마도. 그보다 낮으면 소문
@export var sure_from: float = 1.0
@export var maybe_from: float = 1.0
## 정보가 틀릴 확률. 확실함은 틀리지 않는다
@export var maybe_wrong: float = 0.0
@export var rumor_wrong: float = 0.0
## 특징 하나를 알아내는 데 걸리는 날
@export var days_per_trait: int = 1
## 방어력이 이 값 이상인 적은 갑옷이 단단하다고 알려준다
@export var armored_from: float = 0.0

@export_group("전리품")
## 언제나 얻는 금화와, 운이 가장 좋을 때의 금화
@export var gold_min: Array[int] = [0, 0]
@export var gold_max: Array[int] = [0, 0]
## 아래 확률은 가장 오래 다녀왔을 때의 값이고, 짧게 다녀오면 비율대로 줄어든다
## gold_min보다 하나 더 얻을 확률. gold_max까지 한 개마다 따로 정한다
@export var gold_chance: Array[float] = [0.0, 0.0]
## 나무와 돌을 하나 얻을 확률과 저마다 가장 많이 얻는 수. 금화처럼 한 개마다 따로 정한다
@export var material_chance: Array[float] = [0.0, 0.0]
@export var material_max: Array[int] = [0, 0]
## 설계도는 버전 3에서 쓴다. 그때까지 0으로 둔다
@export var blueprint_chance: Array[float] = [0.0, 0.0]
