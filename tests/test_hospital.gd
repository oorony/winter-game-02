extends TestCase
## 병원과 의사 (이슈 #175). 규칙은 docs/hospital.md

const DOCTOR: UnitData = preload("res://data/units/doctor.tres")
const PETER: UnitData = preload("res://data/units/peter.tres")
const SLASHER: UnitData = preload("res://data/units/slasher.tres")
const HOSPITAL: Buildings.Kind = Buildings.Kind.HOSPITAL


func _state() -> RunState:
	return RunState.new(RunFlow.RULES, 500.0, 1, RunFlow.VILLAGE, RunFlow.MORALE, RunFlow.GROWTH, RunFlow.TRAINING, RunFlow.INN)


## 체력이 rate만큼 남은 병사
func _hurt(state: RunState, rate: float, kind: UnitData = SLASHER) -> Soldier:
	var soldier: Soldier = state.roster.add(kind, 1)
	soldier.hp = soldier.unit.stats.max_hp * rate
	return soldier


func test_doctor_opens_it_for_good() -> void:
	var state: RunState = _state()
	state.builders.crew.add_farmer(Crafter.Skill.BUILD)
	state.village.gold = 100
	var plan: BuildPlan = state.builders.plan_of(HOSPITAL)
	check(plan.days == 3 and plan.gold == 8 and not state.builders.can_build(plan), "3일, 금화 8이고 의사가 없으면 못 지음")
	state.inn.guests = [DOCTOR]
	var doctor: UnitData = state.hire_guest(DOCTOR)
	check(state.letters.size() == 1 and "병원" in state.letters[0].title + state.letters[0].text, "의사가 오면 서류로 알려 줌")
	state._forget([doctor], "전투")
	check(state.builders.can_build(plan), "의사가 죽어도 계속 지을 수 있음")
	state.jobs.append(state.builders.build(plan))
	for i: int in 3:
		state.end_day()
	check(state.buildings.is_built(HOSPITAL) and state.buildings.is_open(HOSPITAL), "다 지으면 누를 수 있음")


func test_beds_heal_faster() -> void:
	var state: RunState = _state()
	state.village.food = 1000
	var inside: Soldier = _hurt(state, 0.1)
	var outside: Soldier = _hurt(state, 0.1)
	check(state.hospital.admit(inside.unit) and not state.hospital.admit(inside.unit), "한 번만 누움")
	check(state.hospital.days_to_heal(inside) == 4, "거의 죽다 살아나도 4일")
	state.end_day()
	check(is_equal_approx(inside.hp / inside.unit.stats.max_hp, 0.34) and is_equal_approx(outside.hp / outside.unit.stats.max_hp, 0.22), "누우면 24%, 밖에서는 12%")
	for i: int in 2:
		state.end_day()
	check(inside.unit in state.hospital.patients, "덜 나으면 계속 누워 있음")
	state.end_day()
	check(inside.health() == 100 and state.hospital.patients.is_empty(), "다 나으면 저절로 일어남")
	check(Array(state.income).any(func(line: String) -> bool: return "병원에서 다 나음" in line), "하루 보고에 나옴")


func test_hungry_patients_do_not_heal() -> void:
	var state: RunState = _state()
	var patient: Soldier = _hurt(state, 0.5)
	state.hospital.admit(patient.unit)
	state.roster.end_day(false, state.hospital)
	check(is_equal_approx(patient.hp, patient.unit.stats.max_hp * 0.5), "굶은 날은 병원에서도 안 나음")


func test_beds_are_limited() -> void:
	var state: RunState = _state()
	check(not state.hospital.admit(state.roster.add(SLASHER, 1).unit), "안 다친 유닛은 못 누움")
	for i: int in 9:
		check(state.hospital.admit(_hurt(state, 0.5).unit) == (i < 8), "침대는 8개")
	var first: UnitData = state.hospital.patients[0]
	state._forget([first], "전투")
	check(state.hospital.beds_left() == 1, "죽으면 침대가 빔")


func test_doctor_heals_more() -> void:
	var state: RunState = _state()
	var peter: UnitData = state.roster.add(PETER, 1).unit
	var doctor: UnitData = state.roster.add(DOCTOR, 1).unit
	check(not state.hospital.seat_doctor(peter) and state.hospital.seat_doctor(doctor), "의사만 앉음")
	var patient: Soldier = _hurt(state, 0.1)
	state.hospital.admit(patient.unit)
	check(is_equal_approx(state.hospital.heal_rate(patient.unit), 0.32) and state.hospital.days_to_heal(patient) == 3, "의사가 있으면 32%")
	check(state.where_is(doctor) == "병원" and state.where_is(patient.unit) == "병원", "앉거나 누우면 다른 일을 못 함")
	state._forget([doctor], "전투")
	check(is_equal_approx(state.hospital.bed_rate(), 0.24), "의사가 죽으면 원래대로")


func test_desk() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var flow: RunFlow = main.get_node("RunFlow")
	flow.record = BestRecord.new("user://test_record.cfg")
	tree.root.add_child(main)
	var state: RunState = flow.state
	state.buildings.built.append(HOSPITAL)
	var light: Soldier = _hurt(state, 0.8)
	var heavy: Soldier = _hurt(state, 0.2)
	var doctor: UnitData = state.roster.add(DOCTOR, 1).unit
	flow.placement.board.refill(flow.placement.board.waiting + ([light.unit, heavy.unit, doctor] as Array[UnitData]))
	flow._open_building(HOSPITAL)
	var desk: HospitalDesk = flow.hospital_desk
	check(desk.visible and flow.cover.visible and desk.beds.get_child_count() == 8 and desk.cards.get_child_count() == 2, "침대 8개와 다친 유닛만 보임")
	(desk.cards.get_child(0) as TrainingCard).pressed.emit()
	await tree.process_frame
	check(state.hospital.patients == [heavy.unit] and desk.cards.get_child_count() == 1, "많이 다친 유닛이 앞이고, 누르면 누움")
	(desk.doctor_slot.get_child(0) as TrainingCard).pressed.emit()
	await tree.process_frame
	check(state.hospital.doctor == doctor and "32%" in desk.rate_label.text, "의사 자리를 누르면 의사가 앉음")
	check(flow._is_busy(heavy.unit) and flow._is_busy(doctor), "정찰을 못 감")
	flow._open_training_desk()
	check(heavy.unit not in flow.training_desk._units and light.unit in flow.training_desk._units, "훈련소에도 안 보임")
	flow._open_building(HOSPITAL)
	(desk.beds.get_child(0) as TrainingCard).pressed.emit()
	await tree.process_frame
	check(state.hospital.patients.is_empty() and desk.cards.get_child_count() == 2, "침대를 누르면 일어남")
	main.queue_free()
	await tree.process_frame
