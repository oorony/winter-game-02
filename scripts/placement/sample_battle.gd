class_name SampleBattle
extends RefCounted
## 정예(이슈 #8)가 생기기 전까지 해보기 위한 시험용 유닛과 웨이브.

const MELEE: UnitData = preload("res://data/units/melee.tres")
const RANGED: UnitData = preload("res://data/units/ranged.tres")
const RAIDER: UnitData = preload("res://data/enemies/raider.tres")


static func roster() -> Array[UnitData]:
	var units: Array[UnitData] = []
	for i: int in 12:
		units.append(MELEE)
	for i: int in 24:
		units.append(RANGED)
	units.append(elite())
	return units


## 일반 유닛 네 명만큼 강한 임시 정예
static func elite() -> UnitData:
	var unit: UnitData = MELEE.duplicate()
	unit.slot_cost = 4
	unit.stats = MELEE.stats.duplicate()
	unit.stats.max_hp *= unit.slot_cost
	unit.stats.ad *= unit.slot_cost
	unit.display_name = "정예"
	unit.is_elite = true
	unit.color = Color("e0a040")
	return unit


static func wave() -> WaveData:
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy = RAIDER
	entry.count = 40
	var result: WaveData = WaveData.new()
	result.entries = [entry]
	return result
