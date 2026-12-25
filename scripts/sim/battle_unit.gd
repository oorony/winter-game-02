class_name BattleUnit
extends RefCounted
## 전투 중인 유닛 하나. 값만 들고 있고, 움직임과 공격은 BattleSim이 정한다.

## 전투 안에서 겹치지 않는 번호. 1부터 시작하고, 0은 "없음"으로 쓴다
var uid: int = 0
var data: UnitData
var is_enemy: bool = false
## 발끝 위치
var position: Vector2 = Vector2.ZERO
var hp: float = 0.0
## Combat.Status -> float
var status: Dictionary = {}

## 배치된 자리. 성문 앞 아군은 싸울 적이 없으면 여기로 돌아온다
var home: Vector2 = Vector2.ZERO
var on_wall: bool = false
## 배치된 구역. 성벽 위 근접은 이 안에서만 옆으로 움직인다
var zone_rect: Rect2 = Rect2()
## 싸우는 상대의 uid. 서로를 직접 가리키면 메모리에서 안 지워져서 번호로 기억한다
var target_uid: int = 0
## 기술마다 다시 쓰기까지 남은 시간 (data.skills와 같은 순서)
var cooldowns: Array[float] = []
## 가장 긴 기술 사거리
var reach: float = 0.0


func _init(unit_uid: int, unit_data: UnitData, enemy: bool, start: Vector2) -> void:
	uid = unit_uid
	data = unit_data
	is_enemy = enemy
	position = start
	home = start
	hp = unit_data.stats.max_hp
	for key: Combat.Status in Combat.Status.values():
		status[key] = 0.0
	for skill: SkillData in unit_data.skills:
		cooldowns.append(0.0)
		reach = maxf(reach, skill.attack_range)
