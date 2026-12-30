extends TestCase
## 한 판의 흐름: 웨이브가 이어지고, 살아남은 유닛만 남고, 함락되면 처음부터

const RULES: RunRules = preload("res://data/run_rules.tres")
const SWORD: ItemData = preload("res://data/items/sword.tres")
const TEST_RECORD: String = "user://test_record.cfg"


func _count(wave: WaveData) -> int:
	return wave.entries.reduce(func(total: int, entry: WaveEntry) -> int: return total + entry.count, 0)


## 진짜 최고 기록을 건드리지 않도록 시험용 파일을 쓰는 메인 화면
func _open_main() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	DirAccess.remove_absolute(TEST_RECORD)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var flow: RunFlow = main.get_node("RunFlow")
	flow.record = BestRecord.new(TEST_RECORD)
	tree.root.add_child(main)
	return main


## 대기 중인 근접 병사 한 명
func _melee(board: PlacementBoard) -> UnitData:
	return board.waiting.filter(func(unit: UnitData) -> bool: return unit.id in RULES.melee.map(func(kind: UnitData) -> StringName: return kind.id))[0]


func _ranged(board: PlacementBoard) -> UnitData:
	return board.waiting.filter(func(unit: UnitData) -> bool: return unit.id in RULES.ranged.map(func(kind: UnitData) -> StringName: return kind.id))[0]


## 준비하는 날을 모두 끝내고 배치 화면으로 간다.
func _pass_days(flow: RunFlow) -> void:
	for i: int in RULES.prep_days:
		flow.office.day_ended.emit()


## 전투를 원하는 결과로 끝내고 돌아가기를 누른다.
func _finish_battle(flow: RunFlow, result: Combat.Result, keep_hp: float) -> void:
	flow.battle_view.sim.result = result
	flow.battle_view.sim.keep_hp = keep_hp
	flow.battle_view.close_button.pressed.emit()


## 한 종류만 나오게 한 규칙
func _only(kind: WaveEntry) -> RunRules:
	var rules: RunRules = RULES.duplicate()
	rules.enemies = [kind]
	return rules


func test_waves_get_harder_and_boss_comes_every_five() -> void:
	for kind: WaveEntry in RULES.enemies:
		var title: String = kind.enemy.display_name
		var full_hp: float = kind.enemy.stats.max_hp
		var state: RunState = RunState.new(_only(kind), 500.0)
		var previous: WaveData = state.make_wave()
		check(_count(previous) == kind.count and _bosses(previous) == 0, "%s: 첫 웨이브는 정한 수만, 강한 적 없이" % title)
		var harder: bool = true
		var boss_on_time: bool = true
		for number: int in range(2, 11):
			state.clear_wave(500.0)
			var wave: WaveData = state.make_wave()
			var count: int = _count(wave) - _bosses(wave)
			# 처음부터 많이 나오는 적은 도중에 한 번에 나올 수 있는 만큼 다 나온다
			harder = harder and (count > _count(previous) - _bosses(previous) or count == RULES.max_count) and wave.entries[0].enemy.stats.max_hp > previous.entries[0].enemy.stats.max_hp
			boss_on_time = boss_on_time and (_bosses(wave) > 0) == (number % 5 == 0)
			previous = wave
		check(harder, "%s: 웨이브마다 더 많고 튼튼함" % title)
		check(boss_on_time, "%s: 강한 적은 5웨이브마다" % title)
		var boss: UnitData = previous.entries.back().enemy
		check(boss.id == kind.enemy.id and boss.stats.max_hp > previous.entries[0].enemy.stats.max_hp and boss.slot_cost > kind.enemy.slot_cost, "%s: 강한 적도 같은 종류이고 더 튼튼하고 큼" % title)
		check(kind.enemy.stats.max_hp == full_hp, "%s: 원래 데이터는 바뀌지 않음" % title)


func test_waves_rush_and_rest() -> void:
	check(is_equal_approx(RULES.rush_shares.reduce(func(sum: float, part: float) -> float: return sum + part, 0.0), 1.0), "나누는 비율의 합은 1")
	for kind: WaveEntry in RULES.enemies:
		var title: String = kind.enemy.display_name
		var state: RunState = RunState.new(_only(kind), 500.0)
		var same_count: bool = true
		var rests: bool = true
		var boss_last: bool = true
		for number: int in range(1, 11):
			var wave: WaveData = state.make_wave()
			var rushes: Array[WaveEntry] = wave.entries.filter(func(entry: WaveEntry) -> bool: return entry.enemy.slot_cost == kind.enemy.slot_cost)
			same_count = same_count and _count(wave) - _bosses(wave) == mini(roundi(kind.count * (1.0 + RULES.count_growth * (number - 1))), RULES.max_count)
			for i: int in range(1, rushes.size()):
				rests = rests and is_equal_approx(rushes[i].start_time - _end(rushes[i - 1]), RULES.rest_time)
			rests = rests and rushes.size() == RULES.rush_shares.size()
			if _bosses(wave) > 0:
				boss_last = boss_last and wave.entries.back().start_time > _end(rushes.back())
			state.clear_wave(500.0)
		check(same_count, "%s: 나눠도 나오는 수는 같음" % title)
		check(rests, "%s: 세 무리로 나뉘고, 무리 사이에 쉼" % title)
		check(boss_last, "%s: 강한 적은 맨 마지막" % title)


func _end(entry: WaveEntry) -> float:
	return entry.start_time + entry.interval * (entry.count - 1)


## 강한 적의 수. 원래보다 크게 그려지는 적을 센다
func _bosses(wave: WaveData) -> int:
	return wave.entries.reduce(func(sum: int, entry: WaveEntry) -> int: return sum + (entry.count if entry.enemy.slot_cost > wave.entries[0].enemy.slot_cost else 0), 0)


func test_each_wave_has_one_random_kind() -> void:
	var seen: Dictionary[StringName, bool] = {}
	var mixed: bool = false
	# 섞여서 온 적은 test_mixed_wave.gd에서 본다
	var rules: RunRules = RULES.duplicate()
	rules.mix_chance = 0.0
	var state: RunState = RunState.new(rules, 500.0, 1)
	var same: RunState = RunState.new(rules, 500.0, 1)
	var repeats: bool = true
	for i: int in 40:
		var wave: WaveData = state.make_wave()
		var id: StringName = wave.entries[0].enemy.id
		mixed = mixed or wave.entries.any(func(entry: WaveEntry) -> bool: return entry.enemy.id != id)
		repeats = repeats and same.make_wave().entries[0].enemy.id == id
		same.clear_wave(500.0)
		state.clear_wave(500.0)
		seen[id] = true
	check(not mixed, "한 웨이브에 여러 종류가 섞이지 않음")
	check(seen.size() == RULES.enemies.size(), "모든 종류가 나옴")
	check(repeats, "seed가 같으면 나오는 순서도 같음")


func test_survivors_keep_their_cell() -> void:
	var a: UnitData = UnitData.new()
	var b: UnitData = UnitData.new()
	var first: Zone = Zone.new()
	var second: Zone = Zone.new()
	first.place(a, Vector2i(0, 0))
	first.place(b, Vector2i(1, 0))
	second.place(b, Vector2i(2, 1))
	second.place(a, Vector2i(3, 1))
	RunState.remove_dead([first, second], [false, true, false, true])
	check(first.units == [b] and second.units == [a], "쓰러진 유닛만 빠짐")
	check(first.cells == [Vector2i(1, 0)] and second.cells == [Vector2i(3, 1)], "산 유닛은 제 칸에 남음")


func test_best_record_is_saved() -> void:
	DirAccess.remove_absolute(TEST_RECORD)
	check(BestRecord.new(TEST_RECORD).waves == 0, "처음에는 기록이 없음")
	check(BestRecord.new(TEST_RECORD).submit(7), "더 많이 막으면 새 기록")
	check(BestRecord.new(TEST_RECORD).waves == 7, "다시 켜도 남아 있음")
	check(not BestRecord.new(TEST_RECORD).submit(7), "같으면 새 기록이 아님")
	DirAccess.remove_absolute(TEST_RECORD)


func test_win_goes_to_next_wave_without_the_dead() -> void:
	var main: Node = await _open_main()
	var flow: RunFlow = main.get_node("RunFlow")
	var board: PlacementBoard = flow.placement.board
	var gate: Zone = board.zones[11]
	_pass_days(flow)
	for i: int in 2:
		board.move(_melee(board), null, gate)
		board.move(_ranged(board), null, board.zones[1])
	var lost: UnitData = gate.units[0]
	var left: UnitData = gate.units[1]
	var waiting: int = board.waiting.size()
	flow.placement.start_button.pressed.emit()
	check(flow.battle_view.visible and not flow.placement.visible, "전투 화면으로 넘어감")
	# 배치 순서는 성벽 2명, 성문 앞 2명. 성문 앞 첫 번째가 쓰러진 것으로 한다
	flow.battle_view._placed[2].hp = 0.0
	_finish_battle(flow, Combat.Result.WIN, 300.0)
	check(flow.state.wave_number == 2 and flow.state.day == 1 and flow.office.visible, "이기면 다음 웨이브의 준비 첫날로")
	_pass_days(flow)
	check(gate.units == [left] and flow.state.roster.soldier_of(lost) == null and board.zones[1].units.size() == 2, "산 유닛은 제자리에, 죽은 유닛은 사라짐")
	check(board.waiting.size() == waiting, "일반 병사는 저절로 오지 않음")
	flow.placement.start_button.pressed.emit()
	check(flow.battle_view.sim.keep_hp == 300.0, "왕의 건물이 입은 피해가 이어짐")
	main.free()


func test_loss_shows_result_and_restarts() -> void:
	var main: Node = await _open_main()
	var flow: RunFlow = main.get_node("RunFlow")
	var board: PlacementBoard = flow.placement.board
	var start_count: int = board.waiting.size()
	for result: Combat.Result in [Combat.Result.WIN, Combat.Result.LOSE]:
		_pass_days(flow)
		if board.placed_count() == 0:
			board.move(_melee(board), null, board.zones[11])
		flow.placement.start_button.pressed.emit()
		_finish_battle(flow, result, 0.0 if result == Combat.Result.LOSE else 500.0)
	check(flow.over_panel.visible and not flow.placement.visible, "함락되면 결과를 보여줌")
	check(flow.over_label.text.contains("막아 낸 웨이브: 1"), "막아 낸 웨이브 수")
	check(BestRecord.new(TEST_RECORD).waves == 1, "최고 기록이 저장됨")
	flow.restart_button.pressed.emit()
	check(flow.state.wave_number == 1 and flow.state.keep_hp == 500.0, "첫 웨이브부터 다시")
	check(board.placed_count() == 0 and board.waiting.size() == start_count, "유닛도 처음 그대로")
	check(not flow.over_panel.visible and flow.office.visible and flow.state.day == 1, "준비 첫날로 돌아감")
	main.free()
	DirAccess.remove_absolute(TEST_RECORD)


func test_battle_starts_looking_at_the_wall() -> void:
	var main: Node = await _open_main()
	var flow: RunFlow = main.get_node("RunFlow")
	var board: PlacementBoard = flow.placement.board
	_pass_days(flow)
	board.move(_melee(board), null, board.zones[12])
	flow.camera.position.y = FieldSpot.of(Field.KEEP).y
	flow.placement.start_button.pressed.emit()
	check(flow.camera.position == TownWall.front_rect().get_center(), "왕의 건물 쪽을 보다가 시작해도 성벽이 보임")
	main.free()


func test_wave_comes_after_seven_days() -> void:
	var main: Node = await _open_main()
	var flow: RunFlow = main.get_node("RunFlow")
	check(flow.office.visible and not flow.placement.visible, "준비 첫날부터 시작함")
	var wave: WaveData = flow.state.wave
	for i: int in 6:
		flow.office.day_ended.emit()
	check(flow.state.day == 7 and flow.town.visible and not flow.office.visible and not flow.placement.visible, "7일째까지는 하루를 끝낼 때마다 마을이 보임")
	check("7일째" in flow.town_hud.jobs.fold_button.text, "마을에도 며칠째인지 보임")
	flow.office.day_ended.emit()
	check(flow.placement.visible and not flow.office.visible and not flow.town.visible, "7일이 지나면 배치 화면이 열림")
	flow.placement.board.move(_melee(flow.placement.board), null, flow.placement.board.zones[11])
	flow.placement.start_button.pressed.emit()
	check(flow.battle_view.sim._spawns.size() == _count(wave), "첫날에 정한 적이 그대로 나옴")
	main.free()


func test_jobs_finish_on_the_right_day() -> void:
	var state: RunState = RunState.new(RULES, 500.0)
	state.begin_prep()
	var done: Array[String] = []
	var next: DayJob = DayJob.new("이어서 하는 일", 1)
	for days: int in [2, 9]:
		var title: String = "%d일 걸리는 일" % days
		var job: DayJob = DayJob.new(title, days)
		job.finished.connect(func() -> void: done.append(title))
		if days == 2:
			job.finished.connect(func() -> void: state.jobs.append(next))
		state.jobs.append(job)
	state.end_day()
	check(done.is_empty(), "하루 만에는 끝나지 않음")
	state.end_day()
	check(done == ["2일 걸리는 일"], "이틀째에 끝남")
	check(state.jobs.size() == 2 and next.days_left == 1, "일이 끝나면서 생긴 일은 다음 날부터 셈")
	while state.days_left() > 0:
		state.end_day()
	state.clear_wave(500.0)
	state.begin_prep()
	state.end_day()
	check(done.size() == 1 and state.jobs.size() == 1, "웨이브가 지나도 하던 일이 이어짐")
	state.end_day()
	check(done.size() == 2 and state.jobs.is_empty(), "9일째에 한 번만 끝남")


func test_village_lives_through_the_days() -> void:
	var main: Node = await _open_main()
	var flow: RunFlow = main.get_node("RunFlow")
	# 풍년이나 쥐 떼로 식량이 바뀌지 않게 함
	flow.state.events.rules = TownEventRules.new()
	var village: Village = flow.state.village
	var soldiers: int = RULES.start_melee + RULES.start_ranged + 1
	flow.town.building_opened.emit(Buildings.Kind.INN)
	flow.inn_desk.hired.emit(flow.state.inn.guests[0])
	flow.inn_desk.closed.emit()
	check(flow.placement.board.unit_count() == soldiers, "정예도 병사로 셈")
	flow.placement.board.move(_melee(flow.placement.board), null, flow.placement.board.zones[11])
	var food: int = village.food + village.harvest() - village.meals(soldiers)
	flow.office.day_ended.emit()
	check(village.food == food, "놓은 유닛과 대기 중인 유닛이 모두 먹음")
	check(flow.village_panel.food_label.text.begins_with("식량 %d " % food), "창에도 보임")
	for i: int in RULES.prep_days - 1:
		flow.office.day_ended.emit()
	flow.placement.start_button.pressed.emit()
	food = village.food
	_finish_battle(flow, Combat.Result.WIN, 500.0)
	check(flow.state.village == village and village.food == food, "웨이브가 지나도 이어짐")
	flow.start_run()
	check(flow.state.village != village and flow.village_panel.food_label.text.begins_with("식량 %d " % RunFlow.VILLAGE.start_food), "다시 시작하면 처음 값으로")
	main.free()


func test_map_opens_the_town_and_castle_returns() -> void:
	var main: Node = await _open_main()
	var flow: RunFlow = main.get_node("RunFlow")
	check(not flow.office.map.disabled and not flow.town.visible, "지도를 누를 수 있음")
	flow.office.map.pressed.emit()
	check(flow.town.visible and not flow.office.visible, "지도를 누르면 마을")
	flow.state.builders.crew.add_farmer(Crafter.Skill.BUILD)
	check(flow.state.village.workers == 1 and "건물 1" in flow.village_panel.people_label.text, "배정하면 집무실 창에도 보임")
	flow.town.castle.pressed.emit()
	check(flow.office.visible and not flow.town.visible, "왕의 건물을 누르면 집무실")
	_pass_days(flow)
	check(flow.placement.visible and not flow.town.visible, "배치할 때는 마을이 보이지 않음")
	flow.placement.start_button.pressed.emit()
	_finish_battle(flow, Combat.Result.WIN, 500.0)
	check(flow.state.builders.total() == 1, "웨이브가 지나도 배정이 이어짐")
	flow.start_run()
	check(flow.state.builders.total() == 0, "다시 시작하면 비어 있음")
	main.free()


func test_win_gives_the_reward_it_showed() -> void:
	var main: Node = await _open_main()
	var flow: RunFlow = main.get_node("RunFlow")
	var state: RunState = flow.state
	_pass_days(flow)
	flow.placement.board.move(_melee(flow.placement.board), null, flow.placement.board.zones[11])
	flow.placement.start_button.pressed.emit()
	flow.battle_view.sim.dropped_items.append(SWORD)
	flow.battle_view.sim.result = Combat.Result.WIN
	flow.battle_view._process(0.0)
	var reward: WaveReward = flow._reward()
	check(flow.battle_view.reward_label.text.begins_with("금화 +%d   이주민 +%d" % [reward.gold, reward.people]) and SWORD.display_name in flow.battle_view.reward_label.text, "승리 화면에 받은 것이 보임")
	var before: Array[int] = [state.village.gold, state.village.people]
	_finish_battle(flow, Combat.Result.WIN, 500.0)
	check(state.village.gold == before[0] + reward.gold and state.village.people == before[1] + reward.people, "보인 만큼 받음")
	check(state.items == reward.items and state.items[0] == SWORD, "장비는 모아 둠")
	check(state.morale.last_reason == Morale.Reason.WON and "웨이브를 막아서 오름" in flow.village_panel.morale_label.text, "사기가 왜 올랐는지 보임")
	_pass_days(flow)
	flow.placement.start_button.pressed.emit()
	check(flow.battle_view.reward_label.text == "", "다음 전투에서는 지워짐")
	main.free()


func test_losses_and_hunger_lower_morale() -> void:
	var state: RunState = RunState.new(RULES, 500.0, 1, RunFlow.VILLAGE, RunFlow.MORALE, RunFlow.GROWTH, RunFlow.TRAINING, RunFlow.INN)
	state.start_units()
	var elite: UnitData = state.hire_guest(state.inn.guests[0])
	state.morale.change_elite(elite, -40.0)
	var low: float = state.morale.value_of(elite)
	state.take_reward(WaveReward.new(), [elite, RULES.melee[0]], 2)
	check(state.morale.last_reason == Morale.Reason.DEATHS and state.morale.value < RunFlow.MORALE.normal, "많이 잃으면 막아도 내려감")
	check(low < RunFlow.MORALE.normal and state.morale.value_of(elite) == RunFlow.MORALE.normal, "잃은 정예의 사기는 남지 않음")
	var before: float = state.morale.value
	state.village.food = 0
	state.end_day(100)
	check(state.morale.value < before and state.morale.last_reason == Morale.Reason.HUNGER, "굶은 날 바로 내려감")


func test_every_mood_and_reason_has_words() -> void:
	for mood: Morale.Mood in Morale.Mood.values():
		check(VillagePanel.MOODS.has(mood), "사기 %d단계의 말이 있음" % mood)
	for reason: Morale.Reason in Morale.Reason.values():
		check(VillagePanel.REASONS.has(reason), "까닭 %d번의 말이 있음" % reason)


func test_scouts_leave_and_come_back_with_news() -> void:
	var main: Node = await _open_main()
	var flow: RunFlow = main.get_node("RunFlow")
	var state: RunState = flow.state
	var board: PlacementBoard = flow.placement.board
	var gate: Zone = board.zones[11]
	check(not flow.office.compass.disabled and flow.office.papers.disabled, "나침반은 누를 수 있고 서류는 아직 없음")
	check("모릅니다" in flow.placement.wave_label.text, "정찰하기 전에는 적을 모름")
	# 무작위로 생긴 일의 서류가 섞이지 않게 한다
	state.events.rules = TownEventRules.new()
	# 근접병을 모두 놓아, 놓은 유닛도 정찰을 보낼 수 있는지 본다
	for i: int in RULES.start_melee:
		board.move(_melee(board), null, gate)
	var soldiers: int = board.unit_count()
	flow.office.compass.pressed.emit()
	check(flow.cover.visible and flow.scout_desk.visible, "나침반을 누르면 창이 열림")
	for unit: UnitData in gate.units.slice(0, 2):
		flow.scout_desk.toggle(unit)
	flow.scout_desk.send_button.pressed.emit()
	check(not flow.cover.visible and gate.units.size() == RULES.start_melee - 2 and board.unit_count() == soldiers - 2, "나간 유닛은 배치에서 빠짐")
	check(state.jobs.size() == 1 and state.scouts_out() == 2, "하고 있는 일에 올라감")
	var food: int = state.village.food + state.village.harvest() - state.village.meals(soldiers)
	flow.office.day_ended.emit()
	check(state.village.food == food, "나가 있어도 식량을 먹음")
	var gold: int = state.village.gold
	# 세금이 섞이지 않게 한다
	state.census.rules = CensusRules.new()
	state.census.rules.people_per_gold = 100000
	for i: int in 2:
		flow.office.day_ended.emit()
	var report: ScoutReport = state.reports[0]
	check(state.scouts_out() == 0 and board.unit_count() == soldiers - report.dead.size(), "살아남은 유닛만 돌아옴")
	check(state.village.gold == gold + report.gold, "찾은 금화를 받음")
	check(flow.placement.wave_label.text == ScoutPaper.all_news(state.reports), "배치 화면에는 정찰로 안 것만 보임")
	flow.office.papers.pressed.emit()
	check(flow.journal.visible and flow.journal.list.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return ScoutPaper.news(report) in label.text), "서류를 누르면 일지에 보고가 보임")
	flow.journal.close_button.pressed.emit()
	check(not flow.cover.visible and flow.office.papers.badge == 0 and flow.town_hud.events_box.get_child_count() == 0 and state.past_letters.any(func(letter: Letter) -> bool: return letter.title == "정찰 보고"), "읽은 보고는 지난 서류로 감")
	for i: int in 3:
		flow.office.day_ended.emit()
	check(state.days_left() == 1 and flow.office.compass.disabled, "마지막 날에는 못 보냄")
	flow.office.day_ended.emit()
	flow.placement.start_button.pressed.emit()
	_finish_battle(flow, Combat.Result.WIN, 500.0)
	check(flow.office.papers.badge == 1 and state.letters[0].asks_festival, "아무도 잃지 않았으므로 축제를 물어봄")
	check(state.reports.is_empty() and "모릅니다" in flow.placement.wave_label.text, "다음 웨이브의 적은 다시 모름")
	main.free()


func test_scout_loot_is_kept() -> void:
	var state: RunState = RunState.new(RULES, 500.0, 1, RunFlow.VILLAGE, RunFlow.MORALE)
	state.begin_prep()
	var rules: ScoutRules = (load("res://data/scout.tres") as ScoutRules).duplicate()
	rules.weak_death = [0.0, 0.0]
	rules.strong_death = [0.0, 0.0]
	rules.gold_chance = [1.0, 1.0]
	rules.material_chance = [1.0, 1.0]
	rules.blueprint_chance = [1.0, 1.0]
	var gold: int = state.village.gold
	var materials: Array[int] = [state.village.wood, state.village.stone]
	for i: int in RULES.blueprints.size() + 1:
		state.send_scouts(ScoutMission.new(rules, [RULES.melee[0]], rules.max_days, ScoutMission.Danger.LOW))
		for day: int in rules.max_days:
			state.end_day()
	check(state.reports.size() == RULES.blueprints.size() + 1 and state.village.gold > gold, "돌아오면 다시 보낼 수 있음")
	var found: int = state.reports.size() * rules.max_days * rules.material_max[ScoutMission.Danger.LOW]
	check(state.village.wood == materials[0] + found and state.village.stone == materials[1] + found, "날마다 찾은 나무와 돌이 쌓임")
	check(state.blueprints.size() == RULES.blueprints.size() and RULES.blueprints.all(func(item: ItemData) -> bool: return item in state.blueprints), "같은 설계도를 두 번 찾지 않음")
	check(RULES.blueprints.all(func(item: ItemData) -> bool: return item.needs_blueprint), "잠긴 무기의 설계도만 찾음")


func test_one_scout_party_at_a_time() -> void:
	var main: Node = await _open_main()
	var flow: RunFlow = main.get_node("RunFlow")
	flow.office.compass.pressed.emit()
	_pick_scouts(flow, 2)
	flow.scout_desk.send_button.pressed.emit()
	var soldiers: int = flow.placement.board.unit_count()
	flow.office.compass.pressed.emit()
	_pick_scouts(flow, 1)
	check(flow.scout_desk.send_button.disabled and "3일 뒤" in flow.scout_desk.risk_label.text, "나가 있으면 더 못 보내고, 언제 돌아오는지 보임")
	flow.scout_desk.mission_sent.emit(flow.scout_desk.mission())
	check(flow.state.scouting.size() == 1 and flow.placement.board.unit_count() == soldiers, "억지로 보내도 아무도 떠나지 않음")
	flow.scout_desk.close_button.pressed.emit()
	for i: int in 3:
		flow.office.day_ended.emit()
	flow.office.compass.pressed.emit()
	_pick_scouts(flow, 1)
	check(not flow.scout_desk.send_button.disabled, "돌아오면 다시 보낼 수 있음")
	main.free()


func test_dead_scouts_are_forgotten() -> void:
	var state: RunState = RunState.new(RULES, 500.0, 1, RunFlow.VILLAGE, RunFlow.MORALE, RunFlow.GROWTH, RunFlow.TRAINING, RunFlow.INN)
	state.begin_prep()
	state.start_units()
	var elite: UnitData = state.hire_guest(state.inn.guests[0])
	state.morale.change_elite(elite, -40.0)
	var rules: ScoutRules = (load("res://data/scout.tres") as ScoutRules).duplicate()
	rules.weak_death = [1.0, 1.0]
	rules.strong_death = [1.0, 1.0]
	state.send_scouts(ScoutMission.new(rules, [elite.with_item(SWORD)], 1, ScoutMission.Danger.LOW))
	state.end_day()
	check(state.items.is_empty() and state.morale.value_of(elite) == RunFlow.MORALE.normal, "모두 죽으면 장비도 잃고 정예의 사기도 남지 않음")
	check("모릅니다" in ScoutPaper.all_news(state.reports), "소식도 없음")


func test_plan_the_placement_before_the_wave() -> void:
	var main: Node = await _open_main()
	var flow: RunFlow = main.get_node("RunFlow")
	var board: PlacementBoard = flow.placement.board
	var gate: Zone = board.zones[11]
	flow.office.chess.pressed.emit()
	check(flow.placement.visible and not flow.office.visible, "체스 말을 누르면 배치 화면")
	check(not flow.placement.start_button.disabled and flow.placement.start_button.text == "돌아가기", "하나도 놓지 않아도 돌아갈 수 있음")
	board.move(_melee(board), null, gate, Vector2i(3, 0))
	flow.placement.start_button.pressed.emit()
	check(flow.office.visible and not flow.placement.visible and not flow.battle_view.visible, "집무실로 돌아가고 전투는 시작하지 않음")
	check(flow.state.day == 1, "날은 지나가지 않음")
	_pass_days(flow)
	check(gate.unit_at(Vector2i(3, 0)) == 0 and flow.placement.start_button.text == "전투 시작", "정해 둔 배치가 웨이브 직전에 그대로 있음")
	flow.placement.start_button.pressed.emit()
	check(flow.battle_view.visible, "이번에는 전투가 시작됨")
	main.free()


func test_wall_damage_stays_until_repaired() -> void:
	var main: Node = await _open_main()
	var flow: RunFlow = main.get_node("RunFlow")
	_pass_days(flow)
	flow.placement.start_button.pressed.emit()
	flow.battle_view.sim.wall.damage(2, INF)
	_finish_battle(flow, Combat.Result.WIN, 500.0)
	var keeper: WallKeeper = flow.state.builders.keeper
	check(keeper.wall.state_of(2) == BattleWall.State.BROKEN and flow.battlefield.cover._looks[2] == WallArt.HOLE, "부서진 칸이 다음 준비까지 남고 배치 화면에도 보임")
	flow.state.builders.crew.add_farmer(Crafter.Skill.BUILD)
	flow.town.wall_opened.emit(2)
	check(flow.cover.visible and flow.work_note.visible and flow.town.is_still, "부서진 성벽을 누르면 수리 창이 열리고 마을이 멈춤")
	flow.work_note.start_button.pressed.emit()
	check(flow.state.jobs.size() == 1 and "성벽 수리" in flow.office.jobs_label.text, "하고 있는 일에 올라감")
	check(not flow.cover.visible and not flow.town.is_still, "시작하면 창이 닫힘")
	flow.office.day_ended.emit()
	check(keeper.wall.state_of(2) == BattleWall.State.BROKEN, "아직 고치는 중")
	for i: int in RULES.prep_days - 1:
		flow.office.day_ended.emit()
	check(keeper.wall.state_of(2) == BattleWall.State.WHOLE, "정한 날이 지나면 고쳐짐")
	keeper.wall.damage(9, INF)
	flow.placement.start_button.pressed.emit()
	check(flow.battle_view.sim.wall.state_of(9) == BattleWall.State.BROKEN and flow.battle_view.sim.wall.state_of(2) == BattleWall.State.WHOLE, "지금 성벽으로 전투를 시작함")
	flow.start_run()
	check(flow.state.builders.keeper.damaged_cells().is_empty(), "다시 시작하면 성벽도 처음부터")
	main.free()


func test_breach_hurts_the_fields() -> void:
	var main: Node = await _open_main()
	var flow: RunFlow = main.get_node("RunFlow")
	var harvests: Array[int] = []
	for hit: Array in [[false, false], [true, false], [true, true]]:
		flow.start_run()
		# 가뭄이나 전염병이 섞이면 밭을 견줄 수 없다
		flow.state.events.rules = TownEventRules.new()
		_pass_days(flow)
		flow.placement.start_button.pressed.emit()
		flow.battle_view.sim.was_breached = hit[0]
		flow.battle_view.sim.was_keep_hit = hit[1]
		check(("밭" in flow._reward_text(flow._reward())) == hit[0], "밭이 망가졌으면 승리 화면에 알려줌")
		var people: int = flow.state.village.people
		_finish_battle(flow, Combat.Result.WIN, 500.0)
		flow.state.village.people = people
		harvests.append(flow.state.village.harvest())
	check(harvests[0] > harvests[1] and harvests[1] > harvests[2], "막으면 그대로, 뚫리면 절반, 왕의 건물까지 오면 모두 내려감")
	main.free()


func test_starting_soldiers_are_even() -> void:
	var state: RunState = RunState.new(RULES, 500.0, 1)
	var ids: Array = state.start_units().map(func(unit: UnitData) -> StringName: return unit.id)
	for kind: UnitData in RULES.melee:
		check(ids.count(kind.id) == 2, "%s 2명으로 시작" % kind.display_name)
	for kind: UnitData in RULES.ranged:
		check(ids.count(kind.id) == 3, "%s 3명으로 시작" % kind.display_name)


func test_wounds_and_levels_go_on() -> void:
	var main: Node = await _open_main()
	var flow: RunFlow = main.get_node("RunFlow")
	var board: PlacementBoard = flow.placement.board
	_pass_days(flow)
	var unit: UnitData = _melee(board)
	board.move(unit, null, board.zones[11])
	flow.placement.start_button.pressed.emit()
	var soldier: Soldier = flow.state.roster.soldier_of(unit)
	flow.battle_view.sim.units[0].hp = 30.0
	flow.battle_view.sim.units[0].kills = 40
	flow.battle_view.pick(flow.battle_view.sim.units[0])
	check("레벨 1" in flow.battle_view.unit_info.label.get_parsed_text(), "전투 중에도 레벨이 보임")
	_finish_battle(flow, Combat.Result.WIN, 500.0)
	var left: float = soldier.hp
	check(soldier.level == 2 and unit.stats.max_hp > 120.0 and left >= 30.0 and soldier.health() < 50, "싸운 병사가 자라고, 다친 체력이 이어짐")
	flow.office.day_ended.emit()
	var hp: float = soldier.hp
	check(hp > left, "하루가 지나면 조금 회복함")
	flow.state.village.food = 0
	flow.state.village.people = 1
	flow.office.day_ended.emit()
	check(soldier.hp == hp, "굶은 날은 회복하지 않음")
	for i: int in RULES.prep_days - 2:
		flow.office.day_ended.emit()
	# 굶어서 사기가 낮으면 하나뿐인 병사가 탈영할 수 있다
	flow.state.morale.value = RunFlow.MORALE.normal
	flow.placement.start_button.pressed.emit()
	check(is_equal_approx(flow.battle_view.sim.units[0].hp, soldier.hp), "다친 채로 다음 전투를 시작함")
	main.free()


func test_dead_scouts_leave_the_roster() -> void:
	var state: RunState = RunState.new(RULES, 500.0, 1, RunFlow.VILLAGE, RunFlow.MORALE)
	state.begin_prep()
	var units: Array[UnitData] = state.start_units()
	var rules: ScoutRules = (load("res://data/scout.tres") as ScoutRules).duplicate()
	rules.weak_death = [1.0, 1.0]
	rules.strong_death = [1.0, 1.0]
	state.send_scouts(ScoutMission.new(rules, [units[0]], 1, ScoutMission.Danger.LOW))
	check(state.roster.all().size() == units.size(), "나가 있는 동안에는 명단에 있음")
	state.end_day()
	check(state.roster.soldier_of(units[0]) == null and state.roster.all().size() == units.size() - 1, "정찰에서 죽으면 명단에서 빠짐")


func test_chosen_side_eats_first() -> void:
	for order: Pantry.Order in [Pantry.Order.ARMY_FIRST, Pantry.Order.PEOPLE_FIRST]:
		var state: RunState = RunState.new(RULES, 500.0, 1, RunFlow.VILLAGE, RunFlow.MORALE, RunFlow.GROWTH)
		var unit: UnitData = state.start_units()[0]
		state.roster.soldier_of(unit).hp = 10.0
		state.pantry.order = order
		state.village.people = 400
		state.village.food = 0
		var soldiers: int = 250
		var change: int = state.village.people_change(soldiers, state.rations_for(soldiers).people_hunger())
		state.end_day(soldiers)
		check((state.roster.soldier_of(unit).hp > 10.0) == (order == Pantry.Order.ARMY_FIRST), "병사 먼저면 회복하고, 주민 먼저면 회복하지 못함")
		check(state.village.people == 400 + change and (change < 0) == (order == Pantry.Order.ARMY_FIRST), "미리 본 만큼 인구가 바뀜")


func test_tax_comes_every_day() -> void:
	var state: RunState = RunState.new(RULES, 500.0, 1, RunFlow.VILLAGE, RunFlow.MORALE)
	var gold: int = state.village.gold
	var days: int = state.census.days_to_tax(state.village.people + 20)
	for i: int in days:
		check(state.income.is_empty(), "아직 세금이 없음")
		state.end_day(20)
	check(state.village.gold == gold + 1 and state.income == PackedStringArray(["세금: 금화 +1"]), "미리 본 날에 금화가 들어오고 까닭이 적힘")


func _pick_scouts(flow: RunFlow, count: int) -> void:
	for i: int in count:
		flow.scout_desk.toggle(flow.scout_desk._units[i])
