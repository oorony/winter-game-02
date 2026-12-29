extends TestCase
## 건물을 놓고 옮기는 규칙 (이슈 #237)

const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const FORGE: Buildings.Kind = Buildings.Kind.FORGE
const INN: Buildings.Kind = Buildings.Kind.INN
## 대장간을 옮겨 볼 다른 동네의 자리
const ELSEWHERE: Vector2 = Vector2(845.0, 772.0)


func _plan(gold: int = 1000) -> TownPlan:
	var builders: Builders = RunState.new(load("res://data/run_rules.tres"), 1000.0, 1, VILLAGE).builders
	builders.buildings.village.gold = gold
	builders.crew.add_farmer(Crafter.Skill.BUILD)
	return TownPlan.new(builders)


func test_where_a_building_fits() -> void:
	var spots: Dictionary[StringName, Vector2] = {&"inn": TownLayout.slot(&"inn")}
	var slot: Vector2 = TownLayout.slot(&"forge")
	check(TownLayout.can_place(&"forge", slot, spots), "동네 안의 빈 자리에 놓임")
	check(not TownLayout.can_place(&"forge", Vector2(640.0, 700.0), spots), "길 위에는 못 놓음")
	check(not TownLayout.can_place(&"forge", Vector2(100.0, 640.0), spots), "동네 밖에는 못 놓음")
	check(not TownLayout.can_place(&"forge", spots[&"inn"] + Vector2(20.0, 5.0), spots), "다른 건물과 겹치면 못 놓음")
	var width: float = TownLayout.land(&"inn", Vector2.ZERO).size.x
	spots = {&"inn": slot - Vector2(width + 2.0, 0.0)}
	check(not TownLayout.can_place(&"forge", slot, spots), "2도트만 떨어지면 못 놓음")
	spots[&"inn"].x -= 1.0
	check(TownLayout.can_place(&"forge", slot, spots), "2도트 넘게 떨어지면 놓임")
	check(TownLayout.can_place(&"inn", spots[&"inn"] + Vector2(1.0, 0.0), {&"inn": spots[&"inn"]}), "자기 자리와는 겹쳐도 됨")


func test_snaps_to_the_nearest_place() -> void:
	var none: Dictionary[StringName, Vector2] = {}
	var slot: Vector2 = TownLayout.slot(&"forge")
	check(TownLayout.nearest(&"forge", slot + Vector2(0.3, -0.4), none) == slot, "놓을 수 있으면 그 자리의 도트에 맞춤")
	var road: Vector2 = Vector2(600.0, 650.0)
	var found: Vector2 = TownLayout.nearest(&"forge", road, none)
	check(not TownLayout.can_place(&"forge", road, none) and TownLayout.can_place(&"forge", found, none), "못 놓는 자리면 놓을 수 있는 자리로 붙음")
	check(found.distance_to(road) <= TownLayout.SNAP_REACH * sqrt(2.0), "멀리 가지는 않음")
	check(TownLayout.nearest(&"forge", Vector2(600.0, 200.0), none) == Vector2.INF, "가까이에 자리가 없으면 없다고 알림")


func test_moving_is_free() -> void:
	var plan: TownPlan = _plan()
	var village: Village = plan.builders.buildings.village
	var before: Array = [village.gold, village.people]
	var start: Vector2 = plan.spots[&"inn"]
	var houses: Array[Dictionary] = TownLayout.shown(plan.spots)
	check(plan.move(INN, ELSEWHERE) and plan.spots[&"inn"] == ELSEWHERE, "다 지은 건물을 옮김")
	check(TownLayout.shown(plan.spots) != houses, "옮긴 곳의 집이 비킴")
	check(not plan.move(INN, plan.spots[&"training"]) and plan.spots[&"inn"] == ELSEWHERE, "못 놓는 자리면 그대로")
	check(plan.move(INN, start) and TownLayout.shown(plan.spots) == houses, "되돌리면 원래 집이 모두 돌아옴")
	check([village.gold, village.people] == before, "옮겨도 금화와 인구는 그대로")
	check(not plan.can_move(Buildings.Kind.CASTLE), "본성은 못 옮김")
	check(not plan.can_move(FORGE), "아직 없는 건물은 못 옮김")


func test_building_starts_when_placed() -> void:
	var plan: TownPlan = _plan()
	var village: Village = plan.builders.buildings.village
	var forge: BuildPlan = plan.builders.plan_of(FORGE)
	var gold: int = village.gold
	check(plan.nearest(FORGE, ELSEWHERE) == ELSEWHERE and village.gold == gold, "자리를 고르기만 하면 금화를 쓰지 않음")
	check(plan.build(forge, plan.spots[&"inn"]) == null and village.gold == gold and &"forge" not in plan.spots, "못 놓는 자리면 짓지 않음")
	var job: DayJob = plan.build(forge, ELSEWHERE)
	check(job != null and village.gold == gold - forge.gold and plan.spots[&"forge"] == ELSEWHERE, "놓는 순간 금화를 내고 공사가 시작됨")
	check(not plan.can_move(FORGE) and not plan.move(FORGE, TownLayout.slot(&"forge")), "짓는 중에는 못 옮김")
	job.finished.emit()
	check(plan.move(FORGE, TownLayout.slot(&"forge")), "다 지으면 옮길 수 있음")
	check(_plan().spots.keys() == [&"training", &"inn", &"builder", &"grave"], "새 판은 처음 자리에서 시작함")


func test_no_gold_means_no_site() -> void:
	var plan: TownPlan = _plan(0)
	check(plan.build(plan.builders.plan_of(FORGE), ELSEWHERE) == null and &"forge" not in plan.spots, "금화가 모자라면 자리도 차지하지 않음")
