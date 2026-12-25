class_name SampleBattle
extends RefCounted
## 진짜 유닛과 웨이브 데이터가 생기기 전까지 배치 화면을 해보기 위한 시험용 값.


static func roster() -> Array[UnitData]:
	var units: Array[UnitData] = []
	var melee: UnitData = _unit("근접병", 1, Color("5a8ce6"))
	var ranged: UnitData = _unit("원거리병", 1, Color("66cc80"))
	for i: int in 12:
		units.append(melee)
	for i: int in 24:
		units.append(ranged)
	units.append(_unit("정예 4자리", 4, Color("e0a040")))
	units.append(_unit("정예 6자리", 6, Color("50c0d8")))
	units.append(_unit("정예 10자리", 10, Color("d070c0")))
	return units


static func wave() -> WaveData:
	var result: WaveData = WaveData.new()
	result.entries = [_entry("해골", 8), _entry("골렘", 2), _entry("해골", 4)]
	return result


static func _unit(title: String, cost: int, color: Color) -> UnitData:
	var unit: UnitData = UnitData.new()
	unit.display_name = title
	unit.slot_cost = cost
	unit.is_elite = cost > 1
	unit.color = color
	return unit


static func _entry(title: String, count: int) -> WaveEntry:
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy = _unit(title, 1, Color.WHITE)
	entry.count = count
	return entry
