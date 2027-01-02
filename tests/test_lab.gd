extends TestCase
## 연구소와 마법사 육성 (이슈 #181). 규칙은 docs/lab.md

const MAGE: UnitData = preload("res://data/units/frida.tres")
const PETER: UnitData = preload("res://data/units/peter.tres")
const LAB: Buildings.Kind = Buildings.Kind.LAB


func _state(has_lab: bool = true) -> RunState:
	var state: RunState = RunState.new(RunFlow.RULES, 500.0, 1, RunFlow.VILLAGE, RunFlow.MORALE, RunFlow.GROWTH, RunFlow.TRAINING, RunFlow.INN)
	state.village.food = 100000
	if has_lab:
		state.buildings.built.append(LAB)
	return state


func test_mage_opens_it_for_good() -> void:
	var state: RunState = _state(false)
	state.builders.crew.add_farmer(Crafter.Skill.BUILD)
	state.village.gold = 1000
	var plan: BuildPlan = state.builders.plan_of(LAB)
	state.inn.guests = [PETER, MAGE]
	state.hire_guest(PETER)
	check(not state.builders.can_build(plan), "마법사가 없으면 못 지음")
	var mage: UnitData = state.hire_guest(MAGE)
	check("연구소" in state.letters.back().title, "마법사가 오면 서류로 알려 줌")
	state._forget([mage], "전투")
	check(state.builders.can_build(plan) and plan.days == 3 and plan.gold == 6, "마법사가 죽어도 계속 지을 수 있음")


func test_free_mages_study() -> void:
	var state: RunState = _state()
	var mage: Soldier = state.roster.add(MAGE, 1)
	var fighter: Soldier = state.roster.add(PETER, 1)
	state.end_day()
	check(is_equal_approx(mage.experience, 25.0) and fighter.experience == 0.0, "마법사만 훈련의 절반을 받음")
	check(state.where_is(mage.unit).is_empty() and mage.hp == mage.unit.stats.max_hp, "다른 일로 보낼 수 있고, 다치지 않음")
	state.training.train(mage.unit)
	check(state.studying().is_empty(), "훈련소의 칸에 있으면 연구하지 않음")
	state.training.leave(mage.unit)
	state.scouting.append(ScoutMission.new(preload("res://data/scout.tres"), [mage.unit], 3, ScoutMission.Danger.LOW))
	state.end_day()
	check(is_equal_approx(mage.experience, 25.0), "정찰을 나가 있으면 연구하지 않음")
	state.scouting.clear()
	state.buildings.built.erase(LAB)
	state.end_day()
	check(is_equal_approx(mage.experience, 25.0), "연구소가 없으면 받지 않음")


func test_study_raises_ap_and_training_raises_ad() -> void:
	for is_trained: bool in [false, true]:
		var state: RunState = _state()
		var mage: Soldier = state.roster.add(MAGE, 1)
		mage.experience = mage.rules.exp_for(1) - 1.0
		if is_trained:
			state.training.train(mage.unit)
		state.end_day()
		check(mage.level == 2 and mage.growth().has(&"ad") == is_trained and mage.growth().has(&"ap") != is_trained, "연구하면 AP, 훈련하면 AD가 오름")
		check(Array(state.income).any(func(line: String) -> bool: return "연구소에서 자람" in line) != is_trained, "연구로 오른 레벨은 하루 보고에 나옴")
		check(mage.experience < 50.0, "훈련한 날은 연구 경험치를 따로 받지 않음")


func test_without_lab_training_raises_ap() -> void:
	var state: RunState = _state(false)
	var mage: Soldier = state.roster.add(MAGE, 1)
	mage.experience = mage.rules.exp_for(1) - 1.0
	state.training.train(mage.unit)
	state.end_day()
	check(mage.growth().has(&"ap") and not mage.growth().has(&"ad"), "연구소가 없으면 훈련해도 AP가 오름")


func test_desk() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var flow: RunFlow = main.get_node("RunFlow")
	flow.record = BestRecord.new("user://test_record.cfg")
	tree.root.add_child(main)
	var state: RunState = flow.state
	state.buildings.built.append(LAB)
	flow._open_building(LAB)
	check(flow.lab_desk.visible and flow.lab_desk.empty_label.visible, "마법사가 없으면 없다고 적음")
	var mage: UnitData = state.roster.add(MAGE, 1).unit
	var teacher: UnitData = state.roster.add(MAGE, 1).unit
	state.training.is_resting = false
	state.training.train(teacher)
	flow._open_building(LAB)
	var cards: Array[Node] = flow.lab_desk.cards.get_children()
	check(cards.size() == 2 and cards.filter(func(card: TrainingCard) -> bool: return card.disabled).size() == 1, "다른 일을 하는 마법사는 어둡게 보임")
	state.town.spots[&"lab"] = TownLayout.slot(&"lab")
	flow._show_day()
	var place: TownBuilding = flow.town.places.filter(func(one: TownBuilding) -> bool: return one.kind == LAB)[0]
	check(place._count == 1 and place._room == 2, "마을에서도 몇 명이 연구하는지 보임")
	flow.placement.board.refill(flow.placement.board.waiting + ([mage] as Array[UnitData]))
	flow._open_training_desk()
	check(flow.training_desk._trains_body(mage), "훈련소 카드에 AD가 오른다고 적음")
	flow.lab_desk.closed.emit()
	check(not flow.lab_desk.visible, "닫힘")
	main.queue_free()
	await tree.process_frame
