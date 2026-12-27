extends TestCase
## 식량 사기와 먼저 먹일 쪽 고르기 (이슈 #79). 규칙은 docs/food.md 3, 4번

const RULES: PantryRules = preload("res://data/pantry.tres")
const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const GROWTH: GrowthRules = preload("res://data/growth.tres")
const SLASHER: UnitData = preload("res://data/units/slasher.tres")
const SOLDIERS: int = 10


## 농부가 없고 건물에서 일하는 사람만 10명이라 하루에 30을 먹는 마을. 병사 10명도 30을 먹는다
func _pantry(food: int, order: Pantry.Order) -> Pantry:
	var village: Village = Village.new(VILLAGE)
	village.people = 10
	village.assign(10)
	village.food = food
	var pantry: Pantry = Pantry.new(RULES, village)
	pantry.order = order
	return pantry


## [병사에게 모자란 식량, 주민에게 모자란 식량]
func _short(food: int, order: Pantry.Order) -> Array[int]:
	var rations: Pantry.Rations = _pantry(food, order).rations(SOLDIERS)
	return [rations.army_short, rations.people_short]


func test_the_chosen_side_eats_first() -> void:
	check(_short(40, Pantry.Order.ARMY_FIRST) == [0, 20], "병사 먼저: 병사가 다 먹고 남은 것을 주민이 먹음")
	check(_short(40, Pantry.Order.PEOPLE_FIRST) == [20, 0], "주민 먼저: 주민이 다 먹고 남은 것을 병사가 먹음")
	check(_short(20, Pantry.Order.ARMY_FIRST) == [10, 30], "먼저 먹는 쪽도 모자라면 다른 쪽은 하나도 못 먹음")
	check(_short(20, Pantry.Order.PEOPLE_FIRST) == [30, 10], "주민 먼저도 같음")
	for order: Pantry.Order in Pantry.Order.values():
		check(_short(60, order) == [0, 0], "넉넉하면 아무도 안 굶음")


func test_adds_up_to_the_village() -> void:
	var village: Village = Village.new(VILLAGE)
	village.assign(6)
	var pantry: Pantry = Pantry.new(RULES, village)
	for food: int in [0, 10, 50, 100, 200]:
		village.food = food
		for order: Pantry.Order in Pantry.Order.values():
			pantry.order = order
			var rations: Pantry.Rations = pantry.rations(SOLDIERS * 3, 4)
			check(rations.army_meals + rations.people_meals == village.meals(SOLDIERS * 3 + 4), "먹어야 하는 식량은 마을의 계산과 같음")
			check(rations.army_short + rations.people_short == village.shortage(SOLDIERS * 3 + 4), "식량 %d: 모자란 식량도 같음 (오늘 만든 것까지 셈)" % food)
	check(village.food == 200 and village.people == VILLAGE.start_people, "미리 보기만 해서는 바뀌지 않음")


func test_crafters_eat_with_the_army() -> void:
	var first: Pantry.Rations = _pantry(36, Pantry.Order.ARMY_FIRST).rations(SOLDIERS, 2)
	check(first.army_meals == 36 and first.is_army_fed() and first.people_short == 30, "병사 먼저면 기술자도 먼저 먹음")
	var last: Pantry.Rations = _pantry(36, Pantry.Order.PEOPLE_FIRST).rations(SOLDIERS, 2)
	check(last.people_short == 0 and last.army_short == 30, "주민 먼저면 기술자도 나중에 먹음")


func test_hungry_army_does_not_heal() -> void:
	for order: Pantry.Order in Pantry.Order.values():
		var roster: Roster = Roster.new(GROWTH, 1)
		var soldier: Soldier = roster.recruit(SLASHER)
		soldier.hurt(50.0)
		var hp: float = soldier.hp
		roster.end_day(_pantry(40, order).rations(SOLDIERS).is_army_fed())
		check((soldier.hp > hp) == (order == Pantry.Order.ARMY_FIRST), "병사가 먹은 날만 회복됨")


func test_people_hunger() -> void:
	check(_pantry(60, Pantry.Order.ARMY_FIRST).rations(SOLDIERS).people_hunger() == 0.0, "다 먹으면 0")
	check_near(_pantry(45, Pantry.Order.ARMY_FIRST).rations(SOLDIERS).people_hunger(), 0.5, 0.001, "절반을 못 먹으면 0.5")
	check(_pantry(45, Pantry.Order.PEOPLE_FIRST).rations(SOLDIERS).people_hunger() == 0.0, "주민 먼저면 안 굶음")
	var empty: Pantry = _pantry(0, Pantry.Order.ARMY_FIRST)
	empty.village.people = 0
	empty.village.workers = 0
	check(empty.rations(0).people_hunger() == 0.0, "아무도 없어도 됨")


func test_buy_food() -> void:
	var pantry: Pantry = _pantry(0, Pantry.Order.ARMY_FIRST)
	var village: Village = pantry.village
	village.gold = 3
	check(pantry.buy(2) and village.gold == 1 and village.food == 100, "금화 1에 식량 50")
	check(not pantry.buy(2) and not pantry.buy(0) and not pantry.buy(-1) and village.gold == 1 and village.food == 100, "금화가 모자라거나 0 이하면 못 삼")
	check(RULES.food_bought_per_gold < VILLAGE.food_per_gold, "사서 되팔아 벌 수 없음")
