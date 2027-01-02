extends TestCase
## 이벤트와 해금 알림 서류 (이슈 #55). 규칙은 docs/events.md, docs/unlocks.md

const FRIDA: UnitData = preload("res://data/units/frida.tres")
const PETER: UnitData = preload("res://data/units/peter.tres")

var _seed: int = 0


func _state() -> RunState:
	return RunState.new(RunFlow.RULES, 500.0, 1, RunFlow.VILLAGE, RunFlow.MORALE, RunFlow.GROWTH, RunFlow.TRAINING, RunFlow.INN)


func _event(kind: TownEvent.Kind, people: int = 0, morale: float = 0.0) -> Letter:
	var event: TownEvent = TownEvent.new(kind)
	event.amount = people
	event.morale = morale
	if kind == TownEvent.Kind.PEDDLER:
		event.peddler = Peddler.new(RunState.EVENTS, Builders.FORGE.items, 1)
	return Letter.of_event(event)


func test_migrants_can_be_taken_or_refused() -> void:
	var state: RunState = _state()
	var people: int = state.village.people
	var morale: float = state.morale.value
	state.letters = [_event(TownEvent.Kind.MIGRANTS, 5, -10.0), _event(TownEvent.Kind.MIGRANTS, 5, -10.0)]
	check(state.letters[0].choices.size() == 2 and "5명" in state.letters[0].text and "사기" not in state.letters[0].text, "몇 명인지 보이고, 사기가 떨어질 수 있다고는 알리지 않음")
	state.answer_letter(false)
	check(state.village.people == people and state.morale.value == morale and state.letters.size() == 1, "돌려보내면 그대로")
	state.answer_letter(true)
	check(state.village.people == people + 5 and state.morale.value == morale and state.letters.is_empty(), "받으면 인구는 바로 늘고, 사기는 아직 그대로")
	state.village.food = 100000
	state.events.rules = TownEventRules.new()
	state.end_day()
	check(state.morale.value == morale - 10.0 and state.morale.last_reason == Morale.Reason.EVENT, "하루 뒤에 사기가 떨어짐")
	check(state.letters.size() == 2 and "사기가 10" in state.letters[0].text and state.letters[0].choices.size() == 1, "같은 날 서류로 알게 됨")
	check(state.letters[1].stranger != null, "새로 온 이주민 서류도 따로 옴")
	state.answer_letter(true)
	state.choose(Stranger.Action.IGNORE)
	check(state.letters.is_empty() and state.village.people == people + 5, "다 읽으면 사라짐")
	state.end_day()
	check(state.letters.is_empty() and state.morale.value > morale - 10.0, "한 번만 떨어짐")
	state.answer_letter(true)


func test_bad_events_happen_without_reading() -> void:
	var state: RunState = _state()
	state.events.rules = RunState.EVENTS.duplicate()
	state.events.rules.chance = 1.0
	state.events.rules.weights = {TownEvent.Kind.PLAGUE: 1.0}
	state.events.rules.plague_share = Vector2(0.5, 0.5)
	var people: int = state.village.people
	while state.letters.is_empty() or state.letters[0].event.kind != TownEvent.Kind.PLAGUE:
		state = _state_with(state.events.rules)
		people = state.village.people
		state.end_day(0)
	check(state.village.people < people * 0.6, "읽지 않아도 전염병으로 인구가 줄어듦")
	check(state.letters[0].choices.size() == 1, "막을 수 없으므로 읽기만 함")
	people = state.village.people
	state.answer_letter(true)
	check(state.village.people == people and state.letters.is_empty(), "읽어도 한 번 더 줄지는 않음")


## 나쁜 일은 무작위로 정해지므로 판마다 다른 씨앗으로 시작한다
func _state_with(rules: TownEventRules) -> RunState:
	_seed += 1
	var state: RunState = RunState.new(RunFlow.RULES, 500.0, _seed, RunFlow.VILLAGE, RunFlow.MORALE, RunFlow.GROWTH, RunFlow.TRAINING, RunFlow.INN)
	state.events.rules = rules
	return state


func test_new_events_have_their_own_letters() -> void:
	var texts: Dictionary[TownEvent.Kind, String] = {TownEvent.Kind.HARVEST: "풍작 단계가 1", TownEvent.Kind.RATS: "식량이 7", TownEvent.Kind.THIEF: "금화 7"}
	for kind: TownEvent.Kind in texts:
		var letter: Letter = _event(kind, 7)
		check(texts[kind] in letter.text and letter.choices.size() == 1, "%s: 무엇이 바뀌었는지 적힘" % letter.title)
	var flow: RunFlow = await _open_flow()
	for kind: TownEvent.Kind in TownEvent.Kind.values():
		check(kind in RunFlow.EVENT_LOOKS and TownIcon.NAMES[RunFlow.EVENT_LOOKS[kind]] == _event(kind).title, "%d: 서류와 이름이 같은 아이콘이 있음" % kind)
	flow.state.letters = [_event(TownEvent.Kind.RATS, 7), _event(TownEvent.Kind.HARVEST)]
	check(flow._news().map(func(one: TownNews) -> Letter.Picture: return one.picture) == [Letter.Picture.RATS, Letter.Picture.HARVEST], "읽지 않은 서류마다 두루마리가 놓임")
	_close_flow(flow)


func test_events_come_with_the_days() -> void:
	var state: RunState = _state()
	var bad: Array[int] = []
	for wave: int in 12:
		state.begin_prep()
		for day: int in state.rules.prep_days:
			state.end_day(0)
			check(state.letters.filter(func(letter: Letter) -> bool: return letter.event != null).size() <= 1, "하루에 하나까지")
			for letter: Letter in state.letters:
				if letter.event != null and letter.event.kind in [TownEvent.Kind.DROUGHT, TownEvent.Kind.PLAGUE]:
					bad.append(state.wave_number)
			state.letters.clear()
		state.wave_number += 1
	check(not bad.is_empty(), "날이 지나면 생김")
	for i: int in bad.size() - 1:
		check(bad[i + 1] - bad[i] >= 3, "가뭄과 전염병은 3웨이브마다 한 번까지")


func test_unlocks_are_told_once() -> void:
	var state: RunState = _state()
	state.village.gold = 1000
	state.inn.is_free = true
	state.inn.guests = [PETER]
	state.hire_guest(PETER)
	check(state.letters.size() == 1 and "벌목장" in state.letters[0].title and state.letters[0].event == null, "목수를 데려오면 벌목장 알림")
	state.letters.clear()
	state.sites.unlock(state.roster)
	check(state.letters.is_empty() and state.sites.unlock(state.roster).is_empty(), "한 번만 알려줌")
	state.events.rules = TownEventRules.new()
	state.roster.add(FRIDA, 1)
	state.end_day(0)
	check(state.letters.is_empty(), "대장간이 없으면 지팡이는 안 열림")
	state.buildings.built.append(Buildings.Kind.FORGE)
	state.end_day(0)
	var staffs: Callable = func() -> int: return state.letters.filter(func(letter: Letter) -> bool: return "나무지팡이" in letter.title).size()
	check(staffs.call() == 1, "대장간과 마법사가 있으면 지팡이 알림")
	state.end_day(0)
	check(staffs.call() == 1, "지팡이도 한 번만")


func test_alert_opens_the_letter() -> void:
	var flow: RunFlow = await _open_flow()
	flow.office.day_ended.emit()
	flow.state.letters = [_event(TownEvent.Kind.MIGRANTS, 5, -10.0)]
	flow._show_day()
	flow.day_paper.close_button.pressed.emit()
	check(flow.town.visible and not flow.cover.visible and flow._news().size() == 1, "하루 보고를 닫으면 마을에 두루마리로만 보임")
	flow.town_hud._on_picked(TownTodo.EVENT)
	flow.town_hud.wheel.center.pressed.emit()
	flow.town_hud.open_button.pressed.emit()
	check(flow.office.visible and flow.journal.visible and _button(flow.journal, "돌려보내기") != null, "알림을 누르면 집무실에서 일지가 열리고 고를 수 있음")
	var people: int = flow.state.village.people
	await _press(flow.journal, "받기")
	check(flow.state.village.people == people + 5, "받으면 인구가 늘어남")
	check(flow.journal.visible and flow.office.papers.badge == 0 and flow.town_hud.todo.is_done(TownTodo.EVENT), "다 고르면 빨간 숫자가 사라지고 끝난 일이 됨")
	var texts: Array = _texts(flow.journal)
	check("→ 받기" in "\n".join(texts) and "하루 보고" in texts and _button(flow.journal, "받기") == null, "고른 것이 그 자리에 남고, 하루 보고도 함께 보임")
	flow.journal.close_button.pressed.emit()
	check(not flow.cover.visible, "닫힘")
	_close_flow(flow)


func _texts(journal: Journal) -> Array:
	return journal.list.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)


func _button(journal: Journal, text: String) -> Button:
	for button: Button in journal.list.find_children("*", "Button", true, false):
		if button.text == text:
			return button
	return null


func _press(journal: Journal, text: String) -> void:
	_button(journal, text).pressed.emit()
	await (Engine.get_main_loop() as SceneTree).process_frame


func test_journal_shows_every_day_on_one_page() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var journal: Journal = (load("res://ui/journal.tscn") as PackedScene).instantiate()
	tree.root.add_child(journal)
	var state: RunState = _state()
	journal.open(state)
	check(_texts(journal).size() == 1 and "없습니다" in _texts(journal)[0], "아무 일도 없으면 없다고 적음")
	state.record(Letter.new("가", "1"))
	state.day = 4
	state.record(Letter.new("나", "2"))
	state.letters = [Letter.new("다", "3"), _event(TownEvent.Kind.MIGRANTS, 5), _event(TownEvent.Kind.MIGRANTS, 7)]
	journal.open(state)
	var titles: Array = _texts(journal).filter(func(text: String) -> bool: return text in ["가", "나", "다", "많은 이주민", "1웨이브 1일째", "1웨이브 4일째", "새 소식"])
	check(titles == ["1웨이브 4일째", "많은 이주민", "많은 이주민", "다", "새 소식", "나", "1웨이브 1일째", "가"], "고를 것이 맨 위, 그 아래로 새것부터 날마다 나뉘어 보임")
	check(state.letters.size() == 2 and state.past_letters.back().title == "다", "읽기만 하는 서류는 열면 읽은 것이 됨")
	journal.answered.connect(func(letter: Letter, choice: int) -> void:
		state.choose(choice, letter)
		journal.refresh())
	var people: int = state.village.people
	journal.list.find_children("*", "Button", true, false)[2].pressed.emit()
	await tree.process_frame
	check(state.village.people == people + 7 and state.letters.size() == 1 and state.letters[0].event.amount == 5, "아래에 있는 것부터 골라도 됨")
	journal.open(state)
	check("새 소식" not in _texts(journal), "다시 열면 새 소식 표시가 사라짐")
	journal.queue_free()


func test_unread_events_are_warned_before_the_day_ends() -> void:
	var flow: RunFlow = await _open_flow()
	var state: RunState = flow.state
	var people: int = state.village.people
	state.letters = [_event(TownEvent.Kind.MIGRANTS, 5)]
	flow._show_day()
	flow.office.candle.pressed.emit()
	check(flow.end_warning.visible and "이주민도 떠" in flow.end_warning.text_label.text and state.day == 1 and not flow.office.night.visible, "촛불을 누르면 이벤트가 남았다고 알려줌")
	flow.end_warning.yes_button.pressed.emit()
	check(flow.journal.visible and not flow.end_warning.visible and state.letters.size() == 1, "이벤트를 읽으러 감")
	flow._close_windows()
	flow.office.candle.pressed.emit()
	flow.end_warning.no_button.pressed.emit()
	check(state.letters.is_empty() and "지나감" in state.past_letters[0].text and state.village.people == people and flow.office.night.visible and not flow.cover.visible, "그래도 끝내면 이주민은 떠나고 하루가 끝남. 빈 훈련 자리는 묻지 않음")
	_close_flow(flow)


func _open_flow() -> RunFlow:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var flow: RunFlow = main.get_node("RunFlow")
	flow.record = BestRecord.new("user://test_letters.cfg")
	tree.root.add_child(main)
	flow.state.events.rules = TownEventRules.new()
	return flow


func _close_flow(flow: RunFlow) -> void:
	flow.get_parent().free()
	DirAccess.remove_absolute("user://test_letters.cfg")
