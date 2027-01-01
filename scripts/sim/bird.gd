class_name Bird
extends RefCounted
## 주인이 날려 보낸 새 한 마리. 땅에 비친 자리만 계산하고, 높이는 화면이 그린다. 화면은 이 값을 읽기만 한다.

## 솟구치기, 꼭대기에서 고르기, 내리꽂기, 맞힌 자리, 다시 오르기, 지나가며 오르기, 돌아오기, 끝남
enum Phase { CLIMB, HOVER, DIVE, HIT, RISE, PASS, HOME, DONE }

## 맞힌 뒤에 지나가는 거리 (px)
const BEYOND: float = 96.0

var owner: BattleUnit
var skill: SkillData
var phase: Phase = Phase.CLIMB
## 지금 하는 일의 길이와 남은 시간 (초)
var length: float
var left: float
## 날아오른 뒤 흐른 시간과, 지금 하는 일을 시작한 때 (초)
var age: float = 0.0
var began: float = 0.0
## 지금 하는 일의 시작과 끝 (땅의 자리)
var from: Vector2
var goal: Vector2
## 꼭대기에서 바로 돌아오는 길인지. 아니면 지나가며 오른 중간 높이에서 온다
var is_from_top: bool = false
var target: BattleUnit
## 맞힌 뒤에 지나가서 닿을 자리
var pass_spot: Vector2
## 날려 보낼 때 정해진 피해의 배율과, 내리꽂을 때마다 줄어드는 배율
var power: float
var rate: float = 1.0
## 지금까지 맞힌 수
var dives: int = 0


func _init(new_owner: BattleUnit, new_skill: SkillData, new_power: float) -> void:
	owner = new_owner
	skill = new_skill
	power = new_power
	goal = owner.position
	start(Phase.CLIMB, goal)


func start(new_phase: Phase, new_goal: Vector2) -> void:
	phase = new_phase
	from = goal
	goal = new_goal
	length = _time_of(new_phase)
	left = length
	began = age


## 시간이 흐른다. 하던 일이 끝났으면 true. 노린 적과 주인은 움직이므로 끝나는 자리도 따라간다
func fly(seconds: float) -> bool:
	if phase == Phase.DIVE and target.hp > 0.0:
		goal = target.position
	elif phase == Phase.HOME:
		goal = owner.position
	left -= seconds
	age += seconds
	return left <= 0.0001


## 맞힌 뒤에 날아온 쪽으로 계속 지나가서 닿는 자리
func beyond() -> Vector2:
	var way: Vector2 = from.direction_to(goal)
	if way.is_zero_approx():
		way = Vector2.RIGHT
	return Vector2(clampf(goal.x + way.x * BEYOND, 0.0, Field.SIZE.x), maxf(goal.y + way.y * BEYOND, 0.0))


func _time_of(of_phase: Phase) -> float:
	var times: BirdData = skill.bird
	match of_phase:
		Phase.CLIMB:
			return times.climb_time
		Phase.HOVER:
			return times.hover_time
		Phase.DIVE:
			return times.dive_time
		Phase.HIT:
			return times.hit_time
		Phase.RISE:
			return times.rise_time
		Phase.PASS:
			return times.pass_time
		Phase.HOME:
			return times.home_time
	return 0.0
