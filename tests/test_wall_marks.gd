extends TestCase
## 부서지는 성벽 그림: 다친 만큼 금이 늘고, 부서지면 효과가 나오는지


func test_cracks_grow_with_damage() -> void:
	check(WallMarks.crack_count(1.0) == 0, "멀쩡하면 금이 없음")
	check(WallMarks.crack_count(0.99) == 1, "조금만 다쳐도 금이 하나 보임")
	check(WallMarks.crack_count(0.5) > WallMarks.crack_count(0.8), "더 다치면 금이 늘어남")
	check(WallMarks.crack_count(0.01) == WallMarks.CRACKS.size(), "부서지기 직전에는 금이 모두 보임")


func test_cells_cover_the_whole_wall() -> void:
	var right: float = 0.0
	for cell: int in Field.WALL_CELLS:
		var box: Rect2 = WallMarks.cell_rect(cell)
		check(is_equal_approx(box.position.x, right) and BattleWall.cell_at(box.get_center().x) == cell, "%d번 칸이 전투의 칸과 같은 자리" % cell)
		right = box.end.x
	check(is_equal_approx(right, Field.SIZE.x), "빈틈없이 끝까지 이어짐")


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
