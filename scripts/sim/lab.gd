class_name Lab
extends RefCounted
## 연구소에서 마법사가 알아서 자라는 것을 계산한다. 화면은 없다. 다 지었는지와 누가 쉬고 있는지는 부르는 쪽이 본다. 규칙은 docs/lab.md

var rules: LabRules
var _training: TrainingRules
var _roster: Roster


func _init(new_rules: LabRules, training: TrainingRules, roster: Roster) -> void:
	rules = new_rules
	_training = training
	_roster = roster


## 살아 있는 모든 마법사. 레벨이 높은 순서
func mages() -> Array[Soldier]:
	var found: Array[Soldier] = _roster.all().filter(func(soldier: Soldier) -> bool: return soldier.unit.is_mage())
	found.sort_custom(func(a: Soldier, b: Soldier) -> bool: return a.level > b.level)
	return found


## 하루 연구로 얻는 경험치. 훈련처럼 레벨이 높을수록 적게 얻는다
func exp_of(soldier: Soldier) -> float:
	return _training.exp_for(soldier.level) * rules.study_share


## 하루 연구한다. 레벨이 오른 마법사를 돌려준다.
func study(students: Array[Soldier]) -> Array[Soldier]:
	return students.filter(func(soldier: Soldier) -> bool: return _roster.gain(soldier.unit, exp_of(soldier)) > 0)
