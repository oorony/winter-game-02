class_name BattleUnit
extends RefCounted
## 전투 중인 유닛 하나. 화면은 이 값을 읽기만 한다.

## 하고 있는 특별 행동: 없음, 돌진하려고 멈춤, 돌진, 뛰기, 물러나기
enum Move { NONE, READY, CHARGE, LEAP, WITHDRAW }

## 전투 안에서 겹치지 않는 번호
var uid: int
var data: UnitData
var is_enemy: bool
## 방어시설이면 그 시설. 유닛이면 null. 전투는 이것을 읽기만 하고, 남은 체력은 전투가 끝난 뒤 Forge.finish_battle()이 옮긴다
var defense: Defense = null
## 방어시설에 타고 전투를 시작한 병사인지
var is_crew: bool = false
## 지금 타고 있는 시설의 uid. 시설이 서 있는 동안은 시설이 대신 맞는다. 시설이 부서지면 0
var covered_by: int = 0
## 이번 전투에서 이미 부은 기름솥인지
var has_poured: bool = false
## 발끝 위치
var position: Vector2
var hp: float
## 전투를 시작할 때의 체력과, 지금까지 가장 낮았던 체력
var start_hp: float
var lowest_hp: float
## 쓰러뜨린 적의 수
var kills: int = 0
## 준 피해. 남은 체력보다 많이 준 것과 성벽, 왕의 건물에 준 것은 빼고, 화상과 출혈은 넣는다
var damage_dealt: float = 0.0
## 막은 피해. 방어력과 내구력으로 줄어들기 전의, 이 유닛이 대신 받아 낸 공격의 세기
var damage_blocked: float = 0.0
## Combat.Status -> float
var status: Dictionary = {}
## 지금 걸려 있는 상태 이름(burn, slow, freeze, bleed, stun, crack) -> 남은 시간 (초)
var effects: Dictionary[StringName, float] = {}
## 다음 빙결 시간의 배율. 이어서 얼수록 작아지고, 한동안 안 얼면 1로 돌아온다
var freeze_rate: float = 1.0
## freeze_rate가 1로 돌아올 때까지 남은 시간 (초)
var freeze_reset_left: float = 0.0
## 몸의 재질. 데이터에 없으면 보통 몸
var body: BodyMaterial

## 배치된 자리. 할 일이 없으면 여기로 돌아온다
var home: Vector2
## 지금 있는 곳. 전투 중에 바뀔 수 있다 (성벽 위에서 떨어지면 지상)
var place: Combat.Place = Combat.Place.GROUND
## 성벽 위 유닛은 자리를 떠나지 않는다
var on_wall: bool:
	get:
		return place == Combat.Place.WALL
## 날다가 얼거나 기절하거나 발리스타에 맞아서 떨어져 있는지. 풀리면 다시 난다
var is_grounded: bool = false
## 노리는 상대의 uid. 없으면 0
var target_uid: int = 0
## 적이 지금 왕의 건물을 노리고 있는지. 이때 맞으면 때린 유닛에게 돌아선다
var targets_keep: bool = false
## 왕의 건물을 노리다가 나를 때린 유닛의 uid. 그 유닛이 쓰러질 때까지 쫓는다. 없으면 0
var angry_uid: int = 0
## 나를 도발한 유닛의 uid. 도발에 걸린 동안(StatusEffects.TAUNT)에만 쓴다
var taunted_by: int = 0
## 나를 붙잡은 유닛 가운데 싸울 상대의 uid. 붙잡히지 않았으면 0
var blocked_by: int = 0
## 나를 함께 붙잡은 모든 유닛의 uid -> 그 유닛이 쓴 저지 수. 더하면 data.block_cost
var blockers: Dictionary[int, int] = {}
## 지금 붙잡고 있는 적들이 차지한 저지 수. data.block까지 찬다
var blocking: int = 0
## 지금 상대를 때리지 못하고 따라간 시간 (초)
var chase_time: float = 0.0
## 싸울 상대 없이 지낸 시간 (초). 아군이 제자리로 돌아가기 전에 잠깐 기다릴 때 쓴다
var idle_time: float = 0.0
## 이번 step에 걷고 있는지. 싸우거나 멈춘 유닛은 false이고, 걷는 유닛이 비켜 준다
var is_walking: bool = false
## 이번 step에 싸울 상대가 없어서 제자리에 있거나 돌아가는 아군인지
var is_returning: bool = false
## 앞이 막혔을 때 먼저 돌아 볼 쪽. 1 = 시계 방향, -1 = 반대. 한번 돈 쪽으로 계속 돈다
var detour_side: float = 1.0
## 바리케이드를 비껴가려고 고른 쪽. 비껴갈 것이 없으면 0
var sidestep_side: float = 0.0
## 행동 부품으로 고른 상대의 uid. 길이 막혀 다른 유닛을 치는 동안에도 잊지 않는다. 없으면 0
var aim_uid: int = 0
## 옆으로 돌 쪽(1 또는 -1)과, 그 쪽을 정할 때 노리던 상대의 uid
var flank_side: float = 1.0
var flank_uid: int = 0
## 하고 있는 특별 행동과 남은 시간 (초). 뛰기는 시간 대신 move_goal에 닿으면 끝난다
var move: Move = Move.NONE
var move_left: float = 0.0
## 돌진하는 방향이나 뛰어내릴 자리
var move_goal: Vector2 = Vector2.ZERO
## 다시 돌진할 때까지 남은 시간 (초)
var charge_wait: float = 0.0
## 한 번만 하는 뛰기와 도망을 이미 했는지
var has_leapt: bool = false
var has_fled: bool = false
## 성벽 위에 내려앉는 유닛이 이미 앉았다가 떠났는지. 한 번만 앉는다
var has_perched: bool = false
## 아직 밀려나지 않고 남은 거리와 방향
var pushed: Vector2 = Vector2.ZERO
## 발을 구르는 유닛이 지금까지 걸은 거리 (px). Behavior.step_length마다 한 번 디딘다
var trodden: float = 0.0
## 마지막으로 걸은 방향
var heading: Vector2 = Vector2.ZERO
## 지금 마나. data.mana_max까지 차면 스킬을 쓰고 0이 된다
var mana: float = 0.0
## 약점이 드러난 동안(StatusEffects.WEAK) 더 받는 피해의 비율
var weak_rate: float = 0.0
## 이어서 치는 스킬과 남은 횟수, 다음 한 번까지 남은 시간 (초). 남은 것이 없으면 0
var volley: SkillData
var shots_left: int = 0
var shot_wait: float = 0.0
## 스킬을 치고 제자리에서 자세를 거두는 남은 시간 (초). 이동안 걷지도 치지도 않는다
var rest_left: float = 0.0
## 지금 던지려는 물약과 던지기까지 남은 시간 (초), 노린 아군의 uid. 던지고 나면 null
var brew: SkillData = null
var brew_left: float = 0.0
var brew_uid: int = 0
## 낫는 동안(StatusEffects.CURE) 얼마나 낫고 내구력이 오르는지
var cure: CureData = null
## 날려 보낸 새가 아직 돌아오지 않았는지. 이동안 마나가 차지 않는다
var is_bird_out: bool = false
## 평타 대신 나갈, 새에게서 받은 강해진 평타의 수
var charges: int = 0
## 강해진 평타를 크게 휘두르고 있는 남은 시간 (초)
var swing_left: float = 0.0
## data.skills와 같은 순서로, 다시 쓰기까지 남은 시간 (초)
var cooldowns: Array[float] = []


func _init(new_uid: int, unit_data: UnitData, enemy: bool, start: Vector2) -> void:
	uid = new_uid
	detour_side = 1.0 if new_uid % 2 == 0 else -1.0
	data = unit_data
	is_enemy = enemy
	place = unit_data.place
	position = start
	home = start
	start_with(unit_data.stats.max_hp)
	body = unit_data.body if unit_data.body != null else BodyMaterial.new()
	status = {
		Combat.Status.HEAT: body.start_heat,
		Combat.Status.WET: body.start_wet,
		Combat.Status.CRACK: 0.0,
		Combat.Status.SHOCK: 0.0,
	}
	cooldowns.resize(unit_data.skills.size())
	cooldowns.fill(0.0)


## 다친 채로 시작할 때 쓴다. 전투가 시작되기 전에만 부른다.
func start_with(new_hp: float) -> void:
	hp = new_hp
	start_hp = new_hp
	lowest_hp = new_hp


## 지금 때릴 수 있는 가장 먼 거리. 스킬을 쓸 수 있는 동안에는 스킬의 사거리도 센다
func reach() -> float:
	if can_aim_skill():
		return maxf(basic_reach(), data.mana_skill.attack_range)
	return maxf(basic_reach(), volley.attack_range) if shots_left > 0 else basic_reach()


## 평타의 가장 먼 사거리. 공격하지 않는 바리케이드는 적을 붙잡는 거리
func basic_reach() -> float:
	if defense != null and data.skills.is_empty():
		return defense.data.block_reach
	var longest: float = 0.0
	for skill: SkillData in data.skills:
		longest = maxf(longest, skill.attack_range)
	return longest


func has_effect(effect: StringName) -> bool:
	return effects.has(effect)


## 몸 바깥끼리 떨어진 거리. 겹쳐 있으면 0
func distance_to(other: BattleUnit) -> float:
	return maxf(position.distance_to(other.position) - data.body_radius - other.data.body_radius, 0.0)


## 땅에 세워 둔 시설, 곧 바리케이드인지. 적은 바리케이드를 유닛처럼 쫓지 않는다
func is_barricade() -> bool:
	return defense != null and not on_wall


## 지금 있는 곳에서 때릴 수 있는 상대인지. 시설에 탄 병사는 시설에 가려서 맞지 않는다
func can_hit(foe: BattleUnit) -> bool:
	var places: int = data.hits_from_wall if on_wall and data.hits_from_wall != 0 else data.hits
	return places & foe.place != 0 and foe.covered_by == 0


## 얼거나 기절하면 움직이지도 공격하지도 못한다. 날다가 성벽 위로 떨어진 적도 다시 날 때까지 꼼짝 못 한다.
func can_act() -> bool:
	if has_effect(StatusEffects.FALL) and on_wall:
		return false
	return not has_effect(StatusEffects.FREEZE) and not has_effect(StatusEffects.STUN)


## 달리거나 뛰거나 물러나는 동안은 붙잡히지 않는다
func slips_by() -> bool:
	return move in [Move.CHARGE, Move.LEAP, Move.WITHDRAW]


func start_move(new_move: Move, seconds: float) -> void:
	move = new_move
	move_left = seconds


func cool_down(seconds: float) -> void:
	shot_wait = maxf(shot_wait - seconds, 0.0)
	rest_left = maxf(rest_left - seconds, 0.0)
	swing_left = maxf(swing_left - seconds, 0.0)
	brew_left = maxf(brew_left - seconds, 0.0)
	charge_wait = maxf(charge_wait - seconds, 0.0)
	for i: int in cooldowns.size():
		cooldowns[i] = maxf(cooldowns[i] - seconds, 0.0)


func is_skill_ready() -> bool:
	return data.mana_skill != null and mana >= data.mana_max


## 맞을 때 받는 피해의 배율. 화상과 출혈에는 쓰지 않는다
func damage_rate() -> float:
	return 1.0 + weak_rate if has_effect(StatusEffects.WEAK) else 1.0


## 물약에 맞아 잠깐 더해진 내구력
func extra_toughness() -> float:
	return cure.toughness if has_effect(StatusEffects.CURE) else 0.0


## 이번 전투에서 잃은 체력이 있는지. 그만큼만 나을 수 있다
func is_curable() -> bool:
	return hp > 0.0 and hp < start_hp


## 물약에 맞은 동안 이만큼의 시간에 낫는다. 전투를 시작할 때의 체력은 넘지 않는다.
func heal_for(seconds: float) -> void:
	if has_effect(StatusEffects.CURE) and is_curable():
		hp = minf(hp + data.stats.max_hp * cure.heal_rate * seconds, start_hp)


## 상대에게 쓰는 스킬이 준비되었는지. 도발은 상대를 고르지 않고, 새는 사거리와 상관없이 스스로 고르고, 물약은 아군에게 던지므로 뺀다
func can_aim_skill() -> bool:
	return is_skill_ready() and data.mana_skill.taunt_time <= 0.0 and data.mana_skill.bird == null and data.mana_skill.cure == null


## 스킬이 없는 유닛과, 새가 나가 있는 유닛은 마나가 차지 않는다.
func gain_mana(amount: float) -> void:
	if data.mana_skill != null and not is_bird_out:
		mana = minf(mana + amount, data.mana_max)


## 마나가 가득 찼고 이 거리에 닿으면 스킬을 쓴다. 아니면 null. 조준하는 스킬이면 치는 것은 모두 use_next_shot()이 한다.
func use_mana_skill(distance: float) -> SkillData:
	if not can_aim_skill() or distance > data.mana_skill.attack_range:
		return null
	_spend_mana()
	volley = data.mana_skill
	shots_left = volley.shots
	shot_wait = volley.aim_time
	if volley.aim_time <= 0.0:
		shots_left -= 1
		shot_wait = volley.shot_gap
	return volley


## 마나가 가득 찼으면 도발하고, 동작이 끝날 때까지 제자리에 선다. 도발하는 스킬이 아니거나 모자라면 null.
func use_taunt() -> SkillData:
	if not is_skill_ready() or data.mana_skill.taunt_time <= 0.0:
		return null
	_spend_mana()
	rest_left = data.mana_skill.rest_time
	return data.mana_skill


## 마나가 가득 찼으면 이 아군에게 물약을 던지기 시작한다. 동작이 끝날 때까지 제자리에 선다.
func use_cure(ally: BattleUnit) -> SkillData:
	_spend_mana()
	brew = data.mana_skill
	brew_left = brew.aim_time
	brew_uid = ally.uid
	rest_left = brew.aim_time + brew.rest_time
	return brew


## 새를 날려 보낼 수 있는지. 받은 힘을 다 쓸 때까지는 새가 곁에 있는다
func can_send_bird() -> bool:
	return is_skill_ready() and data.mana_skill.bird != null and not is_bird_out and charges == 0 and swing_left <= 0.0001


## 마나가 가득 찼으면 새를 날려 보낸다. 평타는 그대로 이어서 친다. 날릴 수 없으면 null.
func use_bird() -> SkillData:
	if not can_send_bird():
		return null
	mana = 0.0
	is_bird_out = true
	return data.mana_skill


## 평타 대신 나가는 강해진 평타인지
func is_charged(skill: SkillData) -> bool:
	return data.mana_skill != null and data.mana_skill.bird != null and skill == data.mana_skill.bird.charged


## 이어서 칠 차례면 한 번 친다. 아직이면 null.
func use_next_shot(distance: float) -> SkillData:
	if shot_wait > 0.0001 or distance > volley.attack_range:
		return null
	shots_left -= 1
	shot_wait = volley.shot_gap
	if shots_left == 0:
		rest_left = volley.rest_time
	return volley


func _spend_mana() -> void:
	mana = 0.0
	for i: int in cooldowns.size():
		cooldowns[i] = maxf(cooldowns[i], data.mana_skill.cooldown)


## 지금 이 거리에서 쓸 수 있는 첫 번째 평타를 친다. 없으면 null.
func use_skill(distance: float) -> SkillData:
	for i: int in cooldowns.size():
		var skill: SkillData = data.skills[i]
		if is_zero_approx(cooldowns[i]) and distance <= skill.attack_range:
			if i == 0 and charges > 0:
				charges -= 1
				swing_left = data.mana_skill.bird.swing_time
				skill = data.mana_skill.bird.charged
			cooldowns[i] = skill.cooldown
			return skill
	return null
