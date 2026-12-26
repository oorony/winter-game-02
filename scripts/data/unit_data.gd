class_name UnitData
extends Resource
## 유닛 한 종류 (일반, 정예, 적 공통). 값은 data/units, data/enemies의 .tres에 넣는다.

@export var id: StringName
@export var display_name: String = ""
@export var is_elite: bool = false
## 구역에서 차지하는 자리. 일반 1, 정예 4 (가로 2 x 세로 2)
@export var slot_cost: int = 1
@export var stats: StatBlock
@export var body: BodyMaterial
@export var skills: Array[SkillData] = []
## 배울 수 있는 마법 계열. 플레이어에게 직접 알려주지 않는다
@export var schools: Array[Combat.School] = []
## 그림이 생기기 전까지 쓰는 네모 색
@export var color: Color = Color.WHITE
