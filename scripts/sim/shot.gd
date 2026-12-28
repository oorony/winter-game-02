class_name Shot
extends RefCounted
## 날아가고 있는 화살이나 마법 하나. 화면은 이 값을 읽기만 한다.

var shooter: BattleUnit
var target: BattleUnit
var skill: SkillData
## 지금 있는 자리. 쏜 유닛의 발끝에서 상대의 발끝으로 간다
var position: Vector2
## 쏠 때 정해진 피해의 배율. 날아가는 동안 쏜 유닛의 사기나 옆의 유닛이 바뀌어도 그대로다
var power: float


func _init(from: BattleUnit, to: BattleUnit, new_skill: SkillData, new_power: float) -> void:
	shooter = from
	target = to
	skill = new_skill
	power = new_power
	position = from.position


## 상대 쪽으로 간다. 이번에 상대의 몸에 닿았으면 true.
func fly(seconds: float) -> bool:
	position = position.move_toward(target.position, skill.flight_speed * seconds)
	return position.distance_to(target.position) <= target.data.body_radius
