class_name Worksites
extends RefCounted
## 벌목장과 광산에서 일하는 농부와 정예, 하루 벌이. 화면은 없다. 규칙은 docs/gold.md, docs/unlocks.md

const RULES: Dictionary[Buildings.Kind, WorksiteRules] = {
	Buildings.Kind.LUMBER: preload("res://data/lumber_camp.tres"),
	Buildings.Kind.MINE: preload("res://data/mine.tres"),
}
## 아직 지을 수 없는 까닭
const LOCKED: Dictionary[Buildings.Kind, String] = {
	Buildings.Kind.LUMBER: "목수가 있어야 함", Buildings.Kind.MINE: "광부가 있어야 함",
}
const GOODS_NAMES: Dictionary[WorksiteRules.Goods, String] = {
	WorksiteRules.Goods.WOOD: "나무", WorksiteRules.Goods.STONE: "돌",
}

var buildings: Buildings
var sites: Dictionary[Buildings.Kind, Worksite] = {}
var _crew: Crew
var _staff: Dictionary[Buildings.Kind, int] = {}
## 앉아 있는 정예와 그곳. 벌목장에는 목수, 광산에는 광부만 앉는다
var _experts: Dictionary[UnitData, Buildings.Kind] = {}


func _init(new_buildings: Buildings, crew: Crew, random_seed: int) -> void:
	buildings = new_buildings
	_crew = crew
	for kind: Buildings.Kind in RULES:
		sites[kind] = Worksite.new(RULES[kind], random_seed + kind)
		_staff[kind] = 0
		buildings.locked[kind] = LOCKED[kind]
	buildings.village.changed.connect(_drop_missing)


## 맞는 정예가 있으면 지을 수 있게 한다. 한 번 열리면 닫히지 않는다. 정예가 들어오면 부르고, 이번에 새로 열린 것을 돌려준다.
func unlock(roster: Roster) -> Array[Buildings.Kind]:
	var fresh: Array[Buildings.Kind] = []
	for kind: Buildings.Kind in sites:
		if sites[kind].open_with(roster) and buildings.locked.erase(kind):
			fresh.append(kind)
	return fresh


## 일하는 농부의 수
func staff(kind: Buildings.Kind) -> int:
	return _staff.get(kind, 0)


func seats() -> int:
	return buildings.village.rules.workers_per_building


## 이곳에 앉은 정예
func experts(kind: Buildings.Kind) -> Array[UnitData]:
	return _experts.keys().filter(func(unit: UnitData) -> bool: return _experts[unit] == kind)


## 농부와 정예를 더한 수
func headcount(kind: Buildings.Kind) -> int:
	return staff(kind) + experts(kind).size()


## 농부 몇 명 몫의 일을 하는지
func power(kind: Buildings.Kind) -> int:
	return staff(kind) + experts(kind).size() * RULES[kind].expert_power


## 이 정예가 벌목장이나 광산에 앉아 있는지
func has(unit: UnitData) -> bool:
	return unit in _experts


func is_expert(kind: Buildings.Kind, unit: UnitData) -> bool:
	return unit.trade == RULES[kind].trade


## 맞는 정예를 앉힌다. 아직 안 지었거나 자리가 없으면 아무것도 바꾸지 않고 false. 다른 일을 하는지는 부르는 쪽이 본다
func add_expert(kind: Buildings.Kind, unit: UnitData) -> bool:
	if not buildings.is_built(kind) or headcount(kind) >= seats() or not is_expert(kind, unit) or has(unit):
		return false
	_experts[unit] = kind
	return true


## 정예를 자리에서 뺀다. 죽었을 때도 부른다
func remove_expert(unit: UnitData) -> void:
	_experts.erase(unit)


## 농부 한 명을 보낸다. 아직 안 지었거나 자리나 농부가 없으면 아무것도 바꾸지 않고 false.
func add(kind: Buildings.Kind) -> bool:
	var village: Village = buildings.village
	if not buildings.is_built(kind) or headcount(kind) >= seats() or village.farmers() <= 0:
		return false
	village.assign(village.workers + 1)
	_staff[kind] += 1
	return true


## 한 명을 농사로 돌려보낸다.
func remove(kind: Buildings.Kind) -> bool:
	if staff(kind) <= 0:
		return false
	_staff[kind] -= 1
	buildings.village.assign(buildings.village.workers - 1)
	return true


## 하루에 평균 얼마나 찾는지. 찾는 날과 수는 무작위다
func daily(goods: WorksiteRules.Goods) -> float:
	var total: float = 0.0
	for kind: Buildings.Kind in sites:
		var rules: WorksiteRules = RULES[kind]
		var share: float = float(rules.goods.count(goods)) / rules.goods.size()
		total += minf(rules.find_chance * power(kind), 1.0) * (rules.find_min + rules.find_max) / 2.0 * share
	return total


## 하루를 끝낸다. 번 것을 마을에 넣고, 하루 보고에 적을 줄을 돌려준다.
func end_day() -> PackedStringArray:
	var lines: PackedStringArray = []
	var village: Village = buildings.village
	for kind: Buildings.Kind in sites:
		if not buildings.is_built(kind):
			continue
		var haul: Worksite.Haul = sites[kind].end_day(power(kind))
		if haul.is_empty():
			continue
		village.gold += haul.gold
		village.wood += haul.count(WorksiteRules.Goods.WOOD)
		village.stone += haul.count(WorksiteRules.Goods.STONE)
		var parts: PackedStringArray = []
		if haul.gold > 0:
			parts.append("금화 +%d" % haul.gold)
		for goods: WorksiteRules.Goods in haul.goods:
			parts.append("%s +%d" % [GOODS_NAMES[goods], haul.count(goods)])
		lines.append("%s: %s" % [Buildings.NAMES[kind], ", ".join(parts)])
	return lines


## 인구가 줄어 Village.workers가 모자라면 이곳 사람부터 자리를 비운다. 건설소의 농부는 Crew가 센다.
func _drop_missing() -> void:
	for kind: Buildings.Kind in _staff:
		while _staff[kind] > 0 and _crew.helpers() + _total() > buildings.village.workers:
			_staff[kind] -= 1


func _total() -> int:
	return _staff.values().reduce(func(sum: int, count: int) -> int: return sum + count, 0)
