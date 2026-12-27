extends TestCase
## 마을 화면과 건물 인원 배정 (이슈 #46)

const RULES: VillageRules = preload("res://data/village_rules.tres")
const PLANS: Array[BuildPlan] = [preload("res://data/buildings/forge.tres")]
const TRAINING: Buildings.Kind = Buildings.Kind.TRAINING
const BUILDER: Buildings.Kind = Buildings.Kind.BUILDER


func _buildings(people: int = RULES.start_people) -> Buildings:
	var village: Village = Village.new(RULES)
	village.people = people
	return Buildings.new(village)


func _open_town(buildings: Buildings) -> Town:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var town: Town = (load("res://ui/town.tscn") as PackedScene).instantiate()
	tree.root.add_child(town)
	town.show_town(Builders.new(buildings, PLANS), 0)
	return town


func test_a_person_works_in_one_place_only() -> void:
	var buildings: Buildings = _buildings()
	var village: Village = buildings.village
	var meals: int = village.meals(0)
	check(buildings.add(BUILDER) and buildings.add(BUILDER) and buildings.add(BUILDER), "건물에 배정함")
	check(village.workers == 3 and village.farmers() == RULES.start_people - 3, "배정한 만큼 농사에서 빠짐")
	check(village.people == RULES.start_people, "전체 인구는 그대로")
	check(village.meals(0) == meals + 3 * (RULES.worker_eats - RULES.farmer_eats), "배정한 사람은 더 많이 먹음")
	check(buildings.remove(BUILDER) and buildings.workers_at(BUILDER) == 2 and village.workers == 2, "빼면 농사로 돌아감")


func test_limits() -> void:
	var buildings: Buildings = _buildings()
	for i: int in RULES.workers_per_building:
		check(buildings.add(BUILDER), "%d명째 배정" % (i + 1))
	check(not buildings.add(BUILDER) and buildings.workers_at(BUILDER) == RULES.workers_per_building, "자리가 차면 더 못 보냄")
	check(not buildings.remove(TRAINING) and buildings.village.workers == RULES.workers_per_building, "없는 사람은 못 뺌")
	check(not _buildings().add(TRAINING), "훈련소에는 일반 인구를 못 보냄")
	check(not buildings.add(Buildings.Kind.INN) and not buildings.add(Buildings.Kind.CASTLE), "할 일이 없는 건물에는 못 보냄")
	var small: Buildings = _buildings(1)
	check(small.add(BUILDER) and not small.add(BUILDER), "농사짓는 사람이 없으면 못 보냄")


func test_workers_leave_when_people_are_gone() -> void:
	var buildings: Buildings = _buildings(5)
	for i: int in 4:
		buildings.add(BUILDER)
	buildings.village.people = 2
	buildings.village.end_day(1000)
	check(buildings.total() == buildings.village.workers and buildings.total() <= buildings.village.people, "남은 사람보다 많이 일하지 않음")
	check(buildings.workers_at(BUILDER) == buildings.village.people, "사람이 줄어든 만큼 빠짐")


func test_screen_assigns_people() -> void:
	var buildings: Buildings = _buildings()
	var town: Town = await _open_town(buildings)
	for place: TownBuilding in town.places:
		if place.kind == BUILDER:
			place.pressed.emit()
	check(town.name_label.text == "건설소" and town.remove_button.disabled, "누른 건물의 설명이 보임")
	for i: int in RULES.workers_per_building:
		town.add_button.pressed.emit()
	check(buildings.workers_at(BUILDER) == RULES.workers_per_building and buildings.workers_at(TRAINING) == 0, "고른 건물에만 보냄")
	check(town.add_button.disabled and town.count_label.text == "4 / 4명", "자리가 차면 버튼이 막힘")
	check(town.farmers_label.text.begins_with("농사짓는 사람 %d명 " % (RULES.start_people - 4)), "농사짓는 사람이 줄어 보임")
	town.remove_button.pressed.emit()
	check(buildings.workers_at(BUILDER) == 3 and not town.add_button.disabled, "뺄 수 있음")
	town.queue_free()


func test_castle_goes_back_and_inn_is_closed() -> void:
	var town: Town = await _open_town(_buildings())
	var opened: Array[int] = [0]
	town.castle_opened.connect(func() -> void: opened[0] += 1)
	town.castle.pressed.emit()
	check(opened[0] == 1, "왕의 건물을 누르면 알림")
	for place: TownBuilding in town.places:
		check(place.disabled == (place.kind in [Buildings.Kind.INN, Buildings.Kind.FORGE]), "%s: 아직 없는 기능만 막힘" % Buildings.NAMES[place.kind])
	town.queue_free()


func test_new_village_replaces_the_old_one() -> void:
	var old: Buildings = _buildings()
	var town: Town = await _open_town(old)
	town._pick(BUILDER)
	town.add_button.pressed.emit()
	town.show_town(Builders.new(_buildings(), PLANS), 0)
	check(town.count_label.text == "0 / 4명", "새 마을은 비어 있음")
	old.add(BUILDER)
	check(town.count_label.text == "0 / 4명", "옛 마을이 바뀌어도 그대로")
	town.queue_free()


func test_fields_stay_inside_the_screen() -> void:
	var town: Town = await _open_town(_buildings())
	var screen: Rect2 = Rect2(Vector2.ZERO, town.fields.size)
	var middle: Rect2 = Rect2(town.places[0].get_global_rect()).merge(town.places[1].get_global_rect())
	for i: int in FieldMap.COLUMNS * FieldMap.ROWS * 2:
		var box: Rect2 = Rect2(town.fields._place_of(i), FieldMap.FIELD_SIZE)
		check(screen.encloses(box) and not middle.intersects(box), "밭 %d은 화면 안에 있고 건물과 겹치지 않음" % i)
	check(town.fields.level_colors.size() == RULES.food_by_level.size(), "단계마다 색이 있음")
	town.queue_free()
