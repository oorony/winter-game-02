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


## 한 종류만 나오게 한 규칙
func _only(kind: WaveEntry) -> RunRules:
	var rules: RunRules = RULES.duplicate()
	rules.enemies = [kind]
	return rules


func test_waves_get_harder_and_boss_comes_every_five() -> void:
	for kind: WaveEntry in RULES.enemies:
		var title: String = kind.enemy.display_name
		var full_hp: float = kind.enemy.stats.max_hp
		var state: RunState = RunState.new(_only(kind), 500.0)
		var previous: WaveData = state.make_wave()
		check(previous.entries.size() == 1 and _count(previous) == kind.count, "%s: 첫 웨이브는 정한 수만, 강한 적 없이" % title)
		var harder: bool = true
		var boss_on_time: bool = true
		for number: int in range(2, 11):
			state.clear_wave(500.0)
			var wave: WaveData = state.make_wave()
			harder = harder and wave.entries[0].count > previous.entries[0].count and wave.entries[0].enemy.stats.max_hp > previous.entries[0].enemy.stats.max_hp
			boss_on_time = boss_on_time and (wave.entries.size() == 2) == (number % 5 == 0)
			previous = wave
		check(harder, "%s: 웨이브마다 더 많고 튼튼함" % title)
		check(boss_on_time, "%s: 강한 적은 5웨이브마다" % title)
		var boss: UnitData = previous.entries[1].enemy
		check(boss.id == kind.enemy.id and boss.stats.max_hp > previous.entries[0].enemy.stats.max_hp and boss.slot_cost > kind.enemy.slot_cost, "%s: 강한 적도 같은 종류이고 더 튼튼하고 큼" % title)
		check(kind.enemy.stats.max_hp == full_hp, "%s: 원래 데이터는 바뀌지 않음" % title)


func test_each_wave_has_one_random_kind() -> void:
	var seen: Dictionary[StringName, bool] = {}
	var mixed: bool = false
	var state: RunState = RunState.new(RULES, 500.0, 1)
	var same: RunState = RunState.new(RULES, 500.0, 1)
	var repeats: bool = true
	for i: int in 40:
		var wave: WaveData = state.make_wave()
		var id: StringName = wave.entries[0].enemy.id
		mixed = mixed or wave.entries.any(func(entry: WaveEntry) -> bool: return entry.enemy.id != id)
		repeats = repeats and same.make_wave().entries[0].enemy.id == id
		same.clear_wave(500.0)
		state.clear_wave(500.0)
		seen[id] = true
	check(not mixed, "한 웨이브에 여러 종류가 섞이지 않음")
	check(seen.size() == RULES.enemies.size(), "모든 종류가 나옴")
	check(repeats, "seed가 같으면 나오는 순서도 같음")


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
