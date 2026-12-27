extends TestCase
## 대장간에서 만들고 끼우기 (이슈 #51)

const RULES: ForgeRules = preload("res://data/forge.tres")
const RUN: RunRules = preload("res://data/run_rules.tres")
const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const SWORD: ItemData = preload("res://data/items/sword.tres")
const ARMOR: ItemData = preload("res://data/items/armor.tres")
const SLASHER: UnitData = preload("res://data/units/slasher.tres")


func _village(gold: int = 1000) -> Village:
	var village: Village = Village.new(VILLAGE)
	village.gold = gold
	return village


func _soldier() -> Soldier:
	return Roster.new(load("res://data/growth.tres"), 1).add(SLASHER, 0)


func test_needs_a_worker_and_gold() -> void:
	var forge: Forge = Forge.new(RULES, [])
	var village: Village = _village(SWORD.gold)
	check(forge.start(SWORD, 0, village, []) == null and village.gold == SWORD.gold, "사람이 없으면 못 만듦")
	check(forge.start(SWORD, 1, village, []) != null and village.gold == 0 and forge.busy_workers() == 1, "금화를 내고 한 명이 만듦")
	check(forge.start(SWORD, 1, village, []) == null and forge.busy_workers() == 1, "금화가 모자라면 못 만듦")
	check(forge.start(ItemData.new(), 1, _village(), []) == null, "목록에 없는 것은 못 만듦")
	for item: ItemData in RULES.items:
		check(item.gold > 0, "%s: 금화가 듦" % item.display_name)


func test_locked_items_need_a_blueprint() -> void:
	var forge: Forge = Forge.new(RULES, [])
	check(forge.is_locked(ARMOR, []) and forge.start(ARMOR, 1, _village(), []) == null, "설계도가 없으면 못 만듦")
	check(not forge.is_locked(ARMOR, [ARMOR]) and forge.start(ARMOR, 1, _village(), [ARMOR]) != null, "설계도를 찾으면 만듦")
	check(not forge.is_locked(SWORD, []), "검은 처음부터 만듦")
	for item: ItemData in RUN.blueprints:
		check(item.needs_blueprint and item in RULES.items, "%s: 정찰에서 찾는 설계도는 만들 수 있는 것" % item.display_name)


func test_ready_after_some_days() -> void:
	var state: RunState = RunState.new(RUN, 500.0, 1, VILLAGE)
	state.village.gold = 1000
	state.begin_prep()
	var forge: Forge = Forge.new(RULES, state.items)
	for i: int in 2:
		state.jobs.append(forge.start(SWORD, 2 - forge.busy_workers(), state.village, state.blueprints))
	for i: int in RULES.days - 1:
		state.end_day()
	check(state.items.is_empty() and forge.busy_workers() == 2, "아직 만드는 중")
	state.end_day()
	check(state.items == [SWORD, SWORD] and forge.busy_workers() == 0, "사람 수만큼 함께 만들어 창고에 들어감")


func test_give_and_take_back() -> void:
	var stock: Array[ItemData] = [SWORD, SWORD, SWORD]
	var forge: Forge = Forge.new(RULES, stock)
	var soldier: Soldier = _soldier()
	check(forge.give(SWORD, soldier) and stock.size() == 2 and soldier.unit.stats.ad > SLASHER.stats.ad, "끼우면 창고에서 빠지고 강해짐")
	check(not forge.give(ARMOR, soldier), "없는 아이템은 못 끼움")
	check(forge.give(SWORD, soldier) and not forge.give(SWORD, soldier) and stock.size() == 1, "두 개까지만. 못 끼우면 창고에 남음")
	check(forge.take_back(SWORD, soldier) and stock.size() == 2 and soldier.unit.items == [SWORD], "빼면 창고로 돌아옴")
	check(not forge.take_back(ARMOR, soldier) and stock.size() == 2, "끼지 않은 것은 못 뺌")
