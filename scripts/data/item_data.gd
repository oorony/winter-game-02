class_name ItemData
extends Resource
## 아이템 한 종류 (기본 무기 등). 낀 유닛이 조금 강해진다. 값은 data/items의 .tres에 넣는다.

@export var id: StringName
@export var display_name: String = ""
## 더해 주는 능력치. 이름은 StatBlock의 변수 이름이다. 예: {&"ad": 6.0}
@export var bonus: Dictionary[StringName, float] = {}
## 물리 기술이 출혈을 일으킬 확률에 더하는 값 (%)
@export var bleed: float = 0.0
## 낀 유닛의 무게에 더하는 값. 다 더해도 UnitData.MAX_WEIGHT를 넘지 않는다
@export var weight: int = 0
## 대장간에서 하나 만드는 데 드는 나무와 돌, 뼈, 철
@export var wood: int = 0
@export var stone: int = 0
@export var bone: int = 0
@export var iron: int = 0
## 켜면 처음에는 만들 수 없고, 열려야 만들 수 있다
@export var needs_blueprint: bool = false
## 켜면 마법사가 한 명이라도 있을 때 열린다. needs_blueprint와 함께 켠다
@export var opens_with_mage: bool = false
