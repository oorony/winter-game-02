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
	var normal: UnitData = _unit(1)
	var elite: UnitData = _unit(4)
	var board: PlacementBoard = _board([normal, elite, elite])
	board.move(normal, null, board.zones[0])
	board.move(elite, null, board.zones[0])
	check(not board.move(elite, null, board.zones[0]), "성벽 한 칸에 남은 3자리에 정예는 못 놓음")
	check(board.waiting == [elite], "못 놓은 유닛은 대기 목록에 그대로")
	check(board.zones[0].used_slots() == 5, "구역도 그대로")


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


func test_start_button_passes_all_zones() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var screen: Placement = (load("res://scenes/placement/placement.tscn") as PackedScene).instantiate()
	tree.root.add_child(screen)
	var received: Array[Zone] = []
	screen.battle_started.connect(func(zones: Array[Zone], _wave: WaveData) -> void: received.assign(zones))
	check(screen.start_button.disabled, "아무도 안 놓으면 시작할 수 없음")
	var unit: UnitData = screen.board.waiting[0]
	screen.board.move(unit, null, screen.board.zones[11])
	check(not screen.start_button.disabled, "놓으면 시작할 수 있음")
	screen.start_button.pressed.emit()
	var kinds: Array = received.map(func(zone: Zone) -> Combat.ZoneKind: return zone.kind)
	var wall: Combat.ZoneKind = Combat.ZoneKind.WALL
	check(kinds.slice(0, 11).all(func(kind: Combat.ZoneKind) -> bool: return kind == wall), "성벽 위 11칸")
	check(kinds.slice(11) == [Combat.ZoneKind.GATE, Combat.ZoneKind.KEEP], "그 뒤에 성문 앞과 왕의 건물 앞")
	check(received[11].units == [unit], "놓은 유닛이 들어 있음")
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


func test_zones_are_where_they_should_be() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var screen: Placement = (load("res://scenes/placement/placement.tscn") as PackedScene).instantiate()
	tree.root.add_child(screen)
	var zones: Array[Zone] = screen.board.zones
	check(is_zero_approx(zones[0].rect.position.x) and is_equal_approx(zones[10].rect.end.x, Field.SIZE.x), "11칸이 성벽을 끝에서 끝까지 덮음")
	check(is_equal_approx(zones[5].rect.get_center().x, Field.GATE_X), "가운데 칸이 성문 가운데")
	check(zones.reduce(func(total: int, zone: Zone) -> int: return total + zone.capacity(), 0) == 148, "모두 148자리")
	var longest: float = SampleBattle.RANGED.skills[0].attack_range
	check(zones[12].rect.position.y - longest > Field.WALL_Y, "왕의 건물 앞에서는 원거리도 성벽 너머를 못 쏨")
	screen.queue_free()


func test_hint_stays_after_drop_but_clears_when_dragged_away() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var screen: Placement = (load("res://scenes/placement/placement.tscn") as PackedScene).instantiate()
	tree.root.add_child(screen)
	var view: ZoneView = screen.zone_layer.get_child(0)
	screen.hint_label.text = "자리가 모자랍니다"
	view.mouse_exited.emit()
	check(not screen.hint_label.text.is_empty(), "손을 뗀 뒤 마우스가 유닛 위로 옮겨 가도 안내가 남음")
	var chip: UnitChip = UnitChip.new(_unit(1), null)
	view.force_drag(chip, Control.new())
	view.mouse_exited.emit()
	check(screen.hint_label.text.is_empty(), "끌고 있다가 구역을 벗어나면 지워짐")
	tree.root.gui_cancel_drag()
	chip.free()
	screen.queue_free()
