extends TestCase
## 훈련소 창과 하루 연결 (이슈 #47). 계산은 tests/test_training.gd

const RUN_RULES: RunRules = preload("res://data/run_rules.tres")
const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const GROWTH: GrowthRules = preload("res://data/growth.tres")
const TRAINING: TrainingRules = preload("res://data/training.tres")
const TEST_RECORD: String = "user://test_record.cfg"

var _units: Array[UnitData] = []


func _open_desk(gold: int = 1000) -> TrainingDesk:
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


func _press(card: BaseButton) -> void:
	card.pressed.emit()
	await (Engine.get_main_loop() as SceneTree).process_frame


func test_tapping_a_unit_fills_the_queue() -> void:
	var desk: TrainingDesk = await _open_desk()
	var ground: TrainingGround = desk._state.training
	var people: int = ground.village.people
	check(_card(desk, 0).unit == TRAINING.kinds[0] and _card(desk, 0).soldier == null and desk.queue.get_child_count() == TRAINING.daily_limit, "병종 카드와 빈 대기열이 보임")
	for i: int in TRAINING.daily_limit + 2:
		await _press(_card(desk, i % TRAINING.kinds.size()))
	check(ground.recruits.size() == TRAINING.daily_limit and ground.village.people == people - TRAINING.daily_limit, "누를 때마다 한 명씩, 한도까지만 들어감")
	check("%d / %d" % [TRAINING.daily_limit, TRAINING.daily_limit] in desk.queue_label.text and "다 찼" in desk.hint_label.text and _card(desk, 0).disabled, "다 찼다고 알려주고 카드가 막힘")
	await _press(desk.queue.get_child(0))
	check(ground.recruits.size() == TRAINING.daily_limit - 1 and ground.village.people == people - TRAINING.daily_limit + 1, "대기열을 누르면 인구로 돌아감")
	desk.queue_free()
	var frugal: TrainingDesk = await _open_desk(1)
	check(_card(frugal, 0).note == "새로 금화 1", "첫 명은 금화 1")
	await _press(_card(frugal, 0))
	check(frugal._state.village.gold == 0 and _card(frugal, 0).note == "새로 금화 0" and not _card(frugal, 0).disabled, "4명까지는 금화가 없어도 더 뽑음")
	for i: int in TRAINING.recruits_per_gold - 1:
		await _press(_card(frugal, 0))
	check(_card(frugal, 0).disabled and "금화가 모자라" in frugal.hint_label.text, "다음 금화가 없으면 막힘")
	frugal.queue_free()
	var poor: TrainingDesk = await _open_desk(0)
	check(_card(poor, 0).disabled and "금화가 모자라" in poor.hint_label.text and "확률로 다칩니다" in poor.hint_label.text, "금화가 없으면 못 뽑는 까닭이 보임")
	poor.queue_free()


func test_training_soldiers_again() -> void:
	var desk: TrainingDesk = await _open_desk()
	var ground: TrainingGround = desk._state.training
	var food: int = ground.village.food
	var kinds: int = TRAINING.kinds.size()
	desk.group_button.button_pressed = false
	var count: int = desk.cards.get_child_count()
	check(count == kinds + _units.size() and _card(desk, kinds).unit.is_elite, "새 병사와 있는 병사가 한 목록에 보임")
	var elite: UnitData = _card(desk, kinds).unit
	await _press(_card(desk, kinds))
	check(ground.trainees == [elite] and ground.village.food == food - TRAINING.extra_food, "다시 훈련하면 식량을 더 먹음")
	check(desk.queue.get_child_count() == 1 + TRAINING.daily_limit - elite.slot_cost and desk.cards.get_child_count() == count - 1, "정예는 네 칸을 쓰고 아래 카드에서 빠짐")
	await _press(desk.queue.get_child(0))
	check(ground.trainees.is_empty() and ground.village.food == food and desk.cards.get_child_count() == count, "대기열을 누르면 취소")
	desk.queue_free()


func test_soldiers_are_grouped_by_kind() -> void:
	var desk: TrainingDesk = await _open_desk()
	var ground: TrainingGround = desk._state.training
	check(desk.group_button.button_pressed, "처음에는 병종별로 묶여 있음")
	check("확률로 다칩니다" in desk.hint_label.text, "처음 목록에서도 다칠 수 있다고 보임")
	var first_hint: String = desk.hint_label.text
	var groups: Array = desk.cards.get_children().filter(func(card: TrainingCard) -> bool: return card.is_group)
	var group: TrainingCard = groups[0]
	var kind: UnitData = group.unit
	var same: int = _units.filter(func(unit: UnitData) -> bool: return PlacementBoard.is_same_kind(unit, kind)).size()
	check(group.note == "%d명" % same, "묶은 카드에 몇 명인지 보임")
	await _press(group)
	check(desk.cards.get_child_count() == same + 1 and ground.trainees.is_empty(), "누르면 훈련하지 않고 뒤로 버튼과 병사가 한 명씩 펼쳐짐")
	await _press(_card(desk, 1))
	check(ground.trainees.size() == 1 and ground.trainees[0].id == kind.id and desk.cards.get_child_count() == same, "골라서 훈련하고, 펼친 채로 이어서 고를 수 있음")
	for i: int in same - 1:
		await _press(_card(desk, 1))
	check(ground.trainees.size() == same and (desk.cards.get_child(0) as TrainingCard).soldier == null, "다 고르면 처음 목록으로 돌아감")
	check(desk.hint_label.text == first_hint, "안내도 바로 처음 것으로 돌아감")
	await _press(desk.queue.get_child(0))
	groups = desk.cards.get_children().filter(func(card: TrainingCard) -> bool: return card.is_group)
	await _press(groups[0])
	await _press(desk.cards.get_child(0))
	check(desk.cards.get_child_count() > 2, "뒤로를 누르면 처음 목록")
	desk.queue_free()


func test_choosing_teachers() -> void:
	var desk: TrainingDesk = await _open_desk()
	var ground: TrainingGround = desk._state.training
	check(desk.teacher_slots.get_child_count() == TRAINING.max_teachers and not desk.picker.visible, "이름 옆에 교관 자리가 있음")
	ground.train(_units[0])
	for i: int in TRAINING.max_teachers:
		await _press(desk.teacher_slots.get_child(i))
		check(desk.picker.visible and desk.picker_cards.get_child_count() == _units.size() - 1 - i, "작은 창에서 고름. 훈련하는 병사와 교관은 빠짐")
		await _press(desk.picker_cards.get_child(0))
	check(ground.teachers.size() == TRAINING.max_teachers and not desk.picker.visible and "+" in desk.teacher_label.text, "고르면 창이 닫히고 늘어난 경험치가 보임")
	var second: UnitData = ground.teachers[1]
	await _press(desk.teacher_slots.get_child(0))
	var chosen: UnitData = (desk.picker_cards.get_child(0) as TrainingCard).unit
	await _press(desk.picker_cards.get_child(0))
	check(ground.teachers == [chosen, second], "누른 자리의 교관만 바뀜")
	desk.group_button.button_pressed = false
	check(not desk.cards.get_children().any(func(card: TrainingCard) -> bool: return card.unit in ground.teachers), "교관은 훈련 목록에 안 보임")
	await _press(desk.teacher_slots.get_child(0))
	await _press(desk.picker_remove)
	check(ground.teachers == [second], "교관을 뺄 수 있음")
	desk.queue_free()


func test_favorites_come_first() -> void:
	var desk: TrainingDesk = await _open_desk()
	desk.group_button.button_pressed = false
	var end: int = desk.cards.get_child_count() - 1
	var last: UnitData = _card(desk, end).unit
	await _press(_card(desk, end).get_child(0))
	check(_card(desk, end).unit == last and last in desk._state.favorites and desk._state.training.trainees.is_empty(), "별을 누르면 표시만 바뀌고 훈련은 하지 않음")
	desk.show_tab(TrainingDesk.Tab.TRAIN)
	check(_card(desk, TRAINING.kinds.size()).unit == last, "다시 열면 있는 병사 가운데 즐겨찾기가 맨 앞")
	desk.queue_free()


func test_days_bring_results_and_new_soldiers() -> void:
	var flow: RunFlow = await _open_flow()
	var board: PlacementBoard = flow.placement.board
	var ground: TrainingGround = flow.state.training
	flow.office.map.pressed.emit()
	flow.town.building_opened.emit(Buildings.Kind.TRAINING)
	check(flow.training_desk.visible and flow.cover.visible, "훈련소를 누르면 바로 창이 열림")
	var waiting: int = board.waiting.size()
	var soldiers: int = flow._soldiers()
	ground.recruit(TRAINING.kinds[0])
	ground.train(board.waiting[0])
	ground.teach(board.waiting[1])
	check(flow._soldiers() == soldiers + 1, "훈련 중인 새 병사도 식량을 먹음")
	var scouts: Array = board.scout_groups(ground.has).reduce(func(all: Array, group: Array) -> Array: return all + group, [])
	check(scouts.size() == waiting - 2, "훈련소에 있는 유닛은 정찰에 못 보냄")
	flow.office.day_ended.emit()
	check(board.waiting.size() == waiting + 1 and flow._soldiers() == soldiers + 1, "다음 날 새 병사가 대기 목록에 옴")
	check("새 병사 1명, 다시 훈련 1명" in flow.office.jobs_label.text, "집무실에 결과가 보임")
	check("잠재력" in flow.training_desk.report and "경험치 +" in flow.training_desk.report, "한 명마다 결과를 적음")
	check(ground.teachers.size() == 1 and ground.trainees.is_empty(), "교관은 이어지고 훈련은 날마다 고름")
	flow._open_training_desk()
	flow.training_desk.show_tab(TrainingDesk.Tab.TRAIN)
	check(flow.training_desk.repeat_button.visible, "어제처럼 다시 훈련할 수 있음")
	flow.training_desk.repeat_button.pressed.emit()
	check(ground.trainees.size() == 1, "어제 훈련한 병사를 다시 고름")
	flow.get_parent().free()
	DirAccess.remove_absolute(TEST_RECORD)


func test_results_show_raised_stats() -> void:
	var desk: TrainingDesk = await _open_desk()
	var ground: TrainingGround = desk._state.training
	ground.train(_units[0])
	var soldier: Soldier = desk._state.roster.soldier_of(_units[0])
	soldier.experience = 0.0
	# 한 번에 레벨이 오를 때까지 훈련한다
	var results: Array[TrainingGround.Result] = []
	for i: int in 100:
		results = ground.end_day()
		if results[0].levels > 0:
			break
		ground.village.food = 100
		ground.train(_units[0])
	check("Lv 1 → 2" in TrainingDesk.details(results) and "+" in TrainingDesk.details(results), "오른 레벨과 능력치를 숫자로 보여줌")
	check(TrainingDesk.summary(results).contains("레벨 오름 1명") and TrainingDesk.summary([]).is_empty(), "집무실에는 한 줄로 줄여 보여줌")
	desk.queue_free()
