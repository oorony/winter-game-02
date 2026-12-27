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
	var state: RunState = RunState.new(RUN_RULES, 500.0, 1, VILLAGE, MoraleRules.new(), GROWTH, TRAINING)
	state.village.gold = gold
	_units = state.start_units()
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


func _row(desk: TrainingDesk, index: int) -> TrainingRow:
	return desk.rows.get_child(index)


## 새 병사 줄의 버튼. side는 빼기 1, 더하기 3
func _press_recruit(desk: TrainingDesk, kind: int, side: int) -> void:
	(desk.recruit_list.get_child(kind).get_child(side) as Button).pressed.emit()
	await (Engine.get_main_loop() as SceneTree).process_frame


func test_recruiting_from_the_window() -> void:
	var desk: TrainingDesk = await _open_desk()
	var ground: TrainingGround = desk._state.training
	var people: int = ground.village.people
	for i: int in TRAINING.daily_limit + 2:
		await _press_recruit(desk, i % TRAINING.kinds.size(), 3)
	check(ground.recruits.size() == TRAINING.daily_limit and ground.village.people == people - TRAINING.daily_limit, "하루 한도까지만 뽑음")
	check("남은 자리 0 / %d" % TRAINING.daily_limit in desk.title_label.text and "다 찼" in desk.hint_label.text, "자리가 찼다고 알려줌")
	check(_row(desk, 0).train.disabled, "자리가 없으면 다시 훈련도 막힘")
	await _press_recruit(desk, 0, 1)
	check(ground.recruits.size() == TRAINING.daily_limit - 1 and ground.village.people == people - TRAINING.daily_limit + 1, "빼면 인구로 돌아감")
	desk.queue_free()
	var poor: TrainingDesk = await _open_desk(0)
	check((poor.recruit_list.get_child(0).get_child(3) as Button).disabled and "금화가 모자라" in poor.hint_label.text, "금화가 없으면 못 뽑는 까닭이 보임")
	poor.queue_free()


func test_training_and_teaching_from_the_list() -> void:
	var desk: TrainingDesk = await _open_desk()
	var ground: TrainingGround = desk._state.training
	var food: int = ground.village.food
	var first: TrainingRow = _row(desk, 0)
	var second: TrainingRow = _row(desk, 1)
	first.train.pressed.emit()
	check(ground.trainees == [first.unit] and ground.village.food == food - TRAINING.extra_food, "다시 훈련하면 식량을 더 먹음")
	check(first.teach.disabled and first.train.text == "훈련 중", "훈련하는 사람은 교관을 못 함")
	var before: String = second.train.text
	_row(desk, 2).teach.pressed.emit()
	check(ground.teachers.size() == 1 and second.train.text != before and "+0%" not in desk.teacher_label.text, "교관을 두면 받을 경험치가 늘어 보임")
	first.train.pressed.emit()
	check(ground.trainees.is_empty() and ground.village.food == food, "다시 누르면 취소")
	desk.queue_free()


func test_favorites_and_kinds() -> void:
	var desk: TrainingDesk = await _open_desk()
	var count: int = desk.rows.get_child_count()
	check(count == _units.size(), "모든 병사가 보임")
	var last: UnitData = _row(desk, count - 1).unit
	_row(desk, count - 1).star.pressed.emit()
	check(_row(desk, count - 1).unit == last and _row(desk, count - 1).star.text == "★", "누를 때는 줄이 움직이지 않음")
	desk.open(desk._state, _units)
	check(_row(desk, 0).unit == last, "다시 열면 즐겨찾기가 맨 위")
	(desk.filters.get_child(1) as Button).pressed.emit()
	check(range(desk.rows.get_child_count()).all(func(i: int) -> bool: return _row(desk, i).unit.id == TRAINING.kinds[0].id), "고른 병종만 보임")
	desk.queue_free()


func test_days_bring_results_and_new_soldiers() -> void:
	var flow: RunFlow = await _open_flow()
	var board: PlacementBoard = flow.placement.board
	var ground: TrainingGround = flow.state.training
	flow.office.map.pressed.emit()
	flow.town.job_button.pressed.emit()
	check(flow.training_desk.visible and flow.cover.visible, "훈련소를 누르고 훈련하기를 누르면 창이 열림")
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
	check(not flow.training_desk.repeat_button.disabled, "어제처럼 다시 훈련할 수 있음")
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
