extends TestCase
## 사기로 전투마다 생기는 일 (이슈 #209, docs/events.md 2번)

const RULES: MoraleRules = preload("res://data/morale.tres")
const ARCHER: UnitData = preload("res://data/units/ranged.tres")
const MELEE: UnitData = preload("res://data/units/melee.tres")
const MAGE: UnitData = preload("res://data/units/storm_mage.tres")


func _morale(value: float) -> Morale:
	var morale: Morale = Morale.new(RULES)
	morale.change(value - RULES.normal)
	return morale


func _rng(random_seed: int = 1) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = random_seed
	return rng


func _event(stat: StringName, way: float) -> MoraleEvent:
	var event: MoraleEvent = MoraleEvent.new(MoraleEvent.Kind.HIGH if way > 0.0 else MoraleEvent.Kind.SCARED)
	event.stat = stat
	event.rate = way * RULES.stat_rates.get(stat, 0.0)
	event.add = way * RULES.stat_adds.get(stat, 0.0)
	return event


func test_limits() -> void:
	var units: Array[UnitData] = [ARCHER.duplicate(), MELEE.duplicate(), MELEE.duplicate()]
	for value: float in [40.0, 50.0, 64.9]:
		check(_morale(value).roll_event(units, units, _rng()) == null, "사기 %.1f: 아무 일도 없음" % value)
	var counts: Dictionary[MoraleEvent.Kind, int] = {}
	var stats: Array[Dictionary] = [{}, {}]
	var left: Dictionary[int, bool] = {}
	for i: int in 400:
		var high: MoraleEvent = _morale(65.0).roll_event(units, units, _rng(i))
		var low: MoraleEvent = _morale(39.9).roll_event(units, units, _rng(i))
		check(high.kind == MoraleEvent.Kind.HIGH and high.deserters.is_empty() and high.rate + high.add > 0.0, "65면 반드시 드높은 사기")
		stats[0][high.stat] = true
		counts[low.kind] = counts.get(low.kind, 0) + 1
		if low.kind == MoraleEvent.Kind.DESERTERS:
			left[low.deserters.size()] = true
			check(low.stat == &"" and low.deserters.all(func(unit: UnitData) -> bool: return unit in units), "탈영병이면 능력치는 그대로")
		else:
			stats[1][low.stat] = true
			check(low.rate + low.add < 0.0, "겁먹으면 내려감")
	check(stats[0].size() == 10 and stats[1].size() == 10, "열 가지 능력치가 모두 나옴")
	check(not counts.has(MoraleEvent.Kind.HIGH) and absi(counts[MoraleEvent.Kind.DESERTERS] - 200) < 40, "40보다 낮으면 둘 중 하나가 반반 (%s)" % counts)
	check(left.size() == 2 and left.has(1) and left.has(2), "한 명이나 두 명이 떠남")


func test_who_can_leave() -> void:
	for i: int in 60:
		var alone: MoraleEvent = _morale(10.0).roll_event([MAGE], [MAGE], _rng(i))
		check(alone.kind == MoraleEvent.Kind.SCARED, "정예만 있으면 떠나지 않고 겁먹음")
		var last: MoraleEvent = _morale(10.0).roll_event([MELEE], [MELEE], _rng(i))
		check(last.kind == MoraleEvent.Kind.SCARED, "마지막 한 명은 남음")
		var mixed: MoraleEvent = _morale(10.0).roll_event([MAGE, MELEE], [MAGE, MELEE], _rng(i))
		check(MAGE not in mixed.deserters, "정예는 떠나지 않음")


func test_someone_placed_stays() -> void:
	var units: Array[UnitData] = []
	for i: int in 12:
		units.append(MELEE.duplicate())
	for count: int in [1, 2, 3]:
		var placed: Array[UnitData] = units.slice(0, count)
		var most: int = 0
		for i: int in 600:
			var gone: Array = _morale(10.0).roll_event(units, placed, _rng(i)).deserters
			most = maxi(most, placed.filter(func(unit: UnitData) -> bool: return unit in gone).size())
		check(most == mini(count - 1, RULES.most_deserters), "%d명을 배치하면 많아도 %d명만 전투에서 빠짐 (%d)" % [count, count - 1, most])


func test_stats_change_and_come_back() -> void:
	for stat: StringName in RULES.stat_rates.keys() + RULES.stat_adds.keys():
		for way: float in [1.0, -1.0]:
			var roster: Roster = Roster.new(RunFlow.GROWTH, 1)
			var soldier: Soldier = roster.recruit(MAGE if stat == &"ap" else ARCHER)
			soldier.hurt(soldier.hp / 2.0)
			var unit: UnitData = soldier.unit
			var health: int = soldier.health()
			var read: Callable = func() -> float: return unit.skills[0].cooldown if stat == &"cooldown" else unit.stats.get(stat)
			var before: float = read.call()
			roster.set_spirit(_event(stat, way))
			var now: float = read.call()
			check(now != before and (now > before) == ((way > 0.0) != (stat == &"cooldown")), "%s이(가) 바뀜 (%.2f → %.2f)" % [stat, before, now])
			check(soldier.health() == health, "다친 정도는 그대로")
			var zone: Zone = Zone.new()
			zone.kind = Combat.ZoneKind.GATE
			zone.rect = Rect2(560.0, 800.0, 480.0, 80.0)
			zone.add(unit)
			var sim: BattleSim = BattleSim.new()
			sim.setup([zone], WaveData.new(), 1)
			roster.start_battle(sim)
			roster.finish_battle(sim)
			# 전투 경험치로 레벨이 올랐으면 비교할 수 없다
			check(soldier.level == 1 and is_equal_approx(read.call(), before) and soldier.health() == health, "%s: 전투가 끝나면 돌아옴" % stat)
			check(ARCHER.stats.get(&"ad") == (load("res://data/units/ranged.tres") as UnitData).stats.ad and unit.stats != ARCHER.stats, "병종의 원래 데이터는 그대로")


func test_battle_flow() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for value: float in [80.0, 10.0]:
		var seen: Dictionary[MoraleEvent.Kind, bool] = {}
		for i: int in 12:
			if seen.size() == (1 if value > 50.0 else 2):
				break
			var main: Node = load("res://scenes/main.tscn").instantiate()
			tree.root.add_child(main)
			await tree.process_frame
			var flow: RunFlow = main.get_node("RunFlow")
			flow.record = BestRecord.new("user://test_morale_event.cfg")
			flow.state._rng.seed = i
			flow.state.morale.change(value - flow.state.morale.value)
			var board: PlacementBoard = flow.placement.board
			board.fill()
			var total: int = board.unit_count()
			var spots: int = board.placed_count()
			flow._on_battle_started(board.zones, flow.state.wave)
			var gone: int = total - board.unit_count()
			var told: String = (flow.notice.get_child(-1) as Label).text
			if gone > 0:
				seen[MoraleEvent.Kind.DESERTERS] = true
				check("%d명이 떠났습니다" % gone in told and flow.state.roster.all().size() == total - gone, "떠난 병사는 명단에도 없음")
				check(flow.battle_view.sim.units.size() == board.placed_count() and board.placed_count() == spots - gone, "전투에도 나오지 않음")
				check(flow.state.graves.is_empty() and flow.state.roster.dead.is_empty(), "죽은 것이 아니므로 묘지에 없음")
				check(flow.state.past_letters.any(func(letter: Letter) -> bool: return letter.title == "탈영병"), "일지에 남음")
			else:
				seen[MoraleEvent.Kind.HIGH if value > 50.0 else MoraleEvent.Kind.SCARED] = true
				var sign: String = " +" if value > 50.0 else " -"
				check(sign in told and "이번 전투 동안" in told, "무엇이 얼마나 바뀌었는지 보임: %s" % told)
				check(flow.state.roster.all().all(func(soldier: Soldier) -> bool: return soldier.spirit != null), "모두에게 적용됨")
			flow.battle_view.sim.result = Combat.Result.WIN
			flow._on_battle_closed()
			check(flow.state.roster.all().all(func(soldier: Soldier) -> bool: return soldier.spirit == null), "전투가 끝나면 사라짐")
			main.free()
		check(seen.size() == (1 if value > 50.0 else 2), "사기 %.0f에서 나올 일이 모두 나옴" % value)
