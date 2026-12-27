class_name ItemData
extends Resource
## 아이템 한 종류 (기본 무기 등). 낀 유닛이 조금 강해진다. 값은 data/items의 .tres에 넣는다.

@export var id: StringName
@export var display_name: String = ""
## 더해 주는 능력치. 이름은 StatBlock의 변수 이름이다. 예: {&"ad": 6.0}
@export var bonus: Dictionary[StringName, float] = {}
## 대장간에서 하나 만드는 데 드는 금화
@export var gold: int = 0
## 켜면 정찰에서 설계도를 찾아야 만들 수 있다
@export var needs_blueprint: bool = false
