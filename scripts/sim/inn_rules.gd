class_name InnRules
extends Resource
## 여관에 올 수 있는 정예와 등급마다의 가격, 나올 확률. 값은 data/inn.tres에서 바꾼다.

## 손님으로 올 수 있는 정예 전부
@export var elites: Array[UnitData] = []
## 한 번에 머무는 손님 수
@export var guests: int = 1
## 등급 -> 금화
@export var prices: Dictionary[Combat.Grade, int] = {}
## 등급 -> 나올 비율. 여기에 없는 등급은 나오지 않는다
@export var chances: Dictionary[Combat.Grade, float] = {}
