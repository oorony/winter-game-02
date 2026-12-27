extends TestCase
## 정찰 보내기와 보고 화면 (이슈 #53)

const MELEE: UnitData = preload("res://data/units/melee.tres")
const WARRIOR: UnitData = preload("res://data/units/warrior.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const SWORD: ItemData = preload("res://data/items/sword.tres")
const ARMOR: ItemData = preload("res://data/items/armor.tres")


func _many(count: int) -> Array:
	var units: Array = []
	units.resize(count)
	units.fill(MELEE)
	return units


func _open_desk(days_left: int) -> ScoutDesk:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var desk: ScoutDesk = (load("res://ui/scout_desk.tscn") as PackedScene).instantiate()
	tree.root.add_child(desk)
	desk.open([_many(6), [WARRIOR]], days_left)
	return desk


func test_sends_what_was_chosen() -> void:
	var desk: ScoutDesk = await _open_desk(7)
	var sent: Array[ScoutMission] = []
	desk.mission_sent.connect(func(mission: ScoutMission) -> void: sent.append(mission))
	check(desk.send_button.disabled, "아무도 고르지 않으면 못 보냄")
	desk.choose(0, 2)
	desk.choose(1, 9)
	desk.more_days_button.pressed.emit()
	desk.high_button.pressed.emit()
	desk.send_button.pressed.emit()
	check(sent.size() == 1 and sent[0].squad == [MELEE, MELEE, WARRIOR], "고른 유닛만, 가진 수까지만 보냄")
	check(sent[0].days == 4 and sent[0].danger == ScoutMission.Danger.HIGH, "고른 기간과 위험도")
	desk.open([_many(6)], 7)
	check(desk.mission().squad.is_empty() and desk.mission().danger == ScoutMission.Danger.LOW, "다시 열면 처음부터 고름")
	desk.queue_free()


func test_buttons_change_the_count() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var desk: ScoutDesk = await _open_desk(7)
	for i: int in 2:
		(desk.unit_list.get_child(0).get_child(3) as Button).pressed.emit()
		await tree.process_frame
	check(desk.mission().squad.size() == 2 and (desk.unit_list.get_child(0).get_child(2) as Label).text == "2 / 6", "+를 누른 만큼 늘어남")
	(desk.unit_list.get_child(0).get_child(1) as Button).pressed.emit()
	await tree.process_frame
	check(desk.mission().squad.size() == 1 and desk.unit_list.get_child_count() == 2, "-를 누르면 줄어듦")
	desk.queue_free()


func test_comes_back_a_day_before_the_wave() -> void:
	var desk: ScoutDesk = await _open_desk(3)
	desk.choose(0, 1)
	for i: int in 5:
		desk.more_days_button.pressed.emit()
	check(desk.mission().days == 2 and desk.more_days_button.disabled, "웨이브 전에 돌아올 수 있는 기간까지만")
	desk.open([_many(6)], 1)
	desk.choose(0, 1)
	check(desk.send_button.disabled, "마지막 날에는 못 보냄")
	desk.open([_many(6)], 99)
	for i: int in 9:
		desk.more_days_button.pressed.emit()
	check(desk.mission().days == desk.rules.max_days, "가장 긴 기간을 넘지 않음")
	desk.queue_free()


func test_risk_is_shown_without_numbers() -> void:
	var desk: ScoutDesk = await _open_desk(7)
	desk.choose(0, 3)
	var safe: Color = desk.risk_label.modulate
	desk.high_button.pressed.emit()
	check(desk.risk_label.modulate != safe, "위험하면 색이 달라짐")
	for word: String in ScoutDesk.RISK_WORDS.values():
		check(not RegEx.create_from_string("[0-9%]").search(word), "숫자를 알려주지 않음")
	desk.queue_free()


func test_report_in_words() -> void:
	var report: ScoutReport = ScoutReport.new()
	var type: ScoutReport.Finding = ScoutReport.Finding.new()
	type.trust = ScoutReport.Trust.SURE
	type.enemy = SKELETON
	var weak: ScoutReport.Finding = ScoutReport.Finding.new()
	weak.trust = ScoutReport.Trust.RUMOR
	weak.enemy_trait = EnemyTraits.Kind.WEAK_BLUNT
	report.findings = [type, weak]
	report.survivors = [MELEE, MELEE]
	report.dead = [WARRIOR]
	report.gold = 15
	report.blueprint = ARMOR
	report.items = [SWORD]
	check(ScoutPaper.news(report) == "[확실함] 이번에 오는 적은 해골\n[소문] 둔기에 약하다", "믿을 만한 정도와 소식")
	check(ScoutPaper.result(report) == "돌아온 유닛: 근접병 2\n잃은 유닛: 전사 1\n얻은 것: 금화 15, 나무갑옷 설계도\n되찾은 장비: 나무칼", "잃은 것과 얻은 것")
	for kind: EnemyTraits.Kind in EnemyTraits.Kind.values():
		check(ScoutPaper.TRAITS.has(kind), "특징 %d번의 문장이 있음" % kind)


func test_report_when_nobody_returns() -> void:
	var report: ScoutReport = ScoutReport.new()
	report.dead = [MELEE]
	check(ScoutPaper.news(report).begins_with("아무도 돌아오지 않았다"), "소식이 없다고 알림")
	check(ScoutPaper.result(report) == "돌아온 유닛: 없음\n잃은 유닛: 근접병 1\n얻은 것: 없음", "잃은 유닛은 보임")


func test_bar_shows_how_dangerous() -> void:
	var desk: ScoutDesk = await _open_desk(7)
	check(desk.risk_bar.value == 0.0 and desk.risk_bar.show_percentage, "아무도 고르지 않으면 비어 있고, 숫자도 보여줌")
	desk.high_button.pressed.emit()
	desk.choose(0, 1)
	var alone: float = desk.risk_bar.value
	desk.choose(0, 5)
	check(alone > desk.risk_bar.value and desk.risk_bar.value > 0.0, "여럿이 가면 막대가 줄어듦")
	desk.queue_free()


func test_news_from_many_reports() -> void:
	var reports: Array[ScoutReport] = []
	for i: int in 2:
		var finding: ScoutReport.Finding = ScoutReport.Finding.new()
		finding.trust = ScoutReport.Trust.SURE
		finding.enemy = SKELETON
		var report: ScoutReport = ScoutReport.new()
		report.survivors = [MELEE]
		report.findings = [finding]
		reports.append(report)
	reports.append(ScoutReport.new())
	check(ScoutPaper.all_news(reports) == "[확실함] 이번에 오는 적은 해골", "같은 소식은 한 번만, 돌아오지 못한 부대는 빼고")


func test_cannot_choose_more_than_the_limit() -> void:
	var desk: ScoutDesk = await _open_desk(7)
	desk.open([_many(30), [WARRIOR]], 7)
	desk.choose(1, 1)
	desk.choose(0, 30)
	check(desk.mission().squad.size() == 12 and "12 / 12명" in desk.send_button.text, "모두 더해 12명까지만 고름")
	for i: int in 2:
		check((desk.unit_list.get_child(i).get_child(3) as Button).disabled, "가득 차면 +를 누를 수 없음")
	desk.choose(0, 3)
	check(desk.mission().squad.size() == 4 and not (desk.unit_list.get_child(0).get_child(3) as Button).disabled, "줄이면 다시 고를 수 있음")
	desk.queue_free()
