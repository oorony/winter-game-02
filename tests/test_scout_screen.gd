extends TestCase
## 정찰 보내기와 보고 화면 (이슈 #53)

const MELEE: UnitData = preload("res://data/units/melee.tres")
const WARRIOR: UnitData = preload("res://data/units/warrior.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const SWORD: ItemData = preload("res://data/items/sword.tres")
const ARMOR: ItemData = preload("res://data/items/armor.tres")


var _roster: Roster
var _soldiers: Array[UnitData] = []
var _elite: UnitData


## 병사 count명과 정예 한 명
func _units(count: int) -> Array[UnitData]:
	_roster = Roster.new(load("res://data/growth.tres"), 1)
	_soldiers.clear()
	for i: int in count:
		_soldiers.append(_roster.recruit(MELEE).unit)
	_elite = _roster.add(WARRIOR, 1).unit
	return ([_elite] as Array[UnitData]) + _soldiers


func _open_desk(days_left: int, count: int = 6) -> ScoutDesk:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var desk: ScoutDesk = (load("res://ui/scout_desk.tscn") as PackedScene).instantiate()
	tree.root.add_child(desk)
	desk.open(_units(count), _roster, days_left)
	return desk


func _press(card: Node) -> void:
	(card as TrainingCard).pressed.emit()
	await (Engine.get_main_loop() as SceneTree).process_frame


func test_sends_what_was_chosen() -> void:
	var desk: ScoutDesk = await _open_desk(7)
	var sent: Array[ScoutMission] = []
	desk.mission_sent.connect(func(mission: ScoutMission) -> void: sent.append(mission))
	check(desk.send_button.disabled, "아무도 고르지 않으면 못 보냄")
	desk.toggle(_soldiers[0])
	desk.toggle(_elite)
	desk.toggle(SKELETON)
	desk.more_days_button.pressed.emit()
	desk.high_button.pressed.emit()
	desk.send_button.pressed.emit()
	check(sent.size() == 1 and sent[0].squad == [_soldiers[0], _elite], "고른 유닛만 보냄")
	check(sent[0].days == 4 and sent[0].danger == ScoutMission.Danger.HIGH, "고른 기간과 위험도")
	desk.open(_units(6), _roster, 7)
	check(desk.mission().squad.is_empty() and desk.mission().danger == ScoutMission.Danger.LOW, "다시 열면 처음부터 고름")
	desk.queue_free()


func test_cards_go_up_and_down() -> void:
	var desk: ScoutDesk = await _open_desk(7)
	_roster.soldier_of(_soldiers[0]).level = 5
	desk._refresh()
	check(desk.cards.get_child_count() == 7 and desk.squad_slots.get_child_count() == desk.rules.max_squad and (desk.cards.get_child(1) as TrainingCard).note == "Lv 5", "유닛마다 레벨이 보이고 위에 빈 자리가 있음")
	await _press(desk.cards.get_child(1))
	check(desk.mission().squad == [_soldiers[0]] and desk.cards.get_child_count() == 6 and (desk.squad_slots.get_child(0) as TrainingCard).unit == _soldiers[0] and "1 / 12" in desk.squad_label.text, "카드를 누르면 정찰대로 올라감")
	await _press(desk.squad_slots.get_child(0))
	check(desk.mission().squad.is_empty() and desk.cards.get_child_count() == 7, "정찰대를 누르면 돌아옴")
	desk.queue_free()


func test_comes_back_a_day_before_the_wave() -> void:
	var desk: ScoutDesk = await _open_desk(3)
	desk.toggle(_soldiers[0])
	for i: int in 5:
		desk.more_days_button.pressed.emit()
	check(desk.mission().days == 2 and desk.more_days_button.disabled, "웨이브 전에 돌아올 수 있는 기간까지만")
	desk.open(_units(6), _roster, 1)
	desk.toggle(_soldiers[0])
	check(desk.send_button.disabled, "마지막 날에는 못 보냄")
	desk.open(_units(6), _roster, 99)
	for i: int in 9:
		desk.more_days_button.pressed.emit()
	check(desk.mission().days == desk.rules.max_days, "가장 긴 기간을 넘지 않음")
	desk.queue_free()


func test_risk_is_shown_without_numbers() -> void:
	var desk: ScoutDesk = await _open_desk(7)
	for i: int in 3:
		desk.toggle(_soldiers[i])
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
	desk.toggle(_soldiers[0])
	var alone: float = desk.risk_bar.value
	for i: int in 4:
		desk.toggle(_soldiers[i + 1])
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
	var desk: ScoutDesk = await _open_desk(7, 30)
	for unit: UnitData in _soldiers:
		desk.toggle(unit)
	check(desk.mission().squad.size() == 12 and "12 / 12명" in desk.squad_label.text, "12명까지만 고름")
	check(desk.cards.get_children().all(func(card: TrainingCard) -> bool: return card.disabled), "가득 차면 카드를 누를 수 없음")
	desk.toggle(_soldiers[0])
	check(desk.mission().squad.size() == 11 and not (desk.cards.get_child(0) as TrainingCard).disabled, "빼면 다시 고를 수 있음")
	desk.queue_free()


func test_high_level_lowers_the_risk() -> void:
	var desk: ScoutDesk = await _open_desk(7)
	desk.toggle(_soldiers[0])
	var low: float = desk.risk_bar.value
	desk.high_button.pressed.emit()
	var high: float = desk.risk_bar.value
	_roster.soldier_of(_soldiers[0]).level = 5
	desk._refresh()
	check(desk.risk_bar.value < high, "레벨이 높으면 덜 죽음")
	check_near(desk.mission()._strength_rate(), 2.0 / desk.rules.needed_strength[1], 0.001, "레벨 5는 레벨 1 두 명 몫")
	var high_now: float = desk.risk_bar.value
	desk.low_button.pressed.emit()
	check(desk.risk_bar.value < low and desk.risk_bar.value < high_now, "같은 유닛도 깊숙이 가면 더 위험함")
	desk.queue_free()
