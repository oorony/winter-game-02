extends TestCase
## 재료와 아이템 팔기 (이슈 #98)

const RULES: MarketRules = preload("res://data/market.tres")
const FORGE: ForgeRules = preload("res://data/forge.tres")
const GROWTH: GrowthRules = preload("res://data/growth.tres")
const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const SWORD: ItemData = preload("res://data/items/sword.tres")
const ARMOR: ItemData = preload("res://data/items/armor.tres")
const PETER: UnitData = preload("res://data/units/peter.tres")


func _market(stock: Array[ItemData] = []) -> Market:
	var village: Village = Village.new(VILLAGE)
	village.gold = 0
	village.wood = RULES.goods_per_gold * 2 + 1
	village.stone = RULES.goods_per_gold
	return Market.new(RULES, village, stock)


func _has(market: Market) -> Array[int]:
	return [market.village.wood, market.village.stone, market.village.gold]


func test_prices_match_the_plan() -> void:
	check(RULES.goods_per_gold == 2 and RULES.gold_per_item == 1, "재료 2개에 금화 1, 아이템 하나에 금화 1")


func test_sell_wood_and_stone() -> void:
	var market: Market = _market()
	var per: int = RULES.goods_per_gold
	var calls: Array[int] = []
	market.village.changed.connect(func() -> void: calls.append(1))
	check(market.wood_worth() == 2 and market.stone_worth() == 1, "모두 팔면 받는 금화를 미리 보여줌")
	check(market.sell_wood(1) and _has(market) == [per + 1, per, 1], "판 만큼 나무가 줄고 금화가 늘어남")
	check(market.sell_stone(1) and _has(market) == [per + 1, 0, 2], "돌도 같음")
	check(calls.size() == 2, "화면이 바뀌게 알림")
	check(market.sell_wood(1) and _has(market) == [1, 0, 3] and market.wood_worth() == 0, "나머지는 남음")


func test_cannot_sell_more_than_you_have() -> void:
	var market: Market = _market()
	var before: Array[int] = _has(market)
	check(not market.sell_wood(3) and not market.sell_stone(2), "모자라면 못 팖")
	check(not market.sell_wood(0) and not market.sell_wood(-1) and not market.sell_stone(0) and not market.sell_stone(-1), "0이나 음수는 안 됨")
	check(not market.sell_item(SWORD) and _has(market) == before, "없는 아이템은 못 팔고, 아무것도 안 바뀜")


func test_sell_one_item_at_a_time() -> void:
	var stock: Array[ItemData] = [SWORD, ARMOR, SWORD]
	var market: Market = _market(stock)
	check(market.sell_item(SWORD) and market.village.gold == RULES.gold_per_item, "금화를 받음")
	check(stock.size() == 2 and stock.count(SWORD) == 1 and ARMOR in stock, "같은 것이 여럿이어도 하나만 팔림")


func test_worn_items_must_be_taken_off_first() -> void:
	var stock: Array[ItemData] = [SWORD]
	var market: Market = _market(stock)
	var forge: Forge = Forge.new(FORGE, market.village, stock, [])
	var peter: Soldier = Roster.new(GROWTH, 1).add(PETER, 0)
	forge.give(SWORD, peter)
	check(not market.sell_item(SWORD), "끼고 있으면 못 팖")
	forge.take_back(SWORD, peter)
	check(market.sell_item(SWORD) and stock.is_empty(), "빼면 팔 수 있음")


func test_making_items_to_sell_earns_nothing_extra() -> void:
	for item: ItemData in FORGE.items:
		check(RULES.gold_per_item * RULES.goods_per_gold <= item.wood + item.stone + item.bone + item.iron, "%s: 만들어 팔아도 재료를 그냥 파는 것보다 벌지 못함" % item.display_name)
