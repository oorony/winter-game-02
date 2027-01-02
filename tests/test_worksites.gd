extends TestCase
## 벌목장과 광산을 짓고 농부를 보내는 화면 (이슈 #95)

const PETER: UnitData = preload("res://data/units/peter.tres")
const LUMBER: Buildings.Kind = Buildings.Kind.LUMBER
const MINE: Buildings.Kind = Buildings.Kind.MINE


func _state() -> RunState:
	return RunState.new(RunFlow.RULES, 500.0, 1, RunFlow.VILLAGE, RunFlow.MORALE, RunFlow.GROWTH)


func test_opens_with_the_right_elite() -> void:
	var state: RunState = _state()
	state.builders.crew.add_farmer(Crafter.Skill.BUILD)
	state.village.gold = 100
	var plan: BuildPlan = state.builders.plan_of(LUMBER)
	check(plan.days == 3 and plan.gold == 6, "3일, 금화 6 (docs/gold.md)")
	check(state.builders.build(plan) == null and state.village.gold == 100, "목수가 없으면 못 지음")
	state.roster.add(PETER, 1)
	state.sites.unlock(state.roster)
	check(MINE in state.buildings.locked and LUMBER not in state.buildings.locked, "목수는 벌목장만 엶")
	check(not state.sites.add(LUMBER), "다 짓기 전에는 못 보냄")
	state.jobs.append(state.builders.build(plan))
	for i: int in 3:
		state.end_day()
	check(state.buildings.is_built(LUMBER) and state.sites.add(LUMBER), "다 지으면 농부를 보냄")


func test_staff_earn_and_come_back() -> void:
	var state: RunState = _state()
	state.buildings.built.append(LUMBER)
	var farmers: int = state.village.farmers()
	for i: int in 5:
		check(state.sites.add(LUMBER) == (i < 4), "네 명까지")
	check(state.village.farmers() == farmers - 4 and state.village.workers == 4, "농사에서 빠짐")
	var gold: int = state.village.gold
	var wood: int = state.village.wood
	var lines: PackedStringArray = []
	for i: int in 30:
		lines.append_array(state.sites.end_day())
	check(state.village.gold == gold + 10 and state.village.wood > wood and state.village.stone == RunFlow.VILLAGE.start_stone, "30일에 금화 10과 나무 조금")
	check(lines[0].begins_with("벌목장: 금화 +1"), "하루 보고에 적을 줄")
	check(state.sites.remove(LUMBER) and state.village.farmers() == farmers - 3, "빼면 다시 농사지음")


func test_experts_do_the_work_of_three() -> void:
	var state: RunState = _state()
	var peter: UnitData = state.roster.add(PETER, 1).unit
	check(not state.sites.add_expert(LUMBER, peter), "다 짓기 전에는 못 앉힘")
	state.buildings.built.append_array([LUMBER, MINE])
	check(not state.sites.add_expert(MINE, peter), "광산에는 광부만")
	var farmers: int = state.village.farmers()
	check(state.sites.add_expert(LUMBER, peter) and state.sites.has(peter) and not state.sites.add_expert(LUMBER, peter), "목수는 벌목장에 한 번만")
	check(state.village.farmers() == farmers and state.sites.power(LUMBER) == 3, "농부 수는 그대로이고 3명 몫")
	for i: int in 4:
		check(state.sites.add(LUMBER) == (i < 3), "농부와 더해 네 명까지")
	var gold: int = state.village.gold
	for i: int in 6:
		state.sites.end_day()
	check(state.village.gold == gold + 3, "농부 3명과 함께면 이틀에 금화 1")
	state._forget([peter], "전투")
	check(not state.sites.has(peter) and state.sites.power(LUMBER) == 3 and state.sites.headcount(LUMBER) == 3, "죽으면 자리가 빔")


func test_seated_expert_is_busy() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var flow: RunFlow = main.get_node("RunFlow")
	flow.record = BestRecord.new("user://test_worksites.cfg")
	tree.root.add_child(main)
	flow.state.buildings.built.append(LUMBER)
	var peter: UnitData = flow.state.roster.add(PETER, 1).unit
	flow.placement.board.refill(flow.placement.board.waiting + ([peter] as Array[UnitData]))
	flow.town.building_opened.emit(LUMBER)
	var desk: SiteDesk = flow.site_desk
	flow.state.training.is_resting = false
	flow.state.training.train(peter)
	desk.slots.get_child(0).pressed.emit()
	await tree.process_frame
	var card: WorkerSlot = desk.picker_cards.get_child(1)
	check(desk.picker.visible and desk.picker_cards.get_child_count() == 2 and card._title == "페터" and card._note == "훈련 중" and card.disabled, "빈 자리를 누르면 농부와 목수가 나오고, 훈련 중이면 까닭이 보임")
	flow.state.training.leave(peter)
	desk._open_picker()
	card = desk.picker_cards.get_child(1)
	check(card._note == "농부 3명 몫" and not card.disabled, "쉬면 고를 수 있음")
	card.pressed.emit()
	await tree.process_frame
	check(flow.state.sites.has(peter) and not desk.picker.visible and desk.slots.get_child_count() == 4 and "4일 뒤 금화 +1" in desk.hint_label.text, "누르면 자리에 앉음")
	check(flow._is_busy(peter) and flow.state.where_is(peter) == "벌목장", "정찰, 건설소, 대장간에는 못 감")
	(desk.slots.get_child(0) as WorkerSlot).pressed.emit()
	await tree.process_frame
	check(not flow.state.sites.has(peter) and flow.state.where_is(peter).is_empty(), "다시 누르면 돌아옴")
	main.free()
	DirAccess.remove_absolute("user://test_worksites.cfg")


func test_missing_people_leave_the_site_first() -> void:
	var state: RunState = _state()
	state.buildings.built.append(LUMBER)
	state.builders.crew.add_farmer(Crafter.Skill.BUILD)
	for i: int in 3:
		state.sites.add(LUMBER)
	state.village.people = 2
	state.village.assign(2)
	check(state.sites.staff(LUMBER) == 1 and state.builders.crew.helpers() == 1, "인구가 줄면 벌목장부터 비고, 센 수가 맞음")


func test_town_and_window() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var flow: RunFlow = main.get_node("RunFlow")
	flow.record = BestRecord.new("user://test_worksites.cfg")
	tree.root.add_child(main)
	var place: TownBuilding = flow.town.places.filter(func(one: TownBuilding) -> bool: return one.kind == LUMBER)[0]
	check(not place.visible and flow.state.builders.why_not(flow.state.builders.plan_of(LUMBER)) == "목수가 있어야 함", "짓기 전에는 마을에 없고, 지을 수 없는 까닭을 앎")
	flow.state.roster.add(PETER, 1)
	flow.state.sites.unlock(flow.state.roster)
	flow._show_day()
	check("벌목장을 지을 수 있음" in flow.office.jobs_label.text, "열리면 알려줌")
	flow.state.buildings.built.append(LUMBER)
	flow.state.town.spots[&"lumber"] = TownLayout.slot(&"lumber")
	flow.town.building_opened.emit(LUMBER)
	check(flow.site_desk.visible and flow.site_desk.title_label.text == "벌목장", "누르면 창이 열림")
	(flow.site_desk.slots.get_child(0) as WorkerSlot).pressed.emit()
	await tree.process_frame
	(flow.site_desk.picker_cards.get_child(0) as WorkerSlot).pressed.emit()
	await tree.process_frame
	check(flow.state.sites.staff(LUMBER) == 1 and place._count == 1 and "12일 뒤 금화 +1" in flow.site_desk.hint_label.text, "인구에서를 고르면 농부가 오고, 언제 버는지 보임")
	(flow.site_desk.slots.get_child(0) as WorkerSlot).pressed.emit()
	await tree.process_frame
	check(flow.state.sites.staff(LUMBER) == 0, "다시 누르면 돌아감")
	main.free()
	DirAccess.remove_absolute("user://test_worksites.cfg")
