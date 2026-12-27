class_name Crafter
extends RefCounted
## 건설소나 대장간의 한 명. 건설 기술과 대장 기술이 따로 오른다.

enum Skill { BUILD, SMITH }

var rules: CraftRules
## 일하는 정예. 인구에서 온 사람이면 null
var unit: UnitData
## 앉은 곳. BUILD는 건설소, SMITH는 대장간. 쉬는 기술자는 마지막으로 앉았던 곳
var place: Skill
## 첫 일을 시작해 기술자가 됐는지. 인구에서 온 사람만 쓰고, 그 전까지는 일반 인구다
var is_trained: bool = false
## 하고 있는 일의 이름. 쉬고 있으면 비어 있다
var doing: String = ""
var _levels: Dictionary[Skill, int] = {}
var _exp: Dictionary[Skill, float] = {}


func _init(new_rules: CraftRules, new_place: Skill, new_unit: UnitData = null) -> void:
	rules = new_rules
	place = new_place
	unit = new_unit


func level(skill: Skill) -> int:
	return _levels.get(skill, 1)


## 다음 레벨까지 모은 경험치. 필요한 양은 rules.exp_for(level(skill))
func experience(skill: Skill) -> float:
	return _exp.get(skill, 0.0)


func is_busy() -> bool:
	return not doing.is_empty()


## 자리에 앉았지만 아직 일반 인구인 사람. 경고 없이 되돌릴 수 있다
func is_helper() -> bool:
	return unit == null and not is_trained


## 경험치를 얻고, 오른 레벨 수를 돌려준다.
func gain(skill: Skill, amount: float) -> int:
	var before: int = level(skill)
	var total: float = experience(skill) + amount
	var now: int = before
	while total >= rules.exp_for(now):
		total -= rules.exp_for(now)
		now += 1
	_levels[skill] = now
	_exp[skill] = total
	return now - before
