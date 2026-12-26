class_name SampleBattle
extends RefCounted
## 배치 화면이나 전투만 따로 열어 볼 때와 테스트에 쓰는 유닛과 웨이브.

const MELEE: UnitData = preload("res://data/units/melee.tres")
const RANGED: UnitData = preload("res://data/units/ranged.tres")
const ELITES: Array[UnitData] = [
	preload("res://data/units/warrior.tres"), preload("res://data/units/storm_mage.tres"), preload("res://data/units/fire_ice_mage.tres"),
]
const RAIDER: UnitData = preload("res://data/enemies/raider.tres")


static func roster() -> Array[UnitData]:
	var units: Array[UnitData] = []
	for i: int in 12:
		units.append(MELEE)
	for i: int in 24:
		units.append(RANGED)
	units.append_array(ELITES)
	return units


static func wave() -> WaveData:
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy = RAIDER
	entry.count = 40
	var result: WaveData = WaveData.new()
	result.entries = [entry]
	return result
