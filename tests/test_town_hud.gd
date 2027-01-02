extends TestCase
## 마을의 할 일 바퀴와 이벤트 아이콘 (이슈 #196), 진행 중인 일과 재화 (이슈 #197). 규칙은 docs/town-ui.md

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


func test_wheel_keeps_its_order_and_can_be_turned() -> void:
	var todo: TownTodo = TownTodo.new()
	todo.update([TownTodo.Kind.TRAINING, TownTodo.Kind.SCOUT, TownTodo.Kind.FORGE])
	todo.pick(TownTodo.Kind.SCOUT)
	check(todo.current() == TownTodo.Kind.SCOUT and todo.left_behind().is_empty(), "돌리기만 하면 지나간 것이 아님")
	todo.pass_by(TownTodo.Kind.SCOUT)
	check(todo.current() == TownTodo.Kind.FORGE, "고른 일의 다음 일로 이어짐")
	todo.pass_by(TownTodo.Kind.FORGE)
	check(todo.current() == TownTodo.Kind.TRAINING, "뒤에 더 없으면 건너뛴 일로 돌아감")
	todo.update([TownTodo.Kind.SCOUT, TownTodo.Kind.FORGE])
	check(todo.today() == [TownTodo.Kind.TRAINING, TownTodo.Kind.SCOUT, TownTodo.Kind.FORGE] and todo.is_done(TownTodo.Kind.TRAINING), "끝낸 일도 제자리에 남음")
	todo.pick(TownTodo.END)
	check(todo.current() == TownTodo.END, "하루 보내기도 고를 수 있음")
	todo.new_day()
	todo.update([TownTodo.Kind.SCOUT])
	check(todo.today() == [TownTodo.Kind.SCOUT], "어제 일은 남지 않음")


func test_finished_scroll_is_tied_up() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var flow: RunFlow = await _open_flow()
	var hud: TownHud = flow.town_hud
	var wheel: TodoWheel = hud.wheel
	hud.wheel.center.pressed.emit()
	hud.open_button.pressed.emit()
	await tree.create_timer(wheel.turn_time + wheel.fold_time + 0.1).timeout
	check(wheel.middle() == TownTodo.Kind.INN and not wheel.is_sealed(TownTodo.Kind.INN), "창이 떠 있는 동안에는 접지 않고 기다림")
	flow._close_windows()
	await tree.create_timer(wheel.turn_time + wheel.fold_time + 0.15).timeout
	check(wheel.is_sealed(TownTodo.Kind.INN) and wheel.middle() == TownTodo.Kind.TRAINING, "창을 닫으면 묶이고 다음 일이 가운데로 옴")
	wheel.sides[1].pressed.emit()
	check(wheel.middle() == TownTodo.Kind.INN and wheel.left_arrow.disabled, "옆의 것을 누르면 가운데로 돌아옴")
	wheel.center.pressed.emit()
	check(wheel.middle() == TownTodo.Kind.TRAINING and not hud.open_button.visible, "끝낸 일을 누르면 다음 일로 넘어가기만 함")
	wheel.right_arrow.pressed.emit()
	check(wheel.middle() == TownTodo.Kind.SCOUT and not hud.open_button.visible, "화살표는 돌리기만 함")
	_close_flow(flow)


## 접히는 도중에 그 일을 다시 할 수 있게 되는 경우
func test_fold_stops_when_the_work_comes_back() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var flow: RunFlow = await _open_flow()
	var hud: TownHud = flow.town_hud
	var wheel: TodoWheel = hud.wheel
	var none: Array[TownNews] = []
	var both: Dictionary[TownTodo.Kind, String] = {TownTodo.Kind.TRAINING: "시험", TownTodo.Kind.SCOUT: "시험"}
	for with_other: bool in [false, true]:
		hud.new_day()
		hud.show_day(both, none)
		hud.show_day({TownTodo.Kind.SCOUT: "시험"} as Dictionary[TownTodo.Kind, String], none)
		for i: int in 300:
			if wheel._fold_started >= 0.0:
				break
			await tree.process_frame
		check(wheel._fold_started >= 0.0 and wheel.middle() == TownTodo.Kind.TRAINING, "훈련이 접히는 중")
		hud.show_day({TownTodo.Kind.TRAINING: "시험"} as Dictionary[TownTodo.Kind, String] if with_other else both, none)
		check(wheel._fold_started < 0.0 and not wheel.is_sealed(TownTodo.Kind.TRAINING), "훈련이 다시 남으면 접기를 그만둠")
		await tree.create_timer(wheel.turn_time + wheel.fold_time + 0.15).timeout
		check(not wheel.is_sealed(TownTodo.Kind.TRAINING) and wheel.is_sealed(TownTodo.Kind.SCOUT) == with_other, "그 뒤에는 정말 끝난 일만 묶임")
	_close_flow(flow)


func test_button_takes_you_there() -> void:
	var flow: RunFlow = await _open_flow()
	var hud: TownHud = flow.town_hud
	flow._open_building(Buildings.Kind.INN)
	flow._close_windows()
	hud.wheel.skip()
	check(hud.todo.current() == TownTodo.Kind.TRAINING and "자리" in hud.wheel.center.tooltip_text, "여관을 본 뒤 첫 할 일은 훈련")
	hud.wheel.center.pressed.emit()
	check(hud.todo.current() == TownTodo.Kind.SCOUT and hud.wheel.middle() == TownTodo.Kind.SCOUT and hud.todo.left_behind().size() == 1, "누르면 다음 할 일로 넘어감")
	await (Engine.get_main_loop() as SceneTree).create_timer(flow.town.glide_time + 0.1).timeout
	check_near(flow.town._zoom, flow.town.close_zoom, 0.01, "가까이 보여줌")
	check(hud.open_button.visible and Rect2(Vector2.ZERO, flow.town.size).has_point(flow.town.on_screen(flow.town.middle_of(Buildings.Kind.TRAINING))), "훈련소가 화면 안에 보임")
	hud.open_button.pressed.emit()
	check(flow.training_desk.visible and not hud.open_button.visible, "거기서 바로 훈련소가 열림")
	flow._close_windows()
	hud.wheel.center.pressed.emit()
	hud.open_button.pressed.emit()
	check(flow.scout_desk.visible, "정찰도 바로 열림")
	flow._close_windows()
	hud._on_picked(TownTodo.Kind.TRAINING)
	hud.wheel.center.pressed.emit()
	check(hud.open_button.visible and "훈련" in hud.open_button.text, "지나간 일도 가운데로 돌려서 누르면 다시 감")
	flow._show_town(true)
	check_near(flow.town._zoom, 1.0, 0.01, "마을을 다시 열면 확대가 풀림")
	_close_flow(flow)


func test_a_day_can_pass_with_only_the_button() -> void:
	var flow: RunFlow = await _open_flow()
	var hud: TownHud = flow.town_hud
	for i: int in 10:
		if hud.todo.current() != TownTodo.END:
			hud.wheel.center.pressed.emit()
	check(hud.todo.current() == TownTodo.END, "할 일을 모두 지나가면 하루 보내기")
	hud.wheel.center.pressed.emit()
	check(flow.office.visible and flow.office.night.visible and not flow.end_warning.visible, "집무실에서 촛불이 꺼짐. 훈련 자리가 남아도 묻지 않음")
	await (Engine.get_main_loop() as SceneTree).create_timer(flow.office.candle_time * 2.0 + flow.office.night_time + 0.2).timeout
	check(flow.state.day == 2 and flow.town.visible and not flow.office.candle.is_out and hud.todo.current() != TownTodo.END, "다음 날 마을에서 다시 처음부터")
	_close_flow(flow)


func test_inn_comes_first_on_the_first_day() -> void:
	var flow: RunFlow = await _open_flow()
	var hud: TownHud = flow.town_hud
	check(hud.todo.current() == TownTodo.Kind.INN and "5명" in hud.wheel.center.tooltip_text, "손님이 새로 온 첫날에는 여관부터")
	hud.wheel.center.pressed.emit()
	check(hud.todo.left_behind() == [TownTodo.Kind.INN], "지나가면 작은 아이콘으로 남음")
	hud.open_button.pressed.emit()
	check(flow.inn_desk.visible and hud.todo.left_behind().is_empty(), "여관을 열면 끝난 것으로 침")
	flow._has_met_guests = false
	flow._on_day_ended()
	check(TownTodo.Kind.INN not in flow._todo_notes(), "안 봤어도 둘째 날에는 안 뜸")
	flow._has_met_guests = true
	flow.state.begin_prep()
	flow._open_prep()
	check(flow._todo_notes().keys()[0] == TownTodo.Kind.INN, "다음 웨이브의 첫날에 다시 뜸")
	flow.state.inn.guests.clear()
	check(TownTodo.Kind.INN not in flow._todo_notes(), "손님이 없으면 안 뜸")
	_close_flow(flow)


func test_space_presses_the_button_once() -> void:
	var flow: RunFlow = await _open_flow()
	var hud: TownHud = flow.town_hud
	_press_space()
	check(hud.todo.left_behind() == [TownTodo.Kind.INN], "스페이스바로 다음 할 일로 넘어감")
	for i: int in 5:
		_press_space(true)
	check(hud.todo.left_behind().size() == 1, "꾹 눌러도 한 번만")
	hud.jobs.fold_button.show()
	hud.jobs.fold_button.grab_focus()
	_press_space()
	check(hud.todo.left_behind().size() == 2 and hud.jobs.rows_box.visible, "다른 버튼에 초점이 있어도 할 일 버튼이 눌림")
	flow._open_building(Buildings.Kind.TRAINING)
	_press_space()
	check(hud.todo.left_behind().size() == 2 and flow.training_desk.visible, "창이 열려 있으면 듣지 않음")
	flow._close_windows()
	flow.town.start_placing(flow.state.builders.plan_of(Buildings.Kind.FORGE))
	_press_space()
	check(hud.todo.left_behind().size() == 2 and not hud.wheel.visible, "건물을 들고 있어도 듣지 않음")
	flow.town.put_back()
	while hud.todo.current() >= 0:
		_press_space()
	_press_space()
	for i: int in 5:
		_press_space(true)
	_press_space()
	await (Engine.get_main_loop() as SceneTree).create_timer(flow.office.candle_time * 2.0 + flow.office.night_time + 0.2).timeout
	for i: int in 5:
		_press_space(true)
	check(flow.state.day == 2 and flow.day_paper.visible, "할 일이 없으면 하루를 보내고, 계속 누르고 있어도 하루만 지나감")
	_close_flow(flow)


func test_views_turn_on_and_off() -> void:
	var flow: RunFlow = await _open_flow()
	var hud: TownHud = flow.town_hud
	var town: Town = flow.town
	check(town.view == Town.View.PLAIN and not town.fields.labels.visible and not hud.bar.visible, "평소에는 밭의 글자도 바도 없음")
	_press(KEY_1)
	check(hud.bar.visible and town.things.shows_buildings and hud.wheel.visible, "1을 누르면 건물 보기")
	check(hud.bar_cards.get_children().map(func(card: BuildingCard) -> Buildings.Kind: return card.kind) == flow.state.buildings.built, "지은 건물만 나옴")
	flow.state.builders.building.append(Buildings.Kind.FORGE)
	flow._show_day()
	check(hud.bar_cards.get_child_count() == flow.state.buildings.built.size(), "짓는 중인 건물은 안 나옴")
	flow.state.builders.building.clear()
	flow.state.buildings.built.assign(Buildings.Kind.values())
	flow._show_day()
	await (Engine.get_main_loop() as SceneTree).process_frame
	check(hud.bar_cards.get_child_count() == Buildings.Kind.size() and hud.bar.position.x + hud.bar.get_combined_minimum_size().x + hud.wheel.reach() * 2.0 + hud.wheel_gap * 2.0 <= hud.size.x, "다 지어도 할 일 바퀴가 들어갈 자리가 남음")
	_press(KEY_2)
	check(town.view == Town.View.FIELDS and town.fields.labels.visible and not hud.bar.visible and hud.wheel.visible, "2를 누르면 밭 보기로 바뀜")
	_press(KEY_2)
	check(town.view == Town.View.PLAIN, "다시 누르면 꺼짐")
	_press(KEY_1)
	_press(KEY_ESCAPE)
	check(town.view == Town.View.PLAIN and town.ground.self_modulate == Color.WHITE, "Esc로도 꺼짐")
	_press(KEY_1)
	town.start_placing(flow.state.builders.plan_of(Buildings.Kind.LAB))
	check(not hud.bar.visible and not hud.view_label.visible, "건물을 들면 꺼짐")
	_press(KEY_1)
	check(town.view == Town.View.PLAIN, "들고 있는 동안에는 켜지지 않음")
	town.put_back()
	flow._open_building(Buildings.Kind.TRAINING)
	_press(KEY_1)
	check(town.view == Town.View.PLAIN, "창이 열려 있으면 듣지 않음")
	flow._close_windows()
	_press(KEY_2)
	flow._show_town(false)
	flow._show_town(true)
	check(town.view == Town.View.PLAIN, "마을을 떠났다 오면 꺼져 있음")
	_close_flow(flow)


func test_wheel_slides_aside_for_the_bar() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var flow: RunFlow = await _open_flow()
	var hud: TownHud = flow.town_hud
	var middle: Callable = func() -> float: return hud.wheel.position.x + hud.wheel.size.x / 2.0
	_press(KEY_1)
	await tree.create_timer(hud.slide_time + 0.1).timeout
	check(middle.call() - hud.wheel.reach() >= hud.bar.get_rect().end.x and middle.call() + hud.wheel.reach() <= hud.size.x, "카드의 오른쪽으로 비켜나고 화면을 벗어나지 않음")
	_press_space()
	check(hud.open_button.visible and hud.todo.left_behind() == [TownTodo.Kind.INN] and hud.bar.visible, "비켜난 자리에서도 그대로 눌림")
	_press(KEY_1)
	await tree.create_timer(hud.slide_time + 0.1).timeout
	check_near(middle.call(), hud.size.x / 2.0, 1.0, "끄면 가운데로 돌아옴")
	_close_flow(flow)


func test_slider_reaches_every_building() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var flow: RunFlow = await _open_flow()
	var hud: TownHud = flow.town_hud
	_press(KEY_1)
	await tree.process_frame
	check(not hud.bar_slider.get_h_scroll_bar().visible, "다 들어가면 슬라이드 바가 없음")
	flow.state.buildings.built.assign(Buildings.Kind.values())
	flow._show_day()
	await tree.create_timer(hud.slide_time + 0.1).timeout
	var slider: ScrollContainer = hud.bar_slider
	check(slider.get_h_scroll_bar().visible and hud.wheel.position.x + hud.wheel.size.x / 2.0 + hud.wheel.reach() <= hud.size.x - hud.wheel_gap, "넘치면 슬라이드 바가 뜨고, 비켜난 바퀴는 화면 안에 다 들어감")
	check(is_equal_approx(hud.bar.get_rect().end.y, hud.size.y - 8.0) and hud.bar.get_rect().end.x < hud.wheel.position.x + hud.wheel.size.x / 2.0 - hud.wheel.reach(), "바가 화면 아래나 바퀴를 넘지 않음")
	var middle: float = hud.wheel.position.x + hud.wheel.size.x / 2.0
	check_near(middle - hud.bar.get_rect().end.x, hud.size.x - middle, 2.0, "카드가 꽉 차면 바퀴 양옆의 틈이 같음")
	for count: int in [1, 5, 7, 8]:
		flow.state.buildings.built.assign(Buildings.Kind.values().slice(0, count))
		flow._show_day()
		await tree.create_timer(hud.slide_time + 0.05).timeout
		check(is_equal_approx(hud.wheel.position.x + hud.wheel.size.x / 2.0, middle), "카드 %d장: 비켜난 자리가 같음" % count)
	flow.state.buildings.built.assign(Buildings.Kind.values())
	flow._show_day()
	await tree.process_frame
	await tree.process_frame
	var last: BuildingCard = hud.bar_cards.get_children().back()
	check(not slider.get_global_rect().encloses(last.get_global_rect()), "처음에는 마지막 건물이 가려짐")
	slider.scroll_horizontal = 10000
	await tree.process_frame
	check(slider.get_global_rect().encloses(last.get_global_rect()), "끝까지 넘기면 마지막 건물이 다 보임")
	var at: int = slider.scroll_horizontal
	flow._show_day()
	await tree.process_frame
	await tree.process_frame
	check(slider.scroll_horizontal == at, "화면을 새로 채워도 넘긴 자리가 그대로임")
	_close_flow(flow)


func test_every_letter_has_its_picture() -> void:
	for kind: TownEvent.Kind in TownEvent.Kind.values():
		var event: TownEvent = TownEvent.new(kind)
		event.peddler = Peddler.new(TownEventRules.new(), [] as Array[ItemData], 1) if kind == TownEvent.Kind.PEDDLER else null
		check(Letter.Picture.keys()[Letter.of_event(event).picture] == TownEvent.Kind.keys()[kind], "%d: 이벤트와 그림이 맞음" % kind)
	for sheet: Texture2D in [TodoWheel.OPEN, TodoWheel.SEALED, TodoWheel.FOLD]:
		check(sheet.get_height() == (TodoWheel.NEWS_ROW + Letter.Picture.size()) * TodoWheel.CELL, "이벤트마다 그림 한 줄이 있음")


func test_bar_goes_to_where_the_building_is_now() -> void:
	var flow: RunFlow = await _open_flow()
	var hud: TownHud = flow.town_hud
	var before: Vector2 = flow.town.middle_of(Buildings.Kind.INN)
	check(flow.state.town.move(Buildings.Kind.INN, Vector2(845.0, 772.0)), "여관을 옮김")
	flow._show_day()
	_press(KEY_1)
	var card: BuildingCard = hud.bar_cards.get_children().filter(func(one: BuildingCard) -> bool: return one.kind == Buildings.Kind.INN)[0]
	card.pressed.emit()
	await (Engine.get_main_loop() as SceneTree).create_timer(flow.town.glide_time + 0.1).timeout
	check(flow.town.middle_of(Buildings.Kind.INN) != before and Rect2(Vector2.ZERO, flow.town.size).has_point(flow.town.on_screen(flow.town.middle_of(Buildings.Kind.INN))), "옮긴 건물이 지금 있는 자리로 감")
	check(hud.bar.visible, "간 뒤에도 바가 남아서 다른 건물로 또 갈 수 있음")
	_close_flow(flow)


## 카드의 아래쪽은 화면 가장자리라서, 누른 채로 두어도 가던 화면이 멈추지 않아야 한다
func test_edge_does_not_stop_the_way_to_a_building() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var flow: RunFlow = await _open_flow()
	var town: Town = flow.town
	_press(KEY_1)
	await tree.process_frame
	await tree.process_frame
	for button: BaseButton in flow.town_hud.bar_cards.get_children() + [flow.town_hud.wheel.center]:
		town.look_at_gate()
		var box: Rect2 = button.get_global_rect()
		var mouse: InputEventMouseMotion = InputEventMouseMotion.new()
		mouse.position = Vector2(box.get_center().x, town.size.y - 20.0)
		if not box.has_point(mouse.position):
			mouse.position.y = box.end.y - 2.0
		mouse.global_position = mouse.position
		town.get_viewport().push_input(mouse, true)
		check(town.get_viewport().gui_get_hovered_control() == button, "버튼의 아래쪽에 마우스를 올림")
		# 화면 없이 돌리면 마우스 좌표가 늘 왼쪽 위 구석이라, 그대로 가장자리에 있는 것이 된다
		town._mouse_inside = true
		town.go_to(town.middle_of(Buildings.Kind.INN))
		await tree.create_timer(town.glide_time + 0.15).timeout
		check(town.on_screen(town.middle_of(Buildings.Kind.INN)).distance_to(town.size / 2.0) < 200.0, "끝까지 옮겨 감")
	_close_flow(flow)


func _press_space(is_echo: bool = false) -> void:
	_press(KEY_SPACE, is_echo)


func _press(code: Key, is_echo: bool = false) -> void:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = code
	key.pressed = true
	key.echo = is_echo
	(Engine.get_main_loop() as SceneTree).root.push_input(key)


func test_scouting_is_asked_once_a_wave() -> void:
	var flow: RunFlow = await _open_flow()
	var state: RunState = flow.state
	check(TownTodo.Kind.SCOUT in flow._todo_notes(), "아직 안 보냈으면 할 일에 뜸")
	var squad: Array[UnitData] = [flow.placement.board.scout_units(flow._is_busy)[0]]
	flow._on_mission_sent(ScoutMission.new(preload("res://data/scout.tres"), squad, 1, ScoutMission.Danger.LOW, state.roster))
	flow._on_day_ended()
	check(state.can_scout() and state.days_left() > 1 and TownTodo.Kind.SCOUT not in flow._todo_notes(), "돌아와서 또 보낼 수 있어도 같은 웨이브에는 다시 뜨지 않음")
	state.begin_prep()
	check(TownTodo.Kind.SCOUT in flow._todo_notes(), "다음 웨이브를 준비할 때 다시 뜸")
	_close_flow(flow)


func test_unread_events_stack_and_open() -> void:
	var flow: RunFlow = await _open_flow()
	var plague: TownEvent = TownEvent.new(TownEvent.Kind.PLAGUE)
	flow.state.letters = [Letter.opened("벌목장", "시험"), Letter.of_event(plague)]
	flow._unread_reports.append(ScoutReport.new())
	flow._show_day()
	var hud: TownHud = flow.town_hud
	var first: int = TownTodo.EVENT
	check(hud._news.values().map(func(one: TownNews) -> Letter.Picture: return one.picture) == [Letter.Picture.OPENED, Letter.Picture.PLAGUE, Letter.Picture.REPORT], "이벤트마다 두루마리 하나")
	check(hud.todo.today().slice(1, 6) == [TownTodo.Kind.TRAINING, first, first + 1, first + 2, TownTodo.Kind.SCOUT], "훈련 다음에 온 차례대로 놓임")
	hud._on_picked(first + 1)
	check("전염병" in hud.wheel.center.tooltip_text, "가운데에 두면 이름이 나옴")
	hud.wheel.center.pressed.emit()
	check("서류" in hud.open_button.text, "누르면 본성으로 가서 읽을 수 있음")
	hud.open_button.pressed.emit()
	check(flow.office.visible and flow.journal.visible and flow.state.letters.is_empty() and flow.state.past_letters.size() == 2, "집무실에서 일지가 열리고, 읽기만 하는 것은 한꺼번에 읽음")
	flow._close_windows()
	check(range(first, first + 3).all(func(key: int) -> bool: return hud.todo.is_done(key)) and hud.wheel.middle() == first + 1, "정찰 보고까지 모두 끝나고, 연 것이 가운데에서 접힘")
	flow._show_town(true)
	await (Engine.get_main_loop() as SceneTree).create_timer(hud.wheel.turn_time + hud.wheel.fold_time + 0.15).timeout
	check(range(first, first + 3).all(hud.wheel.is_sealed), "마을로 돌아오면 읽은 것이 모두 묶임")
	flow.state.letters = [Letter.of_event(TownEvent.new(TownEvent.Kind.MIGRANTS))]
	flow._show_day()
	flow._on_town_day_ended()
	check(flow.end_warning.visible and not flow.office.night.visible, "읽지 않은 이벤트는 사라지므로 물어봄")
	_close_flow(flow)


func test_every_look_is_drawn_and_named() -> void:
	for look: TownIcon.Look in TownIcon.Look.values():
		check(look in TownIcon.NAMES and look in TownIcon.COLORS, "%d: 이름과 색이 있음" % look)


func test_shows_one_row_for_each_job() -> void:
	var flow: RunFlow = await _open_flow()
	var state: RunState = flow.state
	var jobs: TownJobs = flow.town_hud.jobs
	check(jobs.rows_box.get_child_count() == 0 and not jobs.fold_button.visible and flow.town_hud.day_tag.left_text == "D-7", "하는 일이 없으면 날짜만 보임")
	state.village.gold = 100
	state.builders.crew.add_farmer(Crafter.Skill.BUILD)
	state.builders.crew.add_farmer(Crafter.Skill.BUILD)
	state.builders.keeper.wall.damage(1, 50.0)
	var repair: DayJob = state.builders.repair(1)
	flow._on_job_started(repair)
	flow._on_job_started(state.builders.build(state.builders.plan_of(Buildings.Kind.FORGE)))
	state.training.is_resting = false
	state.training.add_farmer()
	flow._show_day()
	var rows: Array = jobs.rows_box.get_children()
	check(rows.map(func(row: TownJobRow) -> TownIcon.Look: return row.look) == [TownIcon.Look.REPAIR, TownIcon.Look.BUILDER, TownIcon.Look.TRAINING], "일마다 다른 그림")
	var row: TownJobRow = rows[1]
	check(row.days > 1 and row.days_done == 0, "시작한 날에는 빈칸만 있음")
	check(rows[2].places.size() == 3 and rows[2].places.count(null) == 2 and rows[2].place_notes[0] == "2일", "훈련 자리 세 개 가운데 하나가 차고 남은 날이 보임")
	flow.town_hud.wheel.center.pressed.emit()
	rows[0].pressed.emit()
	check(not flow.town_hud.open_button.visible, "할 일을 보러 간 버튼은 치움")
	await (Engine.get_main_loop() as SceneTree).create_timer(flow.town.glide_time + 0.1).timeout
	check(Rect2(Vector2.ZERO, flow.town.size).has_point(flow.town.on_screen(TownWall.middle_of(1))) and flow.town._zoom >= 1.5, "누르면 고치는 성벽으로 감")
	flow._on_day_ended()
	rows = jobs.rows_box.get_children()
	check(rows.size() == state.jobs.size() + 1, "끝난 일은 사라짐")
	check(rows[-2].look == TownIcon.Look.BUILDER and rows[-2].days_done == 1, "하루가 지나면 한 칸이 참")
	jobs.fold_button.pressed.emit()
	flow._show_day()
	check(not jobs.rows_box.visible and "(%d)" % rows.size() in jobs.fold_button.text, "접어 두면 다시 그려도 접혀 있음")
	jobs.fold_button.pressed.emit()
	check(jobs.rows_box.visible, "다시 누르면 펴짐")
	_close_flow(flow)


func test_every_job_has_its_kind_and_place() -> void:
	var flow: RunFlow = await _open_flow()
	var hud: TownHud = flow.town_hud
	for kind: DayJob.Kind in DayJob.Kind.values():
		check(kind in TownJobs.LOOKS, "%d: 그림이 있음" % kind)
	check(hud._spot_of_job(DayJob.new("", 1, DayJob.Kind.BUILD, Buildings.Kind.LAB)) == flow.town.middle_of(Buildings.Kind.LAB), "건설은 짓는 곳")
	check_near(hud._spot_of_job(DayJob.new("", 1, DayJob.Kind.REPAIR, Field.GATE_FIRST_CELL)).x, Town.AREA.x / 2.0, 0.1, "성문 수리는 성문의 가운데")
	check(hud._spot_of_job(DayJob.new("", 1, DayJob.Kind.SCOUT)) == TownWall.front_rect().get_center(), "정찰은 성문")
	check(hud._spot_of_job(DayJob.new("", 1, DayJob.Kind.MAKE)) == flow.town.middle_of(Buildings.Kind.FORGE), "제작은 대장간")
	check(hud._spot_of_job(DayJob.new("", 1, DayJob.Kind.STRANGER)) == flow.town.castle.get_rect().get_center(), "가둔 이주민은 본성")
	check_near(hud._spot_of_job(DayJob.new("", 1, DayJob.Kind.STRANGER, Field.GATE_FIRST_CELL)).x, Town.AREA.x / 2.0, 0.1, "일을 맡은 이주민은 성문")
	_close_flow(flow)


func test_goods_show_what_changes_in_a_day() -> void:
	var flow: RunFlow = await _open_flow()
	var bar: ResourceBar = flow.town_hud.resources
	var village: Village = flow.state.village
	check(bar.amounts["식량"][1] == "%+d" % (village.harvest() - village.meals(flow._soldiers())), "식량은 하루에 바뀌는 양")
	check(bar.amounts["나무"][1].is_empty(), "벌목장이 없으면 나무가 늘지 않음")
	flow.state.buildings.built.append(Buildings.Kind.LUMBER)
	flow.state.sites.add(Buildings.Kind.LUMBER)
	check(flow.state.sites.daily(WorksiteRules.Goods.WOOD) > 0.0 and bar._get_tooltip(Vector2(ResourceBar.EDGES[3] + 1.0, 5.0)) == "나무", "일하면 평균이 나옴")
	village.bone = 2
	village.changed.emit()
	check("뼈" not in bar.amounts and not bar.amounts["나무"][1].is_empty(), "마을이 바뀌면 바로 따라 바뀌고, 적의 재료는 나오지 않음")
	var old: Village = village
	flow.start_run()
	old.gold = 999
	old.changed.emit()
	check(bar.amounts["금화"][0] == flow.state.village.gold, "새로 시작하면 옛 마을은 보지 않음")
	_close_flow(flow)


func _open_flow() -> RunFlow:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var flow: RunFlow = main.get_node("RunFlow")
	flow.record = BestRecord.new(RECORD)
	tree.root.add_child(main)
	flow.state.events.rules = TownEventRules.new()
	# 첫날에는 훈련소가 쉬지만, 할 일이 여럿인 탁자를 보려고 열어 둔다
	flow.state.training.is_resting = false
	flow.town_hud.new_day()
	flow._show_day()
	flow._show_town(true)
	return flow


func _close_flow(flow: RunFlow) -> void:
	flow.get_parent().free()
	DirAccess.remove_absolute(RECORD)
