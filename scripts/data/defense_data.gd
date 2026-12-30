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
## 탄 병사가 자기 무기로도 싸우는지
@export var crew_fights: bool = false
## 한 번 쓰면 전투가 끝날 때 사라지는지
@export var is_single_use: bool = false

@export_group("버티기")
@export var max_hp: float = 100.0
@export var armor: float = 0.0
## 붙잡는 적의 수
@export var block: int = 0
@export_range(1, 5) var weight: int = 5
## 전투에서 차지하는 둥근 자리의 반지름과, 몸 바깥에서 이만큼 안에 온 적을 붙잡는 거리 (px)
@export var body_radius: float = 0.0
@export var block_reach: float = 0.0
## 그림이 생기기 전까지 전투에서 쓰는 네모 색
@export var color: Color = Color.WHITE

@export_group("공격")
## 병사가 타면 쏘는 기술. 비우면 공격하지 않는다
@export var attack: SkillData
## 공격력(마법이면 마법력). 탄 병사의 AD를 더한다
@export var power: float = 0.0
@export var armor_pen: float = 0.0
@export var combat_type: CombatType
@export_flags("지상:1", "성벽 위:2", "공중:4") var hits: int = 0
## 0보다 크면 쏘는 대신, 바로 앞의 성벽 밑에 적이 오면 한 전투에 한 번 붓는다. 같은 성벽 칸의 다음 시설은 이만큼 뒤에 붓는다 (초)
@export var pour_gap: float = 0.0
## 붓기 전까지 탄 병사의 공격 속도의 배율
@export var crew_pace: float = 1.0
## 성벽 밖을 보고 있어서, 안으로 들어온 적은 노리지도 맞히지도 못하는지
@export var only_outside: bool = false
## 쏠 때마다 밑의 성벽 칸이 닳는 체력
@export var recoil: float = 0.0

@export_group("만들기")
@export var opens_with: Opening = Opening.FORGE
## 한 번 만들 때 나오는 개수와 드는 재료
@export var made_count: int = 1
@export var gold: int = 0
@export var wood: int = 0
@export var stone: int = 0
@export var iron: int = 0
@export var slime: int = 0


## 전투에서 유닛처럼 맞고 막을 수 있게 만든 것. 움직이지 않고, 탄 병사가 없으면 때리지도 않는다
func as_unit(crew: UnitData = null) -> UnitData:
	var unit: UnitData = UnitData.new()
	unit.id = id
	unit.display_name = display_name
	unit.stats = StatBlock.new()
	unit.stats.max_hp = max_hp
	unit.stats.armor = armor
	unit.stats.move_speed = 0.0
	unit.stats.ad = 0.0
	unit.hits = hits
	if attack != null and crew != null:
		unit.skills = [attack]
		unit.combat_type = combat_type
		var total: float = power + crew.stats.ad
		if attack.damage_kind == Combat.DamageKind.MAGIC:
			unit.stats.ap = total
		else:
			unit.stats.ad = total
		unit.stats.armor_pen = armor_pen
	unit.block = block
	unit.weight = weight
	unit.body_radius = body_radius
	unit.color = color
	unit.slot_cost = size.x * size.y
	return unit
