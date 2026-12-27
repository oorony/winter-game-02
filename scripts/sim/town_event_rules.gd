class_name TownEventRules
extends Resource
## 마을에 생기는 일에 쓰는 숫자. 값은 data/town_events.tres에서 바꾼다. 규칙은 docs/events.md 2번

@export_group("많은 이주민")
## 하루에 올 확률. 식량이 migrants_food_days일 동안 먹을 만큼 있을 때만 온다
@export var migrants_chance: float = 0.0
@export var migrants_food_days: float = 0.0
## 오는 사람. 지금 인구의 비율 (x부터 y까지)
@export var migrants_share: Vector2 = Vector2.ZERO
## 받았을 때 사기가 떨어질 확률과 떨어지는 양
@export var upset_chance: float = 0.0
@export var upset_drop: float = 0.0

@export_group("나쁜 일")
## 하루에 가뭄이나 전염병이 생길 확률. 둘은 반반이다
@export var bad_chance: float = 0.0
## 나쁜 일이 생기면 이만큼의 웨이브 동안은 더 생기지 않는다. 3이면 3웨이브마다 한 번까지
@export var bad_every: int = 1
## 전염병으로 줄어드는 인구의 비율 (x부터 y까지)
@export var plague_share: Vector2 = Vector2.ZERO
