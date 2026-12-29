extends TestCase
## 두 유형의 적이 섞여 나오는 웨이브 (이슈 #212, docs/events.md 3번)

const RULES: RunRules = preload("res://data/run_rules.tres")
const REWARDS: RewardRules = preload("res://data/rewards.tres")
const SCOUT: ScoutRules = preload("res://data/scout.tres")
const MELEE: UnitData = preload("res://data/units/melee.tres")


func _rules(chance: float) -> RunRules:
	var rules: RunRules = RULES.duplicate()
	rules.mix_chance = chance
	return rules


func _state(chance: float, wave_number: int = 6, random_seed: int = 1) -> RunState:
	var state: RunState = RunState.new(_rules(chance), 500.0, random_seed)
	state.wave_number = wave_number
	return state


func _enemies() -> Array[UnitData]:
	var enemies: Array[UnitData] = []
	for entry: WaveEntry in RULES.enemies:
		enemies.append(entry.enemy)
	return enemies


func test_only_from_the_fifth_wave_and_never_with_a_boss() -> void:
	for wave_number: int in range(1, 21):
		var expected: bool = wave_number >= 5 and wave_number % RULES.boss_every != 0
		check(_state(1.0, wave_number).make_wave().is_mixed() == expected, "%d웨이브: %s" % [wave_number, "섞일 수 있음" if expected else "섞이지 않음"])
	check(not _state(0.0).make_wave().is_mixed(), "확률이 0이면 섞이지 않음")


func test_it_is_rare() -> void:
	var state: RunState = _state(RULES.mix_chance)
	var mixed: int = 0
	for i: int in 2000:
		mixed += int(state.make_wave().is_mixed())
	check(mixed > 60 and mixed < 140, "5%%쯤 (2000번 중 %d번)" % mixed)


func test_two_kinds_come_together_at_half_strength() -> void:
	var pairs: Dictionary[Array, bool] = {}
	for i: int in 60:
		var state: RunState = _state(1.0, 6, i)
		var wave: WaveData = state.make_wave()
		var total: float = 0.0
		# 수가 적은 적은 반올림 때문에 조금 더 어긋난다
		var slack: float = 0.001
		var names: Array[StringName] = []
		for kind: UnitData in wave.kinds():
			names.append(kind.id)
			var base: WaveEntry = RULES.enemies.filter(func(entry: WaveEntry) -> bool: return entry.enemy.id == kind.id)[0]
			var alone: int = state._count_of(base, 5)
			var came: int = 0
			for entry: WaveEntry in wave.entries:
				came += entry.count if entry.enemy.id == kind.id else 0
			total += float(came) / alone
			slack += 0.5 / alone
			check(is_equal_approx(kind.stats.max_hp, base.enemy.stats.max_hp * (1.0 + RULES.power_growth * 5)), "웨이브만큼 강해짐")
		names.sort()
		pairs[names] = true
		check(names.size() == 2 and absf(total - 1.0) < slack, "두 종류를 더하면 한 종류만 나올 때와 비슷함 (%.2f)" % total)
		check(wave.entries[0].start_time == 0.0 and wave.entries[1].start_time == 0.0 and wave.entries[0].enemy.id != wave.entries[1].enemy.id, "첫 무리부터 함께 나옴")
	var kinds: int = RULES.enemies.size()
	@warning_ignore("integer_division")
	check(pairs.size() == kinds * (kinds - 1) / 2, "모든 짝이 나옴")


func test_rushes_rest_after_both_kinds() -> void:
	var wave: WaveData = _state(1.0).make_wave()
	var ends: Dictionary[float, float] = {}
	for entry: WaveEntry in wave.entries:
		ends[entry.start_time] = maxf(ends.get(entry.start_time, 0.0), RunState._end_of(entry))
	var starts: Array[float] = ends.keys()
	starts.sort()
	check(starts.size() == RULES.rush_shares.size(), "똑같이 세 무리")
	for i: int in range(1, starts.size()):
		check_near(starts[i], ends[starts[i - 1]] + RULES.rest_time, 0.001, "두 종류가 다 나온 뒤에 쉼")


func test_same_seed_gives_the_same_wave() -> void:
	var a: WaveData = _state(0.5, 6, 7).make_wave()
	var b: WaveData = _state(0.5, 6, 7).make_wave()
	check(a.entries.map(func(entry: WaveEntry) -> Array: return [entry.enemy.id, entry.count, entry.start_time]) == b.entries.map(func(entry: WaveEntry) -> Array: return [entry.enemy.id, entry.count, entry.start_time]), "결과가 같음")


func test_it_counts_as_a_bad_event() -> void:
	for chance: float in [0.0, 1.0]:
		var state: RunState = _state(chance)
		state.events.balance = 2
		state.begin_prep()
		check(state.events.balance == (-1 if chance > 0.0 else 0), "섞이면 첫날부터 부정 하나로 셈")
		var quiet: TownEventRules = state.events.rules.duplicate()
		quiet.chance = 0.0
		state.events.rules = quiet
		state.events.roll(state.village, 0, state.wave_number, 2)
		check(state.events.balance == (-1 if chance > 0.0 else 0), "다음 날에도 남아 있음")


## 언제나 확실한 소식만 가져오는 정찰
func _report(wave: WaveData, days: int, random_seed: int, sure_from: float = -100.0, rumor_wrong: float = 0.0) -> ScoutReport:
	var rules: ScoutRules = SCOUT.duplicate()
	rules.weak_death = [0.0, 0.0]
	rules.strong_death = [0.0, 0.0]
	rules.sure_from = sure_from
	rules.maybe_from = sure_from
	rules.rumor_wrong = rumor_wrong
	var squad: Array[UnitData] = [MELEE]
	return ScoutMission.new(rules, squad, days, ScoutMission.Danger.LOW).finish(wave, _enemies(), [], random_seed)


func test_scouts_bring_traces_of_both() -> void:
	for i: int in 30:
		var wave: WaveData = _state(1.0, 6, i).make_wave()
		var kinds: Array[UnitData] = wave.kinds()
		var report: ScoutReport = _report(wave, 1 + i % SCOUT.max_days, i)
		var named: Array = report.findings.filter(func(found: ScoutReport.Finding) -> bool: return found.enemy != null)
		check(named.size() == 1 and kinds.any(func(kind: UnitData) -> bool: return kind.id == named[0].enemy.id), "유형은 둘 중 하나만 말함")
		var told: Array[EnemyTraits.Kind] = EnemyTraits.of(named[0].enemy, SCOUT.armored_from)
		var other: UnitData = kinds.filter(func(kind: UnitData) -> bool: return kind.id != named[0].enemy.id)[0]
		var others: Array[EnemyTraits.Kind] = EnemyTraits.of(other, SCOUT.armored_from)
		var strange: Array = report.findings.slice(1).filter(func(found: ScoutReport.Finding) -> bool: return found.enemy_trait not in told)
		check(not strange.is_empty() and strange.all(func(found: ScoutReport.Finding) -> bool: return found.enemy_trait in others), "다른 유형의 흔적도 들어 있음 (%d일)" % (1 + i % SCOUT.max_days))
		check("섞" not in ScoutPaper.news(report), "섞였다고 알리지 않음")


func test_wrong_rumors_are_about_neither_kind() -> void:
	for i: int in 20:
		var wave: WaveData = _state(1.0, 6, i).make_wave()
		var report: ScoutReport = _report(wave, SCOUT.max_days, i, 100.0, 1.0)
		check(wave.kinds().all(func(kind: UnitData) -> bool: return kind.id != report.findings[0].enemy.id), "틀린 소문은 오지 않는 적을 말함")


func test_reward_is_the_mean_of_both() -> void:
	for i: int in 20:
		var wave: WaveData = _state(1.0, 6, i).make_wave()
		var low: float = INF
		var high: float = 0.0
		for entry: WaveEntry in RULES.enemies:
			if wave.kinds().any(func(kind: UnitData) -> bool: return kind.id == entry.enemy.id):
				var alone: WaveData = WaveData.new()
				alone.entries = [entry]
				var gold: float = WaveReward.of(REWARDS, alone, 6, [], 1).gold
				low = minf(low, gold)
				high = maxf(high, gold)
		var reward: WaveReward = WaveReward.of(REWARDS, wave, 6, [], 1)
		check(absf(reward.gold - (low + high) / 2.0) <= 0.5, "금화는 두 유형의 평균 (%d)" % reward.gold)


func test_mixed_wave_can_be_fought() -> void:
	var sim: BattleSim = BattleSim.new()
	var wave: WaveData = _state(1.0).make_wave()
	sim.setup([], wave, 1)
	var seen: Dictionary[StringName, bool] = {}
	while sim.result == Combat.Result.RUNNING:
		sim.step()
		for unit: BattleUnit in sim.units:
			seen[unit.data.id] = true
	check(seen.size() == 2 and sim.result == Combat.Result.LOSE, "전투에 두 종류가 함께 나옴")
