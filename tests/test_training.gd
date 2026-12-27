extends TestCase
## 훈련소의 하루 (이슈 #47). 규칙은 docs/training.md

const RULES: TrainingRules = preload("res://data/training.tres")
const GROWTH: GrowthRules = preload("res://data/growth.tres")
const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const SLASHER: UnitData = preload("res://data/units/slasher.tres")
const BOWMAN: UnitData = preload("res://data/units/long_bowman.tres")
const ELITE: UnitData = preload("res://data/units/storm_mage.tres")


func _ground(random_seed: int = 1, rules: TrainingRules = RULES) -> TrainingGround:
	var village: Village = Village.new(VILLAGE)
	village.gold = 1000
	return TrainingGround.new(rules, Roster.new(GROWTH, random_seed), village, random_seed)


func _hurting(chance: float) -> TrainingRules:
	var rules: TrainingRules = RULES.duplicate()
	rules.hurt_chance = chance
	return rules


func test_people_become_soldiers() -> void:
	var ground: TrainingGround = _ground()
	var people: int = ground.village.people
	check(RULES.kinds.size() == 5 and ground.recruit(SLASHER) and ground.recruit(BOWMAN), "병종을 골라 훈련함")
	check(ground.village.people == people - 2 and ground.village.gold == 999, "인구와 금화가 줄어듦")
	check(ground.roster.all().is_empty(), "하루가 끝나야 병사가 됨")
	var results: Array[TrainingGround.Result] = ground.end_day()
	check(results.size() == 2 and results[0].is_new and results[0].soldier.level == 1 and results[1].soldier.unit.id == BOWMAN.id, "1레벨 병사가 됨")
	check(ground.roster.all().size() == 2 and ground.places_left() == RULES.daily_limit and ground.end_day().is_empty(), "다음 날은 처음부터 고름")


func test_cancel_gives_everything_back() -> void:
	var ground: TrainingGround = _ground()
	var unit: UnitData = ground.roster.recruit(SLASHER).unit
	var before: Array[int] = [ground.village.people, ground.village.gold, ground.village.food]
	ground.recruit(SLASHER)
	ground.train(unit)
	check(ground.village.food == before[2] - RULES.extra_food, "다시 훈련하면 식량을 더 먹음")
	check(ground.cancel_recruit(SLASHER) and ground.leave(unit) and [ground.village.people, ground.village.gold, ground.village.food] == before, "취소하면 모두 돌아옴")
	check(not ground.cancel_recruit(SLASHER) and not ground.leave(unit) and [ground.village.people, ground.village.gold, ground.village.food] == before, "두 번 돌려받지 않음")


func test_one_gold_for_four_a_day() -> void:
	var ground: TrainingGround = _ground()
	ground.village.gold = 2
	var left: Array[int] = []
	for i: int in 9:
		ground.recruit(SLASHER)
		left.append(ground.village.gold)
	check(left == [1, 1, 1, 1, 0, 0, 0, 0, 0] and ground.recruits.size() == 8, "4명까지 금화 1. 9번째는 금화가 모자라 못 함")
	for i: int in 8:
		ground.cancel_recruit(SLASHER)
		left.append(ground.village.gold)
	check(left.slice(9) == [0, 0, 0, 1, 1, 1, 1, 2], "취소해도 낸 만큼만 돌려받음")
	ground.recruit(SLASHER)
	ground.end_day()
	check(ground.next_gold() == 1, "다음 날은 처음부터 셈")


func test_ten_a_day() -> void:
	var ground: TrainingGround = _ground()
	var elites: Array[UnitData] = []
	for i: int in 3:
		elites.append(ground.roster.add(ELITE, 0).unit)
	check(ground.train(elites[0]) and ground.train(elites[1]) and ground.places_left() == 2, "정예는 4명으로 셈")
	check(not ground.train(elites[2]), "자리가 모자라면 정예는 못 들어감")
	check(ground.recruit(SLASHER) and ground.train(ground.roster.recruit(SLASHER).unit), "새 병사와 다시 훈련하는 병사를 함께 셈")
	check(not ground.can_recruit() and not ground.recruit(SLASHER) and ground.places_left() == 0, "합쳐서 10명까지")


func test_needs_gold_people_and_food() -> void:
	var ground: TrainingGround = _ground()
	var unit: UnitData = ground.roster.recruit(SLASHER).unit
	ground.village.gold = 0
	check(not ground.recruit(SLASHER), "금화가 모자라면 못 함")
	ground.village.gold = 1000
	ground.village.assign(ground.village.people)
	check(not ground.recruit(SLASHER) and ground.village.workers == ground.village.people, "건물에서 일하는 사람은 데려오지 않음")
	ground.village.food = 0
	check(not ground.train(unit), "식량이 없으면 다시 훈련하지 못함")
	check(not ground.train(SLASHER) and not ground.recruit(ELITE), "병사가 아닌 유닛과 정해지지 않은 병종은 안 됨")


func test_high_levels_learn_less() -> void:
	var ground: TrainingGround = _ground(1, _hurting(0.0))
	var rookie: Soldier = ground.roster.recruit(SLASHER)
	var veteran: Soldier = ground.roster.recruit(SLASHER)
	ground.roster.gain(veteran.unit, 2000.0)
	ground.train(rookie.unit)
	ground.train(veteran.unit)
	var results: Array[TrainingGround.Result] = ground.end_day()
	check(results[0].experience == RULES.train_exp and results[1].experience < results[0].experience / 2.0, "레벨이 높으면 적게 얻음")
	check(rookie.experience == RULES.train_exp and results[0].levels == 0 and results[0].gained.is_empty(), "경험치가 쌓임")
	rookie.experience = GROWTH.exp_for(1) - 1.0
	var old: StatBlock = rookie.unit.stats
	ground.train(rookie.unit)
	results = ground.end_day()
	check(results[0].levels == 1 and is_equal_approx(results[0].gained[&"max_hp"], rookie.unit.stats.max_hp - old.max_hp), "레벨이 오르면 오른 능력치를 알려줌")


func test_teachers() -> void:
	var ground: TrainingGround = _ground(1, _hurting(0.0))
	var units: Array[UnitData] = []
	for i: int in 4:
		units.append(ground.roster.recruit(SLASHER).unit)
	var elite: UnitData = ground.roster.add(ELITE, 0).unit
	check(ground.exp_rate() == 1.0, "교관이 없어도 훈련은 됨")
	check(ground.teach(units[0]), "병사도 교관이 됨")
	var one: float = ground.exp_rate()
	check(ground.teach(elite) and ground.exp_rate() - one > one - 1.0 and one > 1.0, "정예 교관이 더 잘 가르침")
	check(not ground.teach(units[1]) and not ground.train(elite), "교관은 두 명까지, 가르치는 날에는 훈련하지 않음")
	ground.train(units[1])
	check(is_equal_approx(ground.end_day()[0].experience, RULES.train_exp * ground.exp_rate()) and ground.teachers.size() == 2, "경험치가 늘고, 교관은 다음 날에도 남음")
	var before: float = ground.exp_rate()
	ground.roster.gain(elite, 1000.0)
	check(ground.exp_rate() > before, "교관의 레벨이 높을수록 잘 가르침")
	ground.roster.remove(elite)
	check(is_equal_approx(ground.exp_rate(), one), "죽은 교관은 세지 않음")
	ground.end_day()
	check(ground.teachers == [units[0]] and ground.can_teach(units[2]), "죽은 교관의 자리가 빔")


func test_training_can_hurt_but_not_kill() -> void:
	var ground: TrainingGround = _ground(1, _hurting(1.0))
	var soldier: Soldier = ground.roster.recruit(SLASHER)
	for i: int in 10:
		ground.train(soldier.unit)
		ground.recruit(SLASHER)
		var results: Array[TrainingGround.Result] = ground.end_day()
		check(results[1].is_new and results[1].hp_lost == 0.0 and results[1].soldier.hp == SLASHER.stats.max_hp, "처음 훈련은 다치지 않음")
		if i == 0:
			check(is_equal_approx(results[0].hp_lost, SLASHER.stats.max_hp * RULES.hurt_share), "다치면 체력이 줄어듦")
	check(soldier.hp >= 1.0 and soldier.hp < SLASHER.stats.max_hp * 0.1, "훈련으로 죽지는 않음")


func test_same_seed_same_result() -> void:
	var texts: Array[String] = []
	for random_seed: int in [3, 3, 4]:
		var ground: TrainingGround = _ground(random_seed)
		var units: Array[UnitData] = []
		for i: int in 5:
			units.append(ground.roster.recruit(SLASHER).unit)
		var text: String = ""
		for day: int in 10:
			units.all(ground.train)
			for result: TrainingGround.Result in ground.end_day():
				text += "%d %.1f %s|" % [result.levels, result.hp_lost, result.gained]
		texts.append(text)
	check(texts[0] == texts[1] and texts[0] != texts[2], "같은 seed면 같은 결과")
