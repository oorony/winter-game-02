class_name ForgeRules
extends Resource
## 대장간에서 만드는 아이템과 걸리는 날. 값은 data/forge.tres에서 바꾼다. 아이템마다 드는 나무와 돌은 ItemData에 있다.

@export var items: Array[ItemData] = []
## 만들 수 있는 방어시설. 전투에서 움직이고, 만들고 놓는 화면(#247)이 있는 것만 넣는다. 넣으면 조건이 맞을 때 열렸다는 서류가 온다
@export var defenses: Array[DefenseData] = []
## 아이템 하나나 방어시설 한 번을 만드는 데 걸리는 날
@export var days: int = 1
## 재료 연구로 새 재료의 장비를 여는 데 걸리는 날
@export var research_days: int = 1
## 대장간의 자리. 모두 차 있어야 만들 수 있다
@export var workers: int = 1
