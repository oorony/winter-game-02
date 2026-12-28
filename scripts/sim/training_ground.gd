class_name TrainingGround
extends RefCounted
## 훈련소의 하루: 오늘 훈련할 인구와 병사를 고르고, 하루가 끝나면 결과를 낸다. 화면은 없다.
## 금화와 식량은 고를 때 내고, 취소하면 돌려받는다.

## 하루 훈련의 결과. 병사 한 명마다 하나
class Result:
	var soldier: Soldier
	## 인구에서 새로 된 병사인지. 이때 아래 값은 모두 0이다
	var is_new: bool = false
	var experience: float = 0.0
	var levels: int = 0
	## 레벨이 올라 오른 능력치. 이름 -> 오른 양
	var gained: Dictionary[StringName, float] = {}
	## 다쳐서 줄어든 체력. 0이면 다치지 않았다
	var hp_lost: float = 0.0


var rules: TrainingRules
var roster: Roster
var village: Village
## 오늘 병사가 될 인구의 병종. 고르는 순간 인구에서 빠지므로, 오늘 식량을 먹는 병사 수에 이 수를 더해야 한다
var recruits: Array[UnitData] = []
## 오늘 다시 훈련하는 병사와 정예
var trainees: Array[UnitData] = []
## 바꿀 때까지 날마다 가르친다
var teachers: Array[UnitData] = []
## 연구소가 있는지. 그 뒤로는 마법사가 훈련하다 레벨이 오르면 AP 대신 AD가 오른다
var has_lab: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(new_rules: TrainingRules, new_roster: Roster, new_village: Village, random_seed: int) -> void:
	rules = new_rules
	roster = new_roster
	village = new_village
	_rng.seed = random_seed


## 오늘 더 훈련할 수 있는 수
func places_left() -> int:
	var used: int = recruits.size()
	for unit: UnitData in trainees:
		used += unit.slot_cost
	return rules.daily_limit - used


## 교관이나 훈련으로 오늘 훈련소에 있는지. 정찰을 보낼 때 뺀다
func has(unit: UnitData) -> bool:
	return unit in trainees or unit in teachers


## 오늘 한 명을 더 병사로 만들 때 드는 금화. 이미 낸 금화로 되면 0
func next_gold() -> int:
	return rules.gold_for(recruits.size() + 1) - rules.gold_for(recruits.size())


func can_recruit() -> bool:
	return places_left() > 0 and village.farmers() > 0 and village.gold >= next_gold()


## 농사짓던 사람 한 명을 병사로 훈련한다. 할 수 없으면 아무것도 바꾸지 않고 false.
func recruit(kind: UnitData) -> bool:
	if kind not in rules.kinds or not can_recruit():
		return false
	village.gold -= next_gold()
	village.people -= 1
	recruits.append(kind)
	village.changed.emit()
	return true


func cancel_recruit(kind: UnitData) -> bool:
	if kind not in recruits:
		return false
	recruits.erase(kind)
	village.people += 1
	village.gold += next_gold()
	village.changed.emit()
	return true


func can_train(unit: UnitData) -> bool:
	return roster.soldier_of(unit) != null and not has(unit) and places_left() >= unit.slot_cost and village.food >= rules.extra_food


## 병사나 정예를 다시 훈련한다. 할 수 없으면 아무것도 바꾸지 않고 false.
func train(unit: UnitData) -> bool:
	if not can_train(unit):
		return false
	trainees.append(unit)
	village.food -= rules.extra_food
	village.changed.emit()
	return true


func can_teach(unit: UnitData) -> bool:
	return roster.soldier_of(unit) != null and not has(unit) and teachers.size() < rules.max_teachers


func teach(unit: UnitData) -> bool:
	if not can_teach(unit):
		return false
	teachers.append(unit)
	return true


## 훈련이나 교관에서 뺀다. 훈련소에 없으면 false.
func leave(unit: UnitData) -> bool:
	if unit in trainees:
		trainees.erase(unit)
		village.food += rules.extra_food
		village.changed.emit()
		return true
	if unit in teachers:
		teachers.erase(unit)
		return true
	return false


## 지금 교관으로 받는 경험치의 배율. 1.2 = 20% 더 받음
func exp_rate() -> float:
	var rate: float = 1.0
	for unit: UnitData in teachers:
		var teacher: Soldier = roster.soldier_of(unit)
		# 전투나 정찰에서 죽은 교관은 세지 않는다
		if teacher != null:
			rate += rules.bonus_of(teacher)
	return rate


## 이 유닛이 오늘 훈련하면 얻을 경험치. 고르기 전에 보여줄 때도 쓴다.
func exp_of(unit: UnitData) -> float:
	return rules.exp_for(roster.soldier_of(unit).level) * exp_rate()


## 하루를 끝낸다. 회복한 뒤에 다치도록 roster.end_day() 다음에 부른다. 새 병사를 대기 목록에 넣는 일은 부른 쪽이 한다.
func end_day() -> Array[Result]:
	teachers = teachers.filter(func(unit: UnitData) -> bool: return roster.soldier_of(unit) != null)
	var results: Array[Result] = []
	for unit: UnitData in trainees:
		var soldier: Soldier = roster.soldier_of(unit)
		if soldier != null:
			results.append(_train(soldier))
	for kind: UnitData in recruits:
		var result: Result = Result.new()
		result.soldier = roster.recruit(kind)
		result.is_new = true
		results.append(result)
	trainees.clear()
	recruits.clear()
	return results


func _train(soldier: Soldier) -> Result:
	var result: Result = Result.new()
	result.soldier = soldier
	result.experience = exp_of(soldier.unit)
	var before: Dictionary[StringName, float] = soldier.growth()
	result.levels = roster.gain(soldier.unit, result.experience, has_lab)
	var after: Dictionary[StringName, float] = soldier.growth()
	for stat: StringName in after:
		if after[stat] != before.get(stat, 0.0):
			result.gained[stat] = after[stat] - before.get(stat, 0.0)
	if _rng.randf() < rules.hurt_chance:
		result.hp_lost = soldier.hurt(soldier.unit.stats.max_hp * rules.hurt_share)
	return result
