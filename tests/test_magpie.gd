extends TestCase
## 설오의 까치 활공과 강해진 평타 (docs/skills.md 5번)

const SEOLO: UnitData = preload("res://data/units/seolo.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const RAIDER: UnitData = preload("res://data/enemies/raider.tres")
## 성벽 안쪽의 빈 곳
const INSIDE: Vector2 = Vector2(800.0, 1300.0)


func _sim() -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": SKELETON, "order": 0})
	return sim


## 제자리에 서서 때리지 않는 적
func _foe(sim: BattleSim, offset: Vector2, hp: float = 100000.0, origin: UnitData = SKELETON) -> BattleUnit:
	var data: UnitData = origin.duplicate()
	data.stats = origin.stats.duplicate()
	data.stats.max_hp = hp
	data.stats.move_speed = 0.0
	data.skills = []
	return sim._add_unit(data, true, INSIDE + offset)


func _hero(sim: BattleSim) -> BattleUnit:
	var data: UnitData = SEOLO.duplicate()
	data.stats = SEOLO.stats.duplicate()
	data.stats.move_speed = 0.0
	return sim._add_unit(data, false, INSIDE)


## 이만큼 지나는 동안 이 기술에 맞은 {"to": uid, "tick": 몇 번째 step}
func _struck(sim: BattleSim, skill: SkillData, seconds: float) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()
		for event: Dictionary in sim.events:
			if event["type"] == &"attack" and event["skill"] == skill:
				found.append({"to": event["to"], "tick": i})
	return found


func test_data() -> void:
	var bird: BirdData = SEOLO.mana_skill.bird
	check(SEOLO.grade == Combat.Grade.RARE and SEOLO.combat_type.id == &"slash", "희귀, 참격")
	check(bird.redive_rate == 0.8 and bird.charged.coefficient == SEOLO.skills[0].coefficient * 1.5 and bird.charged.bleed == 100.0, "다시 활공할 때 80%, 강화 평타는 1.5배에 반드시 출혈")
	check(bird.charged.attack_range == SEOLO.skills[0].attack_range and bird.charged.cooldown == 0.5, "강화 평타는 평타와 같은 거리이고, 0.5초 만에 다음 평타로 이어짐")


## 아무리 멀어도 체력이 가장 낮은 적을 고르고, 못 쓰러뜨리면 한 번만 친다
func test_dives_at_the_weakest_anywhere() -> void:
	var sim: BattleSim = _sim()
	var hero: BattleUnit = _hero(sim)
	_foe(sim, Vector2(0.0, 300.0))
	var far: BattleUnit = _foe(sim, Vector2(-700.0, -1200.0), 50000.0)
	hero.mana = hero.data.mana_max
	sim.step()
	check(hero.is_bird_out and hero.mana == 0.0 and sim.birds.size() == 1, "마나가 차면 까치가 날아감")
	hero.gain_mana(50.0)
	check(hero.mana == 0.0, "까치가 나가 있는 동안 마나는 차지 않음")
	var hits: Array[Dictionary] = _struck(sim, hero.data.mana_skill, 5.0)
	check(hits.size() == 1 and hits[0]["to"] == far.uid, "가장 약한 적을 한 번")
	check(not hero.is_bird_out and sim.birds.is_empty() and hero.charges == 1, "돌아오면 강화 평타 한 번")
	check_near(hits[0]["tick"] * BattleSim.TICK, 1.2, 0.11, "솟구치고, 고르고, 내리꽂는 시간")


## 쓰러뜨리면 되풀이하고, 그때마다 피해가 80%로 줄어든다
func test_kills_repeat_the_dive() -> void:
	var sim: BattleSim = _sim()
	var hero: BattleUnit = _hero(sim)
	var foes: Array[BattleUnit] = []
	for i: int in 5:
		foes.append(_foe(sim, Vector2(-300.0 + 150.0 * i, -700.0), 10.0 + i))
	var last: BattleUnit = _foe(sim, Vector2(0.0, 400.0), 50000.0)
	hero.mana = hero.data.mana_max
	var hits: Array[Dictionary] = _struck(sim, hero.data.mana_skill, 12.0)
	check(hits.map(func(hit: Dictionary) -> int: return hit["to"]) == (foes + [last]).map(func(foe: BattleUnit) -> int: return foe.uid), "약한 적부터 모두 쓰러뜨리고, 쓰러지지 않는 적에서 멈춤. 횟수에 한도가 없음")
	check(hero.charges == 6 and hero.kills == 5, "내리꽂은 만큼 강화되고, 쓰러뜨린 수도 설오의 것")
	var full: float = DamageCalc.physical(hero.data, last.data, hero.data.mana_skill)
	check_near(last.data.stats.max_hp - last.hp, full * pow(0.8, 5), 0.01, "여섯 번째는 0.8을 다섯 번 곱한 피해")


## 내리꽂는 사이에 적이 쓰러지면 세지 않고 다음 적을 고른다
func test_someone_else_finishes_the_target() -> void:
	var sim: BattleSim = _sim()
	var hero: BattleUnit = _hero(sim)
	var weak: BattleUnit = _foe(sim, Vector2(-300.0, -700.0), 10.0)
	var other: BattleUnit = _foe(sim, Vector2(300.0, -700.0), 50000.0)
	hero.mana = hero.data.mana_max
	while sim.birds.is_empty() or sim.birds[0].phase != Bird.Phase.DIVE:
		sim.step()
	weak.hp = 0.0
	var hits: Array[Dictionary] = _struck(sim, hero.data.mana_skill, 5.0)
	check(hits.size() == 1 and hits[0]["to"] == other.uid and hero.charges == 1, "빗나간 활공은 세지 않음")
	check_near(other.data.stats.max_hp - other.hp, DamageCalc.physical(hero.data, other.data, hero.data.mana_skill), 0.01, "피해도 줄어들지 않음")


func test_no_foe_left_to_dive_at() -> void:
	var sim: BattleSim = _sim()
	var hero: BattleUnit = _hero(sim)
	hero.mana = hero.data.mana_max
	sim.step()
	check(sim.birds.is_empty() and hero.is_skill_ready(), "적이 없으면 날리지 않고 기다림")
	_foe(sim, Vector2(0.0, -700.0), 10.0)
	_struck(sim, hero.data.mana_skill, 6.0)
	check(sim.birds.is_empty() and hero.charges == 1, "남은 적이 없으면 꼭대기에서 돌아옴")


## 강화 평타: 노린 적과 주변의 적이 똑같이 맞고, 반드시 피를 흘리고, 설오는 오른쪽 뒤로 간다
func test_charged_attack() -> void:
	var sim: BattleSim = _sim()
	var hero: BattleUnit = _hero(sim)
	var foe: BattleUnit = _foe(sim, Vector2(50.0, 0.0), 100000.0, RAIDER)
	var near: BattleUnit = _foe(sim, Vector2(110.0, -40.0), 100000.0, RAIDER)
	var outside: BattleUnit = _foe(sim, Vector2(260.0, 0.0))
	hero.charges = 2
	sim.step()
	check(foe.hp < foe.start_hp and is_equal_approx(foe.start_hp - foe.hp, near.start_hp - near.hp), "주변의 적도 똑같은 피해")
	check(foe.has_effect(StatusEffects.BLEED) and near.has_effect(StatusEffects.BLEED) and outside.hp == outside.start_hp, "맞은 적은 모두 출혈. 먼 적은 맞지 않음")
	check(hero.charges == 1 and hero.position.x > foe.position.x and hero.position.y > foe.position.y, "동쪽의 적을 치면 오른쪽(남) 뒤(동)에 섬")
	check(hero.distance_to(foe) <= hero.reach(), "돌아간 자리에서도 적에게 닿음")
	_struck(sim, hero.data.skills[0], 1.0)
	check(hero.charges == 0, "한 번 칠 때마다 하나씩 씀")
	check(not _struck(sim, hero.data.skills[0], 2.0).is_empty(), "다 쓰면 다시 보통 평타")


func test_charged_attack_from_the_wall_stays() -> void:
	var sim: BattleSim = _sim()
	var hero: BattleUnit = _hero(sim)
	hero.position = Vector2(300.0, Field.WALL_Y - BattleSim.WALL_TOP_HALF)
	hero.place = Combat.Place.WALL
	hero.home = hero.position
	var foe: BattleUnit = _foe(sim, Vector2.ZERO)
	foe.position = hero.position + Vector2(0.0, -50.0)
	hero.charges = 1
	var spot: Vector2 = hero.position
	sim.step()
	check(hero.charges == 0 and hero.position == spot, "성벽 위에서는 자리를 떠나지 않음")


## 까치가 돌아오면 힘을 받는 동안 서 있는다
func test_takes_the_power_standing() -> void:
	var sim: BattleSim = _sim()
	var hero: BattleUnit = _hero(sim)
	_foe(sim, Vector2(50.0, 0.0))
	hero.mana = hero.data.mana_max
	while hero.charges == 0:
		sim.step()
	check(_struck(sim, hero.data.mana_skill.bird.charged, 0.5).is_empty() and not _struck(sim, hero.data.mana_skill.bird.charged, 0.6).is_empty(), "받고 나서 강화 평타")


## 설오가 쓰러져도 내리꽂던 것은 마치고, 오르던 새는 그만둔다
func test_hero_falls_while_the_bird_is_out() -> void:
	for phase: Bird.Phase in [Bird.Phase.CLIMB, Bird.Phase.DIVE]:
		var sim: BattleSim = _sim()
		var hero: BattleUnit = _hero(sim)
		_foe(sim, Vector2(0.0, -700.0), 10.0)
		_foe(sim, Vector2(0.0, -900.0), 50000.0)
		hero.mana = hero.data.mana_max
		while sim.birds.is_empty() or sim.birds[0].phase != phase:
			sim.step()
		hero.hp = 0.0
		var hits: int = _struck(sim, hero.data.mana_skill, 5.0).size()
		check(hits == (1 if phase == Bird.Phase.DIVE else 0) and sim.birds.is_empty(), "내리꽂던 것만 마침")


## 받은 힘을 다 쓸 때까지 까치는 곁에 있는다
func test_bird_waits_until_the_power_is_used() -> void:
	var sim: BattleSim = _sim()
	var hero: BattleUnit = _hero(sim)
	_foe(sim, Vector2(50.0, 0.0))
	hero.charges = 2
	hero.mana = hero.data.mana_max
	while hero.charges > 0:
		sim.step()
		check(sim.birds.is_empty(), "힘이 남아 있으면 날아가지 않음")
	_struck(sim, hero.data.mana_skill, 0.7)
	check(sim.birds.is_empty(), "마지막으로 휘두르는 동안에도 곁에 있음")
	_struck(sim, hero.data.mana_skill, 0.2)
	check(sim.birds.size() == 1, "다 쓰면 날아감")
