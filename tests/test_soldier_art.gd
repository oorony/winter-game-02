extends TestCase
## 일반 병사의 도트 그림: 그림과 표가 맞는지, 때리는 순간에 맞는 장이 나오는지, 보는 쪽과 걷기

const KINDS: Array[StringName] = [&"slasher", &"piercer", &"crusher", &"short_bowman", &"long_bowman"]


func _open_view() -> BattleView:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var view: BattleView = (load("res://scenes/battlefield/battle_view.tscn") as PackedScene).instantiate()
	tree.root.add_child(view)
	view.start([], SampleBattle.wave(), 1)
	view.speed = 0.0
	view.set_process(false)
	return view


func _kind(id: StringName) -> UnitData:
	return load("res://data/units/%s.tres" % id)


func test_pictures_match_the_table() -> void:
	for id: StringName in KINDS:
		var facts: Dictionary = SoldierArt.SHEET.data["soldiers"][id]
		var columns: int = 1 + int(facts["walk"]) + facts["attack"].size()
		check(SoldierArt.PICTURES[id].get_size() == Vector2(columns, SoldierArt.Way.size()) * 64.0, "%s: 칸과 줄의 수가 표와 같음" % id)
		check(SoldierArt.has(_kind(id)) and SoldierArt.SHEET.data["ways"] == Array(SoldierArt.Way.keys()), "%s: 그림이 있고 줄의 순서가 같음" % id)
	check(not SoldierArt.has(SampleBattle.ELITES[0]), "정예는 아직 그림이 없음")


func test_arrows() -> void:
	var arrow: Dictionary = SoldierArt.SHEET.data["arrow"]
	for id: StringName in SoldierArt.ARROWS:
		check(SoldierArt.ARROWS[id].get_size() == Vector2(arrow["ways"], 1.0) * arrow["cell"], "%s: 화살 그림의 칸이 표와 같음" % id)
	check(KINDS.filter(func(id: StringName) -> bool: return _kind(id).skills[0].flight_speed > 0.0) == SoldierArt.ARROWS.keys(), "쏘는 병사는 모두 화살 그림이 있음")
	var columns: Array = [Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2.RIGHT].map(func(way: Vector2) -> int: return SoldierArt.arrow_column(way, 32))
	check(columns == [0, 8, 16, 24] and SoldierArt.arrow_column(Vector2.DOWN.rotated(TAU * 0.999), 32) == 0, "날아가는 쪽에 맞는 칸 %s" % [columns])


func test_blow_lands_on_the_hitting_frame() -> void:
	for id: StringName in KINDS:
		var facts: Dictionary = SoldierArt.SHEET.data["soldiers"][id]
		var cooldown: float = _kind(id).skills[0].cooldown
		var hit: int = 1 + int(facts["walk"]) + int(facts["hit"])
		check(SoldierArt.attack_frame(id, cooldown, cooldown) == hit, "%s: 막 때렸을 때 맞는 장" % id)
		check(SoldierArt.attack_frame(id, 0.001, cooldown) == hit - 1, "%s: 때리기 바로 앞은 맞는 장의 앞 장" % id)
		check(SoldierArt.attack_frame(id, cooldown * 2.0, cooldown * 2.0) == hit, "%s: 공격 간격이 달라져도 맞는 장" % id)
		var seen: Dictionary[int, bool] = {}
		for i: int in 400:
			seen[SoldierArt.attack_frame(id, cooldown * (400 - i) / 400.0, cooldown)] = true
		check(seen.size() == facts["attack"].size(), "%s: 한 번 때리는 동안 모든 장이 나옴" % id)


func test_soldiers_look_where_they_go() -> void:
	var ways: Array = range(8).map(func(i: int) -> SoldierArt.Way: return SoldierArt.way_of(Vector2.DOWN.rotated(i * PI / 4.0), posmod(i + 4, 8) as SoldierArt.Way))
	check(ways == range(8), "여덟 쪽을 모두 바르게 고름")
	check(SoldierArt.way_of(Vector2(-1.0, 0.0)) == SoldierArt.Way.W and SoldierArt.way_of(Vector2(1.0, 0.0)) == SoldierArt.Way.E, "왼쪽은 W, 오른쪽은 E")
	check(SoldierArt.way_of(Vector2.UP.rotated(deg_to_rad(25.0)), SoldierArt.Way.N) == SoldierArt.Way.N, "조금 튼 것은 따르지 않음")
	check(SoldierArt.way_of(Vector2.ZERO, SoldierArt.Way.SE) == SoldierArt.Way.SE, "갈 곳이 없으면 보던 쪽")


func test_soldier_walks_then_stands_at_home() -> void:
	var view: BattleView = await _open_view()
	var unit: BattleUnit = view.sim._add_unit(_kind(&"slasher"), false, Vector2(800.0, 700.0))
	unit.position = Vector2(740.0, 700.0)
	var frames: Dictionary[int, bool] = {}
	for i: int in 14:
		view._step()
		if unit.position != unit.home:
			frames[view._frame_of(unit, 1.0)] = true
			check(view._ways.get(unit.uid, SoldierArt.Way.N) in [SoldierArt.Way.N, SoldierArt.Way.E], "제자리로 가는 동안 오른쪽을 봄")
	for i: int in 30:
		view._step()
	check(frames.size() > 2, "걷는 동안 그림이 바뀜")
	check(unit.position == unit.home and view._frame_of(unit, 1.0) == SoldierArt.STAND and view._ways[unit.uid] == SoldierArt.Way.N, "돌아오면 서서 적진을 봄")
	view.free()
