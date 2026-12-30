extends TestCase
## 마을 그림 위의 전투: 자리 계산, 그리는 층, 가려진 유닛 둘레의 원


func _open_view() -> BattleView:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var view: BattleView = (load("res://scenes/battlefield/battle_view.tscn") as PackedScene).instantiate()
	tree.root.add_child(view)
	view.start([], SampleBattle.wave(), 1)
	view.speed = 0.0
	view.set_process(false)
	return view


func _put(view: BattleView, y: float, place: Combat.Place = Combat.Place.GROUND) -> BattleUnit:
	var unit: BattleUnit = view.sim._add_unit(SampleBattle.MELEE, true, Vector2(800.0, y))
	unit.place = place
	return unit


func test_field_matches_the_picture() -> void:
	var front: Rect2 = TownWall.front_rect()
	var walk: float = TownLayout.data["front_wall"]["floor_top"] + TownLayout.data["front_wall"]["floor_bottom"]
	check(FieldSpot.of(Vector2(800.0, 1000.0)) == Vector2(1360.0, 1120.0), "전투의 좌표에 (560, 120)을 더한 자리")
	check(FieldSpot.of(Vector2(800.0, 1000.0), FieldSpot.WALL_LIFT) == Vector2(1360.0, 944.0), "성벽 위는 176 위")
	check(walk == 944.0, "성벽 윗길의 가운데와 같음")
	check_near(FieldSpot.of(Vector2.ZERO).x, front.position.x, 0.1, "전장의 왼쪽 끝이 성벽의 왼쪽 끝")
	check_near(FieldSpot.of(Field.SIZE).x, front.end.x, 0.1, "오른쪽 끝도 같음")
	check(TownLayout.to_rect(TownLayout.data["castle"]["rect"]).has_point(FieldSpot.of(Field.KEEP) / Town.DOT), "적이 노리는 왕의 건물이 본성 그림 안에 있음")


func test_pressed_place_is_the_drawn_place() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var screen: Placement = (load("res://scenes/placement/placement.tscn") as PackedScene).instantiate()
	tree.root.add_child(screen)
	for i: int in screen.board.zones.size():
		var zone: Zone = screen.board.zones[i]
		var area: ZoneView = screen.zone_layer.get_child(i)
		var lift: float = FieldSpot.WALL_LIFT if zone.kind == Combat.ZoneKind.WALL else 0.0
		for spot: Vector2 in [zone.rect.position + Vector2.ONE, zone.rect.get_center(), zone.rect.end - Vector2.ONE]:
			var shown: Vector2 = FieldSpot.of(spot, lift)
			check(area.get_rect().has_point(shown) and FieldSpot.to_field(shown).is_equal_approx(spot), "%d번 구역: 보이는 칸을 누르면 그 칸" % i)
	check(FieldSpot.zone_rect(screen.board.zones[11]).end.y < WallArt.corner().y + 40.0, "성벽 앞 구역은 성벽에 가려지지 않음")
	screen.queue_free()


func test_units_stand_on_their_feet() -> void:
	var view: BattleView = await _open_view()
	var ground: BattleUnit = _put(view, 700.0)
	var guard: BattleUnit = _put(view, 1000.0, Combat.Place.WALL)
	check(view._box(ground, 1.0).get_center().x == 1360.0 and view._box(ground, 1.0).end.y == 820.0, "발이 그 자리에 오고 몸은 그 위")
	check(view._box(guard, 1.0).end.y == 1120.0 - 176.0, "성벽 위의 유닛은 윗길에 섬")
	check(view.unit_at(view._spot(guard, 1.0)) == guard and view.unit_at(view._spot(ground, 1.0)) == ground, "그려진 몸을 누르면 골라짐")
	view.free()


func test_falling_from_the_wall_takes_a_moment() -> void:
	var view: BattleView = await _open_view()
	var guard: BattleUnit = _put(view, 1000.0, Combat.Place.WALL)
	view._update_lift(guard)
	guard.place = Combat.Place.GROUND
	var heights: Array[float] = []
	for i: int in 5:
		view._update_lift(guard)
		heights.append(view._lift_of(guard))
	check(heights == [132.0, 88.0, 44.0, 0.0, 0.0], "0.2초에 걸쳐 땅으로 내려옴")
	view._fallen.append({"at": Vector2.ZERO, "mark": Vector2.ZERO, "size": Vector2.ONE, "layer": BattleView.Layer.ON_WALL, "cell": 2})
	view._drop_fallen(3)
	check(view._fallen[0]["mark"] == Vector2.ZERO, "다른 칸의 표시는 그대로")
	view._drop_fallen(2)
	check(view._fallen[0]["mark"].y == 176.0 and view._fallen[0]["layer"] == BattleView.Layer.INSIDE, "무너진 칸에 쓰러져 있던 표시도 땅으로 내려옴")
	view.free()


func test_layers_and_who_gets_a_circle() -> void:
	var view: BattleView = await _open_view()
	var layer: Callable = func(y: float, place: Combat.Place) -> BattleView.Layer: return BattleView._layer_of(_put(view, y, place))
	check(layer.call(1039.0, Combat.Place.GROUND) == BattleView.Layer.OUTSIDE and layer.call(1040.0, Combat.Place.GROUND) == BattleView.Layer.INSIDE, "1040보다 위의 땅은 성벽 뒤")
	check(layer.call(1000.0, Combat.Place.WALL) == BattleView.Layer.ON_WALL and layer.call(1000.0, Combat.Place.AIR) == BattleView.Layer.SKY, "성벽 위와 하늘은 따로")
	var hidden: Callable = func(y: float, place: Combat.Place) -> bool: return BattleView.is_behind_wall(_put(view, y, place))
	check([750.0, 751.0, 1039.0, 1040.0].map(func(y: float) -> bool: return hidden.call(y, Combat.Place.GROUND)) == [false, true, true, false], "750과 1040 사이의 땅에 있어야 가려짐")
	check(not hidden.call(1000.0, Combat.Place.WALL) and not hidden.call(900.0, Combat.Place.AIR), "성벽 위와 나는 유닛은 아님")
	view.sim.units.clear()
	var foe: BattleUnit = _put(view, 900.0)
	var friend: BattleUnit = _put(view, 900.0)
	friend.is_enemy = false
	check(view._circles(BattleView.is_behind_wall).size() == 2, "적과 우리 유닛 모두")
	var body: Rect2 = view._box(foe, 1.0)
	check(view._circles(BattleView.is_behind_wall)[0] == Vector3(body.get_center().x / 2.0, body.get_center().y / 2.0, body.size.y / 4.0 + 9.0), "몸의 가운데에, 큰 쪽의 절반보다 9도트 넓게")
	view.free()


func test_units_behind_the_keep_show_through() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var view: BattleView = await _open_view()
	var field: Battlefield = (load("res://scenes/battlefield/battlefield.tscn") as PackedScene).instantiate()
	tree.root.add_child(field)
	var state: RunState = RunState.new(RunFlow.RULES, 500.0, 1, RunFlow.VILLAGE)
	field.show_town(TownPlan.new(state.builders).spots, [], state.village)
	view.battlefield = field
	view.sim.units.clear()
	view._redraw()
	check(not field.keep.visible, "아무도 없으면 본성은 그대로")
	var castle: Rect2 = TownLayout.to_rect(TownLayout.data["castle"]["rect"])
	check(field.keep._things[0].body == castle and field.keep._things.size() > 1, "본성과 그 앞의 집을 덮음")
	check(field.keep._things.all(func(piece: TownArt.Thing) -> bool: return castle.encloses(piece.body) and piece.region.size == piece.body.size), "본성 그림의 밖은 덮지 않음")
	var foe: BattleUnit = _put(view, Field.KEEP_BASE.position.y)
	var top: float = KeepCover.picture().position.y
	var layers: Array = [top, top + 1.0, Field.KEEP_BASE.end.y - 1.0, Field.KEEP_BASE.end.y].map(func(y: float) -> BattleView.Layer:
		foe.position.y = y
		return BattleView._layer_of(foe))
	check(layers == [BattleView.Layer.INSIDE, BattleView.Layer.BEHIND_KEEP, BattleView.Layer.BEHIND_KEEP, BattleView.Layer.INSIDE], "본성 그림의 위쪽 끝과 땅에 닿은 아래쪽 끝 사이에서만 가려짐")
	foe.position = Vector2(KeepCover.picture().end.x + foe.data.body_radius, Field.KEEP_BASE.position.y)
	check(BattleView._layer_of(foe) == BattleView.Layer.INSIDE, "본성의 옆에 서면 가려지지 않음")
	foe.position = Vector2(800.0, Field.KEEP_BASE.position.y)
	view._redraw()
	check(field.keep.visible and view._keep_circles() == PackedVector3Array([WallCover.circle_of(view._box(foe, 1.0))]), "가려진 적의 둘레가 옅어짐")
	check(view.behind_keep.z_index == field.things.z_index and field.keep.z_index > view.behind_keep.z_index, "유닛은 본성 위, 덮개 아래")
	foe.place = Combat.Place.AIR
	view._redraw()
	check(not field.keep.visible, "나는 적은 가려지지 않음")
	foe.place = Combat.Place.GROUND
	view._redraw()
	view._close()
	check(not field.keep.visible, "전투가 끝나면 덮개도 사라짐")
	field.free()
	view.free()


func test_overlapping_circles_keep_the_lightest() -> void:
	var one: PackedVector3Array = [Vector3(100.0, 100.0, 20.0)]
	var left: Callable = func(x: float, circles: PackedVector3Array) -> float: return WallCover.left_at(Vector2(x, 100.0), circles, 0.5)
	for row: Array in [[100.0, 0.5], [114.0, 0.5], [115.0, 0.675], [117.0, 0.675], [118.0, 0.8], [119.0, 0.8], [120.0, 1.0]]:
		check_near(left.call(row[0], one), row[1], 0.0001, "가운데에서 %d도트" % (row[0] - 100.0))
	var many: PackedVector3Array = []
	for i: int in 100:
		many.append(one[0])
	check(left.call(100.0, many) == 0.5, "100명이 모여도 절반은 남음")
	check(left.call(118.0, [one[0], Vector3(118.0, 100.0, 20.0)] as PackedVector3Array) == 0.5, "겹친 곳은 가장 옅은 값")


func test_breaking_wall_shows_effect() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var view: BattleView = (load("res://scenes/battlefield/battle_view.tscn") as PackedScene).instantiate()
	tree.root.add_child(view)
	view.start([], SampleBattle.wave(), 1)
	view.set_process(false)
	var shown: int = 0
	while view.sim.result == Combat.Result.RUNNING and shown == 0:
		view._effects.clear()
		view._step()
		shown = view._effects.filter(func(effect: Dictionary) -> bool: return effect["type"] == &"wall").size()
	check(shown > 0, "성벽이 부서지면 효과가 보임")
	view.queue_free()


func test_flyers_climb_over_the_wall() -> void:
	var view: BattleView = await _open_view()
	var gargoyle: BattleUnit = view.sim._add_unit(preload("res://data/enemies/gargoyle.tres"), true, Vector2(700.0, 500.0))
	var heights: Array[float] = []
	for y: float in range(500.0, 1500.0, 5.0):
		gargoyle.position.y = y
		view._update_lift(gargoyle)
		heights.append(view._lift_of(gargoyle))
	check(heights[0] == 46.0 and heights[100] == 222.0 and heights[-1] == 46.0, "성벽에 다가가면 성벽 위까지 오르고, 넘어가면 내려옴")
	var smooth: bool = range(1, heights.size()).all(func(i: int) -> bool: return absf(heights[i] - heights[i - 1]) < 8.0)
	check(smooth, "한 번에 튀지 않고 이어서 오름")
	gargoyle.position.y = 1000.0
	var in_air: float = view._body_spot(gargoyle).y
	gargoyle.place = Combat.Place.WALL
	view._update_lift(gargoyle)
	check(view._body_spot(gargoyle).y - in_air == 46.0, "앉을 때는 위로 튀지 않고 내려앉음")
	gargoyle.place = Combat.Place.AIR
	gargoyle.position.y = 960.0
	view._update_lift(gargoyle)
	gargoyle.place = Combat.Place.GROUND
	view._update_lift(gargoyle)
	check(view._lift_of(gargoyle) > 100.0, "얼어서 떨어질 때도 이어서 내려옴")
	var wolf: BattleUnit = _put(view, 960.0, Combat.Place.AIR)
	check(view._lift_of(wolf) == 46.0, "뛰어오른 유닛은 성벽 높이까지 오르지 않음")
	view.free()
