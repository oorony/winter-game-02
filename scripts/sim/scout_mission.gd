class_name ScoutMission
extends RefCounted
## 정찰 하나: 누구를, 며칠, 얼마나 위험하게 보내는지와 그 결과. 화면은 없고, 날은 DayJob이 센다.

enum Danger { LOW, HIGH }
## 보내기 전에 색으로 넌지시 알려줄 때 쓴다
enum Risk { SAFE, RISKY, DEADLY }

var squad: Array[UnitData]
var days: int
var danger: Danger
var rules: ScoutRules
## 유닛의 레벨을 알아낼 명단. 없으면 모두 레벨 1로 센다
var roster: Roster


func _init(new_rules: ScoutRules, new_squad: Array[UnitData], new_days: int, new_danger: Danger, new_roster: Roster = null) -> void:
	rules = new_rules
	roster = new_roster
	squad = new_squad.duplicate()
	days = new_days
	danger = new_danger


## 부대를 대기 목록에서 빼서 떠난다. 그동안은 배치할 수 없다.
## 기간이나 수가 맞지 않거나, 보낼 유닛이 목록에 모두 있지 않으면 아무것도 바꾸지 않고 false.
func leave(waiting: Array[UnitData]) -> bool:
	if squad.is_empty() or squad.size() > rules.max_squad or days < 1 or days > rules.max_days:
		return false
	var left: Array[UnitData] = waiting.duplicate()
	for unit: UnitData in squad:
		if unit not in left:
			return false
		left.erase(unit)
	waiting.assign(left)
	return true


func risk() -> Risk:
	var chance: float = death_chance()
	if chance < rules.safe_death:
		return Risk.SAFE
	return Risk.RISKY if chance < rules.risky_death else Risk.DEADLY


## 한 명이 하루에 죽을 확률
func daily_death_chance() -> float:
	return lerpf(rules.weak_death[danger], rules.strong_death[danger], _strength_rate())


## 다녀오는 동안 한 명이 죽을 확률. 오래 있을수록 높다
func death_chance() -> float:
	return 1.0 - pow(1.0 - daily_death_chance(), days)


## 돌아온 날에 한 번 부른다. enemies는 나올 수 있는 모든 적, locked는 아직 못 찾은 설계도.
## 살아남은 유닛은 부른 쪽이 대기 목록에 돌려놓는다. 같은 random_seed면 결과가 항상 같다.
func finish(wave: WaveData, enemies: Array[UnitData], locked: Array[ItemData], random_seed: int) -> ScoutReport:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = random_seed
	var report: ScoutReport = ScoutReport.new()
	report.survivors = squad.duplicate()
	for day: int in days:
		_spend_day(report, locked, rng)
	# 아무도 돌아오지 못하면 소식도 전리품도 아이템도 없다
	if report.is_wiped_out():
		return _lost(report)
	for unit: UnitData in report.dead:
		report.items.append_array(unit.items)
	_find_out(report, wave.kinds(), enemies, rng)
	return report


## 하루치. 위험과 전리품을 날마다 따로 정한다.
func _spend_day(report: ScoutReport, locked: Array[ItemData], rng: RandomNumberGenerator) -> void:
	for unit: UnitData in report.survivors.duplicate():
		if rng.randf() < daily_death_chance():
			report.survivors.erase(unit)
			report.dead.append(unit)
	report.gold += _count_lucky(rules.gold_max[danger], rules.gold_chance[danger], rng)
	report.wood += _count_lucky(rules.material_max[danger], rules.material_chance[danger], rng)
	report.stone += _count_lucky(rules.material_max[danger], rules.material_chance[danger], rng)
	if report.blueprint == null and rng.randf() < rules.blueprint_chance[danger] and not locked.is_empty():
		report.blueprint = _pick(locked, rng)


func _lost(report: ScoutReport) -> ScoutReport:
	var lost: ScoutReport = ScoutReport.new()
	lost.dead = report.dead
	return lost


## truths: 정말로 오는 적의 종류. 둘이면 유형은 하나만 말하고, 특징은 말하지 않은 쪽부터 번갈아 섞어 전한다. 섞였다고 알리지는 않는다.
func _find_out(report: ScoutReport, truths: Array[UnitData], enemies: Array[UnitData], rng: RandomNumberGenerator) -> void:
	var truth: UnitData = truths[0] if truths.size() == 1 else _pick(truths, rng)
	var others: Array[UnitData] = enemies.filter(func(enemy: UnitData) -> bool: return truths.all(func(real: UnitData) -> bool: return enemy.id != real.id))
	var type: ScoutReport.Finding = _finding(rng)
	type.enemy = _pick(others, rng) if _is_wrong(type.trust, rng) and not others.is_empty() else truth
	report.findings.append(type)

	var right: Array[EnemyTraits.Kind] = EnemyTraits.of(truth, rules.armored_from)
	# 섞여서 온 다른 유형에게만 있는 특징
	var hidden: Array[EnemyTraits.Kind] = []
	for enemy: UnitData in truths:
		for kind: EnemyTraits.Kind in EnemyTraits.of(enemy, rules.armored_from):
			if kind not in right and kind not in hidden:
				hidden.append(kind)
	# 틀린 소식은 다른 적의 특징에서 고른다. 있을 법한 이야기라야 헷갈린다
	var wrong: Array[EnemyTraits.Kind] = []
	for enemy: UnitData in others:
		for kind: EnemyTraits.Kind in EnemyTraits.of(enemy, rules.armored_from):
			if kind not in right and kind not in hidden and kind not in wrong:
				wrong.append(kind)
	for i: int in ceili(float(days) / rules.days_per_trait):
		var found: ScoutReport.Finding = _finding(rng)
		var is_wrong: bool = _is_wrong(found.trust, rng)
		var pool: Array[EnemyTraits.Kind] = wrong if is_wrong else right
		if not is_wrong and not hidden.is_empty() and (i % 2 == 0 or right.is_empty()):
			pool = hidden
		if pool.is_empty():
			continue
		found.enemy_trait = _pick(pool, rng)
		# 같은 소식을 두 번 전하지 않는다
		pool.erase(found.enemy_trait)
		report.findings.append(found)


## tries번 가운데 chance의 확률로 성공한 횟수
func _count_lucky(tries: int, chance: float, rng: RandomNumberGenerator) -> int:
	var lucky: int = 0
	for i: int in tries:
		lucky += int(rng.randf() < chance)
	return lucky


func _finding(rng: RandomNumberGenerator) -> ScoutReport.Finding:
	var finding: ScoutReport.Finding = ScoutReport.Finding.new()
	var score: float = rules.trust_of_danger[danger] + rules.trust_of_days * days / rules.max_days + rules.trust_of_strength * _strength_rate()
	score += rng.randf_range(-rules.trust_spread, rules.trust_spread)
	if score >= rules.sure_from:
		finding.trust = ScoutReport.Trust.SURE
	else:
		finding.trust = ScoutReport.Trust.MAYBE if score >= rules.maybe_from else ScoutReport.Trust.RUMOR
	return finding


func _is_wrong(trust: ScoutReport.Trust, rng: RandomNumberGenerator) -> bool:
	match trust:
		ScoutReport.Trust.MAYBE:
			return rng.randf() < rules.maybe_wrong
		ScoutReport.Trust.RUMOR:
			return rng.randf() < rules.rumor_wrong
	return false


## 그 위험도에 필요한 힘을 얼마나 채웠는지 (0~1)
func _strength_rate() -> float:
	var total: float = 0.0
	for unit: UnitData in squad:
		var soldier: Soldier = null if roster == null else roster.soldier_of(unit)
		var level: int = 1 if soldier == null else soldier.level
		total += (rules.elite_strength if unit.is_elite else rules.normal_strength) * (1.0 + rules.strength_per_level * (level - 1))
	return minf(total / rules.needed_strength[danger], 1.0)


func _pick(from: Array, rng: RandomNumberGenerator) -> Variant:
	return from[rng.randi_range(0, from.size() - 1)]
