class_name TownEventRules
extends Resource
## 마을에 생기는 일에 쓰는 숫자. 값은 data/town_events.tres에서 바꾼다. 규칙은 docs/events.md

@export_group("뽑기")
## 하루에 랜덤 이벤트가 생길 확률. 긍정과 부정은 반반이다
@export var chance: float = 0.0
## 이벤트마다 잘 나오는 정도. 같은 쪽(긍정이나 부정)끼리 견준다. 없거나 0이면 나오지 않는다
@export var weights: Dictionary[TownEvent.Kind, float] = {}
## 이날부터 긍정과 부정의 수가 balance_limit보다 많이 차이 나지 않게 맞춘다
@export var balance_day: int = 1
@export var balance_limit: int = 0

@export_group("많은 이주민")
## 식량이 이 날수만큼 먹을 만큼 있을 때만 온다
@export var migrants_food_days: float = 0.0
## 오는 사람. 지금 인구의 비율 (x부터 y까지)
@export var migrants_share: Vector2 = Vector2.ZERO
## 받았을 때 사기가 떨어질 확률과 떨어지는 양
@export var upset_chance: float = 0.0
@export var upset_drop: float = 0.0

@export_group("쥐 떼와 좀도둑")
## 쥐 떼로 사라지는 식량의 비율
@export var rats_share: float = 0.0
## 좀도둑이 훔치는 금화 (x부터 y까지)
@export var thief_gold: Vector2i = Vector2i.ZERO

@export_group("가뭄과 전염병")
## 둘 중 하나가 생기면 이만큼의 웨이브 동안은 더 생기지 않는다. 3이면 3웨이브마다 한 번까지
@export var disaster_every: int = 1
## 전염병으로 줄어드는 인구의 비율 (x부터 y까지)
@export var plague_share: Vector2 = Vector2.ZERO
