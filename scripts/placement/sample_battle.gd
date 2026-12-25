class_name SampleBattle
extends RefCounted
## 웨이브 진행(이슈 #9)과 정예(이슈 #8)가 생기기 전까지 해보기 위한 시험용 유닛과 웨이브.

const MELEE: UnitData = preload("res://data/units/melee.tres")
const RANGED: UnitData = preload("res://data/units/ranged.tres")
const RAIDER: UnitData = preload("res://data/enemies/raider.tres")


static func roster() -> Array[UnitData]:
	var units: Array[UnitData] = []
	for i: int in 12:
		units.append(MELEE)
	for i: int in 24:
		units.append(RANGED)
	units.append(_elite("정예 4자리", 4, MELEE, Color("e0a040")))
	units.append(_elite("정예 6자리", 6, RANGED, Color("50c0d8")))
	units.append(_elite("정예 10자리", 10, RANGED, Color("d070c0")))
	return units


static func wave() -> WaveData:
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy = RAIDER
	entry.count = 40
	var result: WaveData = WaveData.new()
	result.entries = [entry]
	return result


## 일반 유닛을 자리 수만큼 강하게 만든 임시 정예
static func _elite(title: String, cost: int, base: UnitData, color: Color) -> UnitData:
	var unit: UnitData = base.duplicate()
	unit.stats = base.stats.duplicate()
	unit.stats.max_hp *= cost
	unit.stats.ad *= cost
	unit.display_name = title
	unit.slot_cost = cost
	unit.is_elite = true
	unit.color = color
	return unit
