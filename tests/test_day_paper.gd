extends TestCase
## 하루 보고 서류 (이슈 #119). 기준은 planning.md 3번

const GROWTH: GrowthRules = preload("res://data/growth.tres")
const TRAINING: TrainingRules = preload("res://data/training.tres")
const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const SLASHER: UnitData = preload("res://data/units/slasher.tres")


func _result(levels: int, hp_lost: float) -> TrainingGround.Result:
	var result: TrainingGround.Result = TrainingGround.Result.new()
	result.levels = levels
	result.hp_lost = hp_lost
	return result


func test_verdict() -> void:
	check(DayPaper.verdict([_result(1, 0.0), _result(0, 0.0)]) == "훈련이 아주 잘 되었습니다", "레벨이 오르고 다친 유닛이 없음")
	check(DayPaper.verdict([_result(1, 5.0), _result(0, 5.0)]) == "훈련이 좋지 않게 흘러갔습니다", "다친 유닛이 더 많음")
	for results: Array[TrainingGround.Result] in [[_result(0, 0.0)] as Array[TrainingGround.Result], [_result(1, 5.0)] as Array[TrainingGround.Result]]:
		check(DayPaper.verdict(results) == "훈련이 무난하게 끝났습니다", "그 밖의 날")
	check(DayPaper.verdict([]).is_empty(), "훈련하지 않은 날은 없음")


func test_lines_match_what_really_changed() -> void:
	var rules: TrainingRules = TRAINING.duplicate()
	rules.hurt_chance = 1.0
	rules.train_exp = 1000.0
	var village: Village = Village.new(VILLAGE)
	var ground: TrainingGround = TrainingGround.new(rules, Roster.new(GROWTH, 1), village, 1)
	var soldier: Soldier = ground.roster.recruit(SLASHER)
	var before: Dictionary[StringName, float] = {&"max_hp": soldier.unit.stats.max_hp, &"ad": soldier.unit.stats.ad}
	ground.train(soldier.unit)
	ground.recruit(SLASHER)
	var results: Array[TrainingGround.Result] = ground.end_day()
	var lines: Array = results.map(DayPaper.line_of)
	check(lines.size() == 2 and lines.any(func(line: String) -> bool: return "새로 병사가 됨" in line), "훈련한 수만큼, 새 병사도 나옴")
	var line: String = lines.filter(func(text: String) -> bool: return "경험치" in text)[0]
	check("Lv 1 → %d" % soldier.level in line and soldier.level > 1, "오른 레벨")
	for stat: StringName in before:
		var gain: float = soldier.unit.stats.get(stat) - before[stat]
		check(gain <= 0.0 or "%s +%s" % [DayPaper.STAT_NAMES[stat], UnitInfo._number(gain)] in line, "%s: 실제로 오른 만큼 적힘" % stat)
	check("다쳐서 체력 -" in line, "줄어든 체력")


func test_paper_shows_food_and_people() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	await tree.process_frame
	var paper: DayPaper = (load("res://ui/day_paper.tscn") as PackedScene).instantiate()
	tree.root.add_child(paper)
	paper.write([], [100, 91], [30, 31], ["세금: 금화 +1"])
	check(paper.has_report and paper.village_label.text == "식량 100 → 91 (-9)\n인구 30 → 31 (+1)\n세금: 금화 +1", "식량과 인구가 얼마나 변했는지 적음")
	check(not paper.verdict_label.visible, "훈련하지 않은 날은 한 줄 평이 없음")
	paper.queue_free()
