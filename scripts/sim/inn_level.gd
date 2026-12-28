class_name InnLevel
extends Resource
## 여관 레벨 하나: 몇 명을 데려오면 오르는지와, 그때 등급마다 나올 확률. 값은 data/inn.tres에서 바꾼다.

## 금화를 내고 데려온 수가 합쳐서 이만큼이면 이 레벨이다
@export var hires: int = 0
## 등급 -> 나올 확률. 여기에 없는 등급은 나오지 않는다
@export var chances: Dictionary[Combat.Grade, float] = {}
