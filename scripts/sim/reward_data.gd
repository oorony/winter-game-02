class_name RewardData
extends Resource
## 한 유형의 적을 막으면 받는 것. 1웨이브 때의 값이다

@export var gold: int = 0
## 새로 오는 이주민
@export var people: int = 0
## 얻는 뼈, 철, 점액. 웨이브가 지나도 늘지 않는다
@export var bone: int = 0
@export var iron: int = 0
@export var slime: int = 0
## 아이템 하나를 얻을 확률
@export_range(0.0, 1.0) var item_chance: float = 0.0
