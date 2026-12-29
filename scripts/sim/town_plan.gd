class_name TownPlan
extends RefCounted
## 이번 판의 건물이 서 있는 자리. 짓는 중인 것도 든다. 놓고 옮기는 규칙만 있고 화면은 없다.
## 자리는 도트이고 언제나 땅의 왼쪽 위다. 비킨 집은 그림일 뿐이라 인구는 바뀌지 않는다.

var builders: Builders
var spots: Dictionary[StringName, Vector2] = {}


func _init(new_builders: Builders) -> void:
	builders = new_builders
	for building: String in TownLayout.data["start"]:
		spots[StringName(building)] = TownLayout.to_vector(TownLayout.data["start"][building])


## 자리표에서 쓰는 건물의 이름
static func name_of(kind: Buildings.Kind) -> StringName:
	return StringName(Buildings.Kind.keys()[kind].to_lower())


## 다 지은 건물은 언제든 공짜로 옮긴다. 본성은 자리표에 없어서 못 옮긴다
func can_move(kind: Buildings.Kind) -> bool:
	return builders.buildings.is_built(kind) and name_of(kind) in spots


## 마우스가 가리킨 자리에서 가장 가까운 놓을 수 있는 자리. 없으면 Vector2.INF
func nearest(kind: Buildings.Kind, wanted: Vector2) -> Vector2:
	return TownLayout.nearest(name_of(kind), wanted, spots)


## 옮겼으면 true. 못 놓는 자리면 그대로 둔다
func move(kind: Buildings.Kind, at: Vector2) -> bool:
	if not can_move(kind) or not TownLayout.can_place(name_of(kind), at, spots):
		return false
	spots[name_of(kind)] = at
	return true


## 놓는 순간 금화를 내고 공사를 시작한다. 돌려준 일을 RunState.jobs에 넣는다. 시작할 수 없으면 아무것도 바꾸지 않고 null.
func build(plan: BuildPlan, at: Vector2) -> DayJob:
	if not TownLayout.can_place(name_of(plan.kind), at, spots):
		return null
	var job: DayJob = builders.build(plan)
	if job != null:
		spots[name_of(plan.kind)] = at
	return job
