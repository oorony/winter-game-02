extends TestCase
## 한 판의 흐름: 웨이브가 이어지고, 살아남은 유닛만 남고, 함락되면 처음부터

const RULES: RunRules = preload("res://data/run_rules.tres")
const TEST_RECORD: String = "user://test_record.cfg"


func _count(wave: WaveData) -> int:
	return wave.entries.reduce(func(total: int, entry: WaveEntry) -> int: return total + entry.count, 0)


## 진짜 최고 기록을 건드리지 않도록 시험용 파일을 쓰는 메인 화면
func _open_main() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	DirAccess.remove_absolute(TEST_RECORD)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var flow: RunFlow = main.get_node("RunFlow")
	flow.record = BestRecord.new(TEST_RECORD)
	tree.root.add_child(main)
	return main


## 전투를 원하는 결과로 끝내고 돌아가기를 누른다.
func _finish_battle(flow: RunFlow, result: Combat.Result, keep_hp: float) -> void:
	flow.battle_view.sim.result = result
	flow.battle_view.sim.keep_hp = keep_hp
	flow.battle_view.close_button.pressed.emit()


func test_waves_get_harder_and_boss_comes_every_five() -> void:
	var state: RunState = RunState.new(RULES, 500.0)
	var previous: WaveData = state.make_wave()
	check(previous.entries.size() == 1, "첫 웨이브에는 강한 적이 없음")
	for number: int in range(2, 11):
		state.clear_wave(500.0)
		var wave: WaveData = state.make_wave()
		check(_count(wave) >= _count(previous) or number % 5 == 1, "%d웨이브의 적이 줄지 않음" % number)
		check(wave.entries[0].enemy.stats.max_hp > previous.entries[0].enemy.stats.max_hp, "%d웨이브의 적이 더 튼튼함" % number)
		check((wave.entries.size() == 2) == (number % 5 == 0), "%d웨이브의 강한 적" % number)
		previous = wave
	check(RULES.enemy.stats.max_hp == 100.0, "원래 적 데이터는 바뀌지 않음")


func test_survivors_keep_their_zone() -> void:
	var a: UnitData = UnitData.new()
	var b: UnitData = UnitData.new()
	var first: Zone = Zone.new()
	var second: Zone = Zone.new()
	first.units = [a, b]
	second.units = [b, a]
	check(RunState.survivors([first, second], [true, false, false, true]) == [[a], [a]], "쓰러진 유닛만 빠짐")


func test_best_record_is_saved() -> void:
	DirAccess.remove_absolute(TEST_RECORD)
	check(BestRecord.new(TEST_RECORD).waves == 0, "처음에는 기록이 없음")
	check(BestRecord.new(TEST_RECORD).submit(7), "더 많이 막으면 새 기록")
	check(BestRecord.new(TEST_RECORD).waves == 7, "다시 켜도 남아 있음")
	check(not BestRecord.new(TEST_RECORD).submit(7), "같으면 새 기록이 아님")
	DirAccess.remove_absolute(TEST_RECORD)


func test_win_goes_to_next_wave_without_the_dead() -> void:
	var main: Node = await _open_main()
	var flow: RunFlow = main.get_node("RunFlow")
	var board: PlacementBoard = flow.placement.board
	var gate: Zone = board.zones[11]
	for i: int in 2:
		board.move(RULES.melee, null, gate)
		board.move(RULES.ranged, null, board.zones[1])
	var waiting: int = board.waiting.size()
	flow.placement.start_button.pressed.emit()
	check(flow.battle_view.visible and not flow.placement.visible, "전투 화면으로 넘어감")
	# 배치 순서는 성벽 2명, 성문 앞 2명. 성문 앞 첫 번째가 쓰러진 것으로 한다
	flow.battle_view._placed[2].hp = 0.0
	_finish_battle(flow, Combat.Result.WIN, 300.0)
	check(flow.state.wave_number == 2 and flow.placement.visible, "이기면 다음 웨이브의 배치로")
	check(gate.units == [RULES.melee] and board.zones[1].units.size() == 2, "산 유닛은 제자리에, 죽은 유닛은 사라짐")
	check(board.waiting.size() == waiting + RULES.reinforce_melee + RULES.reinforce_ranged, "새 유닛이 대기 목록에 옴")
	flow.placement.start_button.pressed.emit()
	check(flow.battle_view.sim.keep_hp == 300.0, "왕의 건물이 입은 피해가 이어짐")
	main.free()


func test_loss_shows_result_and_restarts() -> void:
	var main: Node = await _open_main()
	var flow: RunFlow = main.get_node("RunFlow")
	var board: PlacementBoard = flow.placement.board
	var start_count: int = board.waiting.size()
	for result: Combat.Result in [Combat.Result.WIN, Combat.Result.LOSE]:
		if board.placed_count() == 0:
			board.move(RULES.melee, null, board.zones[11])
		flow.placement.start_button.pressed.emit()
		_finish_battle(flow, result, 0.0 if result == Combat.Result.LOSE else 500.0)
	check(flow.over_panel.visible and not flow.placement.visible, "함락되면 결과를 보여줌")
	check(flow.over_label.text.contains("막아 낸 웨이브: 1"), "막아 낸 웨이브 수")
	check(BestRecord.new(TEST_RECORD).waves == 1, "최고 기록이 저장됨")
	flow.restart_button.pressed.emit()
	check(flow.state.wave_number == 1 and flow.state.keep_hp == 500.0, "첫 웨이브부터 다시")
	check(board.placed_count() == 0 and board.waiting.size() == start_count, "유닛도 처음 그대로")
	check(not flow.over_panel.visible and flow.placement.visible, "배치 화면으로 돌아감")
	main.free()
	DirAccess.remove_absolute(TEST_RECORD)


func test_battle_starts_looking_at_the_wall() -> void:
	var main: Node = await _open_main()
	var flow: RunFlow = main.get_node("RunFlow")
	var board: PlacementBoard = flow.placement.board
	board.move(RULES.melee, null, board.zones[12])
	flow.camera.position.y = Field.KEEP.y
	flow.placement.start_button.pressed.emit()
	check(flow.camera.position.y == Field.WALL_Y, "왕의 건물 쪽을 보다가 시작해도 성벽이 보임")
	main.free()
