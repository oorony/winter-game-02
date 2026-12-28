class_name InnRules
extends Resource
## 여관에 올 수 있는 정예와 등급마다의 가격, 나올 확률. 값은 data/inn.tres에서 바꾼다.

## 손님으로 올 수 있는 정예 전부
@export var elites: Array[UnitData] = []
## 한 번에 머무는 손님 수
@export var guests: int = 1
## 등급 -> 금화
@export var prices: Dictionary[Combat.Grade, int] = {}
## 금화를 내고 데려올 때마다 다음 정예가 비싸지는 금화. 공짜로 데려온 첫 한 명은 세지 않는다
@export var price_growth: int = 0
## 여관 레벨. 0레벨부터 순서대로이고, 데려온 수가 많아야 하는 레벨이 뒤에 온다
@export var levels: Array[InnLevel] = []


## 금화를 내고 이만큼 데려왔을 때의 여관 레벨
func level_of(paid: int) -> int:
	var level: int = 0
	while level + 1 < levels.size() and paid >= levels[level + 1].hires:
		level += 1
	return level


## 금화를 내고 이만큼 데려왔을 때 등급마다 나올 확률
func chances_of(paid: int) -> Dictionary[Combat.Grade, float]:
	if levels.is_empty():
		return {}
	return levels[level_of(paid)].chances
