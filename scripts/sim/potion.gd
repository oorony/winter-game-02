class_name Potion
extends RefCounted
## 아군에게 던진 물약 하나. 사람이 아니라 땅의 한 자리로 날아가서 터진다. 화면은 이 값을 읽기만 한다.

var thrower: BattleUnit
var skill: SkillData
## 던진 자리와 터질 자리
var start: Vector2
var goal: Vector2
## 터질 자리가 땅인지 성벽 위인지. 같은 곳에 있는 아군만 맞는다
var place: Combat.Place
## 지금 있는 자리. 발끝 높이이고, 솟는 높이는 화면이 그린다
var position: Vector2


func _init(from: BattleUnit, to: BattleUnit, new_skill: SkillData) -> void:
	thrower = from
	skill = new_skill
	start = from.position
	goal = to.position
	place = to.place
	position = start


## 터질 자리로 간다. 이번에 닿았으면 true.
func fly(seconds: float) -> bool:
	position = position.move_toward(goal, skill.flight_speed * seconds)
	return position == goal
