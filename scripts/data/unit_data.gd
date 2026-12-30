class_name UnitData
extends Resource
## 유닛 한 종류 (일반, 정예, 적 공통). 값은 data/units, data/enemies의 .tres에 넣는다.

## 건물을 열어 주는 직업. 목수는 벌목장, 광부는 광산, 의사는 병원
enum Trade { NONE, CARPENTER, MINER, DOCTOR, MASON }

## 한 유닛이 낄 수 있는 아이템 수
const MAX_ITEMS: int = 2
## 가장 무거운 유닛의 무게 (docs/combat.md 3번)
const MAX_WEIGHT: int = 5

@export var id: StringName
@export var display_name: String = ""
@export var is_elite: bool = false
@export var grade: Combat.Grade = Combat.Grade.NONE
## 화면에 보여줄 정예의 직업. 예: 화염 마법사
@export var job: String = ""
## 코드에서 직업을 가릴 때는 job의 글자 대신 이것을 본다
@export var trade: Trade = Trade.NONE
## 물리로 싸우는 유닛의 전투 유형. 마법사와 적은 비워 둔다
@export var combat_type: CombatType
## 정예의 잠재력. 일반 병사는 한 명마다 무작위라 여기에 적지 않는다
@export var potential: int = 0
## 구역에서 차지하는 자리. 일반 1, 정예 4 (가로 2 x 세로 2)
@export var slot_cost: int = 1
## 전투에서 몸이 차지하는 둥근 자리의 반지름 (px). 둘의 자리는 서로 겹치지 않는다. 0이면 자리를 차지하지 않는다
@export var body_radius: float = 0.0
## 저지 수: 이만큼까지 적을 붙잡아 멈추게 한다. 0이면 붙잡지 못한다
@export var block: int = 0
## 적이 붙잡힐 때 차지하는 저지 수
@export var block_cost: int = 1
## 무게 (1~5). BattleConfig.shove_gap 이상 무거우면 걸어가며 상대를 밀친다
@export_range(1, MAX_WEIGHT) var weight: int = 1
## 이만큼 안에 들어온 상대를 알아채고 다가간다. 지금 서 있는 곳에서 잰다 (px). 0이면 다가가지 않고, 때리는 사거리에 들어온 상대만 친다
@export var notice_range: float = 0.0
## 적의 탱커. 같은 거리 띠에서 먼저 맞는다. 아군은 전투 유형이 정한다
@export var is_tank: bool = false
## 적이 옆으로 이만큼 안에 뚫린 구멍이 있으면 성벽을 치지 않고 그리로 몰려든다 (px). 성벽 한 칸은 약 145
@export var hole_sight: float = 0.0
## 행동 부품: 노리는 상대, 다가가는 법, 무리, 특별 행동. 비우면 가까운 상대에게 곧장 간다
@export var behavior: Behavior
## 쓰러지면 이만큼의 작은 유닛으로 갈라진다. 언 채로 쓰러지면 갈라지지 않고, 갈라진 것은 다시 갈라지지 않는다. 0이면 갈라지지 않는다
@export var split_count: int = 0
## 갈라진 하나의 체력과 공격력의 배율. 0.5 = 원래의 절반
@export var split_rate: float = 0.0
## 이 적의 웨이브에 섞여 나오는 유닛. 얼마나 섞일지는 WaveEntry.mate_share가 정한다. 비우면 섞이지 않는다
@export var mate: UnitData
@export var stats: StatBlock
@export var body: BodyMaterial
## 평타. 마법사는 여러 개를 번갈아 쓴다
@export var skills: Array[SkillData] = []
## 마나가 가득 차면 쓰는 스킬. 비우면 마나가 차지 않고 평타만 친다. 이 기술의 cooldown은 쓴 뒤에 쉬는 시간이다
@export var mana_skill: SkillData
## 스킬을 쓰는 데 필요한 마나
@export var mana_max: float = 100.0
## 전투를 시작할 때 있는 곳. 성벽 위에 배치하면 성벽 위가 되므로, 나는 유닛만 공중으로 바꾼다
@export var place: Combat.Place = Combat.Place.GROUND
## 때릴 수 있는 곳. 때릴 수 없는 곳의 상대는 노리지도 않는다. 건물만 고른 적은 유닛을 무시하고 왕의 건물로 간다
@export_flags("지상:1", "성벽 위:2", "공중:4", "건물:8") var hits: int = Combat.Place.GROUND | Combat.Place.BUILDING
## 성벽 위에 있을 때 때릴 수 있는 곳. 비우면 hits와 같다
@export_flags("지상:1", "성벽 위:2", "공중:4", "건물:8") var hits_from_wall: int = 0
## 특성: 이 거리 안에 있는 같은 편의 피해가 aura_power만큼 커진다. 0.2 = 20%. 자기 자신은 빼고, 겹치면 큰 쪽 하나만
@export var aura_radius: float = 0.0
@export var aura_power: float = 0.0
## 배울 수 있는 마법 계열. 플레이어에게 직접 알려주지 않는다
@export var schools: Array[Combat.School] = []
## 그림이 생기기 전까지 쓰는 네모 색
@export var color: Color = Color.WHITE

## 낀 아이템. 직접 넣지 말고 with_item()을 쓴다. 능력치가 stats에 이미 더해져 있다
var items: Array[ItemData] = []
## 아이템을 끼기 전의 유닛. 끼지 않았으면 null
var _bare: UnitData = null


## 가장 먼 기술의 사거리
func longest_reach() -> float:
	return skills.reduce(func(longest: float, skill: SkillData) -> float: return maxf(longest, skill.attack_range), 0.0)


## 유닛을 무시하고 건물로 가는 적인지
func aims_at_buildings() -> bool:
	return hits == Combat.Place.BUILDING or aims_at(Behavior.Aim.BUILDING)


## 쓰러져서 갈라진 작은 유닛. 체력과 공격력만 줄고 나머지는 같다
func split_piece() -> UnitData:
	var piece: UnitData = duplicate()
	piece.stats = stats.duplicate()
	piece.stats.max_hp *= split_rate
	piece.stats.ad *= split_rate
	piece.display_name = "작은 " + display_name
	piece.split_count = 0
	# 넓이가 절반이 되게 줄인다. 강한 적에게서 갈라진 것은 차지하는 저지 수도 줄어든다
	piece.body_radius *= sqrt(0.5)
	piece.slot_cost = maxi(ceili(slot_cost * 0.5), 1)
	piece.block_cost = maxi(ceili(block_cost * 0.5), 1)
	return piece


func aims_at(aim: Behavior.Aim) -> bool:
	return behavior != null and aim in behavior.aims


## 능력치의 내구력에 전투 유형의 내구력을 더한 값
func toughness() -> float:
	return stats.toughness + (0.0 if combat_type == null else combat_type.toughness)


## 같은 거리 띠에 있으면 먼저 맞는 탱커인지
func draws_attacks() -> bool:
	return is_tank or (combat_type != null and combat_type.is_tank)


func is_mage() -> bool:
	return not schools.is_empty()


## 정예만 두 개까지 낀다
func can_equip() -> bool:
	return is_elite and items.size() < MAX_ITEMS


## 아이템을 하나 더 낀 유닛. 같은 종류의 다른 유닛까지 강해지지 않게 복사본을 돌려준다.
## 낄 수 없으면 자기 자신을 그대로 돌려준다.
func with_item(item: ItemData) -> UnitData:
	if not can_equip():
		return self
	var more: Array[ItemData] = items.duplicate()
	more.append(item)
	return _equipped(more)


## 아이템을 하나 뺀 유닛. 모두 빼면 원래 유닛으로 돌아간다.
func without_item(item: ItemData) -> UnitData:
	if item not in items:
		return self
	var left: Array[ItemData] = items.duplicate()
	left.erase(item)
	return _equipped(left)


func _equipped(new_items: Array[ItemData]) -> UnitData:
	var bare: UnitData = self if _bare == null else _bare
	if new_items.is_empty():
		return bare
	var unit: UnitData = bare.duplicate()
	unit.stats = bare.stats.duplicate()
	unit.items = new_items
	unit._bare = bare
	for item: ItemData in new_items:
		for stat: StringName in item.bonus:
			unit.stats.set(stat, unit.stats.get(stat) + item.bonus[stat])
	unit.weight = bare.weight_with(new_items)
	return unit


## 이 아이템들을 꼈을 때의 무게
func weight_with(worn: Array[ItemData]) -> int:
	var total: int = weight
	for item: ItemData in worn:
		total += item.weight
	return mini(total, MAX_WEIGHT)
