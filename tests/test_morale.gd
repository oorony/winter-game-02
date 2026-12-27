extends TestCase
## 사기 (이슈 #54). 규칙만 검사하고, 폭은 data/morale.tres에서 읽는다.

const RULES: MoraleRules = preload("res://data/morale.tres")
const MELEE: UnitData = preload("res://data/units/melee.tres")
const WARRIOR: UnitData = preload("res://data/units/warrior.tres")
const STORM: UnitData = preload("res://data/units/storm_mage.tres")
const RAIDER: UnitData = preload("res://data/enemies/raider.tres")
const SWORD: ItemData = preload("res://data/items/sword.tres")


func _morale(amount: float = 0.0) -> Morale:
	var morale: Morale = Morale.new(RULES)
	morale.join(WARRIOR)
	if amount != 0.0:
		morale.change(amount)
	return morale


func _village() -> Village:
	return Village.new(load("res://data/village_rules.tres"))


## unit과 적 한 명이 서로 한 번씩 때린 뒤의 피해: [적이 받은 피해, 아군이 받은 피해]
func _damage(unit: UnitData, morale: Morale) -> Array[float]:
	var zone: Zone = Zone.new()
	zone.kind = Combat.ZoneKind.GATE
	zone.rect = Rect2(560.0, 800.0, 480.0, 80.0)
	zone.add(unit)
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy = RAIDER
	var wave: WaveData = WaveData.new()
	wave.entries = [entry]
	var sim: BattleSim = BattleSim.new()
	sim.setup([zone], wave, 1)
	sim.morale = morale
	sim.step()
	var ally: BattleUnit = sim.units[0]
	var enemy: BattleUnit = sim.units[1]
	var before: Array[float] = [enemy.hp, ally.hp]
	enemy.position = ally.position
	sim._attack(ally, enemy)
	sim._attack(enemy, ally)
	return [before[0] - enemy.hp, before[1] - ally.hp]


func test_hunger_lowers_and_food_heals() -> void:
	var village: Village = _village()
	var morale: Morale = _morale()
	morale.end_day(village, 5)
	check(morale.value == RULES.normal and morale.last_reason == Morale.Reason.NONE, "보통 때 배불리 먹으면 그대로")
	village.food = 0
	var drops: Array[float] = []
	for soldiers: int in [40, 200]:
		morale = _morale()
		morale.end_day(village, soldiers)
		drops.append(RULES.normal - morale.value)
	check(0.0 < drops[0] and drops[0] < drops[1], "많이 모자랄수록 많이 내려감")
	check(morale.last_reason == Morale.Reason.HUNGER and morale.last_change < 0.0, "왜 내려갔는지 알 수 있음")
	var low: float = morale.value
	morale.end_day(village, 0)
	check(morale.value > low and morale.value <= RULES.normal and morale.last_reason == Morale.Reason.FED, "다시 배불리 먹으면 조금씩 돌아옴")
	morale = _morale(30.0)
	morale.end_day(village, 0)
	check(morale.value < RULES.normal + 30.0, "들뜬 마음도 조금씩 가라앉음")


func test_wins_and_deaths() -> void:
	var clean: Morale = _morale()
	clean.win_wave(0, 10)
	check(clean.value > RULES.normal and clean.last_reason == Morale.Reason.WON, "아무도 잃지 않고 막으면 오름")
	var bloody: Morale = _morale()
	bloody.win_wave(9, 10)
	check(bloody.value < RULES.normal and bloody.last_reason == Morale.Reason.DEATHS, "많이 잃으면 막아도 내려감")


func test_last_wave_still_matters_in_the_next_battle() -> void:
	var run_rules: RunRules = load("res://data/run_rules.tres")
	var village: Village = _village()
	var results: Array[float] = []
	for dead: int in [0, 5]:
		var morale: Morale = _morale()
		morale.win_wave(dead, 10)
		for i: int in run_rules.prep_days:
			morale.end_day(village, 0)
		results.append(morale.power_of(MELEE))
	check(results[0] > 1.0, "아무도 잃지 않으면 다음 전투까지 의욕이 남음")
	check(results[1] < 1.0, "많이 잃으면 다음 전투까지 슬픔이 남음")


func test_stays_between_limits() -> void:
	var morale: Morale = _morale(-1000.0)
	check(morale.value == Morale.LOWEST and morale.mood() == Morale.Mood.DESPAIR, "0보다 내려가지 않음")
	check_near(morale.power_of(MELEE), RULES.power_lowest, 0.001, "가장 낮을 때의 공격력")
	morale.change(1000.0)
	check(morale.value == Morale.HIGHEST and morale.mood() == Morale.Mood.EAGER, "100보다 올라가지 않음")
	check_near(morale.power_of(MELEE), RULES.power_highest, 0.001, "가장 높을 때의 공격력")
	check(_morale().power_of(MELEE) == 1.0 and _morale().people_rate() == 1.0 and _morale().mood() == Morale.Mood.CALM, "보통 때는 아무 영향이 없음")


func test_elites_have_their_own() -> void:
	var morale: Morale = _morale(-20.0)
	check(1.0 > morale.power_of(WARRIOR) and morale.power_of(WARRIOR) > morale.power_of(MELEE), "마을의 일에는 정예가 덜 흔들림")
	var village_value: float = morale.value
	morale.join(STORM)
	morale.change_elite(WARRIOR, -30.0)
	check(morale.value == village_value and morale.power_of(STORM) == 1.0, "한 정예의 일은 마을과 다른 정예에게 번지지 않음")
	check(morale.power_of(WARRIOR) == morale.power_of(WARRIOR.with_item(SWORD)), "아이템을 껴도 같은 정예의 사기")
	morale.leave(WARRIOR)
	morale.join(WARRIOR)
	check(morale.mood_of(WARRIOR) == Morale.Mood.CALM, "새로 합류하면 보통 값부터")


func test_changes_ally_damage_only() -> void:
	var usual: Array[float] = _damage(MELEE, null)
	var low: Array[float] = _damage(MELEE, _morale(-1000.0))
	var high: Array[float] = _damage(MELEE, _morale(1000.0))
	check_near(low[0], usual[0] * RULES.power_lowest, 0.01, "사기가 낮으면 덜 아프게 때림")
	check_near(high[0], usual[0] * RULES.power_highest, 0.01, "사기가 높으면 더 세게 때림")
	check(low[1] == usual[1] and high[1] == usual[1], "적의 공격력은 그대로")
	check(_damage(MELEE, _morale()) == usual, "보통 때는 사기가 없을 때와 같음")


func test_changes_newcomers() -> void:
	var state: RunState = RunState.new(load("res://data/run_rules.tres"), 500.0, 1)
	var rules: RewardRules = RewardRules.new()
	var data: RewardData = RewardData.new()
	data.gold = 10
	data.people = 10
	state.begin_prep()
	rules.by_enemy = {state.wave.entries[0].enemy.id: data}
	var people: Array[int] = []
	for amount: float in [-1000.0, 0.0, 1000.0]:
		var reward: WaveReward = WaveReward.of(rules, state.wave, 1, [], 1, _morale(amount))
		people.append(reward.people)
		check(reward.gold == 10, "금화는 사기와 상관없음")
	check(people == [roundi(10 * RULES.people_lowest), 10, roundi(10 * RULES.people_highest)], "사기가 높을수록 이주민이 많이 옴")
