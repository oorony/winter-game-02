class_name Crew
extends RefCounted
## 건설소와 대장간에서 일하는 사람 모두. 자리를 정하고, 일을 맡기고, 일을 마치면 기술을 올린다. 화면은 없다. 규칙은 docs/builders.md
## 농사짓던 사람은 앉아만 있으면 일반 인구라 Village.workers로 세고, 첫 일을 시작하면 기술자가 되어 Village.people에서 빠진다.
## 기술자의 식량은 병사 수에 eaters()를 더해 센다.

var rules: CraftRules
var forge: ForgeRules
var village: Village
## 자리에 앉은 사람
var members: Array[Crafter] = []
## 자리 없이 쉬는 기술자. 정예는 여기에 들지 않는다
var resting: Array[Crafter] = []
## 자리를 떠난 정예. 다시 오면 기술이 이어진다
var _away: Dictionary[UnitData, Crafter] = {}


func _init(new_rules: CraftRules, new_forge: ForgeRules, new_village: Village) -> void:
	rules = new_rules
	forge = new_forge
	village = new_village
	village.changed.connect(_drop_missing)


## 자리의 수. 건설소는 네 명, 대장간은 한 명
func seats(place: Crafter.Skill) -> int:
	return forge.workers if place == Crafter.Skill.SMITH else village.rules.workers_per_building


## 그곳에 앉은 사람. 그곳의 기술이 높은 사람이 앞에 온다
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
	return at(place).size() < seats(place)


## 이 정예가 지금 자리에 앉아 있는지
func has(unit: UnitData) -> bool:
	return members.any(func(one: Crafter) -> bool: return one.unit == unit)


## 식량을 먹는 병사 수에 더할 기술자. 쉬는 사람도 먹는다. 정예는 이미 병사로 세므로 뺀다
func eaters() -> int:
	return resting.size() + members.filter(func(one: Crafter) -> bool: return one.unit == null and one.is_trained).size()


## 앉아 있지만 아직 일반 인구인 사람의 수. Village.workers에 들어 있다
func helpers() -> int:
	return members.filter(func(one: Crafter) -> bool: return one.is_helper()).size()


## 농사짓던 사람 한 명을 앉힌다. 자리나 사람이 없으면 아무것도 바꾸지 않고 null.
func add_farmer(place: Crafter.Skill) -> Crafter:
	if not has_room(place) or village.farmers() <= 0:
		return null
	village.assign(village.workers + 1)
	var one: Crafter = Crafter.new(rules, place)
	members.append(one)
	return one


## 쉬던 기술자를 앉힌다. 자리가 없거나 쉬는 사람이 아니면 false.
func seat(one: Crafter, place: Crafter.Skill) -> bool:
	if one not in resting or not has_room(place):
		return false
	resting.erase(one)
	one.place = place
	members.append(one)
	return true


## 정예를 앉힌다. 자리가 없거나 이미 앉은 정예면 null.
func add_elite(unit: UnitData, place: Crafter.Skill) -> Crafter:
	if not unit.is_elite or has(unit) or not has_room(place):
		return null
	var one: Crafter = _away.get(unit, Crafter.new(rules, place, unit))
	_away.erase(unit)
	one.place = place
	members.append(one)
	return one


## 자리에서 뺀다. 기술자는 기술을 지닌 채 쉬고, 정예도 기술이 남고, 아직 일반 인구면 농사로 돌아간다. 일하는 중이면 false.
func leave(one: Crafter) -> bool:
	if one not in members or one.is_busy():
		return false
	members.erase(one)
	if one.unit != null:
		_away[one.unit] = one
	elif one.is_trained:
		resting.append(one)
	else:
		village.assign(village.workers - 1)
	return true


## 기술자를 농부로 돌린다. 기술을 모두 잃으므로 먼저 경고한다. 앉아 있어도 쉬고 있어도 되고, 일하는 중이거나 기술자가 아니면 false.
func to_farmer(one: Crafter) -> bool:
	if one.is_busy() or not one.is_trained or (one not in members and one not in resting):
		return false
	members.erase(one)
	resting.erase(one)
	village.people += 1
	village.changed.emit()
	return true


## 정예가 죽었을 때 부른다. 하던 일은 이어지고, 그 자리는 바로 빈다.
func forget(unit: UnitData) -> void:
	members = members.filter(func(one: Crafter) -> bool: return one.unit != unit)
	_away.erase(unit)


## 막 시작한 일(DayJob)을 맡긴다. 앉은 곳의 기술만큼 날을 줄이고, 다 되면 걸린 날만큼 경험치를 준다.
## 쉬는 중인 사람이 아니면 아무것도 바꾸지 않고 false.
func work_on(job: DayJob, one: Crafter) -> bool:
	if one not in members or one.is_busy():
		return false
	job.days_left = rules.days_for(one.level(one.place), job.days_left)
	one.doing = job.title
	job.finished.connect(_finish.bind(one, job.days_left))
	if one.is_helper():
		one.is_trained = true
		village.people -= 1
		village.assign(village.workers - 1)
	return true


func _finish(one: Crafter, days: int) -> void:
	one.doing = ""
	one.gain(one.place, days)


## 굶어서 인구가 줄어 Village.workers가 모자라면, 아직 일반 인구인 사람부터 자리를 비운다.
func _drop_missing() -> void:
	while helpers() > village.workers:
		members.erase(members.filter(func(one: Crafter) -> bool: return one.is_helper()).back())
