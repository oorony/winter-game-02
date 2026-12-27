extends TestCase
## 세금과 인구 증가 (이슈 #97). 규칙은 docs/gold.md 1번, planning.md 4번

const RULES: CensusRules = preload("res://data/census.tres")
const VILLAGE: VillageRules = preload("res://data/village_rules.tres")


func test_leftover_tax_is_kept() -> void:
	var census: Census = Census.new(RULES)
	var taxes: Array = range(5).map(func(_day: int) -> int: return census.end_day(45))
	check(RULES.people_per_gold == 100 and taxes == [0, 0, 1, 0, 1], "하루에 100명당 금화 1. 45명이면 45, 90, 135가 쌓여 3일째에 들어오고 35가 남음")
	check(Census.new(RULES).end_day(250) == 2, "많으면 하루에 여럿")


func test_tax_is_shown_before_the_day_ends() -> void:
	var census: Census = Census.new(RULES)
	check(census.days_to_tax(45) == 3 and census.days_to_tax(100) == 1 and census.days_to_tax(0) == -1, "다음 세금까지 남은 날")
	for total: int in [45, 60, 0, 130, 95, 200, 7]:
		var shown: int = census.tax_today(total)
		check((census.days_to_tax(total) == 1) == (shown > 0), "%d명: 1일 남았으면 오늘 들어옴" % total)
		check(census.tax_today(total) == shown and census.end_day(total) == shown, "%d명: 미리 본 만큼 들어옴" % total)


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
