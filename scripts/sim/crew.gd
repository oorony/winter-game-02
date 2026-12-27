class_name Crew
extends RefCounted
## 건설소와 대장간에서 일하는 사람 모두. 자리를 정하고, 일을 맡기고, 일을 마치면 기술을 올린다. 화면은 없다.
## 인구에서 온 사람은 병사처럼 Village.people에서 빠진다. 그래서 식량을 먹는 병사 수에 eaters()를 더해야 한다.

var rules: CraftRules
var village: Village
var members: Array[Crafter] = []
## 자리를 떠난 정예. 다시 오면 기술이 이어진다
var _away: Dictionary[UnitData, Crafter] = {}


func _init(new_rules: CraftRules, new_village: Village) -> void:
	rules = new_rules
	village = new_village


## 그곳에 있는 사람. 그곳의 기술이 높은 사람이 앞에 온다
func at(place: Crafter.Skill) -> Array[Crafter]:
	var here: Array[Crafter] = []
	for one: Crafter in members:
		if one.place != place:
			continue
		var index: int = here.size()
		while index > 0 and here[index - 1].level(place) < one.level(place):
			index -= 1
		here.insert(index, one)
	return here


func idle_at(place: Crafter.Skill) -> Array[Crafter]:
	return at(place).filter(func(one: Crafter) -> bool: return not one.is_busy())


func has_room(place: Crafter.Skill) -> bool:
	return at(place).size() < village.rules.workers_per_building


## 이 정예가 지금 일하는 자리에 있는지
func has(unit: UnitData) -> bool:
	return members.any(func(one: Crafter) -> bool: return one.unit == unit)


## 식량을 먹는 병사 수에 더할 사람. 정예는 이미 병사로 세므로 빼고 센다
func eaters() -> int:
	return members.filter(func(one: Crafter) -> bool: return one.unit == null).size()


## 농사짓던 사람 한 명을 데려온다. 자리나 사람이 없으면 아무것도 바꾸지 않고 null.
func add_farmer(place: Crafter.Skill) -> Crafter:
	if not has_room(place) or village.farmers() <= 0:
		return null
	var one: Crafter = Crafter.new(rules, place)
	members.append(one)
	village.people -= 1
	village.changed.emit()
	return one


## 정예를 앉힌다. 자리가 없거나 이미 일하는 정예면 null.
func add_elite(unit: UnitData, place: Crafter.Skill) -> Crafter:
	if not unit.is_elite or has(unit) or not has_room(place):
		return null
	var one: Crafter = _away.get(unit, Crafter.new(rules, place, unit))
	_away.erase(unit)
	one.place = place
	members.append(one)
	return one


## 건설소와 대장간 사이를 옮긴다. 기술은 그대로다. 일하는 중이거나 자리가 없으면 false.
func move(one: Crafter, place: Crafter.Skill) -> bool:
	if one not in members or one.is_busy() or one.place == place or not has_room(place):
		return false
	one.place = place
	return true


## 자리에서 뺀다. 인구에서 온 사람은 농사로 돌아가며 기술을 모두 잃고, 정예는 기술을 지킨다. 일하는 중이면 false.
func leave(one: Crafter) -> bool:
	if one not in members or one.is_busy():
		return false
	members.erase(one)
	if one.unit != null:
		_away[one.unit] = one
	else:
		village.people += 1
		village.changed.emit()
	return true


## 정예가 죽었을 때 부른다. 하던 일은 이어지고, 그 자리는 바로 빈다.
func forget(unit: UnitData) -> void:
	members = members.filter(func(one: Crafter) -> bool: return one.unit != unit)
	_away.erase(unit)


## 이 사람들이 days일짜리 일을 끝내는 데 걸리는 날. 여럿이면 평균 레벨로 정한다. 고르기 전에 보여줄 때도 쓴다.
func days_for(team: Array[Crafter], skill: Crafter.Skill, days: int) -> int:
	var total: int = team.reduce(func(sum: int, one: Crafter) -> int: return sum + one.level(skill), 0)
	@warning_ignore("integer_division")
	return rules.days_for(total / team.size(), days)


## 막 시작한 일(DayJob)을 맡긴다. 기술만큼 날을 줄이고, 다 되면 걸린 날만큼 저마다 경험치를 준다.
## 한 명이라도 쉬고 있지 않거나 다른 곳에 있으면 아무것도 바꾸지 않고 false.
func work_on(job: DayJob, team: Array[Crafter], skill: Crafter.Skill) -> bool:
	if team.is_empty() or team.any(func(one: Crafter) -> bool: return one not in members or one.is_busy() or one.place != skill):
		return false
	job.days_left = days_for(team, skill, job.days_left)
	for one: Crafter in team:
		one.doing = job.title
	job.finished.connect(_finish.bind(team.duplicate(), skill, job.days_left))
	return true


func _finish(team: Array[Crafter], skill: Crafter.Skill, days: int) -> void:
	for one: Crafter in team:
		one.doing = ""
		one.gain(skill, days)
