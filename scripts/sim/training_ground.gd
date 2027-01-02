class_name TrainingGround
extends RefCounted
## 훈련소의 칸. 넣어 둔 사람은 하루가 지날 때마다 저절로 훈련한다. 화면은 없다. 규칙은 docs/training.md

## 칸에 들어가 있는 한 사람. 농부면 soldier가 null이다
class Trainee:
	var soldier: Soldier
	## 지금까지 훈련한 날
	var days: int = 0
	## 이번 훈련으로 얻은 경험치. 레벨이 오르거나 웨이브에 나갈 때까지는 병사의 것이 아니다
	var earned: float = 0.0


## 하루 훈련의 결과. 칸마다 하나
class Result:
	## 농부면 null
	var soldier: Soldier
	## 끝날 때까지 남은 날. 0이면 오늘 끝났다
	var days_left: int = 0
	var levels: int = 0
	## 레벨이 올라 오른 능력치. 이름 -> 오른 양
	var gained: Dictionary[StringName, float] = {}


var rules: TrainingRules
var roster: Roster
var village: Village
## 칸마다의 사람. 빈칸은 null
var places: Array[Trainee] = []
## 오늘 쉬는지. 쉬는 날에는 아무도 넣을 수 없고 날도 세지 않는다
var is_resting: bool = false
## 연구소가 있는지. 그 뒤로는 마법사가 훈련하다 레벨이 오르면 AP 대신 AD가 오른다
var has_lab: bool = false


func _init(new_rules: TrainingRules, new_roster: Roster, new_village: Village) -> void:
	rules = new_rules
	roster = new_roster
	village = new_village
	places.resize(rules.places)


func free_places() -> int:
	return places.count(null)


## 칸에 들어가 있는 병사나 정예인지
func has(unit: UnitData) -> bool:
	return _place_of(unit) >= 0


## 칸에 있는 농부. 인구에서는 빠져 있으므로, 오늘 식량을 먹는 병사 수에 이 수를 더해야 한다
func farmers() -> int:
	return places.filter(func(one: Trainee) -> bool: return one != null and one.soldier == null).size()


## 훈련이 끝나서 병종을 고를 농부가 있는 칸의 번호
func ready_places() -> Array[int]:
	var found: Array[int] = []
	for i: int in places.size():
		if is_ready(i):
			found.append(i)
	return found


func is_ready(place: int) -> bool:
	return places[place] != null and places[place].soldier == null and places[place].days >= rules.farmer_days


func can_add_farmer() -> bool:
	return not is_resting and free_places() > 0 and village.farmers() > 0 and village.gold >= rules.farmer_gold


## 농부 한 명을 빈칸에 넣는다. place를 비우면 앞의 빈칸. 넣을 수 없으면 아무것도 바꾸지 않고 false.
func add_farmer(place: int = places.find(null)) -> bool:
	if not can_add_farmer() or places[place] != null:
		return false
	village.gold -= rules.farmer_gold
	village.people -= 1
	places[place] = Trainee.new()
	village.changed.emit()
	return true


func can_train(unit: UnitData) -> bool:
	return not is_resting and free_places() > 0 and roster.soldier_of(unit) != null and not has(unit)


## 병사나 정예를 빈칸에 넣는다. place를 비우면 앞의 빈칸. 넣을 수 없으면 아무것도 바꾸지 않고 false.
func train(unit: UnitData, place: int = places.find(null)) -> bool:
	if not can_train(unit) or places[place] != null:
		return false
	places[place] = Trainee.new()
	places[place].soldier = roster.soldier_of(unit)
	return true


## 지금 빼면 잃는 것이 있는지. 넣은 날에는 없다
func loses_by_leaving(place: int) -> bool:
	return places[place].days > 0


## 칸에서 뺀다. 이번 훈련으로 얻은 경험치는 사라진다. 농부는 인구로 돌아가고, 넣은 날이면 금화도 돌려받는다.
func take_out(place: int) -> void:
	var one: Trainee = places[place]
	places[place] = null
	if one.soldier == null:
		village.people += 1
		if one.days == 0:
			village.gold += rules.farmer_gold
		village.changed.emit()


## 죽거나 떠난 유닛의 칸을 비운다. 훈련소에 없으면 false.
func leave(unit: UnitData) -> bool:
	if not has(unit):
		return false
	places[_place_of(unit)] = null
	return true


## 훈련이 끝난 농부를 병사로 만든다. 대기 목록에 넣는 일은 부른 쪽이 한다. 아직 끝나지 않았거나 없는 병종이면 null.
func graduate(place: int, kind: UnitData) -> UnitData:
	if not is_ready(place) or kind not in rules.kinds:
		return null
	places[place] = null
	return roster.recruit(kind).unit


## 이 칸의 훈련이 끝날 때까지 남은 날
func days_left(place: int) -> int:
	var one: Trainee = places[place]
	return maxi(rules.farmer_days - one.days, 0) if one.soldier == null else _days_to_level(one.soldier, one.earned)


## 이 유닛을 지금 넣으면 레벨이 오를 때까지 걸리는 날
func days_for(unit: UnitData) -> int:
	return _days_to_level(roster.soldier_of(unit), 0.0)


func _days_to_level(soldier: Soldier, earned: float) -> int:
	return maxi(ceili((_missing(soldier) - earned) / rules.train_exp), 1)


## 다음 레벨까지 모자란 경험치
static func _missing(soldier: Soldier) -> float:
	return soldier.rules.exp_for(soldier.level) - soldier.experience


## 하루를 끝낸다. 레벨이 오른 유닛은 칸에서 나온다. 쉬는 날이면 아무 일도 없다.
func end_day() -> Array[Result]:
	var results: Array[Result] = []
	if is_resting:
		return results
	for i: int in places.size():
		var one: Trainee = places[i]
		if one == null or is_ready(i):
			continue
		one.days += 1
		var result: Result = Result.new()
		result.soldier = one.soldier
		if one.soldier != null:
			one.earned += rules.train_exp
			if one.earned >= _missing(one.soldier):
				_give(result, one.earned)
				places[i] = null
		if places[i] != null:
			result.days_left = days_left(i)
		results.append(result)
	return results


## 웨이브를 막은 뒤 한 번 부른다. 싸우고 살아남은 유닛은 이번 훈련으로 얻은 경험치의 일부를 받고 칸에서 나온다. 유닛마다 받은 경험치를 돌려준다.
func finish_battle(survivors: Array[UnitData]) -> Dictionary[UnitData, float]:
	var given: Dictionary[UnitData, float] = {}
	for unit: UnitData in survivors:
		if has(unit):
			given[unit] = places[_place_of(unit)].earned * rules.battle_share
			roster.gain(unit, given[unit], has_lab)
			leave(unit)
	return given


func _give(result: Result, amount: float) -> void:
	var soldier: Soldier = result.soldier
	var before: Dictionary[StringName, float] = soldier.growth()
	result.levels = roster.gain(soldier.unit, amount, has_lab)
	var after: Dictionary[StringName, float] = soldier.growth()
	for stat: StringName in after:
		if after[stat] != before.get(stat, 0.0):
			result.gained[stat] = after[stat] - before.get(stat, 0.0)


func _place_of(unit: UnitData) -> int:
	return places.find_custom(func(one: Trainee) -> bool: return one != null and one.soldier != null and one.soldier.unit == unit)
