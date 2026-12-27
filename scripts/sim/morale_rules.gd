class_name MoraleRules
extends Resource
## 사기에 쓰는 숫자. 값은 data/morale.tres에서 바꾼다. 사기는 0~100이다.

## 처음 값이자 보통 때의 값. 이때는 공격력도 이주민도 그대로다
@export_range(1.0, 99.0) var normal: float = 50.0

@export_group("오르내리는 폭")
## 먹을 식량이 하나도 없는 날에 내려가는 양. 조금 모자라면 비율대로 줄어든다
@export var hunger_drop: float = 0.0
## 모두 배불리 먹은 날에 보통 값으로 돌아가는 양
## 준비가 7일이므로 크게 잡으면 지난 웨이브의 영향이 다음 전투 전에 모두 사라진다
@export var daily_return: float = 0.0
## 웨이브를 막으면 올라가는 양
@export var win_gain: float = 0.0
## 웨이브에서 모두 쓰러졌을 때 내려가는 양. 일부만 쓰러지면 비율대로 줄어든다
@export var death_drop: float = 0.0
## 마을에 생긴 일로 정예의 사기가 바뀌는 폭. 1이면 마을과 똑같이 바뀐다
@export var elite_rate: float = 1.0

@export_group("주는 영향")
## 사기가 0일 때와 100일 때의 배율. 보통 값에서는 언제나 1이고, 그 사이는 고르게 이어진다
@export var power_lowest: float = 1.0
@export var power_highest: float = 1.0
@export var people_lowest: float = 1.0
@export var people_highest: float = 1.0

@export_group("화면에 보일 말")
## 사기가 이 값보다 낮으면 절망 / 불안. good_from 이상이면 의욕
@export var despair_below: float = 0.0
@export var uneasy_below: float = 0.0
@export var good_from: float = 100.0
