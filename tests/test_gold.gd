extends TestCase
## 금화를 한 자릿수로 (이슈 #92). 표는 docs/gold.md. 보상, 정찰, 수리, 훈련은 저마다의 테스트에서 본다

const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const FORGE: BuildPlan = preload("res://data/buildings/forge.tres")


func test_start_and_prices() -> void:
	var village: Village = Village.new(VILLAGE)
	check(village.gold == 10 and village.wood == 3 and village.stone == 3, "금화 10, 나무 3, 돌 3으로 시작함")
	check(FORGE.gold == 8 and FORGE.days == 3, "대장간은 3일, 금화 8")
	village.food = 199
	check(not village.sell_food(2) and village.sell_food(1) and village.food == 99 and village.gold == 11, "식량 100에 금화 1")
