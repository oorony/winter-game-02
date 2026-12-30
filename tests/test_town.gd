extends TestCase
## 마을 화면 (이슈 #46)

const RULES: VillageRules = preload("res://data/village_rules.tres")
const PLANS: Array[BuildPlan] = [preload("res://data/buildings/forge.tres"), preload("res://data/buildings/lumber.tres"), preload("res://data/buildings/mine.tres"), preload("res://data/buildings/hospital.tres"), preload("res://data/buildings/lab.tres")]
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
	town.show_town(TownPlan.new(Builders.new(buildings, PLANS)), 0)
	return town


func _place(town: Town, kind: Buildings.Kind) -> TownBuilding:
	return town.places.filter(func(place: TownBuilding) -> bool: return place.kind == kind)[0]


func test_pressing_a_building_opens_it() -> void:
	var town: Town = await _open_town(_buildings())
	var opened: Array = []
	town.castle_opened.connect(func() -> void: opened.append("왕의 건물"))
	town.building_opened.connect(func(kind: Buildings.Kind) -> void: opened.append(kind))
	town.castle.pressed.emit()
	for kind: Buildings.Kind in [TRAINING, BUILDER]:
		_place(town, kind).pressed.emit()
	check(opened == ["왕의 건물", TRAINING, BUILDER], "건물은 바로 열림")
	for place: TownBuilding in town.places:
		check(place.visible == town._buildings.is_built(place.kind) and not place.disabled, "%s: 지은 건물만 보이고 누를 수 있음" % Buildings.NAMES[place.kind])
	town.queue_free()


func test_new_village_replaces_the_old_one() -> void:
	var old: Builders = Builders.new(_buildings(), PLANS)
	var plan: TownPlan = TownPlan.new(old)
	var town: Town = await _open_town(old.buildings)
	old.crew.add_farmer(Crafter.Skill.BUILD)
	town.show_town(plan, 0)
	check(_place(town, BUILDER)._count == 1, "배정하면 마을에도 보임")
	town.show_town(TownPlan.new(Builders.new(_buildings(), PLANS)), 0)
	old.crew.add_farmer(Crafter.Skill.BUILD)
	check(_place(town, BUILDER)._count == 0, "새 마을은 비어 있고, 옛 마을이 바뀌어도 그대로")
	town.queue_free()


func test_everything_has_its_own_place() -> void:
	var town: Town = await _open_town(_buildings())
	town._buildings.built.assign(Buildings.Kind.values())
	for place: TownBuilding in town.places:
		var building: StringName = TownPlan.name_of(place.kind)
		town._plan.spots[building] = TownLayout.slot(building)
	town._refresh()
	var boxes: Array[Rect2] = []
	var all: Array = town.places + [town.castle]
	for place: TownBuilding in all:
		boxes.append(Rect2(place.position, place.size - Vector2(0.0, TownBuilding.LABEL_HEIGHT)))
	for i: int in boxes.size():
		check(Rect2(Vector2.ZERO, Town.AREA).encloses(boxes[i]) and boxes[i].end.y > TownWall.front_rect().end.y, "%d번째 건물은 성벽 안에 있음" % i)
		for j: int in range(i + 1, boxes.size()):
			if boxes[i].intersects(boxes[j]):
				check((all[i].get_index() > all[j].get_index()) == (boxes[i].end.y > boxes[j].end.y), "%d, %d번째 건물의 그림이 겹친 곳은 앞의 건물이 눌림" % [i, j])
	for i: int in TownLayout.data["fields"].size():
		check(Rect2(Vector2.ZERO, Town.AREA).encloses(FieldMap.place_of(i)) and FieldMap.place_of(i).position.y > town.castle.get_rect().end.y, "%d번째 밭은 마을 아래쪽에 있음" % i)
	check(town.fields.pictures.size() == RULES.food_by_level.size(), "단계마다 그림이 있음")
	town.queue_free()


func test_town_draws_what_stands() -> void:
	var buildings: Buildings = _buildings()
	var town: Town = await _open_town(buildings)
	var names: Callable = func() -> Array: return town.things._things.map(func(thing: TownArt.Thing) -> StringName: return thing.building).filter(func(name: StringName) -> bool: return name != &"")
	var before: int = town.things._things.size()
	check(&"training" in names.call() and &"forge" not in names.call(), "지은 건물만 서 있음")
	check(town.things._things.filter(func(thing: TownArt.Thing) -> bool: return thing.texture == TownArt.RESIDENTS).size() == buildings.village.farmers(), "농부는 있는 만큼만 서 있음")
	town._builders.building.append(Buildings.Kind.FORGE)
	town._plan.spots[&"forge"] = TownLayout.slot(&"forge")
	town._refresh()
	var forge: TownArt.Thing = town.things._things.filter(func(thing: TownArt.Thing) -> bool: return thing.building == &"forge")[0]
	check(forge.texture == load("res://assets/art/town/site.png") and town.things._things.size() < before, "짓기 시작하면 공사 중인 그림이 서고 집이 비킴")
	check(_place(town, Buildings.Kind.FORGE).disabled and _place(town, Buildings.Kind.FORGE).note == "짓는 중", "짓는 동안에는 눌리지 않음")
	var sorted: bool = true
	for i: int in range(1, town.things._things.size()):
		sorted = sorted and town.things._things[i - 1].sort <= town.things._things[i].sort
	check(sorted, "뒤에 있는 것부터 그림")
	_place(town, TRAINING).mouse_entered.emit()
	check(town.things.lit == &"training", "마우스를 올리면 밝아짐")
	_place(town, TRAINING).mouse_exited.emit()
	check(town.things.lit == &"", "치우면 돌아옴")
	town.castle.mouse_entered.emit()
	check(town.things.lit in names.call() and town.things.lit == &"castle", "본성도 밝아짐")
	town.queue_free()


func test_looking_around() -> void:
	var town: Town = await _open_town(_buildings())
	town.set_anchors_preset(Control.PRESET_TOP_LEFT)
	town.size = Vector2(1280.0, 720.0)
	town.look_at_gate()
	check(town.ground.position == Vector2(-720.0, -890.0) and town.ground.scale == Vector2.ONE, "처음에는 1배이고 성문이 보임")
	town._center = Vector2(-500.0, 9000.0)
	town._fit()
	check(town.ground.position == Vector2(0.0, 720.0 - town._bottom), "끝까지 가도 마을 밖은 보이지 않음")
	var seen: Array[float] = []
	for step: int in [1, 1, 1, -1, -1, -1, -1]:
		town._step_zoom(Vector2(640.0, 360.0), step)
		seen.append(town._goal_zoom)
	check(seen == [1.5, 2.0, 2.0, 1.5, 1.0, 0.5, 0.5], "정한 배율에서만 멈춤")
	town.look_at_gate()
	check(town.ground.scale == Vector2.ONE * 0.5, "옮겨 가던 중에 멈춰도 어중간한 배율로 남지 않음")
	town.size = Vector2(3000.0, 720.0)
	check(town.ground.scale == Vector2.ONE * 1.5, "화면이 아주 넓으면 마을 밖이 안 보이는 다음 배율이 됨")
	check(town.close_zoom in Town.ZOOMS, "보러 갈 때의 배율도 그 가운데 하나")
	town.queue_free()


func test_looks_down_only_to_the_last_field() -> void:
	var town: Town = await _open_town(_buildings())
	var village: Village = town._buildings.village
	town.set_anchors_preset(Control.PRESET_TOP_LEFT)
	town.size = Vector2(1280.0, 720.0)
	var plants: Callable = func() -> int: return town.things._things.filter(func(thing: TownArt.Thing) -> bool: return thing.texture == TownArt.PROPS and thing.sort > 1260.0).size()
	var before: int = -1
	var last: float = 0.0
	for people: int in [0, 60, 200, 400, 2000]:
		village.people = people
		town._refresh()
		town._center = Vector2(1360.0, 9000.0)
		town._fit()
		var count: int = FieldMap.shown_count(village)
		var end: float = FieldMap.bottom_of(count)
		check(town._bottom == minf(end + Town.FIELD_ROOM, Town.AREA.y) and town.on_screen(Vector2(0.0, town._bottom)).y == 720.0, "밭 %d곳: 마지막 밭의 바로 아래까지만 내려감" % count)
		check(range(count).all(func(i: int) -> bool: return FieldMap.place_of(i).end.y <= town._bottom), "밭 %d곳: 모든 밭을 볼 수 있음" % count)
		check(town.things._things.filter(func(thing: TownArt.Thing) -> bool: return thing.sort * Town.DOT > end + 10.0).is_empty(), "밭 %d곳: 그 아래의 농가와 나무는 아직 없음" % count)
		check(plants.call() >= before and town._bottom >= last, "밭이 늘면 농가와 나무도 늘고 더 내려감")
		before = plants.call()
		last = town._bottom
	check(before >= 20, "밭이 다 차면 농가와 나무도 모두 있음")
	var seen: Vector2 = town.ground.position
	village.people = 60
	town._refresh()
	check(town.ground.position == seen, "밭이 줄어도 보던 화면은 튀지 않음")
	town._center.y -= 300.0
	town._fit()
	var up: Vector2 = town.ground.position
	town._center.y += 200.0
	town._fit()
	check(town.ground.position == up, "올라간 만큼은 다시 내려가지 않음")
	town.look_at_gate()
	check(town._bottom == FieldMap.bottom_of(FieldMap.shown_count(village)) + Town.FIELD_ROOM, "떠났다 오면 지금 있는 밭까지")
	town._step_zoom(Vector2(640.0, 360.0), -1)
	town.look_at_gate()
	town._center = Vector2(1360.0, 9000.0)
	town._fit()
	check(town._zoom == 0.5 and town.on_screen(Vector2(0.0, town._bottom)).y == 720.0, "줄여서 봐도 아래로 넘어가지 않음")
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
	for spot: Vector2 in [Vector2(400.0, 1000.0), Vector2(2300.0, 1000.0), Vector2(1360.0, 1300.0)]:
		check(TownWall.cell_at(spot) == -1 and not town.wall._has_point(spot), "정면 성벽이 아닌 곳은 안 눌림")
	var pressed: Array[int] = []
	town.wall.cell_pressed.connect(func(cell: int) -> void: pressed.append(cell))
	for cell: int in keeper.damaged_cells():
		for spot: Vector2 in [TownWall.place_of(cell), TownWall.middle_of(cell)]:
			var click: InputEventMouseButton = InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			click.position = spot
			check(town.wall._has_point(spot), "고칠 성벽과 느낌표가 모두 눌림")
			town.wall._gui_input(click)
	check(pressed == [0, 0, Field.GATE_FIRST_CELL, Field.GATE_FIRST_CELL], "느낌표를 눌러도 그 칸이 열림")
	keeper.repairing.append(0)
	check(not town.wall._has_point(TownWall.place_of(0)), "수리 중인 곳은 다시 안 눌림")
	town.queue_free()


func test_moving_while_zooming_does_not_jump() -> void:
	var town: Town = await _open_town(_buildings())
	town._goal_zoom = 1.0
	town._zoom = 1.0
	town._center = Town.AREA / 2.0
	town._mouse_inside = false
	var start: Vector2 = town._center
	var mouse: Vector2 = town.size / 2.0 + Vector2(200.0, -100.0)
	town._step_zoom(mouse, 1)
	var goal: float = town._goal_zoom
	var expected: Vector2 = BattlefieldCamera.zoomed_position(start, mouse - town.size / 2.0, 1.0, goal)
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_D
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	town._process(0.01)
	check(town._zoom == 1.0, "움직여도 배율이 건너뛰지 않음")
	for i: int in 20:
		expected.x += town.pan_speed * 0.01 / town._zoom
		if town._glide.is_valid():
			town._glide.custom_step(0.01)
		town._process(0.01)
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	check(town._zoom == goal, "끝나면 고른 배율에 멈춤")
	check(absf(town._center.y - expected.y) < 2.0 and absf(town._center.x - expected.x) < 15.0, "마우스가 가리키던 곳에서 움직인 만큼만 옮겨짐")
	town.go_to(Town.AREA / 2.0)
	check(not town._is_wheeling, "할 일을 보러 가는 것은 휠 확대가 아님")
	town.queue_free()
