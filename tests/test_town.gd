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


func _place(town: Town, kind: Buildings.Kind) -> TownBuilding:
	return town.places.filter(func(place: TownBuilding) -> bool: return place.kind == kind)[0]


func test_pressing_a_building_opens_it() -> void:
	var town: Town = await _open_town(_buildings())
	var opened: Array = []
	town.castle_opened.connect(func() -> void: opened.append("왕의 건물"))
	town.building_opened.connect(func(kind: Buildings.Kind) -> void: opened.append(kind))
	town.lot_opened.connect(func(plan: BuildPlan) -> void: opened.append(plan))
	town.castle.pressed.emit()
	for kind: Buildings.Kind in [TRAINING, BUILDER, Buildings.Kind.FORGE]:
		_place(town, kind).pressed.emit()
	check(opened == ["왕의 건물", TRAINING, BUILDER, PLANS[0]], "건물은 바로 열리고 빈터는 지을 건물을 알려줌")
	for place: TownBuilding in town.places:
		check(place.disabled == (place.kind == Buildings.Kind.INN), "%s: 아직 없는 기능만 막힘" % Buildings.NAMES[place.kind])
	town.queue_free()


func test_new_village_replaces_the_old_one() -> void:
	var old: Buildings = _buildings()
	var town: Town = await _open_town(old)
	old.add(BUILDER)
	check(_place(town, BUILDER)._count == 1 and town.farmers_label.text.begins_with("농사짓는 사람 %d명 " % (RULES.start_people - 1)), "배정하면 마을에도 보임")
	town.show_town(Builders.new(_buildings(), PLANS), 0)
	old.add(BUILDER)
	check(_place(town, BUILDER)._count == 0, "새 마을은 비어 있고, 옛 마을이 바뀌어도 그대로")
	town.queue_free()


func test_everything_has_its_own_place() -> void:
	var town: Town = await _open_town(_buildings())
	var boxes: Array[Rect2] = []
	for place: TownBuilding in town.places + [town.castle]:
		boxes.append(place.get_rect())
	for i: int in FieldMap.COLUMNS * FieldMap.ROWS * 2:
		boxes.append(Rect2(town.fields._place_of(i), FieldMap.FIELD_SIZE))
	for i: int in boxes.size():
		var is_inside: bool = Rect2(Vector2.ZERO, Town.AREA).encloses(boxes[i])
		# 위쪽 반원에서는 네 귀퉁이가 성벽 안쪽이어야 한다
		for corner: Vector2 in [boxes[i].position, Vector2(boxes[i].end.x, boxes[i].position.y)]:
			is_inside = is_inside and (corner.y > TownWall.CENTER.y or (corner.distance_to(TownWall.CENTER) < TownWall.RADIUS - TownWall.THICKNESS / 2.0 and corner.y > TownWall.front_rect().end.y))
		check(is_inside, "%d번째 자리는 성벽 안에 있음" % i)
		check(boxes.slice(i + 1).all(func(other: Rect2) -> bool: return not boxes[i].intersects(other)), "%d번째 자리는 다른 것과 겹치지 않음" % i)
	check(town.fields.level_colors.size() == RULES.food_by_level.size(), "단계마다 색이 있음")
	town.queue_free()


func test_looking_around() -> void:
	var town: Town = await _open_town(_buildings())
	town.set_anchors_preset(Control.PRESET_TOP_LEFT)
	town.size = Vector2(1280.0, 720.0)
	town.look_at_gate()
	check(town.ground.position == Vector2.ZERO and town.ground.scale == Vector2.ONE, "처음에는 성문이 보이는 맨 위")
	town._center.y = 5000.0
	town._fit()
	check_near(town.ground.position.y, 720.0 - Town.AREA.y, 0.01, "아래로 끝까지 가도 마을 밖은 보이지 않음")
	town._zoom_at(Vector2(640.0, 360.0), 100.0)
	check_near(town.ground.scale.x, town.max_zoom, 0.01, "정한 만큼만 확대됨")
	town._zoom_at(Vector2(640.0, 360.0), 0.01)
	check_near(town.ground.scale.x, 1.0, 0.01, "마을 밖이 보이게 축소되지 않음")
	town.queue_free()


func test_only_damaged_wall_can_be_pressed() -> void:
	var town: Town = await _open_town(_buildings())
	var keeper: WallKeeper = town._builders.keeper
	keeper.wall.damage(0, INF)
	keeper.wall.damage(Field.GATE_FIRST_CELL + 1, INF)
	for cell: int in Field.WALL_CELLS:
		var first: int = Field.GATE_FIRST_CELL if Field.is_gate_cell(cell) else cell
		check(TownWall.cell_at(TownWall.place_of(cell)) == first, "%d번 칸의 자리를 알아냄" % cell)
		check(town.wall._has_point(TownWall.place_of(cell)) == (first in [0, Field.GATE_FIRST_CELL]), "%d번: 다친 곳만 눌림" % cell)
	for angle: float in [-PI + 0.2, -PI + 0.8, -0.8, -0.2]:
		check(TownWall.cell_at(TownWall.CENTER + Vector2.from_angle(angle) * TownWall.RADIUS) == -1, "전투가 없는 옆 성벽은 부서지는 칸이 아님")
	check(not town.wall._has_point(TownWall.CENTER), "성벽이 아닌 곳은 안 눌림")
	var pressed: Array[int] = []
	town.wall.cell_pressed.connect(func(cell: int) -> void: pressed.append(cell))
	for cell: int in keeper.damaged_cells():
		for spot: Vector2 in [TownWall.place_of(cell), TownWall._mark_place(cell)]:
			var click: InputEventMouseButton = InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			click.position = spot
			check(town.wall._has_point(spot), "고칠 성벽과 그 아래 느낌표가 모두 눌림")
			town.wall._gui_input(click)
	check(pressed == [0, 0, Field.GATE_FIRST_CELL, Field.GATE_FIRST_CELL], "느낌표를 눌러도 그 칸이 열림")
	keeper.repairing.append(0)
	check(not town.wall._has_point(TownWall.place_of(0)), "수리 중인 곳은 다시 안 눌림")
	town.queue_free()
