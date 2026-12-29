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
	var before: int = board.zones[0].used_slots()
	check(not board.move(elite, null, board.zones[0]), "남은 자리가 모자라면 정예는 못 놓음")
	check(board.waiting.has(elite), "못 놓은 유닛은 대기 목록에 그대로")
	check(board.zones[0].used_slots() == before, "구역도 그대로")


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
	check(zones.reduce(func(total: int, zone: Zone) -> int: return total + zone.capacity(), 0) == 260, "모두 260자리")
	check(is_equal_approx(zones[11].slot_size().x, UnitChip.SLOT_SIZE.x) and zones[11].rect.position.x < 24.0 and zones[11].rect.end.x > Field.SIZE.x - 24.0, "성벽 앞이 전장을 끝에서 끝까지 덮음")
	var longest: float = SampleBattle.RANGED.skills[0].attack_range
	var front_row: float = zones[12].rect.position.y + zones[12].slot_size().y / 2.0
	check(front_row - longest > Field.WALL_Y, "왕의 건물 앞에서는 원거리도 성벽 너머를 못 쏨")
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


func test_move_to_a_cell() -> void:
	var unit: UnitData = _unit(1)
	var board: PlacementBoard = _board([unit, unit])
	var zone: Zone = board.zones[0]
	board.move(unit, null, zone, Vector2i(0, 0))
	board.move(unit, null, zone, Vector2i(3, 1))
	check(not board.move(unit, zone, zone, Vector2i(0, 0), Vector2i(3, 1)), "다른 유닛이 있는 칸으로는 못 옮김")
	check(board.move(unit, zone, zone, Vector2i(2, 0), Vector2i(3, 1)), "같은 구역 안에서 칸을 옮김")
	check(zone.cells == [Vector2i(0, 0), Vector2i(2, 0)], "같은 종류가 있어도 고른 유닛만 움직임")


func test_picked_unit_goes_where_you_click() -> void:
	var unit: UnitData = _unit(1)
	var board: PlacementBoard = _board([unit, unit])
	var zone: Zone = board.zones[0]
	board.pick(unit)
	board.place_picked(zone, Vector2i(0, 0))
	check(board.picked == unit, "남은 유닛이 있으면 이어서 놓을 수 있음")
	check(not board.place_picked(zone, Vector2i(0, 0)) and board.picked == unit, "못 놓아도 고른 것은 그대로")
	board.place_picked(zone, Vector2i(1, 0))
	check(board.picked == null and board.waiting.is_empty(), "다 놓으면 고른 것이 풀림")
	check(board.take_out(zone, Vector2i(1, 0)) and zone.cells == [Vector2i(0, 0)] and board.waiting == [unit], "놓은 유닛을 대기 목록으로 뺌")
	check(not board.take_out(zone, Vector2i(1, 0)), "빈칸에서는 뺄 것이 없음")
	board.pick(unit)
	board.pick(unit)
	check(board.picked == null, "다시 고르면 취소")


func test_fill_places_everyone_and_keeps_the_placed() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var screen: Placement = (load("res://scenes/placement/placement.tscn") as PackedScene).instantiate()
	tree.root.add_child(screen)
	var board: PlacementBoard = screen.board
	var total: int = board.waiting.size()
	board.move(SampleBattle.MELEE, null, board.zones[0], Vector2i(3, 1))
	screen.fill_button.pressed.emit()
	check(board.waiting.is_empty() and board.placed_count() == total and screen.fill_button.disabled, "모두 놓임")
	check(board.zones[0].cells[0] == Vector2i(3, 1), "먼저 놓은 유닛은 그대로")
	check(board.zones[11].units.count(SampleBattle.MELEE) == 11, "근접은 성벽 앞")
	check(board.zones.slice(0, 11).all(func(zone: Zone) -> bool: return zone.units.all(func(unit: UnitData) -> bool:
		return unit.longest_reach() > PlacementBoard.MELEE_REACH or zone == board.zones[0])), "원거리는 성벽 위")
	screen.queue_free()


## 마우스 입력으로 유닛을 고르고, 칸을 누르거나 끌어다 놓는다.
func test_click_a_unit_then_a_cell() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var screen: Placement = (load("res://scenes/placement/placement.tscn") as PackedScene).instantiate()
	tree.root.add_child(screen)
	var board: PlacementBoard = screen.board
	var chip: UnitChip = screen.waiting_list.chips.get_child(0)
	chip.gui_input.emit(_release(Vector2.ONE))
	check(board.picked == chip.unit, "대기 목록의 유닛을 누르면 고름")
	var view: ZoneView = screen.zone_layer.get_child(11)
	var slot: Vector2 = board.zones[11].slot_size()
	view._gui_input(_release(slot * Vector2(65.5, 1.5)))
	check(board.zones[11].cells == [Vector2i(65, 1)], "누른 칸에 놓임")
	board.forget_pick()
	var waiting: int = board.waiting.size()
	view._gui_input(_mouse(slot * Vector2(30.5, 0.5), true))
	view._gui_input(_mouse(slot * Vector2(65.5, 1.5), false))
	check(board.zones[11].units.size() == 1, "다른 곳에서 누르고 와서 떼면 안 빠짐")
	view._gui_input(_mouse(slot * Vector2(65.5, 1.5), true))
	view._gui_input(_mouse(slot * Vector2(65.5, 1.5), false))
	check(board.zones[11].units.is_empty() and board.waiting.size() == waiting + 1, "놓인 유닛을 한 번 누르면 빠짐")
	board.move(chip.unit, null, board.zones[11], Vector2i(0, 0))
	var placed: UnitChip = UnitChip.new(chip.unit, board.zones[11], 1, Vector2i(0, 0))
	var elite: UnitChip = UnitChip.new(SampleBattle.ELITES[0], null)
	check(not view._can_drop_data(slot * Vector2(1.0, 1.0), elite), "유닛과 겹치는 칸에는 끌어다 놓을 수 없음")
	check(view._can_drop_data(slot * Vector2(65.5, 1.5), placed), "빈 칸에는 놓을 수 있음")
	view._drop_data(slot * Vector2(65.5, 1.5), placed)
	view._drop_data(slot * Vector2(0.2, 0.2), elite)
	check(board.zones[11].cells == [Vector2i(65, 1), Vector2i(0, 0)], "끌어다 놓은 칸에 놓이고, 끝에서는 안쪽으로 당겨짐")
	placed.free()
	elite.free()
	screen.queue_free()


func _release(at: Vector2) -> InputEventMouseButton:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	return event


func _mouse(at: Vector2, is_down: bool) -> InputEventMouseButton:
	var event: InputEventMouseButton = _release(at)
	event.pressed = is_down
	return event


func _held_motion(at: Vector2) -> InputEventMouseMotion:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	return event


func test_hold_and_pass_over_cells() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var screen: Placement = (load("res://scenes/placement/placement.tscn") as PackedScene).instantiate()
	tree.root.add_child(screen)
	var board: PlacementBoard = screen.board
	var view: ZoneView = screen.zone_layer.get_child(0)
	var slot: Vector2 = board.zones[0].slot_size()
	board.pick(SampleBattle.RANGED)
	view._gui_input(_mouse(slot * 0.5, true))
	check(board.zones[0].cells == [Vector2i(0, 0)], "누르자마자 한 명 놓임")
	view._gui_input(_held_motion(slot * Vector2(5.5, 0.5)))
	check(board.zones[0].units.size() == 4 and board.zones[1].units.size() == 2, "빨리 지나가도 건너뛰지 않고, 옆 구역까지 이어짐")
	view._gui_input(_held_motion(slot * Vector2(0.5, 0.5)))
	check(board.placed_count() == 6, "이미 찬 칸은 그냥 지나감")
	view._gui_input(_mouse(slot * 0.5, false))
	check(board.picked == SampleBattle.RANGED, "손을 떼도 카드는 켜져 있음")
	view._gui_input(_held_motion(slot * Vector2(0.5, 1.5)))
	check(board.placed_count() == 6, "손을 뗀 뒤에는 놓이지 않음")
	view._gui_input(_mouse(slot * 0.5, true))
	view._gui_input(_mouse(slot * 0.5, false))
	check(board.placed_count() == 5 and board.zones[0].unit_at(Vector2i(0, 0)) < 0 and board.is_painting(), "카드를 켠 채로 찬 칸을 누르면 빠지고, 카드는 켜져 있음")
	view._gui_input(_mouse(slot * 0.5, true))
	view._gui_input(_mouse(slot * 0.5, false))
	check(board.placed_count() == 6, "빈칸을 누르면 다시 놓이고, 손을 떼도 빠지지 않음")
	screen.queue_free()


func test_paint_stops_when_none_left() -> void:
	var board: PlacementBoard = _board([_unit(1)])
	var elite: UnitData = _unit(4)
	elite.is_elite = true
	board.waiting.append(elite)
	board.zones[0].rect = Rect2(0.0, 0.0, 160.0, 80.0)
	board.pick(board.waiting[0])
	check(board.paint(Vector2(5.0, 5.0), Vector2(155.0, 5.0)) == 1 and board.picked == null, "다 놓으면 카드가 꺼짐")
	board.pick(elite)
	check(board.paint(Vector2(5.0, 45.0), Vector2(155.0, 45.0)) == 0 and board.waiting == [elite], "정예는 칠하듯 놓지 않음")


func test_only_elite_cards_can_be_dragged() -> void:
	var soldier: UnitChip = UnitChip.new(SampleBattle.MELEE, null, 6)
	var placed: UnitChip = UnitChip.new(SampleBattle.MELEE, Zone.new())
	check(soldier._get_drag_data(Vector2.ZERO) == null, "일반 병사 카드는 켜고 끄기만 함")
	check(soldier.size.x > placed.size.x, "대기 목록에서는 카드로 크게 보임")
	soldier.free()
	placed.free()


const SLASHER: UnitData = preload("res://data/units/slasher.tres")
const PIERCER: UnitData = preload("res://data/units/piercer.tres")
const BORIS: UnitData = preload("res://data/units/boris.tres")


## [병종, 레벨, 체력 비율]마다 병사 한 명. 대기 목록에 넣은 순서대로다
func _roster_board(rows: Array[Array]) -> PlacementBoard:
	var board: PlacementBoard = _board([])
	board.zones[0].rect = Rect2(0.0, 0.0, 160.0, 80.0)
	board.zones[1].rect = Rect2(160.0, 0.0, 160.0, 80.0)
	board.roster = Roster.new(load("res://data/growth.tres"), 1)
	var units: Array[UnitData] = []
	for row: Array in rows:
		var soldier: Soldier = board.roster.add(row[0], 0)
		soldier.level = row[1]
		soldier.hp *= row[2]
		units.append(soldier.unit)
	board.refill(units)
	return board


func _levels(board: PlacementBoard, units: Array) -> Array:
	return units.map(func(unit: UnitData) -> int: return board.soldier_of(unit).level)


func test_healthy_and_high_level_go_first() -> void:
	var board: PlacementBoard = _roster_board([[SLASHER, 1, 1.0], [SLASHER, 9, 0.5], [BORIS, 1, 1.0], [PIERCER, 2, 1.0], [SLASHER, 4, 1.0], [SLASHER, 8, 0.9], [SLASHER, 2, 1.0]])
	var groups: Array[Array] = board.waiting_groups()
	check(groups.map(func(group: Array) -> int: return group.size()) == [5, 1, 1] and groups[2][0].is_elite, "병종마다 한 장, 정예는 뒤에")
	board.pick(groups[0][0])
	board.paint(Vector2(5.0, 5.0), Vector2(155.0, 5.0))
	check(_levels(board, board.zones[0].units) == [4, 2, 1, 8], "안 다친 병사가 레벨 높은 순서로, 그다음 덜 다친 병사")
	check(board.picked == board.waiting_groups()[0][0] and _levels(board, [board.picked]) == [9], "다음 병사가 이어서 골라짐")
	board.place_picked(board.zones[1], Vector2i(0, 0))
	check(board.picked == null and board.zones[1].units[0].id == SLASHER.id, "그 병종을 다 놓으면 꺼짐")
	board.move(board.zones[0].units[0], board.zones[0], null)
	check(board.waiting_groups()[0][0].id == SLASHER.id, "뺐다 넣어도 카드의 자리가 그대로")


func test_scouts_are_the_weakest_waiting() -> void:
	var board: PlacementBoard = _roster_board([[SLASHER, 5, 1.0], [SLASHER, 1, 1.0], [SLASHER, 2, 1.0], [SLASHER, 3, 1.0]])
	board.move(board.waiting[1], null, board.zones[0])
	check(_levels(board, board.scout_units()) == [2, 3, 5, 1], "대기 중인 레벨 낮은 병사부터, 놓은 병사는 마지막")


func test_opened_kind_shows_its_soldiers() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var screen: Placement = (load("res://scenes/placement/placement.tscn") as PackedScene).instantiate()
	tree.root.add_child(screen)
	var board: PlacementBoard = screen.board
	var list: WaitingList = screen.waiting_list
	var made: PlacementBoard = _roster_board([[SLASHER, 1, 1.0], [SLASHER, 7, 0.4], [SLASHER, 3, 1.0], [PIERCER, 1, 1.0], [BORIS, 1, 1.0]])
	board.roster = made.roster
	board.refill(made.waiting)
	check((list.chips.get_child(0) as UnitChip).hurt == 1 and not list.soldier_panel.visible, "카드에 다친 수가 보이고, 켜기 전에는 줄이 없음")
	(list.chips.get_child(0) as UnitChip).gui_input.emit(_release(Vector2.ONE))
	var row: Array = list.soldier_chips.get_children()
	check(list.soldier_panel.visible and _levels(board, row.map(func(chip: UnitChip) -> UnitData: return chip.unit)) == [3, 1, 7], "켠 병종의 병사만, 먼저 놓을 순서로 보임")
	check(list.chips.get_child_count() == 3 and (list.chips.get_child(0) as UnitChip).picked and board.is_painting(), "병종 카드는 그대로 있고, 전장을 칠할 수 있음")
	var hurt: UnitChip = row[2]
	var hurt_unit: UnitData = hurt.unit
	check(hurt.is_single and hurt.soldier.health() == 40 and not hurt._is_group_card(), "레벨과 체력이 보이고 끌 수 있음")
	hurt.gui_input.emit(_release(Vector2.ONE))
	check(board.picked == hurt_unit and not board.is_painting() and (list.soldier_chips.get_child(2) as UnitChip).picked, "누르면 그 한 명을 고름")
	var view: ZoneView = screen.zone_layer.get_child(0)
	var slot: Vector2 = board.zones[0].slot_size()
	view._gui_input(_mouse(slot * 0.5, true))
	view._gui_input(_held_motion(slot * Vector2(3.5, 0.5)))
	view._gui_input(_mouse(slot * Vector2(3.5, 0.5), false))
	check(board.zones[0].units == [hurt_unit] and list.soldier_chips.get_child_count() == 2, "누른 채로 지나가도 고른 한 명만 놓이고 줄에서 빠짐")
	check(board.is_painting() and _levels(board, [board.picked]) == [3], "놓은 뒤에는 다시 정해진 순서")
	await tree.process_frame
	check((view.get_child(0) as UnitChip).is_single, "놓은 병사의 레벨도 카드를 켠 동안 보임")
	board.choose(board.waiting[0])
	board.choose(board.waiting[0])
	check(board.is_painting(), "고른 병사를 다시 누르면 취소")
	(list.chips.get_child(0) as UnitChip).gui_input.emit(_release(Vector2.ONE))
	check(not list.soldier_panel.visible and board.picked == null, "카드를 끄면 줄이 사라짐")
	(list.chips.get_child(2) as UnitChip).gui_input.emit(_release(Vector2.ONE))
	check(board.picked != null and board.picked.is_elite and not list.soldier_panel.visible, "정예는 줄이 안 뜸")
	(list.chips.get_child(1) as UnitChip).gui_input.emit(_release(Vector2.ONE))
	check(board.picked.id == PIERCER.id and list.soldier_chips.get_child_count() == 1, "다른 병종을 누르면 바뀜")
	screen.open()
	check(board.picked == null and not list.soldier_panel.visible, "화면을 다시 열면 꺼짐")
	screen.queue_free()
