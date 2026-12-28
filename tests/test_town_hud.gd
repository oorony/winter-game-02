extends TestCase
## 마을의 할 일 버튼과 이벤트 아이콘 (이슈 #196). 규칙은 docs/town-ui.md 3번과 4번

const RECORD: String = "user://test_town_hud.cfg"


func test_todo_goes_in_order() -> void:
	var todo: TownTodo = TownTodo.new()
	check(todo.current() == -1, "할 일이 없음")
	todo.update([TownTodo.Kind.SCOUT, TownTodo.Kind.TRAINING, TownTodo.Kind.FORGE])
	check(todo.current() == TownTodo.Kind.TRAINING, "훈련부터")
	todo.pass_by(TownTodo.Kind.TRAINING)
	todo.pass_by(TownTodo.Kind.TRAINING)
	check(todo.current() == TownTodo.Kind.SCOUT and todo.left_behind() == [TownTodo.Kind.TRAINING], "한 번 누르면 지나가고 작은 아이콘으로 남음")
	todo.pass_by(TownTodo.Kind.SCOUT)
	todo.update([TownTodo.Kind.TRAINING, TownTodo.Kind.FORGE])
	check(todo.left_behind() == [TownTodo.Kind.TRAINING] and todo.current() == TownTodo.Kind.FORGE, "한 일은 사라짐")
	todo.pass_by(TownTodo.Kind.FORGE)
	check(todo.current() == -1, "모두 지나가면 더 없음")
	todo.new_day()
	check(todo.current() == TownTodo.Kind.TRAINING and todo.left_behind().is_empty(), "다음 날에는 다시 처음부터")


func test_button_takes_you_there() -> void:
	var flow: RunFlow = await _open_flow()
	var hud: TownHud = flow.town_hud
	check(hud.main_button.look == TownIcon.Look.TRAINING and "자리" in hud.note_label.text, "첫 할 일은 훈련")
	hud.main_button.pressed.emit()
	check(hud.main_button.look == TownIcon.Look.SCOUT and hud.passed_box.get_child_count() == 1, "누르면 다음 할 일로 넘어감")
	await (Engine.get_main_loop() as SceneTree).create_timer(flow.town.glide_time + 0.1).timeout
	check_near(flow.town._zoom, flow.town.close_zoom, 0.01, "가까이 보여줌")
	check(hud.open_button.visible and Rect2(Vector2.ZERO, flow.town.size).has_point(flow.town.on_screen(flow.town.middle_of(Buildings.Kind.TRAINING))), "훈련소가 화면 안에 보임")
	hud.open_button.pressed.emit()
	check(flow.training_desk.visible and not hud.open_button.visible, "거기서 바로 훈련소가 열림")
	flow._close_windows()
	hud.main_button.pressed.emit()
	hud.open_button.pressed.emit()
	check(flow.scout_desk.visible, "정찰도 바로 열림")
	flow._close_windows()
	(hud.passed_box.get_child(0) as TownIcon).pressed.emit()
	check(hud.open_button.visible and "훈련" in hud.open_button.text, "지나간 일을 누르면 다시 감")
	flow._show_town(true)
	check_near(flow.town._zoom, 1.0, 0.01, "마을을 다시 열면 확대가 풀림")
	_close_flow(flow)


func test_a_day_can_pass_with_only_the_button() -> void:
	var flow: RunFlow = await _open_flow()
	var hud: TownHud = flow.town_hud
	for i: int in 10:
		if hud.main_button.look != TownIcon.Look.END:
			hud.main_button.pressed.emit()
	check(hud.main_button.look == TownIcon.Look.END, "할 일을 모두 지나가면 하루 보내기")
	hud.main_button.pressed.emit()
	check(flow.office.visible and flow.office.night.visible and not flow.end_warning.visible, "집무실에서 촛불이 꺼짐. 훈련 자리가 남아도 묻지 않음")
	await (Engine.get_main_loop() as SceneTree).create_timer(flow.office.candle_time * 2.0 + flow.office.night_time + 0.2).timeout
	check(flow.state.day == 2 and flow.town.visible and not flow.office.candle.is_out and hud.main_button.look != TownIcon.Look.END, "다음 날 마을에서 다시 처음부터")
	_close_flow(flow)


func test_unread_events_stack_and_open() -> void:
	var flow: RunFlow = await _open_flow()
	var plague: TownEvent = TownEvent.new(TownEvent.Kind.PLAGUE)
	flow.state.letters = [Letter.opened("벌목장", "시험"), Letter.of_event(plague)]
	flow._unread_reports.append(ScoutReport.new())
	flow._show_day()
	var looks: Array = flow.town_hud.events_box.get_children().map(func(icon: TownIcon) -> TownIcon.Look: return icon.look)
	check(looks == [TownIcon.Look.NEWS, TownIcon.Look.PLAGUE, TownIcon.Look.REPORT], "이벤트마다 아이콘 하나")
	(flow.town_hud.events_box.get_child(1) as TownIcon).pressed.emit()
	check(flow.office.visible and flow.letter_paper.visible and flow.letter_paper.title_label.text == "전염병", "누른 이벤트가 집무실에서 열림")
	flow._close_windows()
	flow._show_town(true)
	(flow.town_hud.events_box.get_child(2) as TownIcon).pressed.emit()
	check(flow.scout_paper.visible and not flow.letter_paper.visible, "정찰 보고도 바로 열림")
	flow._close_windows()
	flow._on_town_day_ended()
	check(flow.end_warning.visible and not flow.office.night.visible, "읽지 않은 이벤트는 사라지므로 물어봄")
	_close_flow(flow)


func test_every_look_is_drawn_and_named() -> void:
	for look: TownIcon.Look in TownIcon.Look.values():
		check(look in TownIcon.NAMES and look in TownIcon.COLORS, "%d: 이름과 색이 있음" % look)


func _open_flow() -> RunFlow:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var flow: RunFlow = main.get_node("RunFlow")
	flow.record = BestRecord.new(RECORD)
	tree.root.add_child(main)
	flow.state.events.rules = TownEventRules.new()
	flow._show_town(true)
	return flow


func _close_flow(flow: RunFlow) -> void:
	flow.get_parent().free()
	DirAccess.remove_absolute(RECORD)
