class_name BattleUnit
extends RefCounted
## 전투 중인 유닛 하나. 화면은 이 값을 읽기만 한다.

## 전투 안에서 겹치지 않는 번호
var uid: int
var data: UnitData
var is_enemy: bool
## 발끝 위치
var position: Vector2
var hp: float
## Combat.Status -> float
var status: Dictionary = {}

## 배치된 자리. 할 일이 없으면 여기로 돌아온다
var home: Vector2
## 성벽 위 유닛은 자리를 떠나지 않는다
var on_wall: bool = false
## data.skills와 같은 순서로, 다시 쓰기까지 남은 시간 (초)
var cooldowns: Array[float] = []


func _init(new_uid: int, unit_data: UnitData, enemy: bool, start: Vector2) -> void:
	uid = new_uid
	data = unit_data
	is_enemy = enemy
	position = start
	home = start
	hp = unit_data.stats.max_hp
	cooldowns.resize(unit_data.skills.size())
	cooldowns.fill(0.0)


## 가장 먼 기술의 사거리
func reach() -> float:
	var longest: float = 0.0
	for skill: SkillData in data.skills:
		longest = maxf(longest, skill.attack_range)
	return longest


func cool_down(seconds: float) -> void:
	for i: int in cooldowns.size():
		cooldowns[i] = maxf(cooldowns[i] - seconds, 0.0)


## 지금 이 거리에서 쓸 수 있는 첫 번째 기술을 쓴다. 없으면 null.
func use_skill(distance: float) -> SkillData:
	for i: int in cooldowns.size():
		var skill: SkillData = data.skills[i]
		if is_zero_approx(cooldowns[i]) and distance <= skill.attack_range:
			cooldowns[i] = skill.cooldown
			return skill
	return null
