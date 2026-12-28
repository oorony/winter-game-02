extends TestCase
## 정찰 결과 계산 (이슈 #52). 규칙은 실제 숫자(data/scout.tres)를 여러 번 돌려 비교한다.

const RULES: ScoutRules = preload("res://data/scout.tres")
const RUN: RunRules = preload("res://data/run_rules.tres")
const MELEE: UnitData = preload("res://data/units/melee.tres")
const WARRIOR: UnitData = preload("res://data/units/warrior.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const SLIME: UnitData = preload("res://data/enemies/slime.tres")
const GOLEM: UnitData = preload("res://data/enemies/golem.tres")
const SWORD: ItemData = preload("res://data/items/sword.tres")
const ARMOR: ItemData = preload("res://data/items/armor.tres")
const LOW: ScoutMission.Danger = ScoutMission.Danger.LOW
const HIGH: ScoutMission.Danger = ScoutMission.Danger.HIGH
const RUNS: int = 400


func _traits(enemy: UnitData) -> Array[EnemyTraits.Kind]:
	return EnemyTraits.of(enemy, RULES.armored_from)


func _squad(normals: int, elites: int = 0) -> Array[UnitData]:
	var squad: Array[UnitData] = []
	for i: int in normals:
		squad.append(MELEE)
	for i: int in elites:
		squad.append(WARRIOR)
	return squad


func _mission(squad: Array[UnitData], days: int, danger: ScoutMission.Danger, rules: ScoutRules = RULES) -> ScoutMission:
	return ScoutMission.new(rules, squad, days, danger)


func _wave(enemy: UnitData) -> WaveData:
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy = enemy
	var wave: WaveData = WaveData.new()
	wave.entries = [entry]
	return wave


func _finish(mission: ScoutMission, random_seed: int, enemy: UnitData = SKELETON) -> ScoutReport:
	return mission.finish(_wave(enemy), [SKELETON, SLIME, GOLEM], [ARMOR], random_seed)


## 여러 번 보낸 평균: 죽은 수, 확실함의 비율, 금화, 재료
func _average(mission: ScoutMission) -> Dictionary[String, float]:
	var total: Dictionary[String, float] = {"dead": 0.0, "sure": 0.0, "gold": 0.0, "wood": 0.0, "stone": 0.0}
	for i: int in RUNS:
		var report: ScoutReport = _finish(mission, i)
		total["dead"] += float(report.dead.size()) / mission.squad.size() / RUNS
		total["gold"] += float(report.gold) / RUNS
		total["wood"] += float(report.wood) / RUNS
		total["stone"] += float(report.stone) / RUNS
		if not report.findings.is_empty() and report.findings[0].trust == ScoutReport.Trust.SURE:
			total["sure"] += 1.0 / RUNS
	return total


## 죽을 확률과 신뢰도를 정해 둔 규칙
func _fixed(death: float, trust: float) -> ScoutRules:
	var rules: ScoutRules = RULES.duplicate()
	rules.weak_death = [death, death]
	rules.strong_death = [death, death]
	rules.trust_of_danger = [trust, trust]
	rules.trust_of_days = 0.0
	rules.trust_of_strength = 0.0
	rules.trust_spread = 0.0
	return rules


func _text(report: ScoutReport) -> String:
	var parts: PackedStringArray = [str(report.dead.size()), str(report.gold), str(report.wood), str(report.stone), str(report.blueprint)]
	for finding: ScoutReport.Finding in report.findings:
		parts.append("%d %s %d" % [finding.trust, finding.enemy, finding.enemy_trait])
	return "|".join(parts)


func test_traits_come_from_enemy_data() -> void:
	check(EnemyTraits.Kind.WEAK_BLUNT in _traits(SKELETON) and EnemyTraits.Kind.TOUGH_PIERCE in _traits(SKELETON), "해골은 타격에 약하고 관통에 강함")
	check(EnemyTraits.Kind.WET in _traits(SLIME) and EnemyTraits.Kind.TOUGH_BLUNT in _traits(SLIME), "슬라임은 젖어 있고 타격에 강함")
	check(EnemyTraits.Kind.BRITTLE in _traits(GOLEM) and EnemyTraits.Kind.RUSHES_KEEP in _traits(GOLEM), "골렘은 금이 잘 가고 왕의 건물로 감")
	check(EnemyTraits.Kind.ARMORED in _traits(GOLEM) and EnemyTraits.Kind.ARMORED not in _traits(SKELETON), "갑옷이 단단한 적은 골렘뿐")
	for entry: WaveEntry in RUN.enemies:
		check(not _traits(entry.enemy).is_empty(), "%s: 알아낼 특징이 있음" % entry.enemy.display_name)


func test_squad_leaves_the_waiting_list() -> void:
	var waiting: Array[UnitData] = _squad(3, 1)
	check(_mission(_squad(2, 1), 3, LOW).leave(waiting) and waiting == [MELEE], "나간 유닛은 대기 목록에서 빠짐")
	check(not _mission(_squad(2), 3, LOW).leave(waiting) and waiting.size() == 1, "없는 유닛까지 보내려 하면 아무도 떠나지 않음")
	check(not _mission(_squad(0), 3, LOW).leave(waiting), "아무도 없이는 못 감")
	check(not _mission(_squad(1), 0, LOW).leave(waiting) and not _mission(_squad(1), RULES.max_days + 1, LOW).leave(waiting), "기간은 1일부터 6일까지")


func test_at_most_12_at_once() -> void:
	var waiting: Array[UnitData] = _squad(20, 1)
	check(RULES.max_squad == 12 and not _mission(_squad(13), 3, LOW).leave(waiting) and waiting.size() == 21, "13명은 아무도 떠나지 않음")
	check(not _mission(_squad(12, 1), 3, LOW).leave(waiting), "정예도 한 명으로 셈")
	check(_mission(_squad(11, 1), 3, LOW).leave(waiting) and waiting.size() == 9, "정예까지 12명은 떠남")


func test_same_seed_gives_same_report() -> void:
	var mission: ScoutMission = _mission(_squad(4, 1), 4, HIGH)
	var kinds: Dictionary[String, bool] = {}
	for i: int in 20:
		check(_text(_finish(mission, i)) == _text(_finish(mission, i)), "같은 시드는 같은 결과")
		kinds[_text(_finish(mission, i))] = true
	check(kinds.size() > 5, "시드가 다르면 결과도 달라짐")


func test_high_danger_kills_more_and_gives_more() -> void:
	var low: Dictionary[String, float] = _average(_mission(_squad(4), 4, LOW))
	var high: Dictionary[String, float] = _average(_mission(_squad(4), 4, HIGH))
	for key: String in low:
		check(high[key] > low[key], "위험도가 높으면 모두 커짐: %s" % key)


func test_days_and_strength_make_it_more_certain() -> void:
	var short: Dictionary[String, float] = _average(_mission(_squad(3), 3, LOW))
	var long: Dictionary[String, float] = _average(_mission(_squad(3), 6, LOW))
	check(long["sure"] > short["sure"] and long["gold"] > short["gold"] and long["wood"] > short["wood"] * 1.4 and long["stone"] > short["stone"] * 1.4, "오래 다녀올수록 믿을 만하고 많이 얻음")
	check(long["dead"] > short["dead"] * 1.5, "오래 있을수록 많이 죽음")
	check(_average(_mission(_squad(1), 6, LOW))["sure"] < long["sure"], "여럿이 갈수록 믿을 만함")
	check(_finish(_mission(_squad(3), 6, LOW, _fixed(0.0, 1.0)), 1).findings.size() > _finish(_mission(_squad(3), 1, LOW, _fixed(0.0, 1.0)), 1).findings.size(), "오래 다녀올수록 특징을 많이 알아냄")


func test_high_danger_needs_an_elite() -> void:
	check(_mission(_squad(3), 3, LOW).risk() == ScoutMission.Risk.SAFE, "낮은 위험도는 일반 유닛 몇 명이면 안전함")
	check(_mission(_squad(3), 3, HIGH).risk() == ScoutMission.Risk.DEADLY, "높은 위험도에 일반 유닛만 보내면 매우 위험함")
	check(_mission(_squad(3, 1), 3, HIGH).risk() == ScoutMission.Risk.RISKY, "정예가 함께 가면 나아지지만 여전히 위험함")


func test_each_day_is_a_new_risk() -> void:
	var day: ScoutMission = _mission(_squad(3), 1, LOW, _fixed(0.5, 1.0))
	var two: ScoutMission = _mission(_squad(3), 2, LOW, _fixed(0.5, 1.0))
	check(is_equal_approx(day.death_chance(), 0.5) and is_equal_approx(two.death_chance(), 0.75), "하루마다 반이 죽으면 이틀에는 4분의 3")
	check(absf(_average(two)["dead"] - two.death_chance()) < 0.05, "보여 준 확률만큼 죽음")
	check(_mission(_squad(3), 6, LOW).risk() == ScoutMission.Risk.RISKY, "안전하던 부대도 오래 있으면 위험해짐")


func test_only_sure_news_is_always_right() -> void:
	var wrong: Dictionary[float, int] = {1.0: 0, 0.5: 0, 0.0: 0}
	for trust: float in wrong:
		var mission: ScoutMission = _mission(_squad(3), 6, LOW, _fixed(0.0, trust))
		for i: int in RUNS:
			for finding: ScoutReport.Finding in _finish(mission, i).findings:
				var right: bool = finding.enemy == SKELETON if finding.enemy != null else finding.enemy_trait in _traits(SKELETON)
				wrong[trust] += 0 if right else 1
	check(wrong[1.0] == 0, "확실함은 틀리지 않음")
	check(wrong[0.5] > 0 and wrong[0.0] > wrong[0.5], "소문이 아마도보다 자주 틀림")


func test_never_repeats_the_same_news() -> void:
	var mission: ScoutMission = _mission(_squad(3), 6, LOW, _fixed(0.0, 0.0))
	var repeated: bool = false
	for i: int in RUNS:
		var seen: Array[EnemyTraits.Kind] = []
		for finding: ScoutReport.Finding in _finish(mission, i).findings.slice(1):
			repeated = repeated or finding.enemy_trait in seen
			seen.append(finding.enemy_trait)
	check(not repeated, "같은 특징을 두 번 알려주지 않음")


func test_items_are_lost_only_when_all_die() -> void:
	var squad: Array[UnitData] = [WARRIOR.with_item(SWORD), WARRIOR.with_item(SWORD)]
	var gone: ScoutReport = _finish(_mission(squad, 6, HIGH, _fixed(1.0, 1.0)), 1)
	check(gone.is_wiped_out() and gone.dead.size() == 2 and gone.items.is_empty(), "모두 죽으면 아이템도 잃음")
	check(gone.findings.is_empty() and gone.gold == 0 and gone.wood == 0 and gone.stone == 0 and gone.blueprint == null, "소식과 전리품도 없음")
	var half: ScoutMission = _mission(squad, 6, HIGH, _fixed(0.5, 1.0))
	var checked: bool = false
	for i: int in 50:
		var report: ScoutReport = _finish(half, i)
		if report.dead.size() == 1:
			checked = true
			check(report.items == [SWORD] and report.survivors[0].items == [SWORD], "한 명이라도 돌아오면 죽은 유닛의 아이템도 가져옴")
	check(checked, "한 명만 죽은 경우가 있었음")


func test_loot_stays_in_range() -> void:
	for danger: ScoutMission.Danger in [LOW, HIGH]:
		var gold: Dictionary[int, bool] = {}
		var material: Dictionary[int, bool] = {}
		for i: int in RUNS:
			var report: ScoutReport = _finish(_mission(_squad(8, 1), 6, danger), i)
			check(report.blueprint == null, "버전 2에서는 설계도를 찾지 않음")
			if not report.is_wiped_out():
				gold[report.gold] = true
				material[report.wood] = true
				material[report.stone] = true
		check(gold.size() > 2 and gold.keys().max() <= RULES.gold_max[danger] * 6, "금화는 날마다 따로 정해 더해서, 하루치의 6배까지")
		check(material.size() > 1 and material.keys().max() <= RULES.material_max[danger] * 6, "나무와 돌도 조금 얻음")
	var rules: ScoutRules = _fixed(0.0, 1.0)
	rules.gold_chance = [1.0, 1.0]
	check(_finish(_mission(_squad(1), 1, HIGH, rules), 1).gold == 2 and _finish(_mission(_squad(1), 4, HIGH, rules), 1).gold == 8, "하루마다 2씩이면 나흘에 8")


func test_blueprint_only_from_locked_items() -> void:
	var rules: ScoutRules = RULES.duplicate()
	rules.blueprint_chance = [0.5, 0.5]
	var mission: ScoutMission = _mission(_squad(5, 1), 6, HIGH, rules)
	var found: int = 0
	for i: int in 50:
		found += 1 if _finish(mission, i).blueprint == ARMOR else 0
		check(mission.finish(_wave(GOLEM), [GOLEM], [], i).blueprint == null, "남은 설계도가 없으면 찾지 않음")
	check(found > 0, "잠긴 설계도를 찾음")


func test_works_with_a_real_wave() -> void:
	var state: RunState = RunState.new(RUN, 500.0, 3)
	state.wave_number = RUN.boss_every
	state.begin_prep()
	var enemies: Array[UnitData] = []
	for entry: WaveEntry in RUN.enemies:
		enemies.append(entry.enemy)
	var report: ScoutReport = _mission(_squad(3), 6, LOW, _fixed(0.0, 1.0)).finish(state.wave, enemies, [], 1)
	check(report.findings[0].enemy.id == state.wave.entries[0].enemy.id, "강해진 복사본이 나오는 웨이브에서도 유형이 맞음")
	# 틀린 소문이라도, 강해진 자기 자신을 다른 적으로 여겨 고르면 안 된다
	var rules: ScoutRules = _fixed(0.0, 0.0)
	rules.rumor_wrong = 1.0
	for i: int in 20:
		report = _mission(_squad(3), 6, LOW, rules).finish(state.wave, enemies, [], i)
		check(report.findings[0].enemy.id != state.wave.entries[0].enemy.id, "틀린 소문은 정말로 다른 적을 말함")
