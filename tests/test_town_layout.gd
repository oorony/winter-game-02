extends TestCase
## 마을의 자리표와 집이 비키는 규칙 (이슈 #236)

const ORIGINAL_HOUSES: int = 117


func _all_spots() -> Dictionary[StringName, Vector2]:
	var spots: Dictionary[StringName, Vector2] = {}
	for building: String in TownLayout.data["buildings"]:
		spots[StringName(building)] = TownLayout.slot(StringName(building))
	return spots


func test_every_building_has_a_place() -> void:
	for kind: Buildings.Kind in Buildings.Kind.values():
		var building: StringName = TownPlan.name_of(kind)
		check(kind == Buildings.Kind.CASTLE or building in TownLayout.data["buildings"], "%s: 자리표에 있음" % building)
	var spots: Dictionary[StringName, Vector2] = _all_spots()
	for building: StringName in spots:
		check(TownLayout.block_of(TownLayout.land(building, spots[building])) >= 0, "%s: 동네 하나 안에 들어감" % building)
	for building: String in TownLayout.data["start"]:
		check(TownLayout.slot(building) == TownLayout.to_vector(TownLayout.data["start"][building]), "%s: 처음 자리" % building)
	check(TownLayout.block_of(Rect2(640.0, 700.0, 105.0, 39.0)) == -1, "길 위는 동네가 아님")


func test_houses_make_room_for_buildings() -> void:
	var houses: Array = TownLayout.data["houses"]
	var none: Dictionary[StringName, Vector2] = {}
	var empty: Array[Dictionary] = TownLayout.shown(none)
	check(houses.all(func(house: Dictionary) -> bool: return house in empty), "건물이 없으면 모든 집이 보임")
	check(empty.size() == houses.size() + TownLayout.data["yard"].size() + TownLayout.data["fixed"].size(), "작은 집은 보이지 않음")
	var full: Array[Dictionary] = TownLayout.shown(_all_spots())
	check(houses.slice(0, ORIGINAL_HOUSES).all(func(house: Dictionary) -> bool: return house in full), "아홉 채가 모두 서도 앞의 117채는 그대로")
	check(houses.slice(ORIGINAL_HOUSES).all(func(house: Dictionary) -> bool: return house not in full), "건물 자리의 23채는 모두 비킴")


func test_small_houses_fill_the_gap() -> void:
	# 작은 집이 둘인 집의 오른쪽 끝에만 건물을 세운다
	var house: Dictionary = TownLayout.data["houses"].filter(func(one: Dictionary) -> bool: return one["small"].size() == 2)[0]
	var foot: PackedVector2Array = TownLayout._polygon(house["foot"])
	var right: float = maxf(foot[0].x, maxf(foot[1].x, maxf(foot[2].x, foot[3].x)))
	var spots: Dictionary[StringName, Vector2] = {&"forge": Vector2(right - 12.0, foot[0].y - 25.0)}
	var shown: Array[Dictionary] = TownLayout.shown(spots)
	check(house not in shown and house["small"].any(func(small: Dictionary) -> bool: return small in shown), "비킨 집 대신 겹치지 않는 작은 집이 보임")
	spots.clear()
	check(house in TownLayout.shown(spots), "건물이 떠나면 원래 집이 돌아옴")
