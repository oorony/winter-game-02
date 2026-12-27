extends TestCase
## 세금과 인구 증가 (이슈 #97). 규칙은 docs/gold.md 1번, planning.md 4번

const RULES: CensusRules = preload("res://data/census.tres")
const VILLAGE: VillageRules = preload("res://data/village_rules.tres")


func test_tax_per_30_people() -> void:
	check(Census.tax(RULES, 30, 0) == 1 and Census.tax(RULES, 60, 0) == 2, "인구 30명당 금화 1")
	check(Census.tax(RULES, 29, 0) == 0 and Census.tax(RULES, 59, 0) == 1, "나머지는 버림")
	check(Census.tax(RULES, 0, 0) == 0, "아무도 없으면 0")


func test_training_does_not_lower_tax() -> void:
	for soldiers: int in [0, 1, 15, 30]:
		check(Census.tax(RULES, 30 - soldiers, soldiers) == 1, "%d명이 병사가 되어도 세금은 같음" % soldiers)


func test_training_does_not_slow_growth() -> void:
	var all_people: float = Census.growth(VILLAGE, 100, 0, 0.0)
	check_near(all_people, 100 * VILLAGE.growth_rate, 0.001, "배불리 먹으면 정해진 비율로 늚")
	check_near(Census.growth(VILLAGE, 40, 60, 0.0), all_people, 0.001, "60명이 병사가 되어도 똑같이 늚")
	check(Census.growth(VILLAGE, 100, 60, 0.0) > all_people, "병사가 더 있으면 더 늚")


func test_hunger() -> void:
	var limit: float = VILLAGE.hunger_limit
	check_near(Census.growth(VILLAGE, 40, 60, limit / 2.0), 50 * VILLAGE.growth_rate, 0.001, "한도의 절반만큼 굶으면 절반만 늚")
	check_near(Census.growth(VILLAGE, 40, 60, limit), 0.0, 0.001, "한도만큼 굶으면 안 늚")
	check_near(Census.growth(VILLAGE, 40, 60, limit * 2.0), -40 * VILLAGE.growth_rate, 0.001, "더 굶으면 일반 인구만 줄어듦")
	check_near(Census.growth(VILLAGE, 40, 60, 1.0), -40 * minf(VILLAGE.growth_rate * (1.0 / limit - 1.0), VILLAGE.max_loss_rate), 0.001, "하루에 줄어드는 한도")
	check(Census.growth(VILLAGE, 0, 60, 1.0) == 0.0, "일반 인구가 없으면 더 줄지 않음")


## 병사가 없으면 지금 마을의 계산과 같아야 연결할 때 바뀌는 것이 병사 몫뿐이다
func test_same_as_the_village_without_soldiers() -> void:
	for food: int in [0, 100, 170, 180, 200, 300]:
		var village: Village = Village.new(VILLAGE)
		village.people = 100
		village.assign(100)
		village.food = food
		var hunger: float = float(village.shortage(0)) / village.meals(0)
		check(village._whole(Census.growth(VILLAGE, 100, 0, hunger)) == village.people_change(0), "식량 %d" % food)
