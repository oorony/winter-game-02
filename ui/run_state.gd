class_name RunState
extends RefCounted
## 한 판의 진행: 지금 몇 웨이브인지, 왕의 건물 체력, 다음에 올 적과 아군. 화면은 없다.

var rules: RunRules
var wave_number: int = 1
var keep_hp: float


func _init(new_rules: RunRules, full_keep_hp: float) -> void:
	rules = new_rules
	keep_hp = full_keep_hp


## 웨이브를 막아 냈다. 왕의 건물이 입은 피해는 다음 웨이브로 이어진다.
func clear_wave(left_keep_hp: float) -> void:
	keep_hp = left_keep_hp
	wave_number += 1


## 지금까지 막아 낸 웨이브 수
func cleared() -> int:
	return wave_number - 1


func start_units() -> Array[UnitData]:
	return _units(rules.start_melee, rules.start_ranged)


func reinforcements() -> Array[UnitData]:
	return _units(rules.reinforce_melee, rules.reinforce_ranged)


## 지금 웨이브에 나올 적. 웨이브가 갈수록 많아지고 강해진다.
func make_wave() -> WaveData:
	var grown: int = wave_number - 1
	var power: float = 1.0 + rules.power_growth * grown
	var wave: WaveData = WaveData.new()
	wave.entries.append(_entry(_stronger(rules.enemy, power, power), mini(rules.first_count + rules.count_growth * grown, rules.max_count)))
	if wave_number % rules.boss_every == 0:
		var boss: UnitData = _stronger(rules.enemy, power * rules.boss_hp_rate, power * rules.boss_ad_rate)
		boss.display_name = "강한 적"
		# 화면에서 크게 보이게 한다
		boss.slot_cost = 4
		@warning_ignore("integer_division")
		wave.entries.append(_entry(boss, wave_number / rules.boss_every))
	return wave


## 쓰러진 유닛을 뺀 배치를 돌려준다. alive는 구역 순서대로 이어 붙인 유닛들의 생존 여부.
static func survivors(zones: Array[Zone], alive: Array[bool]) -> Array[Array]:
	var result: Array[Array] = []
	var index: int = 0
	for zone: Zone in zones:
		var left: Array[UnitData] = []
		for unit: UnitData in zone.units:
			if alive[index]:
				left.append(unit)
			index += 1
		result.append(left)
	return result


func _units(melee_count: int, ranged_count: int) -> Array[UnitData]:
	var units: Array[UnitData] = []
	for i: int in melee_count:
		units.append(rules.melee)
	for i: int in ranged_count:
		units.append(rules.ranged)
	return units


func _entry(enemy: UnitData, count: int) -> WaveEntry:
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy = enemy
	entry.count = count
	entry.interval = rules.spawn_interval
	return entry


## 원래 데이터는 그대로 두고, 체력과 공격력만 키운 복사본을 만든다.
static func _stronger(base: UnitData, hp_rate: float, ad_rate: float) -> UnitData:
	var unit: UnitData = base.duplicate()
	unit.stats = base.stats.duplicate()
	unit.stats.max_hp *= hp_rate
	unit.stats.ad *= ad_rate
	return unit
