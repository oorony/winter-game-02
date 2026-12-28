class_name CombatType
extends Resource
## 전투 유형 하나: 참격, 관통, 타격, 단궁, 장궁, 방패 (docs/skills.md 2번). 값은 data/combat_types의 .tres에 넣는다.
## 물리 유닛은 직업(UnitData.job)이 달라도 전투 유형이 같으면 같은 규칙으로 싸운다.

@export var id: StringName
@export var display_name: String = ""
## 방어관통력을 이만큼 곱해서 쓴다
@export var pen_rate: float = 1.0
## 탱커. 같은 거리 띠에서 먼저 맞는다
@export var is_tank: bool = false
## 능력치의 내구력에 언제나 더해지는 내구력. 0.1 = 받는 피해 10% 감소
@export_range(0.0, 0.6) var toughness: float = 0.0
