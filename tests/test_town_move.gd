extends TestCase
## 마을에서 건물을 끌어서 옮기고, 건설소에서 골라 놓는 화면 (이슈 #237). 규칙은 test_town_plan.gd에서 본다

const RECORD: String = "user://test_town_move.cfg"
const INN: Buildings.Kind = Buildings.Kind.INN
const FORGE: Buildings.Kind = Buildings.Kind.FORGE
## 여관을 옮길 자리와, 가까이에 놓을 곳이 없는 자리
const ELSEWHERE: Vector2 = Vector2(845.0, 772.0)
const NOWHERE: Vector2 = Vector2(600.0, 200.0)

var _tree: SceneTree = Engine.get_main_loop() as SceneTree
var _window: Vector2i


## 정면 성벽부터 본성까지 한눈에 보이는 마을
func _open_flow() -> RunFlow:
	# 화면 없이 돌릴 때의 창은 아주 작아서, 창 밖의 마우스가 눌리지 않는다
	_window = _tree.root.size
	_tree.root.size = Vector2i(1280, 720)
	await _tree.process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var flow: RunFlow = main.get_node("RunFlow")
	flow.record = BestRecord.new(RECORD)
	_tree.root.add_child(main)
	flow._show_town(true)
	flow.town._zoom = 0.5
	flow.town._goal_zoom = 0.5
	flow.town._center = Vector2(1360.0, 1080.0)
	flow.town._fit()
	flow.town.edge_size = 0.001
	flow.town.side_edge_size = 0.001
	await _tree.process_frame
	return flow


func _close_flow(flow: RunFlow) -> void:
	flow.get_parent().free()
	_tree.root.size = _window
	DirAccess.remove_absolute(RECORD)


func _point(flow: RunFlow, at: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	flow.get_viewport().push_input(event, true)


func _button(flow: RunFlow, at: Vector2, is_down: bool, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	event.pressed = is_down
	event.position = at
	event.global_position = at
	flow.get_viewport().push_input(event, true)


func _middle(flow: RunFlow, kind: Buildings.Kind) -> Vector2:
	return flow.town.on_screen(flow.town.middle_of(kind))


## 건물의 땅이 이 자리에 오도록 마우스를 둘 곳
func _to(flow: RunFlow, kind: Buildings.Kind, at: Vector2) -> Vector2:
	return _middle(flow, kind) + (at - flow.state.town.spots[TownPlan.name_of(kind)]) * Town.DOT * flow.town._zoom


## 건물을 눌러서 그 자리까지 끈다. 아직 놓지 않는다
func _drag(flow: RunFlow, kind: Buildings.Kind, at: Vector2) -> Vector2:
	var end: Vector2 = _to(flow, kind, at)
	_point(flow, _middle(flow, kind))
	_button(flow, _middle(flow, kind), true)
	_point(flow, end)
	if flow.town.carry.is_on():
		flow.town._aim()
	return end


func test_short_press_opens_and_drag_moves() -> void:
	var flow: RunFlow = await _open_flow()
	var town: Town = flow.town
	var opened: Array[Buildings.Kind] = []
	town.building_opened.connect(func(kind: Buildings.Kind) -> void: opened.append(kind))
	var start: Vector2 = _middle(flow, INN)
	_point(flow, start)
	_button(flow, start, true)
	_point(flow, start + Vector2(4.0, 3.0))
	_button(flow, start + Vector2(4.0, 3.0), false)
	check(opened == [INN] and flow.inn_desk.visible, "짧게 누르면 조금 흔들려도 창이 열림")
	flow._close_windows()
	opened.clear()
	var before: Array = [flow.state.village.gold, flow.state.village.people]
	var end: Vector2 = _drag(flow, INN, ELSEWHERE)
	check(town.carry.building == &"inn" and town.carry.target == ELSEWHERE and flow.town_hud.hint_label.visible and not flow.town_hud.main_button.visible, "끌면 들리고 놓일 자리가 보임")
	check(not town.things._things.any(func(thing: TownArt.Thing) -> bool: return thing.building == &"inn"), "원래 자리에는 집이 돌아옴")
	check(not town.things._leaving.is_empty() and town.things._leaving.all(func(thing: TownArt.Thing) -> bool: return not thing.prop.is_empty()), "비킬 집이 흐려짐")
	_button(flow, end, false)
	check(flow.state.town.spots[&"inn"] == ELSEWHERE and opened.is_empty() and not town.carry.is_on(), "놓으면 옮겨지고 창은 열리지 않음")
	check(_middle(flow, INN).distance_to(end) < 2.0 and town.spots[&"inn"] == ELSEWHERE, "누르는 곳도 함께 옮겨짐")
	check([flow.state.village.gold, flow.state.village.people] == before and flow.town_hud.main_button.visible, "금화와 인구는 그대로")
	_button(flow, end, true)
	_button(flow, end, false)
	check(opened == [INN], "옮긴 자리에서 다시 눌림")
	flow.start_run()
	check(flow.town.spots[&"inn"] == TownLayout.slot(&"inn"), "새 판은 처음 자리에서 시작함")
	_close_flow(flow)


func test_drag_can_be_undone() -> void:
	var flow: RunFlow = await _open_flow()
	var town: Town = flow.town
	var home: Vector2 = flow.state.town.spots[&"inn"]
	var end: Vector2 = _drag(flow, INN, NOWHERE)
	check(town.carry.is_on() and not town.carry.can_drop() and town.things._leaving.is_empty(), "놓을 곳이 없으면 빨갛게 보임")
	_button(flow, end, false)
	check(flow.state.town.spots[&"inn"] == home and not town.carry.is_on(), "거기서 놓으면 원래 자리로 돌아감")
	end = _drag(flow, INN, ELSEWHERE)
	_button(flow, end, true, MOUSE_BUTTON_RIGHT)
	check(not town.carry.is_on(), "오른쪽 클릭으로 그만둠")
	_button(flow, end, false, MOUSE_BUTTON_RIGHT)
	_button(flow, end, false)
	check(flow.state.town.spots[&"inn"] == home and not flow.cover.visible, "그 뒤에 손을 떼어도 그대로")
	end = _drag(flow, INN, ELSEWHERE)
	var escape: InputEventAction = InputEventAction.new()
	escape.action = &"ui_cancel"
	escape.pressed = true
	flow.get_viewport().push_input(escape)
	_button(flow, end, false)
	check(flow.state.town.spots[&"inn"] == home and not town.carry.is_on(), "Esc로도 그만둠")
	end = _drag(flow, INN, ELSEWHERE)
	flow._show_town(false)
	check(not town.carry.is_on() and flow.state.town.spots[&"inn"] == home, "마을을 떠나면 되돌아감")
	_button(flow, end, false)
	flow._show_town(true)
	var castle: Vector2 = _middle(flow, Buildings.Kind.CASTLE)
	_button(flow, castle, true)
	_point(flow, castle + Vector2(200.0, 0.0))
	check(not town.carry.is_on(), "본성은 들리지 않음")
	_button(flow, castle + Vector2(200.0, 0.0), false)
	_close_flow(flow)


func test_new_building_is_placed_from_the_desk() -> void:
	var flow: RunFlow = await _open_flow()
	var town: Town = flow.town
	var state: RunState = flow.state
	state.village.gold = 1000
	flow._open_builder_desk()
	var cards: Array[Node] = flow.builder_desk.plans_box.get_children()
	check(cards.size() == state.builders.plans.size() and cards.all(func(card: PlanCard) -> bool: return card.disabled), "지을 수 있는 건물이 모두 보이고, 사람이 없으면 못 고름")
	check("쉬는 사람 없음" in (cards[0] as PlanCard).text() and "목수가 있어야 함" in (cards[1] as PlanCard).text(), "못 짓는 까닭이 보임")
	state.builders.crew.add_farmer(Crafter.Skill.BUILD)
	flow.builder_desk._refresh()
	check("기술자가 되어" in flow.builder_desk.hint_label.text, "인구에서 빠진다고 미리 알려줌")
	var card: PlanCard = flow.builder_desk.plans_box.get_child(0)
	var plan: BuildPlan = card.plan
	check(plan.kind == FORGE and not card.disabled and "%d일  금화 %d" % [plan.days, plan.gold] in card.text(), "드는 날과 금화가 보임")
	card.pressed.emit()
	await _tree.process_frame
	check(not flow.cover.visible and town.carry.building == &"forge" and state.village.gold == 1000, "고르면 마을에서 자리를 정하고, 금화는 아직 쓰지 않음")
	var inn: Vector2 = _middle(flow, INN)
	_button(flow, inn, true, MOUSE_BUTTON_RIGHT)
	_button(flow, inn, false, MOUSE_BUTTON_RIGHT)
	check(not town.carry.is_on() and state.jobs.is_empty() and state.village.gold == 1000, "그만두면 아무것도 쓰지 않음")
	town.start_placing(plan)
	var half: Vector2 = TownLayout.land(&"forge", Vector2.ZERO).size / 2.0
	for spot: Vector2 in [NOWHERE, ELSEWHERE]:
		var at: Vector2 = town.on_screen((spot + half) * Town.DOT)
		_point(flow, at)
		_button(flow, at, true)
		_button(flow, at, false)
		check(town.carry.is_on() == (spot == NOWHERE), "못 놓는 곳을 누르면 계속 들고 있고, 놓을 수 있으면 놓임")
	check(state.jobs.size() == 1 and state.village.gold == 1000 - plan.gold and town.sites == [&"forge"], "놓는 순간 금화를 내고 공사가 시작됨")
	check(state.town.spots[&"forge"].distance_to(ELSEWHERE) <= 1.0, "누른 자리에 섬")
	check(flow.town_hud._spot_of_job(state.jobs[0]).distance_to((ELSEWHERE + half) * Town.DOT) < 120.0, "진행 중인 일을 누르면 지금 있는 자리로 감")
	_drag(flow, FORGE, TownLayout.slot(&"forge"))
	check(not town.carry.is_on(), "짓는 중에는 들리지 않음")
	_close_flow(flow)


func test_other_buildings_stay_shut_while_placing() -> void:
	var flow: RunFlow = await _open_flow()
	flow.state.village.gold = 1000
	flow.state.builders.crew.add_farmer(Crafter.Skill.BUILD)
	flow.town.start_placing(flow.state.builders.plans[0])
	var inn: Vector2 = _middle(flow, INN)
	_point(flow, inn)
	_button(flow, inn, true)
	_button(flow, inn, false)
	check(not flow.cover.visible, "놓을 자리를 고르는 동안에는 다른 건물의 창이 열리지 않음")
	_close_flow(flow)
