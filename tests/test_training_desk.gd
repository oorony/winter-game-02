extends TestCase
## 훈련소 창과 하루 연결 (이슈 #325). 계산은 tests/test_training.gd

const RUN_RULES: RunRules = preload("res://data/run_rules.tres")
const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const GROWTH: GrowthRules = preload("res://data/growth.tres")
const TRAINING: TrainingRules = preload("res://data/training.tres")
const TEST_RECORD: String = "user://test_record.cfg"

var _units: Array[UnitData] = []


func _open_desk(gold: int = 100) -> TrainingDesk:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var desk: TrainingDesk = (load("res://ui/training_desk.tscn") as PackedScene).instantiate()
	tree.root.add_child(desk)
	var state: RunState = RunState.new(RUN_RULES, 500.0, 1, VILLAGE, MoraleRules.new(), GROWTH, TRAINING, RunFlow.INN)
	state.village.gold = gold
	_units = state.start_units()
	_units.append(state.hire_guest(state.inn.guests[0]))
	desk.open(state, _units)
	return desk


func _open_flow() -> RunFlow:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	DirAccess.remove_absolute(TEST_RECORD)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var flow: RunFlow = main.get_node("RunFlow")
	flow.record = BestRecord.new(TEST_RECORD)
	tree.root.add_child(main)
	return flow


func _card(desk: TrainingDesk, index: int) -> TrainingCard:
	return desk.cards.get_child(index)


func _place(desk: TrainingDesk, index: int) -> TrainingCard:
	return desk.places.get_child(index)


func _press(card: BaseButton) -> void:
	card.pressed.emit()
	await (Engine.get_main_loop() as SceneTree).process_frame


func test_filling_and_emptying_places() -> void:
	var desk: TrainingDesk = await _open_desk()
	var ground: TrainingGround = desk._state.training
	desk.group_button.button_pressed = false
	var count: int = desk.cards.get_child_count()
	check(desk.places.get_child_count() == 3 and _card(desk, 0).is_farmer and "금화 1" in _card(desk, 0).note and count == 1 + _units.size(), "빈칸 세 개, 아래에 농부와 있는 병사")
	check(desk._can_drop(Vector2.ZERO, _card(desk, 0), 2) and not desk._can_drop(Vector2.ZERO, null, 2), "카드만 놓을 수 있음")
	desk._drop(Vector2.ZERO, _card(desk, 0), 2)
	await (Engine.get_main_loop() as SceneTree).process_frame
	check(ground.places[2] != null and ground.places[0] == null and _place(desk, 2).is_farmer and "2일" in _place(desk, 2).note, "끌어다 놓은 칸에 들어가고 남은 날이 보임")
	var elite: UnitData = _card(desk, 1).unit
	check("레벨업까지 %d일" % ground.days_for(elite) in _card(desk, 1).note, "넣기 전에 며칠이 걸리는지 보임")
	await _press(_card(desk, 1))
	check(elite.is_elite and ground.places[0].soldier.unit == elite and desk.cards.get_child_count() == count - 1, "누르면 앞의 빈칸에 들어가고 아래에서 빠짐")
	await _press(_card(desk, 1))
	check(ground.free_places() == 0 and _card(desk, 0).disabled and _card(desk, 1).disabled and "다 찼" in desk.hint_label.text, "다 차면 카드가 막힘")
	await _press(_place(desk, 0))
	check(ground.places[0] == null and not desk.warning.visible and desk.cards.get_child_count() == count - 1, "넣은 날에는 누르면 바로 빠짐")
	desk.queue_free()


func test_warns_before_losing_exp() -> void:
	var desk: TrainingDesk = await _open_desk()
	var ground: TrainingGround = desk._state.training
	ground.add_farmer()
	ground.train(_units[0])
	ground.end_day()
	desk.open(desk._state, _units)
	check(_place(desk, 1).days_done == 1 and _place(desk, 1).days == 1 + ground.days_left(1), "지난 날과 남은 날이 칸으로 보임")
	await _press(_place(desk, 1))
	check(desk.warning.visible and "경험치 50" in desk.warning_label.text, "빼기 전에 잃는 경험치를 알려줌")
	desk.stay_button.pressed.emit()
	check(ground.has(_units[0]) and not desk.warning.visible, "그대로 두기")
	await _press(_place(desk, 0))
	check("금화 1" in desk.warning_label.text, "농부는 금화를 잃는다고 알려줌")
	desk.leave_button.pressed.emit()
	check(ground.farmers() == 0 and ground.has(_units[0]), "빼기")
	desk.queue_free()


func test_choosing_the_kind() -> void:
	var desk: TrainingDesk = await _open_desk()
	var ground: TrainingGround = desk._state.training
	var made: Array[UnitData] = []
	desk.graduated.connect(func(unit: UnitData) -> void: made.append(unit))
	for i: int in 2:
		ground.add_farmer()
	for i: int in 2:
		ground.end_day()
	desk.open(desk._state, _units)
	await _press(_place(desk, 0))
	check(desk.kind_picker.visible and desk.kind_cards.get_child_count() == 5 and not desk.news_label.text.is_empty(), "끝난 농부를 누르면 병종 다섯과 아는 적이 보임")
	await _press(desk.kind_cards.get_child(3))
	check(made.size() == 1 and made[0].id == TRAINING.kinds[3].id and ground.places[0] == null, "고른 병종의 병사가 됨")
	check(desk.kind_picker.visible, "끝난 농부가 더 있으면 이어서 물음")
	await _press(desk.kind_cards.get_child(0))
	check(made.size() == 2 and not desk.kind_picker.visible and ground.free_places() == 3, "다 고르면 닫힘")
	desk.queue_free()


func test_says_why_it_is_blocked() -> void:
	var desk: TrainingDesk = await _open_desk(0)
	check(_card(desk, 0).disabled and "금화가 모자라" in desk.hint_label.text, "금화가 없으면 까닭이 보임")
	desk._state.training.is_resting = true
	desk.open(desk._state, _units)
	check("쉽니다" in desk.hint_label.text and desk._drag(Vector2.ZERO, _card(desk, 0)) == null, "쉬는 날에는 끌리지 않음")
	desk.queue_free()


func test_soldiers_are_grouped_by_kind() -> void:
	var desk: TrainingDesk = await _open_desk()
	var ground: TrainingGround = desk._state.training
	check(desk.group_button.button_pressed, "처음에는 병종별로 묶여 있음")
	var group: TrainingCard = desk.cards.get_children().filter(func(card: TrainingCard) -> bool: return card.is_group)[0]
	var kind: UnitData = group.unit
	var same: int = _units.filter(func(unit: UnitData) -> bool: return PlacementBoard.is_same_kind(unit, kind)).size()
	check(group.note == "%d명" % same, "묶은 카드에 몇 명인지 보임")
	await _press(group)
	check(desk.cards.get_child_count() == same + 1 and ground.free_places() == 3, "누르면 뒤로 버튼과 병사가 한 명씩 펼쳐짐")
	await _press(_card(desk, 1))
	check(ground.places[0].soldier.unit.id == kind.id and desk.cards.get_child_count() == same, "골라서 넣고, 펼친 채로 이어서 고를 수 있음")
	await _press(desk.cards.get_child(0))
	check(_card(desk, 0).is_farmer, "뒤로를 누르면 처음 목록")
	desk.queue_free()


func test_favorites_come_first() -> void:
	var desk: TrainingDesk = await _open_desk()
	desk.group_button.button_pressed = false
	var end: int = desk.cards.get_child_count() - 1
	var last: UnitData = _card(desk, end).unit
	await _press(_card(desk, end).get_child(0))
	check(_card(desk, end).unit == last and last in desk._state.favorites and desk._state.training.free_places() == 3, "별을 누르면 표시만 바뀌고 훈련은 하지 않음")
	desk.open(desk._state, _units)
	check(_card(desk, 1).unit == last, "다시 열면 즐겨찾기가 맨 앞")
	desk.queue_free()


func test_a_week_of_training() -> void:
	var flow: RunFlow = await _open_flow()
	var board: PlacementBoard = flow.placement.board
	var ground: TrainingGround = flow.state.training
	flow.state.village.gold = 10
	flow.office.map.pressed.emit()
	flow.town.building_opened.emit(Buildings.Kind.TRAINING)
	check(flow.training_desk.visible and flow.cover.visible and not ground.can_add_farmer(), "첫날에는 훈련소가 쉼")
	check(TownTodo.Kind.TRAINING not in flow._todo_notes(), "쉬는 날에는 할 일에도 없음")
	flow._close_windows()
	flow.office.day_ended.emit()
	check(flow.state.day == 2 and TownTodo.Kind.TRAINING in flow._todo_notes(), "이틀째부터 할 일에 나옴")
	var soldiers: int = flow._soldiers()
	var waiting: int = board.waiting.size()
	ground.add_farmer()
	ground.train(board.waiting[0])
	check(flow._soldiers() == soldiers + 1, "훈련소의 농부도 식량을 먹음")
	check(board.scout_units(flow._is_busy).size() == waiting - 1, "훈련하는 유닛은 정찰에 못 보냄")
	flow.office.day_ended.emit()
	flow.office.day_ended.emit()
	check(flow.state.day == 4 and ground.ready_places() == [0] and "병종" in flow._todo_notes()[TownTodo.Kind.TRAINING], "2일째에 넣으면 4일째에 고름")
	flow._open_training_desk()
	flow.training_desk._graduate(0, TRAINING.kinds[0])
	check(board.waiting.size() == waiting + 1 and flow.training_desk.visible and flow._soldiers() == soldiers + 1, "고르면 바로 대기 목록에 옴")
	flow._close_windows()
	while flow.state.day < 6:
		flow.office.day_ended.emit()
	ground.add_farmer()
	flow.office.day_ended.emit()
	flow.office.day_ended.emit()
	check(flow.state.days_left() == 0 and flow.day_paper.visible and not flow.placement.visible, "6일째에 넣었으면 배치 화면이 바로 열리지 않음")
	flow.day_paper.close_button.pressed.emit()
	check(flow.training_desk.visible and flow.training_desk.kind_picker.visible, "보고를 읽으면 병종을 물음")
	flow.training_desk._graduate(ground.ready_places()[0], TRAINING.kinds[1])
	check(flow.placement.visible and not flow.cover.visible and board.waiting.size() == waiting + 2, "고르면 배치 화면으로 감")
	flow.get_parent().free()
	DirAccess.remove_absolute(TEST_RECORD)


func test_auto_fill_skips_trainees() -> void:
	var flow: RunFlow = await _open_flow()
	var board: PlacementBoard = flow.placement.board
	var unit: UnitData = board.waiting[0]
	flow.state.training.is_resting = false
	flow.state.training.train(unit)
	check(board.waiting_groups()[0].back() == unit, "칠하듯 놓을 때도 맨 뒤")
	board.fill()
	check(board.waiting.size() == 1 and board.waiting[0] == unit, "자동 채우기는 훈련하는 유닛을 건너뜀")
	check(board.move(unit, null, board.zones[0]), "직접 놓을 수는 있음")
	flow.get_parent().free()
	DirAccess.remove_absolute(TEST_RECORD)
