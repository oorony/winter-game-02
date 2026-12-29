class_name Defense
extends RefCounted
## 만들어 둔 방어시설 하나: 남은 체력과 탄 병사. 놓는 자리는 Zone이 안다. 규칙은 docs/defenses.md 1, 2번

var data: DefenseData
var hp: float
## 배정된 병사. 시설의 자리 안에 있어서 구역의 칸을 따로 쓰지 않는다. 없으면 null
var crew: UnitData = null
## 이번 전투에서 쓴 1회용인지. 기름을 부었거나, 바리케이드가 맞았다
var is_used: bool = false


func _init(new_data: DefenseData) -> void:
	data = new_data
	hp = data.max_hp


## 일반 병사만 탄다. 이미 탄 병사가 있으면 먼저 내려야 한다.
func can_board(unit: UnitData) -> bool:
	return data.needs_crew and crew == null and not unit.is_elite


## 태울 수 없으면 아무것도 바꾸지 않고 false.
func board(unit: UnitData) -> bool:
	if not can_board(unit):
		return false
	crew = unit
	return true


## 탄 병사를 내리고 돌려준다. 없으면 null
func leave() -> UnitData:
	var unit: UnitData = crew
	crew = null
	return unit


## 탈 사람이 필요한데 없으면 움직이지 않는다
func is_working() -> bool:
	return hp > 0.0 and (crew != null or not data.needs_crew)


## 전투가 끝난 뒤에도 남는지. 부서진 것과 쓴 1회용은 사라진다
func is_kept() -> bool:
	return hp > 0.0 and not (data.is_single_use and is_used)


## 구역들에 이미 놓은 수까지 세어서, 이 시설을 하나 더 놓아도 되는지
static func has_room_for(new_data: DefenseData, zones: Array[Zone]) -> bool:
	if new_data.max_placed <= 0:
		return true
	var placed: int = 0
	for zone: Zone in zones:
		placed += zone.defenses.filter(func(defense: Defense) -> bool: return defense.data == new_data).size()
	return placed < new_data.max_placed
