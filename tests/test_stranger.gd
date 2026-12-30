extends TestCase
## 이주민 가운데 눈에 띄는 한 명 (이슈 #305, docs/events.md 3번 "새로 온 이주민")

const RULES: StrangerRules = preload("res://data/strangers.tres")
const FRIDA: UnitData = preload("res://data/units/frida.tres")
const PETER: UnitData = preload("res://data/units/peter.tres")
const GATE: int = Field.GATE_FIRST_CELL


## 다른 이벤트 없이 준비 첫날에서 시작한다
func _state(random_seed: int = 1) -> RunState:
	var state: RunState = RunState.new(RunFlow.RULES, 500.0, random_seed, RunFlow.VILLAGE, RunFlow.MORALE, RunFlow.GROWTH, RunFlow.TRAINING, RunFlow.INN)
	state.events.rules = TownEventRules.new()
	state.stranger_rules = RULES.duplicate()
	state.begin_prep()
	state.village.food = 100000
	state.village.gold = 10
	return state


func _one(kind: Stranger.Kind) -> Stranger:
	var one: Stranger = Stranger.new()
	one.kind = kind
	one.group = 5
	one.words = RULES.hints[Stranger.Hint.PLAIN][0]
	one.elite = PETER if kind == Stranger.Kind.ELITE else null
	return one


func _take_migrants(state: RunState) -> void:
	var event: TownEvent = TownEvent.new(TownEvent.Kind.MIGRANTS)
	event.amount = 5
	state.letters.append(Letter.of_event(event))
	state.choose(0, state.letters.back())


## 이 사람에게 이 일을 고르고 결과가 올 때까지 기다린다
func _after(state: RunState, kind: Stranger.Kind, action: Stranger.Action) -> void:
	state.letters = [Letter.of_stranger(_one(kind))]
	state.choose(action)
	for i: int in RULES.result_days:
		check(state.letters.is_empty(), "결과는 아직 오지 않음")
		state.end_day()


## 아무 일도 없이 days일이 지났을 때의 금화. 그동안 걷은 세금이 들어 있다
func _idle_gold(days: int = RULES.result_days) -> int:
	var state: RunState = _state()
	for i: int in days:
		state.end_day()
	return state.village.gold


func _strangers(state: RunState) -> Array[Letter]:
	return state.letters.filter(func(letter: Letter) -> bool: return letter.stranger != null)


func _enemies(wave: WaveData) -> int:
	return wave.entries.reduce(func(sum: int, entry: WaveEntry) -> int: return sum + entry.count, 0)


func test_kinds_and_hints_follow_the_chances() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var kinds: Dictionary[Stranger.Kind, int] = {}
	var hints: Dictionary[Array, int] = {}
	var fine: int = 0
	var times: int = 40000
	for i: int in times:
		var one: Stranger = Stranger.roll(RULES, 5, RunFlow.INN.elites, rng)
		kinds[one.kind] = kinds.get(one.kind, 0) + 1
		var key: Array = [one.kind, one.hint if one.hint != Stranger.Hint.MAGE else Stranger.Hint.ELITE]
		hints[key] = hints.get(key, 0) + 1
		if one.words not in RULES.hints[one.hint]:
			check(false, "묶음에 없는 문장: %s" % one.words)
		if one.elite != null:
			fine += int(one.elite.grade == Combat.Grade.FINE)
			if one.elite.grade > Combat.Grade.RARE or (one.hint == Stranger.Hint.MAGE and not one.elite.is_mage()) or (one.hint == Stranger.Hint.ELITE and one.elite.is_mage()):
				check(false, "정예의 등급이나 문장이 틀림: %s" % one.elite.display_name)
	var spies: int = kinds[Stranger.Kind.SPY]
	var elites: int = kinds[Stranger.Kind.ELITE]
	check_near(float(spies) / times, 0.12, 0.01, "첩자 12%")
	check_near(float(elites) / times, 0.03, 0.005, "숨은 정예 3%")
	check_near(float(fine) / elites, 0.75, 0.06, "정예의 75%는 고급")
	check(hints[[Stranger.Kind.PLAIN, Stranger.Hint.PLAIN]] == kinds[Stranger.Kind.PLAIN], "평범한 사람은 평범한 문장만")
	check_near(float(hints[[Stranger.Kind.SPY, Stranger.Hint.PLAIN]]) / spies, 0.10, 0.03, "첩자의 평범한 문장")
	check_near(float(hints[[Stranger.Kind.SPY, Stranger.Hint.VAGUE]]) / spies, 0.15, 0.03, "첩자의 중의적인 문장")
	check_near(float(hints[[Stranger.Kind.SPY, Stranger.Hint.SPY]]) / spies, 0.75, 0.03, "첩자의 문장")
	check_near(float(hints[[Stranger.Kind.ELITE, Stranger.Hint.VAGUE]]) / elites, 0.60, 0.06, "정예의 중의적인 문장")
	check_near(float(hints[[Stranger.Kind.ELITE, Stranger.Hint.ELITE]]) / elites, 0.30, 0.06, "정예의 문장")
	check(hints.size() == 7, "첩자와 정예의 문장은 섞이지 않음")


func test_every_group_has_six_lines() -> void:
	for hint: Stranger.Hint in Stranger.Hint.values():
		check(RULES.hints[hint].size() == 6, "%d: 문장 6개" % hint)


func test_no_elite_left_means_a_plain_person() -> void:
	var rules: StrangerRules = RULES.duplicate()
	rules.spy_chance = 0.0
	rules.elite_chance = 1.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	check(Stranger.roll(rules, 1, [], rng).kind == Stranger.Kind.PLAIN, "남은 정예가 없으면 평범한 사람")
	check(Stranger.roll(rules, 1, [PETER], rng).elite == PETER, "남은 한 명이 나옴")
	var state: RunState = _state()
	state.stranger_rules = rules
	state.inn.guests = [PETER]
	check(PETER not in state.inn.strangers() and FRIDA in state.inn.strangers(), "여관에 있는 정예는 나오지 않음")
	_take_migrants(state)
	state.end_day()
	check(_strangers(state)[0].stranger.elite not in state.inn.strangers(), "한 번 온 정예는 다시 오지 않음")


func test_letter_comes_the_next_day_or_the_next_wave() -> void:
	for day: int in range(1, 8):
		var state: RunState = _state(day)
		while state.day < day:
			state.end_day()
		_take_migrants(state)
		check(_strangers(state).is_empty(), "%d일차: 받은 날에는 오지 않음" % day)
		state.end_day()
		check(_strangers(state).size() == int(day <= 4), "%d일차에 받으면 %s" % [day, "다음 날 옴" if day <= 4 else "아직 오지 않음"])
		while state.days_left() > 0:
			state.skip_letters()
			state.end_day()
		state.skip_letters()
		state.wave_number += 1
		state.begin_prep()
		check(_strangers(state).size() == int(day >= 5), "%d일차에 받으면 다음 웨이브 첫날에 %s" % [day, "옴" if day >= 5 else "또 오지 않음"])


func test_refused_migrants_send_no_letter() -> void:
	var state: RunState = _state()
	var event: TownEvent = TownEvent.new(TownEvent.Kind.MIGRANTS)
	event.amount = 5
	state.letters = [Letter.of_event(event)]
	state.answer_letter(false)
	state.end_day()
	check(state.letters.is_empty(), "돌려보내면 서류가 없음")


func test_letter_tells_one_line_and_not_the_kind() -> void:
	var letter: Letter = Letter.of_stranger(_one(Stranger.Kind.SPY))
	check(letter.text == "새로 온 5명 가운데 하나가 눈에 띕니다.\n말을 걸면 수줍게 웃는다고 합니다.", "한 명에 대한 한 문장")
	check(letter.choices == PackedStringArray(["가둠", "일을 맡김", "모른 척함"]), "세 가지 일")
	check(RunFlow.look_of(letter) == TownIcon.Look.STRANGER, "아이콘")


func test_jailed_people_eat_but_do_not_farm() -> void:
	var state: RunState = _state()
	var farmers: int = state.village.farmers()
	var meals: int = state.village.meals(0)
	state.letters = [Letter.of_stranger(_one(Stranger.Kind.PLAIN))]
	state.choose(Stranger.Action.JAIL)
	check(state.village.farmers() == farmers - 1 and state.village.meals(0) == meals, "농사는 빠지고 밥은 먹음")
	check(state.jobs.size() == 1 and state.jobs[0].days_left == 2, "2일 동안 진행 중인 일로 보임")
	check(not state.village.assign(state.village.people), "가둔 사람은 건물에 앉힐 수 없음")
	state.end_day()
	state.end_day()
	check(state.village.jailed == 0 and state.jobs.is_empty(), "2일 뒤 풀려남")


func test_plain_person() -> void:
	var state: RunState = _state()
	var morale: float = state.morale.value
	_after(state, Stranger.Kind.PLAIN, Stranger.Action.JAIL)
	check(state.morale.value == morale - 5.0 and state.letters.size() == 1, "가두면 사기 -5")
	for falls: bool in [false, true]:
		state = _state()
		state.stranger_rules.fall_chance = float(falls)
		var wood: int = state.village.wood
		state.letters = [Letter.of_stranger(_one(Stranger.Kind.PLAIN))]
		state.choose(Stranger.Action.WORK)
		state.end_day()
		var people: int = state.village.people + state.village.people_change(0)
		state.end_day()
		check(state.village.people == people - int(falls) and state.village.wood == wood + int(not falls), "일을 맡기면 나무 +1이나 인구 -1")
	state = _state()
	_after(state, Stranger.Kind.PLAIN, Stranger.Action.IGNORE)
	check(state.letters.is_empty() and state.jobs.is_empty() and state.morale.value == morale and state.village.gold == _idle_gold(), "모른 척하면 아무 일도 서류도 없음")


func test_spy_steals_and_breaks_the_gate() -> void:
	var state: RunState = _state()
	_after(state, Stranger.Kind.SPY, Stranger.Action.WORK)
	check(state.village.gold == _idle_gold() - 4 and "금화 4개" in state.letters[0].text, "일을 맡기면 금화 -4")
	check_near(state.builders.keeper.wall.hp_ratio(GATE), 0.5, 0.001, "성문 체력 -50%")
	check(not state.builders.keeper.wall.is_open(GATE), "성문은 열리지 않음")
	state = _state()
	_after(state, Stranger.Kind.SPY, Stranger.Action.IGNORE)
	check(state.village.gold == _idle_gold() - 2, "모른 척하면 금화 -2")
	state.village.gold = 1
	state.letters.clear()
	state._finish_ignored(_one(Stranger.Kind.SPY))
	check(state.village.gold == 0 and "금화 1개" in state.letters[0].text, "가진 것보다 많이 잃지 않음")
	state.letters.clear()
	state._finish_ignored(_one(Stranger.Kind.SPY))
	check(state.village.gold == 0 and "금화" not in state.letters[0].text, "금화가 없으면 적지 않음")
	check(state.builders.keeper.wall.hp_ratio(GATE) == 1.0, "모른 척하면 성문은 그대로")


func test_gate_keeps_a_tenth() -> void:
	var wall: BattleWall = BattleWall.new(RunFlow.BATTLE)
	wall.weaken(GATE, 0.5, 0.1)
	wall.weaken(GATE, 0.5, 0.1)
	check_near(wall.hp_ratio(GATE), 0.1, 0.001, "10%는 남음")
	wall.damage(GATE, RunFlow.BATTLE.wall_cell_hp * RunFlow.BATTLE.gate_hp_rate * 0.05)
	wall.weaken(GATE, 0.5, 0.1)
	check_near(wall.hp_ratio(GATE), 0.05, 0.001, "이미 적으면 더 깎이지도 늘지도 않음")


func test_spy_names_the_enemy() -> void:
	var state: RunState = _state()
	_after(state, Stranger.Kind.SPY, Stranger.Action.JAIL)
	var enemy: UnitData = state.wave.kinds()[0]
	var news: String = "[확실함] 이번에 오는 적은 %s" % enemy.display_name
	check(news in state.letters[0].text and state.letters[0].choices == PackedStringArray(["처형", "추방"]), "자백하고 처벌을 고름")
	check(ScoutPaper.all_news(state.reports) == news, "배치 화면에도 보임")
	check(state.village.jailed == 0, "감옥에서 나감")
	var fresh: Array[EnemyTraits.Kind] = EnemyTraits.of(enemy, RunState.SCOUT.armored_from)
	for i: int in fresh.size():
		state._interrogate()
	var traits: Array = state.reports.slice(1).map(func(report: ScoutReport) -> EnemyTraits.Kind: return report.findings[0].enemy_trait)
	check(not fresh.is_empty() and fresh.all(func(kind: EnemyTraits.Kind) -> bool: return kind in traits), "유형을 이미 알면 아직 모르는 특징을 하나씩")


func test_execute_and_exile() -> void:
	var state: RunState = _state()
	state.stranger_rules.betray_chance = 1.0
	var count: int = _enemies(state.wave)
	var morale: float = state.morale.value
	state.letters = [Letter.confession(_one(Stranger.Kind.SPY), "")]
	state.choose(Stranger.Sentence.EXECUTE)
	check(state.morale.value == morale, "사기는 바로 바뀌지 않음")
	state.end_day()
	check(state.morale.value == morale - 5.0 and _enemies(state.wave) == count and not state.is_betrayed, "처형하면 하루 뒤 사기 -5")
	state = _state()
	state.stranger_rules.betray_chance = 1.0
	state.letters = [Letter.confession(_one(Stranger.Kind.SPY), "")]
	state.skip_letters()
	state.end_day()
	check(state.morale.value == morale + 5.0 and state.is_betrayed and _enemies(state.wave) > count, "고르지 않으면 추방. 사기 +5, 적이 늘 수 있음")
	state.begin_prep()
	check(not state.is_betrayed, "이번 웨이브만")
	state.stranger_rules.betray_chance = 0.0
	count = _enemies(state.wave)
	state.letters = [Letter.confession(_one(Stranger.Kind.SPY), "")]
	state.choose(Stranger.Sentence.EXILE)
	check(not state.is_betrayed and _enemies(state.wave) == count, "알리지 않으면 그대로")


func test_betrayed_waves_grow_by_a_tenth() -> void:
	for number: int in range(1, 21):
		var state: RunState = _state(number)
		state.rules = RunFlow.RULES.duplicate()
		state.rules.mix_chance = 1.0
		state.wave_number = number
		state.wave = state.make_wave()
		var has_boss: bool = number % state.rules.boss_every == 0
		var boss: WaveEntry = state.wave.entries.back()
		var bosses: int = boss.count
		var before: int = _enemies(state.wave) - (bosses if has_boss else 0)
		var gaps: Array[float] = _gaps(state.wave)
		state._grow_wave(0.1)
		var after: int = _enemies(state.wave) - (bosses if has_boss else 0)
		check(after == before + maxi(roundi(before * 0.1), 1), "%d웨이브: %d마리에서 %d마리" % [number, before, after])
		check(not has_boss or boss.count == bosses, "%d웨이브: 강한 적은 그대로" % number)
		var now: Array[float] = _gaps(state.wave)
		for i: int in gaps.size():
			check(now[i] >= gaps[i] - 0.001, "%d웨이브: 무리 사이의 쉬는 시간이 줄지 않음" % number)


## 앞 무리들이 다 나온 뒤 다음 무리가 나올 때까지의 시간
func _gaps(wave: WaveData) -> Array[float]:
	var gaps: Array[float] = []
	var last: float = 0.0
	var start: float = wave.entries[0].start_time
	for entry: WaveEntry in wave.entries:
		if entry.start_time > start:
			gaps.append(entry.start_time - last)
			start = entry.start_time
		last = maxf(last, RunState._end_of(entry))
	return gaps


func test_hidden_elite() -> void:
	var state: RunState = _state()
	var paid: int = state.inn.paid
	state.letters = [Letter.of_stranger(_one(Stranger.Kind.ELITE))]
	state.choose(Stranger.Action.WORK)
	state.end_day()
	var people: int = state.village.people + state.village.people_change(0)
	state.end_day()
	check(state.joined.size() == 1 and state.joined[0].id == PETER.id and state.roster.soldier_of(state.joined[0]) != null, "일을 맡기면 합류")
	check(state.village.people == people - 1 and state.village.gold == _idle_gold() and state.inn.is_free and state.inn.paid == paid, "공짜이고, 인구 한 명이 정예가 됨")
	check(state.letters.any(func(letter: Letter) -> bool: return "벌목장" in letter.title), "열리는 건물도 알림")
	state.end_day()
	check(state.joined.is_empty(), "합류는 한 번만")
	for action: Stranger.Action in [Stranger.Action.JAIL, Stranger.Action.IGNORE]:
		state = _state()
		var morale: float = state.morale.value
		_after(state, Stranger.Kind.ELITE, action)
		check(state.joined.is_empty() and PETER.display_name in state.letters[0].text, "떠나면서 이름을 남김")
		check(state.morale.value == morale - (5.0 if action == Stranger.Action.JAIL else 0.0), "가뒀을 때만 사기 -5")


func test_screens() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var flow: RunFlow = (load("res://scenes/main.tscn") as PackedScene).instantiate().find_children("*", "RunFlow", true, false)[0]
	var root: Node = flow
	while root.get_parent() != null:
		root = root.get_parent()
	tree.root.add_child(root)
	await tree.process_frame
	var state: RunState = flow.state
	state.events.rules = TownEventRules.new()
	state.letters = [Letter.of_stranger(_one(Stranger.Kind.ELITE)), Letter.confession(_one(Stranger.Kind.SPY), "")]
	flow._on_end_asked()
	check("모른 척" in flow.end_warning.text_label.text and "추방" in flow.end_warning.text_label.text, "읽지 않으면 어떻게 되는지 알려줌")
	flow._close_windows()
	var asks: Letter = state.letters[0]
	state.letters.clear()
	state._finish_jail(_one(Stranger.Kind.PLAIN), 0)
	flow._on_end_asked()
	check("모른 척" not in flow.end_warning.text_label.text, "결과만 남았으면 모른 척한다고 하지 않음")
	flow._close_windows()
	state.letters = [asks]
	flow._open_papers()
	var buttons: Array = flow.journal.list.find_children("*", "Button", true, false)
	check(buttons.map(func(button: Button) -> String: return button.text) == ["가둠", "일을 맡김", "모른 척함"], "단추 셋")
	buttons[1].pressed.emit()
	await tree.process_frame
	check(state.jobs.size() == 1 and state.past_letters.back().text.ends_with("→ 일을 맡김"), "둘째 단추는 일을 맡김")
	flow._on_day_ended()
	flow._on_day_ended()
	check(flow.placement.board.waiting.any(func(unit: UnitData) -> bool: return unit.id == PETER.id), "합류한 정예는 대기 목록으로")
	state.is_betrayed = true
	flow._tell_events(state.wave)
	check(flow.notice.get_children().any(func(line: Label) -> bool: return "추방한 첩자" in line.text), "적이 늘면 전투가 시작될 때 알림")
	root.queue_free()
	await tree.process_frame
