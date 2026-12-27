extends TestCase
## 여관 창과 게임 연결 (이슈 #56). 계산은 tests/test_inn.gd

const TEST_RECORD: String = "user://test_record.cfg"


func _open_flow() -> RunFlow:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	DirAccess.remove_absolute(TEST_RECORD)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var flow: RunFlow = main.get_node("RunFlow")
	flow.record = BestRecord.new(TEST_RECORD)
	tree.root.add_child(main)
	return flow


func _card(flow: RunFlow, index: int) -> GuestCard:
	return flow.inn_desk.guests.get_child(index)


func _hire(flow: RunFlow, index: int) -> void:
	_card(flow, index).hire_button.pressed.emit()
	await (Engine.get_main_loop() as SceneTree).process_frame


func test_first_elite_is_free_then_costs_gold() -> void:
	var flow: RunFlow = await _open_flow()
	var board: PlacementBoard = flow.placement.board
	check(not board.all_units().any(func(unit: UnitData) -> bool: return unit.is_elite), "정예 없이 시작함")
	check("공짜" in flow.office.jobs_label.text and flow.town.places.any(func(place: TownBuilding) -> bool: return place.is_calling), "첫 정예가 공짜라고 알려줌")
	flow.town.building_opened.emit(Buildings.Kind.INN)
	check(flow.inn_desk.visible and flow.cover.visible and flow.inn_desk.guests.get_child_count() == RunFlow.INN.guests, "여관을 누르면 손님 다섯 명이 보임")
	var guest: UnitData = _card(flow, 0).unit
	check(guest.job in (_card(flow, 0).get_child(0) as TrainingCard).note and "잠재력 %d" % guest.potential in _card(flow, 0).info.text, "직업과 잠재력이 보임")
	var gold: int = flow.state.village.gold
	var soldiers: int = flow._soldiers()
	await _hire(flow, 0)
	check(board.waiting.any(func(unit: UnitData) -> bool: return unit.id == guest.id) and flow.state.village.gold == gold and flow._soldiers() == soldiers + 1, "공짜로 데려오면 바로 대기 목록에 옴")
	check(flow.inn_desk.guests.get_child_count() == RunFlow.INN.guests - 1 and not flow.state.inn.is_free, "데려온 손님은 사라짐")
	check(not flow.town.places.any(func(place: TownBuilding) -> bool: return place.is_calling), "느낌표가 사라짐")
	flow.state.village.gold = 0
	flow.inn_desk.refresh()
	check(_card(flow, 0).hire_button.disabled and "금화" in _card(flow, 0).hire_button.text, "금화가 모자라면 못 누름")
	var price: int = flow.state.inn.price_of(_card(flow, 0).unit)
	flow.state.village.gold = price
	flow.inn_desk.refresh()
	await _hire(flow, 0)
	check(flow.state.village.gold == 0 and flow._soldiers() == soldiers + 2, "금화를 내고 데려옴")
	flow.inn_desk.close_button.pressed.emit()
	check(not flow.cover.visible and not flow.inn_desk.visible, "창이 닫힘")
	flow.get_parent().free()
	DirAccess.remove_absolute(TEST_RECORD)


func test_new_guests_come_after_a_wave() -> void:
	var state: RunState = RunState.new(RunFlow.RULES, 500.0, 1, RunFlow.VILLAGE, RunFlow.MORALE, RunFlow.GROWTH, RunFlow.TRAINING, RunFlow.INN)
	state.hire_guest(state.inn.guests[0])
	var before: Array[UnitData] = state.inn.guests.duplicate()
	state.begin_prep()
	state.end_day()
	check(state.inn.guests == before, "날이 지나도 손님은 그대로")
	state.clear_wave(500.0)
	check(state.inn.guests.size() == RunFlow.INN.guests and state.inn.guests != before, "웨이브를 막으면 새 손님이 옴")
