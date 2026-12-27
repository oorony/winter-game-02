class_name VillageRules
extends Resource
## 인구, 금화, 식량에 쓰는 숫자. 값은 data/village_rules.tres에서 바꾼다.

@export_group("시작")
@export var start_people: int = 0
@export var start_food: int = 0
@export var start_gold: int = 0
@export var start_wood: int = 0
@export var start_stone: int = 0

@export_group("식량")
## 밭 하나를 맡는 농부의 수
@export var farmers_per_field: int = 1
## 농부 한 명이 하루에 만드는 식량. 풍작 단계 1부터 차례로 적는다
@export var food_by_level: Array[int] = [0]
## 적이 성벽 안으로 들어오면 내려가는 풍작 단계
@export var trample_drop: int = 0
## 하루에 먹는 식량. 병사 = 훈련된 인구
@export var farmer_eats: int = 0
@export var worker_eats: int = 0
@export var soldier_eats: int = 0
## 식량 몇을 팔면 금화 1을 받는지
@export var food_per_gold: int = 1

@export_group("건물")
## 건물 하나에 배정할 수 있는 사람
@export var workers_per_building: int = 0

@export_group("인구")
## 식량이 모자라지 않은 날 늘어나는 인구의 비율
@export var growth_rate: float = 0.0
## 먹어야 할 식량이 이만큼의 비율로 모자라면 인구가 늘지 않는다. 더 모자라면 줄어든다
@export var hunger_limit: float = 1.0
## 하루에 줄어들 수 있는 인구의 가장 큰 비율
@export var max_loss_rate: float = 0.0
