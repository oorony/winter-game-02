extends TestCase
## 웨이브를 막으면 받는 보상 (이슈 #44)

const RULES: RewardRules = preload("res://data/rewards.tres")
const RUN: RunRules = preload("res://data/run_rules.tres")
const ARMOR: ItemData = preload("res://data/items/armor.tres")


func _wave(id: StringName) -> WaveData:
	var wave: WaveData = WaveData.new()
	wave.entries.assign(RUN.enemies.filter(func(entry: WaveEntry) -> bool: return entry.enemy.id == id))
	return wave


func test_every_enemy_has_a_reward() -> void:
	for entry: WaveEntry in RUN.enemies:
		var data: RewardData = RULES.by_enemy.get(entry.enemy.id)
		check(data != null and data.gold > 0, "%s: 막으면 금화를 받음" % entry.enemy.display_name)
	check(RULES.items.all(func(item: ItemData) -> bool: return not item.needs_blueprint), "설계도로 잠근 아이템은 보상으로 나오지 않음")


func test_reward_depends_on_enemy() -> void:
	for id: StringName in RULES.by_enemy:
		var reward: WaveReward = WaveReward.of(RULES, _wave(id), 1, [], 1)
		check(reward.gold == RULES.by_enemy[id].gold and reward.people == RULES.by_enemy[id].people, "%s: 유형에 맞는 보상" % id)


func test_reward_grows_with_waves() -> void:
	var first: WaveReward = WaveReward.of(RULES, _wave(&"slime"), 1, [], 1)
	var sixth: WaveReward = WaveReward.of(RULES, _wave(&"slime"), 6, [], 1)
	check(sixth.gold > first.gold and sixth.people > first.people, "뒤 웨이브일수록 많이 받음")
	var by_enemy: Dictionary[StringName, Array] = {&"skeleton": [4, 4, 5, 5, 6, 6, 7], &"golem": [6, 6, 7, 7, 8, 8, 9], &"slime": [4, 4, 5, 5, 6, 6, 7], &"giant": [6, 6, 7, 7, 8, 8, 9], &"rat": [4, 4, 5, 5, 6, 6, 7], &"wolf": [5, 5, 6, 6, 7, 7, 8]}
	for id: StringName in by_enemy:
		var gold: Array = range(1, 8).map(func(number: int) -> int: return WaveReward.of(RULES, _wave(id), number, [], 1).gold)
		check(gold == by_enemy[id], "%s: 2웨이브마다 금화가 1씩 늘어남 (docs/gold.md)" % id)


func test_items_by_chance_and_dropped_ones_always() -> void:
	var found: int = 0
	var returned: bool = true
	var same: bool = true
	for i: int in 200:
		var reward: WaveReward = WaveReward.of(RULES, _wave(&"skeleton"), 1, [ARMOR], i)
		returned = returned and reward.items[0] == ARMOR
		same = same and reward.items == WaveReward.of(RULES, _wave(&"skeleton"), 1, [ARMOR], i).items
		found += reward.items.size() - 1
	check(returned, "쓰러진 유닛의 아이템은 언제나 돌아옴")
	check(same, "같은 시드는 같은 보상")
	check_near(found / 200.0, RULES.by_enemy[&"skeleton"].item_chance, 0.12, "정한 확률만큼 아이템을 얻음")
	var dropped: Array[ItemData] = [ARMOR]
	for i: int in 20:
		WaveReward.of(RULES, _wave(&"skeleton"), 1, dropped, i)
	check(dropped == [ARMOR], "전투가 모아 둔 목록은 바꾸지 않음")


func test_village_gets_it() -> void:
	var village: Village = Village.new(load("res://data/village_rules.tres"))
	var before: Array[int] = [village.gold, village.people, village.food]
	var told: Array[int] = [0]
	village.changed.connect(func() -> void: told[0] += 1)
	var reward: WaveReward = WaveReward.of(RULES, _wave(&"golem"), 2, [], 1)
	reward.give_to(village)
	check(village.gold == before[0] + reward.gold and village.people == before[1] + reward.people and village.food == before[2], "금화와 이주민이 더해짐")
	check(told[0] == 1, "화면이 다시 그리도록 한 번 알림")


func test_works_with_a_strong_wave() -> void:
	var state: RunState = RunState.new(RUN, 500.0, 2)
	state.wave_number = RUN.boss_every
	check(WaveReward.of(RULES, state.make_wave(), state.wave_number, [], 1).gold > 0, "강한 적이 있는 웨이브도 보상이 나옴")
