class_name Stranger
extends RefCounted
## 새로 온 이주민 가운데 눈에 띄는 한 명. 정체와 서류에 보일 문장을 정한다. 고른 행동의 결과는 RunState가 일으킨다. 규칙은 docs/events.md 3번

## 평범한 사람, 첩자, 숨은 정예
enum Kind { PLAIN, SPY, ELITE }
## 문장의 묶음. VAGUE는 첩자와 정예가 함께 쓰고, MAGE는 정예가 마법사일 때 ELITE 대신 쓴다
enum Hint { PLAIN, VAGUE, SPY, ELITE, MAGE }
## 플레이어가 고르는 행동. 서류의 단추도 이 순서다
enum Action { JAIL, WORK, IGNORE }
## 자백한 첩자의 처벌. 서류의 단추도 이 순서다
enum Sentence { EXECUTE, EXILE }

var kind: Kind = Kind.PLAIN
## 함께 온 사람의 수
var group: int = 0
var hint: Hint = Hint.PLAIN
var words: String = ""
## 정예일 때만 있다
var elite: UnitData = null


## 무리마다 한 번 부른다. elites는 데려올 수 있는 정예. 알맞은 등급이 하나도 없으면 정예 대신 평범한 사람이 된다.
static func roll(rules: StrangerRules, new_group: int, elites: Array[UnitData], rng: RandomNumberGenerator) -> Stranger:
	var one: Stranger = Stranger.new()
	one.group = new_group
	var roll_kind: float = rng.randf()
	if roll_kind < rules.spy_chance:
		one.kind = Kind.SPY
	elif roll_kind < rules.spy_chance + rules.elite_chance:
		one.elite = _pick_elite(rules, elites, rng)
		one.kind = Kind.PLAIN if one.elite == null else Kind.ELITE
	one.hint = one._roll_hint(rules, rng)
	var lines: PackedStringArray = rules.hints[one.hint]
	one.words = lines[rng.randi_range(0, lines.size() - 1)]
	return one


func _roll_hint(rules: StrangerRules, rng: RandomNumberGenerator) -> Hint:
	if kind == Kind.PLAIN:
		return Hint.PLAIN
	var at: float = rng.randf()
	if at < rules.plain_hint:
		return Hint.PLAIN
	if at < rules.plain_hint + (rules.spy_vague_hint if kind == Kind.SPY else rules.elite_vague_hint):
		return Hint.VAGUE
	if kind == Kind.SPY:
		return Hint.SPY
	return Hint.MAGE if elite.is_mage() else Hint.ELITE


## 남아 있는 등급 가운데서 확률대로 등급을 고르고, 그 안에서 한 명을 고른다. 없으면 null.
static func _pick_elite(rules: StrangerRules, elites: Array[UnitData], rng: RandomNumberGenerator) -> UnitData:
	var by_grade: Dictionary[Combat.Grade, Array] = {}
	var total: float = 0.0
	for grade: Combat.Grade in rules.elite_grades:
		var same: Array[UnitData] = elites.filter(func(unit: UnitData) -> bool: return unit.grade == grade)
		if not same.is_empty():
			by_grade[grade] = same
			total += rules.elite_grades[grade]
	if by_grade.is_empty():
		return null
	var at: float = rng.randf() * total
	var picked: Array = by_grade.values().back()
	for grade: Combat.Grade in by_grade:
		at -= rules.elite_grades[grade]
		if at < 0.0:
			picked = by_grade[grade]
			break
	return picked[rng.randi_range(0, picked.size() - 1)]
