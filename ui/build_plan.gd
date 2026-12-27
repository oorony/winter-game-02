class_name BuildPlan
extends Resource
## 새로 지을 수 있는 건물 하나에 드는 날과 금화. 값은 data/buildings의 .tres에 넣는다.

@export var kind: Buildings.Kind = Buildings.Kind.FORGE
## 건설소 사람 한 명이 짓는 데 걸리는 날. 3일 이상으로 한다
@export var days: int = 3
@export var gold: int = 0
