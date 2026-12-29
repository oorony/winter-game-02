class_name DefenseData
extends Resource
## 방어시설 한 종류. 값은 data/defenses의 .tres에 넣는다. 규칙은 docs/defenses.md

## 대장간에서 언제부터 만들 수 있는지: 처음부터, 목수나 석공이 있으면, 점액을 얻으면, 철을 연구하면
enum Opening { FORGE, BUILDER, SLIME, IRON }

@export var id: StringName
@export var display_name: String = ""

@export_group("놓기")
## 차지하는 칸 (가로, 세로)
@export var size: Vector2i = Vector2i.ONE
## 놓을 수 있는 구역
@export var zone_kinds: Array[Combat.ZoneKind] = []
## 켜면 앞줄에만 놓는다
@export var is_front_only: bool = false
## 한 전투에 놓을 수 있는 수. 0이면 자리가 있는 만큼
@export var max_placed: int = 0
## 일반 병사 한 명이 타야 움직이는지
@export var needs_crew: bool = false
## 한 번 쓰면 전투가 끝날 때 사라지는지
@export var is_single_use: bool = false

@export_group("버티기")
@export var max_hp: float = 100.0
@export var armor: float = 0.0
## 붙잡는 적의 수
@export var block: int = 0
@export_range(1, 5) var weight: int = 5

@export_group("만들기")
@export var opens_with: Opening = Opening.FORGE
## 한 번 만들 때 나오는 개수와 드는 재료
@export var made_count: int = 1
@export var gold: int = 0
@export var wood: int = 0
@export var stone: int = 0
@export var iron: int = 0
@export var slime: int = 0
