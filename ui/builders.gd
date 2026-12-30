class_name Builders
extends RefCounted
## 건설소 사람들이 하는 일: 성벽 수리와 건물 짓기. 화면은 없다.
## 일 하나에 한 명이 붙는다. 쉬는 사람과 금화가 있으면 여러 일을 함께 한다.

const REPAIR: RepairRules = preload("res://data/repair.tres")
const BATTLE: BattleConfig = preload("res://data/battle.tres")
const CRAFT: CraftRules = preload("res://data/craft.tres")
const FORGE: ForgeRules = preload("res://data/forge.tres")

var buildings: Buildings
## 건설소와 대장간의 사람
var crew: Crew
var keeper: WallKeeper = WallKeeper.new(REPAIR, BATTLE)
var plans: Array[BuildPlan]
## 만들어 둔 방어시설. Forge.defenses를 그대로 받아 함께 쓴다
var defenses: Array[Defense] = []
## 고치는 중인 방어시설. 고치는 동안에도 쓸 수 있다
var fixing: Array[Defense] = []
## 짓는 중인 건물
var building: Array[Buildings.Kind] = []


func _init(new_buildings: Buildings, new_plans: Array[BuildPlan]) -> void:
	buildings = new_buildings
	crew = Crew.new(CRAFT, FORGE, buildings.village)
	plans = new_plans


## 이 건물을 짓는 데 드는 날과 금화. 지을 수 없는 건물이면 null
func plan_of(kind: Buildings.Kind) -> BuildPlan:
	for plan: BuildPlan in plans:
		if plan.kind == kind:
			return plan
	return null


func total() -> int:
	return crew.at(Crafter.Skill.BUILD).size()


## 쉬는 사람 수
func idle() -> int:
	return crew.idle_at(Crafter.Skill.BUILD).size()


## days일짜리 일에 실제로 걸리는 날. 쉬는 사람 가운데 기술이 가장 높은 사람이 맡는다
func days_for(days: int) -> int:
	var idle_crew: Array[Crafter] = crew.idle_at(Crafter.Skill.BUILD)
	return days if idle_crew.is_empty() else crew.rules.days_for(idle_crew[0].level(Crafter.Skill.BUILD), days)


## 쉬는 사람이 지금 바로 짓거나 고칠 수 있는 것이 있는지
func has_work() -> bool:
	return idle() > 0 and (plans.any(can_build) or damaged_defenses().any(func(one: Defense) -> bool: return can_fix(one) or can_fix(one, true)) or keeper.damaged_cells().any(func(cell: int) -> bool: return can_repair(cell) or can_repair_with_goods(cell)))


func can_repair(cell: int) -> bool:
	return keeper.can_repair(cell, idle(), buildings.village.gold)


## 금화 대신 나무와 돌로 고칠 수 있는지
func can_repair_with_goods(cell: int) -> bool:
	return keeper.can_repair_with_goods(cell, idle(), buildings.village)


## 돌려준 일을 RunState.jobs에 넣는다. 시작할 수 없으면 아무것도 바꾸지 않고 null.
func repair(cell: int, with_goods: bool = false) -> DayJob:
	return _give(keeper.start_repair(cell, idle(), buildings.village, with_goods))


## 다친 방어시설. 1회용은 고치지 않는다. 고치는 중인 것은 빠진다
func damaged_defenses() -> Array[Defense]:
	return defenses.filter(func(one: Defense) -> bool: return one.hp < one.data.max_hp and not one.data.is_single_use and one not in fixing)


## with_goods: 금화 대신 나무와 돌로
func can_fix(defense: Defense, with_goods: bool = false) -> bool:
	var village: Village = buildings.village
	if idle() <= 0 or defense not in damaged_defenses():
		return false
	return village.goods() >= REPAIR.defense_goods_for(defense) if with_goods else village.gold >= REPAIR.defense_gold_for(defense)


## repair()와 같은 방법으로 쓴다.
func fix(defense: Defense, with_goods: bool = false) -> DayJob:
	if not can_fix(defense, with_goods):
		return null
	var job: DayJob = DayJob.new("%s 수리" % defense.data.display_name, REPAIR.defense_days, DayJob.Kind.REPAIR)
	job.finished.connect(_finish_fixing.bind(defense))
	fixing.append(defense)
	if with_goods:
		buildings.village.spend_goods(REPAIR.defense_goods_for(defense))
	else:
		buildings.village.gold -= REPAIR.defense_gold_for(defense)
	buildings.village.changed.emit()
	return _give(job)


## 고치는 동안 부서져서 사라졌으면 아무 일도 없다
func _finish_fixing(defense: Defense) -> void:
	fixing.erase(defense)
	if defense in defenses:
		defense.hp = defense.data.max_hp


func can_build(plan: BuildPlan) -> bool:
	return why_not(plan).is_empty()


## 지을 수 없는 까닭. 지을 수 있으면 비어 있다
func why_not(plan: BuildPlan) -> String:
	if buildings.is_built(plan.kind):
		return "이미 지음"
	if plan.kind in building:
		return "짓는 중"
	if plan.kind in buildings.locked:
		return buildings.locked[plan.kind]
	if idle() <= 0:
		return "쉬는 사람 없음"
	return "금화 부족" if buildings.village.gold < plan.gold else ""


## repair()와 같은 방법으로 쓴다.
func build(plan: BuildPlan) -> DayJob:
	if not can_build(plan):
		return null
	var job: DayJob = DayJob.new("%s 짓기" % Buildings.NAMES[plan.kind], plan.days, DayJob.Kind.BUILD, plan.kind)
	job.finished.connect(_finish.bind(plan.kind))
	building.append(plan.kind)
	buildings.village.gold -= plan.gold
	buildings.village.changed.emit()
	return _give(job)


func _give(job: DayJob) -> DayJob:
	if job != null:
		crew.work_on(job, crew.idle_at(Crafter.Skill.BUILD)[0])
	return job


func _finish(kind: Buildings.Kind) -> void:
	building.erase(kind)
	buildings.built.append(kind)
