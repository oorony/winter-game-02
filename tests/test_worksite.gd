extends TestCase
## 벌목장과 광산에서 버는 것 (이슈 #95). 규칙은 docs/gold.md 3번

const CAMP: WorksiteRules = preload("res://data/lumber_camp.tres")
const MINE: WorksiteRules = preload("res://data/mine.tres")
const GROWTH: GrowthRules = preload("res://data/growth.tres")
const PETER: UnitData = preload("res://data/units/peter.tres")
const MINER: UnitData = preload("res://data/units/miner.tres")
const BORIS: UnitData = preload("res://data/units/boris.tres")
const WOOD: WorksiteRules.Goods = WorksiteRules.Goods.WOOD
const STONE: WorksiteRules.Goods = WorksiteRules.Goods.STONE
const ORE: WorksiteRules.Goods = WorksiteRules.Goods.ORE


func test_opens_with_the_right_elite() -> void:
	for pair: Array in [[CAMP, PETER, MINER], [MINE, MINER, PETER]]:
		var site: Worksite = Worksite.new(pair[0], 1)
		var roster: Roster = Roster.new(GROWTH, 1)
		roster.add(BORIS, 0)
		roster.add(pair[2], 0)
		check(not site.open_with(roster) and not site.is_open, "맞는 직업이 없으면 못 지음")
		var worker: Soldier = roster.add(pair[1], 0)
		check(site.open_with(roster) and site.is_open, "%s이 있으면 열림" % pair[1].job)
		check(not site.open_with(roster), "한 번만 알려줌")
		roster.remove(worker.unit)
		check(not site.open_with(roster) and site.is_open, "없어져도 닫히지 않음")


func test_four_people_earn_one_gold_in_three_days() -> void:
	for rules: WorksiteRules in [CAMP, MINE]:
		var site: Worksite = Worksite.new(rules, 1)
		check(site.days_to_gold(4) == 3 and site.days_to_gold(1) == 12 and site.days_to_gold(0) == -1, "남은 날을 미리 보여줌")
		var golds: Array = range(6).map(func(_day: int) -> int: return site.end_day(4).gold)
		check(golds == [0, 0, 1, 0, 0, 1], "4명이 3일마다 금화 1")


func test_work_is_kept_when_people_change() -> void:
	var site: Worksite = Worksite.new(CAMP, 1)
	site.end_day(4)
	site.end_day(4)
	for i: int in 10:
		check(site.end_day(0).is_empty(), "사람이 없으면 아무것도 못 범")
	check(site.days_to_gold(2) == 2, "쌓인 일은 남음")
	check(site.end_day(2).gold == 0 and site.end_day(2).gold == 1, "적은 사람은 그만큼 오래 걸림")


func test_goods_come_about_once_in_three_days() -> void:
	for rules: WorksiteRules in [CAMP, MINE]:
		var site: Worksite = Worksite.new(rules, 7)
		var found: int = 0
		var totals: Dictionary[WorksiteRules.Goods, int] = {}
		var in_range: bool = true
		for i: int in 3000:
			var haul: Worksite.Haul = site.end_day(4)
			var count: int = 0
			for kind: WorksiteRules.Goods in haul.goods:
				totals[kind] = totals.get(kind, 0) + haul.count(kind)
				count += haul.count(kind)
			found += 1 if count > 0 else 0
			in_range = in_range and (count == 0 or (count >= rules.find_min and count <= rules.find_max))
		check_near(found / 1000.0, 1.0, 0.1, "3일에 한 번쯤 찾음")
		check(in_range, "한 번에 정해진 수만큼만 나옴")
		var sum: int = totals.values().reduce(func(all: int, one: int) -> int: return all + one, 0)
		check_near(float(sum) / found, 2.0, 0.1, "한 번에 2개쯤")
		var kinds: Array = totals.keys()
		kinds.sort()
		check(kinds == ([WOOD] if rules == CAMP else [STONE, ORE]), "벌목장은 나무만, 광산은 돌과 광석만")


func test_fewer_people_find_less() -> void:
	var counts: Array[int] = []
	for workers: int in [1, 4]:
		var site: Worksite = Worksite.new(CAMP, 3)
		var total: int = 0
		for i: int in 3000:
			total += site.end_day(workers).count(WOOD)
		counts.append(total)
	check_near(float(counts[1]) / counts[0], 4.0, 0.6, "4명이면 재료도 4배쯤")


func test_same_seed_same_haul() -> void:
	var runs: Array = [5, 5, 6].map(func(random_seed: int) -> Array:
		var site: Worksite = Worksite.new(MINE, random_seed)
		return range(60).map(func(_day: int) -> Dictionary: return site.end_day(4).goods))
	check(runs[0] == runs[1] and runs[0] != runs[2], "같은 seed면 같은 결과")
