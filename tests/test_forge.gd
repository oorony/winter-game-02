extends TestCase
## 대장간에서 만들고 끼우기 (이슈 #51, #93). 규칙은 docs/smithy.md

const RULES: ForgeRules = preload("res://data/forge.tres")
const RUN: RunRules = preload("res://data/run_rules.tres")
const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const GROWTH: GrowthRules = preload("res://data/growth.tres")
const SWORD: ItemData = preload("res://data/items/sword.tres")
const ARMOR: ItemData = preload("res://data/items/armor.tres")
const STAFF: ItemData = preload("res://data/items/staff.tres")
const SLASHER: UnitData = preload("res://data/units/slasher.tres")
const BORIS: UnitData = preload("res://data/units/boris.tres")
const FRIDA: UnitData = preload("res://data/units/frida.tres")
const CREW: int = 1


func _forge(wood: int = 100, stone: int = 100, stock: Array[ItemData] = []) -> Forge:
	var village: Village = Village.new(VILLAGE)
	village.wood = wood
	village.stone = stone
	return Forge.new(RULES, village, stock, [])


func test_costs_wood_and_stone() -> void:
	for item: ItemData in RULES.items.filter(func(one: ItemData) -> bool: return one.bone == 0 and one.iron == 0):
		var cost: Vector2i = Vector2i(1, 2) if item.id in [&"shield", &"armor"] else Vector2i(2, 1)
		check(Vector2i(item.wood, item.stone) == cost, "%s: 나무 %d, 돌 %d" % [item.display_name, cost.x, cost.y])
		check(item.display_name.begins_with("나무"), "%s: 나무 장비" % item.display_name)
	var forge: Forge = _forge(SWORD.wood, SWORD.stone)
	var gold: int = forge.village.gold
	check(forge.start(SWORD, CREW) != null and forge.village.wood == 0 and forge.village.stone == 0 and forge.village.gold == gold, "나무와 돌을 쓰고 금화는 그대로")
	for short: Forge in [_forge(SWORD.wood - 1, 100), _forge(100, SWORD.stone - 1)]:
		var left: Array[int] = [short.village.wood, short.village.stone]
		check(short.start(SWORD, CREW) == null and [short.village.wood, short.village.stone] == left and short.making == null, "하나라도 모자라면 못 만듦")
	check(_forge().start(ItemData.new(), CREW) == null, "목록에 없는 것은 못 만듦")


func test_needs_one_worker() -> void:
	var forge: Forge = _forge()
	check(RULES.workers == CREW and forge.start(SWORD, 0) == null and forge.busy_workers() == 0, "사람이 없으면 못 만듦")
	check(forge.start(SWORD, CREW) != null and forge.busy_workers() == CREW, "한 명이면 만들고, 그동안 바쁨")


func test_one_at_a_time_for_three_days() -> void:
	var state: RunState = RunState.new(RUN, 500.0, 1, VILLAGE)
	state.village.wood = 100
	state.village.stone = 100
	state.begin_prep()
	var forge: Forge = Forge.new(RULES, state.village, state.items, state.blueprints)
	state.jobs.append(forge.start(SWORD, CREW))
	check(state.jobs[0].title == "나무칼 만들기" and state.jobs[0].days_left == 3, "3일 걸림")
	check(forge.start(ARMOR, CREW) == null and forge.start(ARMOR, CREW * 2) == null, "만드는 중에는 또 만들 수 없음")
	for i: int in 2:
		state.end_day()
	check(state.items.is_empty() and forge.making == SWORD, "아직 만드는 중")
	state.end_day()
	check(state.items == [SWORD] and forge.busy_workers() == 0, "창고에 들어감")
	check(forge.start(ARMOR, CREW) != null, "끝나면 다음 것을 만듦")


func test_staff_opens_with_a_mage() -> void:
	var forge: Forge = _forge()
	check(RULES.items.filter(func(item: ItemData) -> bool: return forge.is_locked(item) and item.bone == 0 and item.iron == 0) == [STAFF], "나무 장비는 지팡이만 빼고 처음부터 만듦")
	var roster: Roster = Roster.new(GROWTH, 1)
	roster.add(BORIS, 0)
	check(forge.open_new(roster.has_mage()).is_empty() and forge.start(STAFF, CREW) == null, "마법사가 없으면 못 만듦")
	var mage: Soldier = roster.add(FRIDA, 0)
	check(forge.open_new(roster.has_mage()) == [STAFF], "마법사가 있으면 열림")
	check(forge.open_new(roster.has_mage()).is_empty() and forge.opened == [STAFF], "한 번만 알려줌")
	roster.remove(mage.unit)
	check(not roster.has_mage() and forge.open_new(false).is_empty() and forge.start(STAFF, CREW) != null, "마법사가 없어져도 닫히지 않음")


func test_only_elites_wear_items() -> void:
	var roster: Roster = Roster.new(GROWTH, 1)
	var forge: Forge = _forge(0, 0, [SWORD, SWORD, SWORD])
	var common: Soldier = roster.add(SLASHER, 0)
	check(not forge.give(SWORD, common) and common.unit.items.is_empty() and forge.stock.size() == 3, "병사는 못 끼고 창고에 남음")
	var elite: Soldier = roster.add(BORIS, 0)
	check(forge.give(SWORD, elite) and forge.stock.size() == 2 and elite.unit.stats.ad > BORIS.stats.ad, "정예가 끼면 창고에서 빠지고 강해짐")
	check(not forge.give(ARMOR, elite), "없는 아이템은 못 끼움")
	check(forge.give(SWORD, elite) and not forge.give(SWORD, elite) and forge.stock.size() == 1, "같은 것도 두 개까지만")
	check(forge.take_back(SWORD, elite) and forge.stock.size() == 2 and elite.unit.items == [SWORD], "빼면 창고로 돌아옴")
	check(not forge.take_back(ARMOR, elite) and forge.stock.size() == 2, "끼지 않은 것은 못 뺌")
