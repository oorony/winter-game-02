extends TestCase
## 난이도 표 도구(tests/balance): 배치대로 놓는지, 판정이 맞는지

const RULES: RunRules = preload("res://data/run_rules.tres")


func _zones() -> Array[Zone]:
	return BalanceTable.screen_zones((Engine.get_main_loop() as SceneTree).root)


func test_plans_put_units_in_the_right_zones() -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame
	var units: Array[UnitData] = []
	for i: int in 11:
		units.append(RULES.ranged)
	for i: int in 6:
		units.append(RULES.melee)
	units.append(SampleBattle.ELITES[0])
	for plan: String in BalanceTable.PLANS:
		var zones: Array[Zone] = _zones()
		var left: Array[UnitData] = BalanceTable.place(zones, units, plan)
		var placed: int = 0
		for zone: Zone in zones:
			placed += zone.units.size()
		check(left.is_empty() and placed == units.size(), "%s: 모두 놓임" % plan)
	var spread: Array[Zone] = _zones()
	BalanceTable.place(spread, units, "성문 앞, 성벽에 고르게")
	check(spread.slice(0, 11).all(func(zone: Zone) -> bool: return zone.units == [RULES.ranged]), "원거리가 성벽 칸마다 한 명씩")
	check(spread[BalanceTable.GATE].units.size() == 7, "근접과 전사는 성문 앞")
	var mage: Array[Zone] = _zones()
	BalanceTable.place(mage, SampleBattle.ELITES, "성문 앞, 성벽에 고르게")
	check(mage[BalanceTable.GATE].units == [SampleBattle.ELITES[0]], "마법사는 성벽 위")
	var half: Array[Zone] = _zones()
	BalanceTable.place(half, units, "성문 앞과 왕의 건물 앞에 반씩")
	check(absi(half[BalanceTable.GATE].used_slots() - half[BalanceTable.KEEP].used_slots()) <= 4, "앞과 안에 비슷하게 나뉨")


func test_units_without_room_are_returned() -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame
	var units: Array[UnitData] = []
	for i: int in 25:
		units.append(RULES.melee)
	var left: Array[UnitData] = BalanceTable.place(_zones(), units, "왕의 건물 앞, 성벽에 고르게")
	check(left.size() == 5, "20자리를 넘은 유닛은 대기로 남음")


func test_same_seed_plays_the_same() -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame
	var plan: String = "성문 앞, 성벽에 고르게"
	var first: Dictionary = BalanceTable.play(_zones(), plan, RULES.enemies[0], 1, 2)
	check(first["cleared"] == 2 and first["seconds"].size() == 2, "정한 웨이브까지만 함")
	check(first == BalanceTable.play(_zones(), plan, RULES.enemies[0], 1, 2), "같은 seed면 같은 결과")


func test_report_judges_plans() -> void:
	check(BalanceTable.good_plans(["가", "나", "다"], [10.0, 8.0, 7.9], 0.8) == ["가", "나"], "가장 좋은 배치의 80% 이상만 통함")
	check(BalanceTable.good_plans(["가"], [0.0], 0.8).is_empty(), "하나도 못 막으면 통하는 배치가 아님")
	var jobs: Array[Dictionary] = []
	# "가"는 두 적 모두에게, "나"는 첫 번째 적에게만 통한다
	for row: Array in [["가", 0, 10], ["나", 0, 9], ["가", 1, 10], ["나", 1, 2]]:
		jobs.append({"plan": row[0], "kind": RULES.enemies[row[1]], "cleared": row[2], "seconds": [70.0]})
	var text: String = BalanceTable.report(jobs, 12, 0.8, Vector2(60.0, 90.0))
	check("[x] 해골: 통하는 배치 2가지" in text and "[ ] 골렘: 통하는 배치 1가지" in text, "적마다 통하는 배치를 셈")
	check("[ ] 모든 적에게 통하는 만능 배치: 가" in text, "만능 배치를 찾아냄")
	check("[x] 해골: 통하는 배치에서 웨이브 하나에 평균 70초" in text, "웨이브 시간을 목표와 비교함")
