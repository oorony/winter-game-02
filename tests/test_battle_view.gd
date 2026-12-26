extends TestCase
## 전투 보기: 배치한 자리에서 시작하고, 배속이나 화면이 결과를 바꾸지 않는지


func _zones() -> Array[Zone]:
	var wall: Zone = Zone.new()
	wall.rect = Rect2(560.0, 960.0, 480.0, 80.0)
	var gate: Zone = Zone.new()
	gate.kind = Combat.ZoneKind.GATE
	gate.rect = Rect2(560.0, 800.0, 480.0, 80.0)
	for i: int in 4:
		wall.add(SampleBattle.RANGED)
	for i: int in 6:
		gate.add(SampleBattle.MELEE)
	wall.add(SampleBattle.roster().back())
	return [wall, gate]


func _open_view() -> BattleView:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var view: BattleView = (load("res://scenes/battlefield/battle_view.tscn") as PackedScene).instantiate()
	tree.root.add_child(view)
	return view


## 끝난 전투를 글자로 요약한다.
func _summary(sim: BattleSim) -> String:
	var lines: PackedStringArray = ["%d %s" % [sim.result, sim.keep_hp]]
	for unit: BattleUnit in sim.units:
		lines.append("%d %s %s" % [unit.uid, unit.position, unit.hp])
	return "\n".join(lines)


func test_battle_starts_where_units_were_placed() -> void:
	var zones: Array[Zone] = _zones()
	var sim: BattleSim = BattleSim.new()
	sim.setup(zones, SampleBattle.wave(), 1)
	var expected: Array[Vector2] = zones[0].spots() + zones[1].spots()
	var actual: Array = sim.units.map(func(unit: BattleUnit) -> Vector2: return unit.position)
	check(actual.size() == 11 and range(11).all(func(i: int) -> bool: return actual[i].is_equal_approx(expected[i])),
		"배치 화면의 자리와 전투의 자리가 같음")


func test_speed_and_view_do_not_change_result() -> void:
	var plain: BattleSim = BattleSim.new()
	plain.setup(_zones(), SampleBattle.wave(), 3)
	while plain.result == Combat.Result.RUNNING:
		plain.step()
	for speed: float in [1.0, 4.0]:
		var view: BattleView = await _open_view()
		view.set_process(false)
		view.start(_zones(), SampleBattle.wave(), 3)
		view.set_process(false)
		view.speed = speed
		while view.sim.result == Combat.Result.RUNNING:
			view._process(0.03)
		view._process(0.03)
		check(_summary(view.sim) == _summary(plain), "%d배속으로 봐도 계산만 한 것과 결과가 같음" % speed)
		check(view.close_button.visible and not view.result_label.text.is_empty(), "끝나면 결과와 돌아가기 버튼이 보임")
		view.free()


func test_pause_stops_battle() -> void:
	var view: BattleView = await _open_view()
	view.start(_zones(), SampleBattle.wave(), 1)
	view.set_process(false)
	view._process(0.05)
	var enemies: int = view.sim.units.size()
	var before: String = _summary(view.sim)
	var mark_time: float = view._mark_time
	view.speed = 0.0
	for i: int in 100:
		view._process(0.05)
	check(enemies == 12 and _summary(view.sim) == before, "정지하면 아무 일도 일어나지 않음")
	check(mark_time > 0.0 and view._mark_time == mark_time, "정지하면 상태 표시의 움직임도 멈춤")
	view.free()
