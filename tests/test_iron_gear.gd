extends TestCase
## 철과 점액, 철 장비의 계산 (이슈 #242). 규칙은 docs/smithy.md 4번

const IRON_SWORD: ItemData = preload("res://data/items/iron_sword.tres")
const IRON_SPEAR: ItemData = preload("res://data/items/iron_spear.tres")
const IRON_SHIELD: ItemData = preload("res://data/items/iron_shield.tres")
const IRON_ARMOR: ItemData = preload("res://data/items/iron_armor.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const GOLEM: UnitData = preload("res://data/enemies/golem.tres")
const SLIME: UnitData = preload("res://data/enemies/slime.tres")
const WARRIOR: UnitData = preload("res://data/units/warrior.tres")


func _village() -> Village:
	return Village.new(RunFlow.VILLAGE)


func _reward(enemies: Array[UnitData]) -> WaveReward:
	var wave: WaveData = WaveData.new()
	for enemy: UnitData in enemies:
		var entry: WaveEntry = WaveEntry.new()
		entry.enemy = enemy
		entry.count = 1
		wave.entries.append(entry)
	return WaveReward.of(RunFlow.REWARDS, wave, 1, [], 1)


func test_each_enemy_leaves_its_own_material() -> void:
	var expected: Dictionary[UnitData, Array] = {SKELETON: [2, 0, 0], GOLEM: [0, 2, 0], SLIME: [0, 0, 3]}
	for enemy: UnitData in expected:
		var village: Village = _village()
		_reward([enemy]).give_to(village)
		check([village.bone, village.iron, village.slime] == expected[enemy], "%s의 재료가 마을에 들어옴" % enemy.display_name)
	var mixed: WaveReward = _reward([GOLEM, SLIME])
	check(mixed.iron == 1 and mixed.slime == 2 and mixed.bone == 0, "섞여서 오면 평균을 내고 반은 올림")


func test_materials_show_up_once_found() -> void:
	var state: RunState = RunState.new(RunFlow.RULES, 500.0)
	var bar: ResourceBar = ResourceBar.new()
	bar.show_state(state, 0)
	check(bar.amounts.keys() == ["인구", "식량", "금화", "나무", "돌"], "얻기 전에는 자리를 차지하지 않음")
	state.village.iron = 2
	state.village.slime = 3
	bar.show_state(state, 0)
	check(bar.amounts["철"][0] == 2 and bar.amounts["점액"][0] == 3 and "뼈" not in bar.amounts, "얻은 재료만 보임")
	state.village.bone = 1
	bar.show_state(state, 0)
	check(bar.custom_minimum_size.x < 1000.0 and bar.amounts.size() == 8, "모두 얻어도 화면에 들어감")
	bar.free()


func test_iron_gear_costs_iron() -> void:
	var rules: ForgeRules = (load("res://data/forge.tres") as ForgeRules).duplicate()
	rules.items = [IRON_SWORD, IRON_SPEAR, IRON_SHIELD, IRON_ARMOR]
	var village: Village = _village()
	var stock: Array[ItemData] = []
	var opened: Array[ItemData] = []
	var forge: Forge = Forge.new(rules, village, stock, opened)
	village.iron = 3
	check(forge.locked_iron_items().size() == 4 and forge.locked_bone_items().is_empty() and not forge.can_make(IRON_SWORD, 1), "연구하기 전에는 못 만듦")
	opened.append_array(rules.items)
	var before: Array[int] = [village.wood, village.stone, village.bone]
	check(forge.locked_iron_items().is_empty() and forge.start(IRON_SWORD, 1) != null and village.iron == 1, "철 2개를 씀")
	check([village.wood, village.stone, village.bone] == before, "다른 재료는 쓰지 않음")
	forge._finish()
	check(stock == [IRON_SWORD] and not forge.can_make(IRON_SHIELD, 1), "철이 모자라면 못 만듦")


func test_heavy_gear_raises_weight() -> void:
	var soldier: Soldier = Soldier.new(WARRIOR, 1, RunFlow.GROWTH)
	soldier.equip(IRON_SHIELD)
	check(soldier.unit.weight == WARRIOR.weight + 1 and soldier.unit.stats.armor == WARRIOR.stats.armor + 30.0, "철방패를 끼면 무게가 1 오르고 방어력이 30 오름")
	soldier.equip(IRON_ARMOR)
	check(soldier.unit.weight == WARRIOR.weight + 2, "둘을 끼면 2 오름")
	soldier.unequip(IRON_SHIELD)
	soldier.unequip(IRON_ARMOR)
	check(soldier.unit.weight == WARRIOR.weight, "빼면 원래대로")
	check(WARRIOR.with_item(IRON_SHIELD).weight == WARRIOR.weight + 1 and WARRIOR.with_item(IRON_SHIELD).without_item(IRON_SHIELD) == WARRIOR, "UnitData로 껴도 같음")
	var heavy: UnitData = WARRIOR.duplicate()
	heavy.weight = UnitData.MAX_WEIGHT
	check(heavy.with_item(IRON_SHIELD).weight == UnitData.MAX_WEIGHT, "가장 무거운 5를 넘지 않음")


func test_iron_from_the_peddler() -> void:
	var rules: TownEventRules = (load("res://data/town_events.tres") as TownEventRules).duplicate()
	rules.peddler_sells = [Peddler.Ware.IRON]
	rules.peddler_offers = 1
	var peddler: Peddler = Peddler.new(rules, [], 1)
	var village: Village = _village()
	village.gold = 3
	check(peddler.offers[0].label() == "철 1개" and peddler.buy(0, village, []), "금화 3에 철을 삼")
	check(village.iron == 1 and village.bone == 0 and village.gold == 0, "철만 들어옴")


## 뼈와 철은 따로 묻고, 따로 연구한다
func test_iron_research_is_separate_from_bone() -> void:
	var state: RunState = RunState.new(RunFlow.RULES, 500.0, 1, RunFlow.VILLAGE, RunFlow.MORALE, RunFlow.GROWTH, RunFlow.TRAINING, RunFlow.INN)
	state.events.rules = TownEventRules.new()
	state.village.food = 100000
	state.buildings.built.append(Buildings.Kind.FORGE)
	state.village.iron = 1
	state.end_day()
	var asks: Array[Letter] = state.letters.filter(func(letter: Letter) -> bool: return letter.asks_research)
	check(asks.size() == 1 and asks[0].material == "철", "철이 생기면 철 연구를 물음")
	state.answer_letter(true, asks[0])
	state.village.bone = 1
	state.end_day()
	asks = state.letters.filter(func(letter: Letter) -> bool: return letter.asks_research)
	check(asks.size() == 1 and asks[0].material == "뼈", "철을 연구하는 동안에도 뼈를 물음")
	state.answer_letter(false, asks[0])
	for i: int in 2:
		check(state.forge.locked_iron_items().size() == 4, "3일이 지나야 열림")
		state.end_day()
	check(state.forge.locked_iron_items().is_empty() and state.village.iron == 1 and state.forge.locked_bone_items().size() == 4, "철 장비만 열리고 철은 쓰지 않음")
	check(state.letters.any(func(letter: Letter) -> bool: return "철 장비" in letter.title and "철갑옷을" in letter.text), "서류로 알려 줌")
