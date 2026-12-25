extends TestCase
## 배치 화면의 규칙: 놓기, 옮기기, 빼기, 자리 부족


func _unit(cost: int) -> UnitData:
	var unit: UnitData = UnitData.new()
	unit.slot_cost = cost
	return unit


func _board(units: Array[UnitData]) -> PlacementBoard:
	var board: PlacementBoard = PlacementBoard.new()
	board.waiting = units
	board.zones = [Zone.new(), Zone.new()]
	return board


func test_place_move_and_take_back() -> void:
	var unit: UnitData = _unit(4)
	var board: PlacementBoard = _board([unit])
	var first: Zone = board.zones[0]
	var second: Zone = board.zones[1]
	check(board.move(unit, null, first) and board.waiting.is_empty(), "대기 목록에서 구역으로")
	check(board.move(unit, first, second) and first.units.is_empty(), "구역에서 다른 구역으로")
	check(board.move(unit, second, null) and board.waiting == [unit], "구역에서 대기 목록으로")
	check(board.placed_count() == 0, "배치된 유닛이 없음")


func test_no_room_changes_nothing() -> void:
	var big: UnitData = _unit(10)
	var elite: UnitData = _unit(6)
	var board: PlacementBoard = _board([big, elite, elite])
	board.move(big, null, board.zones[0])
	board.move(elite, null, board.zones[0])
	check(not board.move(elite, null, board.zones[0]), "남은 4자리에 6자리는 못 놓음")
	check(board.waiting == [elite], "못 놓은 유닛은 대기 목록에 그대로")
	check(board.zones[0].used_slots() == 16, "구역도 그대로")


func test_unit_cannot_be_copied() -> void:
	var unit: UnitData = _unit(1)
	var board: PlacementBoard = _board([unit])
	board.move(unit, null, board.zones[0])
	check(not board.move(unit, null, board.zones[1]), "이미 나간 유닛은 다시 놓을 수 없음")
	check(board.placed_count() == 1, "한 명 그대로")


func test_wave_text_merges_same_enemy() -> void:
	var wave: WaveData = WaveData.new()
	for title: String in ["해골", "골렘", "해골"]:
		var entry: WaveEntry = WaveEntry.new()
		entry.enemy = _unit(1)
		entry.enemy.display_name = title
		entry.count = 4
		wave.entries.append(entry)
	check(Placement.wave_text(wave) == "이번 웨이브: 해골 8, 골렘 4", "같은 적은 합쳐서 표시")


func test_start_button_passes_four_zones() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var screen: Placement = (load("res://scenes/placement/placement.tscn") as PackedScene).instantiate()
	tree.root.add_child(screen)
	var received: Array[Zone] = []
	screen.battle_started.connect(func(zones: Array[Zone], _wave: WaveData) -> void: received.assign(zones))
	check(screen.start_button.disabled, "아무도 안 놓으면 시작할 수 없음")
	var unit: UnitData = screen.board.waiting[0]
	screen.board.move(unit, null, screen.board.zones[3])
	check(not screen.start_button.disabled, "놓으면 시작할 수 있음")
	screen.start_button.pressed.emit()
	var kinds: Array = received.map(func(zone: Zone) -> Combat.ZoneKind: return zone.kind)
	var wall: Combat.ZoneKind = Combat.ZoneKind.WALL
	check(kinds == [wall, wall, wall, Combat.ZoneKind.GATE], "성벽 위 3구역과 성문 앞 1구역을 넘김")
	check(received[3].units == [unit], "놓은 유닛이 들어 있음")
	check(not screen.visible and not screen.ui.visible, "전투가 시작되면 배치 화면이 닫힘")
	screen.queue_free()


func test_old_hint_timer_does_not_clear_new_hint() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var screen: Placement = (load("res://scenes/placement/placement.tscn") as PackedScene).instantiate()
	tree.root.add_child(screen)
	screen.hint_label.text = "첫 번째 안내"
	screen.notification(Node.NOTIFICATION_DRAG_END)
	screen.notification(Node.NOTIFICATION_DRAG_BEGIN)
	screen.hint_label.text = "두 번째 안내"
	await tree.create_timer(Placement.HINT_TIME + 0.2).timeout
	check(screen.hint_label.text == "두 번째 안내", "다시 끄는 동안에는 이전 타이머가 안내를 지우지 않음")
	screen.notification(Node.NOTIFICATION_DRAG_END)
	await tree.create_timer(Placement.HINT_TIME + 0.2).timeout
	check(screen.hint_label.text.is_empty(), "손을 떼고 시간이 지나면 지워짐")
	screen.queue_free()
