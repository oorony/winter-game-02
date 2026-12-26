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
## 적이 성벽 안으로 들어온 뒤: 켜면 유닛을 무시하고 왕의 건물로 가고, 끄면 가까운 유닛부터 공격한다
@export var rushes_keep: bool = false
## 특성: 이 거리 안에 있는 같은 편의 피해가 aura_power만큼 커진다. 0.2 = 20%. 자기 자신은 빼고, 겹치면 큰 쪽 하나만
@export var aura_radius: float = 0.0
@export var aura_power: float = 0.0
## 배울 수 있는 마법 계열. 플레이어에게 직접 알려주지 않는다
@export var schools: Array[Combat.School] = []
## 그림이 생기기 전까지 쓰는 네모 색
@export var color: Color = Color.WHITE
