extends TestCase
## 여관 손님과 정예 데려오기 (이슈 #56). 규칙은 docs/inn.md

const RULES: InnRules = preload("res://data/inn.tres")
const FINE: Combat.Grade = Combat.Grade.FINE
const RARE: Combat.Grade = Combat.Grade.RARE
const HERO: Combat.Grade = Combat.Grade.HERO
const LEGEND: Combat.Grade = Combat.Grade.LEGEND


func _village(gold: int) -> Village:
	var village: Village = Village.new(VillageRules.new())
	village.gold = gold
	return village


## 공짜 한 명을 이미 데려온 여관
func _paid_inn(random_seed: int = 1) -> Inn:
	var inn: Inn = Inn.new(RULES, random_seed)
	inn.hire(inn.guests[0], _village(0))
	inn.welcome()
	return inn


func _count(guests: Array[UnitData], grade: Combat.Grade) -> int:
	return guests.filter(func(guest: UnitData) -> bool: return guest.grade == grade).size()


func test_rules_match_the_plan() -> void:
	check(RULES.elites.size() == 29 and RULES.guests == 5, "29명 가운데 5명이 머묾")
	check([RULES.prices[FINE], RULES.prices[RARE], RULES.prices[HERO], RULES.prices[LEGEND]] == [6, 12, 24, 50], "고급 6, 희귀 12, 영웅 24, 전설 50")
	for elite: UnitData in RULES.elites:
		check(elite.is_elite and elite.grade in RULES.prices and RULES.levels.any(func(level: InnLevel) -> bool: return level.chances.has(elite.grade)), "%s: 가격과 확률이 있음" % elite.display_name)


func test_five_different_guests() -> void:
	for i: int in 30:
		var guests: Array[UnitData] = Inn.new(RULES, i).guests
		var ids: Dictionary[StringName, bool] = {}
		for guest: UnitData in guests:
			ids[guest.id] = true
		check(guests.size() == 5 and ids.size() == 5, "seed %d: 서로 다른 5명" % i)
	check(Inn.new(RULES, 7).guests == Inn.new(RULES, 7).guests, "같은 seed면 같은 손님")
	check(Inn.new(RULES, 7).guests != Inn.new(RULES, 8).guests, "seed가 다르면 다른 손님")


## 등급마다 사람이 넉넉한 여관에서, 금화를 내고 paid명을 데려온 뒤 새로 온 손님의 등급마다 비율
func _shares(paid: int) -> Dictionary[Combat.Grade, float]:
	var rules: InnRules = RULES.duplicate()
	rules.elites = []
	for grade: Combat.Grade in [FINE, RARE, HERO, LEGEND]:
		for i: int in rules.guests:
			var elite: UnitData = UnitData.new()
			elite.grade = grade
			rules.elites.append(elite)
	var inn: Inn = Inn.new(rules, 1)
	inn.paid = paid
	var shares: Dictionary[Combat.Grade, float] = {FINE: 0.0, RARE: 0.0, HERO: 0.0, LEGEND: 0.0}
	for i: int in 1000:
		inn.welcome()
		for guest: UnitData in inn.guests:
			shares[guest.grade] += 1.0 / (1000 * rules.guests)
	return shares


func test_level_follows_the_number_hired() -> void:
	var levels: Array[int] = []
	for paid: int in 17:
		levels.append(RULES.level_of(paid))
	check(levels == [0, 1, 1, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 4, 5, 5], "1, 3, 6, 10, 15명에 한 레벨씩 (%s)" % str(levels))
	check(RULES.level_of(1000) == 5, "5레벨이 끝")


func test_grade_chances_match_the_plan() -> void:
	var plan: Dictionary[int, Array] = {0: [70, 30, 0, 0], 1: [64, 36, 0, 0], 3: [51, 41, 8, 0], 6: [39, 43, 15, 3], 10: [26, 44, 22, 8], 15: [15, 45, 25, 15]}
	for paid: int in plan:
		var chances: Dictionary[Combat.Grade, float] = RULES.chances_of(paid)
		var percents: Array = [FINE, RARE, HERO, LEGEND].map(func(grade: Combat.Grade) -> int: return roundi(chances.get(grade, 0.0) * 100.0))
		check(percents == plan[paid], "%d명: docs/inn.md의 표와 같음 (%s)" % [paid, str(percents)])
		check(is_equal_approx(chances.values().reduce(func(sum: float, chance: float) -> float: return sum + chance, 0.0), 1.0), "%d명: 합쳐서 100%%" % paid)
		var shares: Dictionary[Combat.Grade, float] = _shares(paid)
		for grade: Combat.Grade in shares:
			check_near(shares[grade], chances.get(grade, 0.0), 0.03, "%d명: 등급 %d가 확률만큼 나옴" % [paid, grade])


## 영웅과 전설은 아직 사람이 없어서, 남은 등급끼리 비율대로 나온다
func test_grades_without_people_are_skipped() -> void:
	var inn: Inn = Inn.new(RULES, 1)
	inn.paid = 15
	var rare: int = 0
	for i: int in 1000:
		inn.welcome()
		rare += _count(inn.guests, RARE)
		check(inn.guests.size() == RULES.guests, "손님은 그대로 5명")
	check(rare > 3000, "희귀가 고급보다 훨씬 많음 (%d / 5000)" % rare)


func test_level_rises_only_by_paying_and_waits_for_new_guests() -> void:
	var inn: Inn = Inn.new(RULES, 1)
	inn.hire(inn.guests[0], _village(0))
	check(RULES.level_of(inn.paid) == 0, "공짜 한 명은 세지 않음")
	var staying: Array[UnitData] = inn.guests.slice(1)
	inn.hire(inn.guests[0], _village(100))
	check(RULES.level_of(inn.paid) == 1 and inn.guests == staying, "레벨이 올라도 머물던 손님은 그대로")


func test_first_one_is_free() -> void:
	var inn: Inn = Inn.new(RULES, 1)
	var village: Village = _village(0)
	var first: UnitData = inn.guests[2]
	check(inn.price_of(first) == 0 and inn.hire(first, village) and village.gold == 0, "첫 한 명은 공짜")
	check(inn.guests.size() == 4 and first not in inn.guests, "자리는 비어 있음")
	check(not inn.can_hire(inn.guests[0], 0) and inn.price_of(inn.guests[0]) == RULES.prices[inn.guests[0].grade], "두 번째부터는 금화가 듦")


func test_needs_gold() -> void:
	var inn: Inn = _paid_inn()
	var guest: UnitData = inn.guests[0]
	var price: int = RULES.prices[guest.grade]
	var poor: Village = _village(price - 1)
	check(not inn.hire(guest, poor) and poor.gold == price - 1 and inn.guests.size() == 5, "금화가 모자라면 아무것도 안 바뀜")
	var village: Village = _village(price + 5)
	check(inn.hire(guest, village) and village.gold == 5, "등급의 가격만큼 냄")
	check(inn.price_of(inn.guests[0]) == RULES.prices[inn.guests[0].grade] + RULES.price_growth and RULES.price_growth == 2, "살 때마다 다음 정예가 2씩 비싸짐")
	check(not inn.hire(guest, _village(1000)), "이미 데려온 사람은 또 못 데려옴")


func test_hired_never_come_back() -> void:
	var inn: Inn = _paid_inn()
	var village: Village = _village(100000)
	var hired: Array[UnitData] = []
	var skipped: UnitData = inn.guests[4]
	var came_again: bool = false
	for i: int in 3:
		hired.append(inn.guests[0])
		inn.hire(inn.guests[0], village)
	for i: int in 200:
		inn.welcome()
		came_again = came_again or skipped in inn.guests
		check(not inn.guests.any(func(guest: UnitData) -> bool: return guest in hired), "데려온 정예는 살았든 죽었든 안 옴")
	check(came_again, "고르지 않은 손님은 또 올 수 있음")


func test_running_out_of_people() -> void:
	var inn: Inn = Inn.new(RULES, 3)
	# 영웅까지 오는 여관 레벨
	inn.paid = 3
	var village: Village = _village(100000)
	var met: int = 0
	for i: int in 10:
		for guest: UnitData in inn.guests.duplicate():
			met += int(inn.hire(guest, village))
		inn.welcome()
	check(met == 29 and inn.guests.is_empty(), "모두 데려오면 더 오지 않음")
