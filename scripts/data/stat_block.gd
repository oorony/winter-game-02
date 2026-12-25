class_name StatBlock
extends Resource
## 유닛 하나의 능력치. 플레이어에게 숫자를 보여주지 않는다.

@export var max_hp: float = 100.0
@export var move_speed: float = 60.0

@export_group("공격")
@export var ad: float = 10.0
@export var armor_pen: float = 0.0
@export var ap: float = 0.0
@export var magic_pen: float = 0.0

@export_group("방어")
@export var armor: float = 0.0
@export var magic_resist: float = 0.0
## 받는 피해를 비율로 줄인다. 0.2 = 20% 감소
@export_range(0.0, 0.6) var toughness: float = 0.0
## 유형방어도: 방어력에 더해진다. 음수면 그 유형에 약하다
@export var slash_guard: float = 0.0
@export var pierce_guard: float = 0.0
@export var blunt_guard: float = 0.0
