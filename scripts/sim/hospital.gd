class_name Hospital
extends RefCounted
## 병원 침대에 누운 유닛과 의사. 화면은 없다. 다 지었는지와 다른 일을 하는지는 부르는 쪽이 본다. 규칙은 docs/hospital.md

var rules: HospitalRules
## 누운 유닛. 먼저 누운 유닛이 앞에 있다
var patients: Array[UnitData] = []
## 앉아 있는 의사. 없으면 null
var doctor: UnitData
var _roster: Roster


func _init(new_rules: HospitalRules, roster: Roster) -> void:
	rules = new_rules
	_roster = roster


func beds_left() -> int:
	return rules.beds - patients.size()


## 침대에 누웠거나 의사로 앉아 있는지
func has(unit: UnitData) -> bool:
	return unit == doctor or unit in patients


## 다쳤고, 침대가 남았고, 아직 병원에 없는지
func can_admit(unit: UnitData) -> bool:
	var soldier: Soldier = _roster.soldier_of(unit)
	return soldier != null and soldier.health() < 100 and beds_left() > 0 and not has(unit)


## 침대에 눕힌다. 눕힐 수 없으면 아무것도 바꾸지 않고 false.
func admit(unit: UnitData) -> bool:
	if not can_admit(unit):
		return false
	patients.append(unit)
	return true


## 의사를 앉힌다. 의사가 아니거나 이미 있으면 아무것도 바꾸지 않고 false.
func seat_doctor(unit: UnitData) -> bool:
	if doctor != null or unit.trade != UnitData.Trade.DOCTOR or has(unit):
		return false
	doctor = unit
	return true


## 침대나 의사 자리에서 뺀다. 죽었을 때도 부른다
func leave(unit: UnitData) -> void:
	patients.erase(unit)
	if unit == doctor:
		doctor = null


## 이 유닛이 하루에 낫는 최대 체력의 비율
func heal_rate(unit: UnitData) -> float:
	return bed_rate() if unit in patients else _roster.rules.daily_heal


## 침대에 누우면 하루에 낫는 비율
func bed_rate() -> float:
	return rules.daily_heal + (rules.doctor_heal if doctor != null else 0.0)


## 침대에 누워서 다 나을 때까지 걸리는 날
func days_to_heal(soldier: Soldier) -> int:
	return ceili(snappedf((1.0 - soldier.hp / soldier.unit.stats.max_hp) / bed_rate(), 0.001))


## 다 나은 유닛을 일으키고 돌려준다. 하루가 지나 회복한 뒤에 부른다.
func discharge() -> Array[UnitData]:
	var healed: Array[UnitData] = patients.filter(func(unit: UnitData) -> bool: return _roster.soldier_of(unit).health() >= 100)
	for unit: UnitData in healed:
		patients.erase(unit)
	return healed
