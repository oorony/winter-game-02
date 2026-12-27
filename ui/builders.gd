class_name Builders
extends RefCounted
## 건설소 사람들이 하는 일: 성벽 수리와 건물 짓기. 화면은 없다.
## 일 하나에 한 명이 붙는다. 쉬는 사람과 금화가 있으면 여러 일을 함께 한다.

const REPAIR: RepairRules = preload("res://data/repair.tres")
const BATTLE: BattleConfig = preload("res://data/battle.tres")

var buildings: Buildings
var keeper: WallKeeper = WallKeeper.new(REPAIR, BATTLE)
var plans: Array[BuildPlan]
## 짓는 중인 건물
var building: Array[Buildings.Kind] = []


func _init(new_buildings: Buildings, new_plans: Array[BuildPlan]) -> void:
	buildings = new_buildings
	plans = new_plans


## 이 빈터에 지을 수 있는 건물. 아직 계획이 없으면 null
func plan_of(kind: Buildings.Kind) -> BuildPlan:
	for plan: BuildPlan in plans:
		if plan.kind == kind:
			return plan
	return null


func total() -> int:
	return buildings.workers_at(Buildings.Kind.BUILDER)


## 쉬는 사람 수. 굶어서 사람이 저절로 빠져도 하던 일은 이어지므로 0보다 작아질 수 있다
func idle() -> int:
	return total() - keeper.busy_workers() - building.size()


func can_repair(cell: int) -> bool:
	return keeper.can_repair(cell, idle(), buildings.village.gold)


## 돌려준 일을 RunState.jobs에 넣는다. 시작할 수 없으면 아무것도 바꾸지 않고 null.
func repair(cell: int) -> DayJob:
	return keeper.start_repair(cell, idle(), buildings.village)


func can_build(plan: BuildPlan) -> bool:
	return idle() > 0 and buildings.village.gold >= plan.gold and not buildings.is_built(plan.kind) and plan.kind not in building


## repair()와 같은 방법으로 쓴다.
func build(plan: BuildPlan) -> DayJob:
	if not can_build(plan):
		return null
	var job: DayJob = DayJob.new("%s 짓기" % Buildings.NAMES[plan.kind], plan.days)
	job.finished.connect(_finish.bind(plan.kind))
	building.append(plan.kind)
	buildings.village.gold -= plan.gold
	buildings.village.changed.emit()
	return job


func _finish(kind: Buildings.Kind) -> void:
	building.erase(kind)
	buildings.built.append(kind)
