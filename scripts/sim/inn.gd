class_name Inn
extends RefCounted
## 여관에 머무는 손님과, 금화를 내고 정예로 데려오는 일. 화면은 없다.

var rules: InnRules
## 지금 머무는 손님. 데려간 자리는 다음 손님이 올 때까지 비어 있다
var guests: Array[UnitData] = []
## 다음 한 명이 공짜인지. 판을 시작할 때 한 번뿐이다
var is_free: bool = true
## 금화를 내고 데려온 수. 그만큼 다음 정예가 비싸지고, 여관 레벨이 올라 높은 등급이 잘 나온다. 정예가 죽어도 줄지 않는다
var paid: int = 0
## 이번 판에 데려온 정예. 살았든 죽었든 다시 손님으로 오지 않는다
var _hired: Array[UnitData] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(new_rules: InnRules, random_seed: int) -> void:
	rules = new_rules
	_rng.seed = random_seed
	welcome()


## 손님을 모두 새로 받는다. 등급의 확률은 지금의 여관 레벨을 따른다. 웨이브를 막아 낸 뒤에만 부른다. 올 사람이 모자라면 있는 만큼만 온다.
func welcome() -> void:
	guests.clear()
	var chances: Dictionary[Combat.Grade, float] = rules.chances_of(paid)
	var left: Array[UnitData] = rules.elites.filter(func(elite: UnitData) -> bool:
		return elite not in _hired and chances.get(elite.grade, 0.0) > 0.0)
	while guests.size() < rules.guests and not left.is_empty():
		var grade: Combat.Grade = _roll_grade(left, chances)
		var same: Array[UnitData] = left.filter(func(elite: UnitData) -> bool: return elite.grade == grade)
		var guest: UnitData = same[_rng.randi_range(0, same.size() - 1)]
		guests.append(guest)
		left.erase(guest)


func price_of(guest: UnitData) -> int:
	return 0 if is_free else rules.prices[guest.grade] + rules.price_growth * paid


func can_hire(guest: UnitData, gold: int) -> bool:
	return guest in guests and gold >= price_of(guest)


## 금화를 내고 데려온다. 데려올 수 없으면 아무것도 바꾸지 않고 false.
func hire(guest: UnitData, village: Village) -> bool:
	if not can_hire(guest, village.gold):
		return false
	village.gold -= price_of(guest)
	paid += int(not is_free)
	is_free = false
	guests.erase(guest)
	_hired.append(guest)
	village.changed.emit()
	return true


## 여관을 거치지 않고 올 수 있는 정예. 데려왔거나 지금 여관에 머무는 정예는 빠진다
func strangers() -> Array[UnitData]:
	return rules.elites.filter(func(elite: UnitData) -> bool: return elite not in _hired and elite not in guests)


## 이주민에 섞여 온 정예. 합류하든 떠나든 이번 판에 손님으로 오지 않는다. 데려온 수에는 세지 않아서 값이 오르지 않는다.
func set_aside(elite: UnitData) -> void:
	_hired.append(elite)


## 아직 올 사람이 남은 등급 가운데서 확률대로 하나를 고른다.
func _roll_grade(left: Array[UnitData], chances: Dictionary[Combat.Grade, float]) -> Combat.Grade:
	var open: Array[Combat.Grade] = []
	var total: float = 0.0
	for grade: Combat.Grade in chances:
		if left.any(func(elite: UnitData) -> bool: return elite.grade == grade):
			open.append(grade)
			total += chances[grade]
	var roll: float = _rng.randf() * total
	for grade: Combat.Grade in open:
		roll -= chances[grade]
		if roll < 0.0:
			return grade
	return open.back()
