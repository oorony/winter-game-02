extends TestCase
## 날아가서 맞는 화살과 마법 (docs/combat.md 6번)

const RANGED: UnitData = preload("res://data/units/ranged.tres")
const ROWAN: UnitData = preload("res://data/units/rowan.tres")
const FIRE_ICE: UnitData = preload("res://data/units/fire_ice_mage.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const CENTER: Vector2 = Vector2(800.0, 500.0)


func _sim() -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": SKELETON, "order": 0})
	return sim


## 제자리에서 오래 버티는 복사본. 스킬은 쓰지 않는다
func _still(origin: UnitData, is_harmless: bool) -> UnitData:
	var unit: UnitData = origin.duplicate()
	unit.stats = origin.stats.duplicate()
	unit.stats.max_hp = 100000.0
	unit.stats.move_speed = 0.0
	unit.mana_skill = null
	if is_harmless:
		unit.skills = []
	return unit


func _is_hurt(unit: BattleUnit) -> bool:
	return unit.hp < unit.start_hp


func test_every_ranged_skill_flies() -> void:
	for file: String in DirAccess.get_files_at("res://data/skills"):
		# 운영체제에 따라 .gitkeep 같은 파일도 나온다
		if not file.trim_suffix(".remap").ends_with(".tres"):
			continue
		var skill: SkillData = load("res://data/skills/" + file.trim_suffix(".remap")) as SkillData
		check((skill.flight_speed > 0.0) == (skill.attack_range > 200.0), "%s: 멀리서 쏘는 것만 날아감" % skill.display_name)


func test_farther_targets_are_hit_later() -> void:
	var last: int = 0
	for distance: float in [60.0, 200.0, 400.0]:
		var sim: BattleSim = _sim()
		sim._add_unit(_still(RANGED, false), false, CENTER)
		var foe: BattleUnit = sim._add_unit(_still(SKELETON, true), true, CENTER - Vector2(0.0, distance))
		var ticks: int = 0
		while not _is_hurt(foe) and ticks < 100:
			sim.step()
			ticks += 1
			check(_is_hurt(foe) == sim.events.any(func(event: Dictionary) -> bool: return event["type"] == &"attack"), "맞은 순간에만 attack이 나옴")
		check_near(ticks * BattleSim.TICK, distance / RANGED.skills[0].flight_speed, 0.06, "%.0f px: 빠르기만큼 걸림" % distance)
		check(ticks > last, "멀수록 늦게 맞음")
		last = ticks


func test_status_arrives_with_the_hit() -> void:
	var sim: BattleSim = _sim()
	# 서리가 뒤따라 맞으면 온도가 상쇄되므로 불덩이만 쓰게 한다
	var mage: UnitData = _still(FIRE_ICE, false)
	mage.skills = [FIRE_ICE.skills[0]]
	sim._add_unit(mage, false, CENTER)
	var foe: BattleUnit = sim._add_unit(_still(SKELETON, true), true, CENTER - Vector2(0.0, 300.0))
	sim.step()
	check(sim.flying.size() == 1 and foe.status[Combat.Status.HEAT] == 0.0 and not _is_hurt(foe), "날아가는 동안에는 그대로")
	var start: Vector2 = sim.flying[0].position
	sim.step()
	check(sim.flying[0].position.y < start.y, "화면이 읽을 자리가 상대 쪽으로 움직임")
	for i: int in 12:
		sim.step()
	check(foe.status[Combat.Status.HEAT] > 0.0 and _is_hurt(foe), "맞으면 피해와 상태가 함께 들어감")


func test_shot_follows_a_moving_target() -> void:
	var sim: BattleSim = _sim()
	sim._add_unit(_still(RANGED, false), false, CENTER)
	var foe: BattleUnit = sim._add_unit(_still(SKELETON, true), true, CENTER - Vector2(0.0, 400.0))
	sim.step()
	foe.position += Vector2(150.0, 0.0)
	for i: int in 12:
		sim.step()
	check(_is_hurt(foe), "움직여도 따라가서 맞힘")


func test_shot_vanishes_when_the_target_dies() -> void:
	var sim: BattleSim = _sim()
	sim._add_unit(_still(RANGED, false), false, CENTER)
	var foe: BattleUnit = sim._add_unit(_still(SKELETON, true), true, CENTER - Vector2(0.0, 300.0))
	var next: BattleUnit = sim._add_unit(_still(SKELETON, true), true, CENTER - Vector2(0.0, 320.0))
	sim.step()
	check(sim.flying.size() == 1, "쏨")
	foe.hp = 0.0
	sim.step()
	check(sim.flying.is_empty() and not _is_hurt(next), "상대가 쓰러지면 옆의 적을 맞히지 않고 사라짐")


func test_shot_outlives_its_shooter() -> void:
	var sim: BattleSim = _sim()
	var archer: BattleUnit = sim._add_unit(_still(RANGED, false), false, CENTER)
	var foe: BattleUnit = sim._add_unit(_still(SKELETON, true), true, CENTER - Vector2(0.0, 400.0))
	foe.targets_keep = true
	sim.step()
	archer.hp = 0.0
	for i: int in 12:
		sim.step()
	check(_is_hurt(foe) and archer.damage_dealt > 0.0, "쏜 유닛이 쓰러져도 맞고, 준 피해로 셈")
	check(foe.angry_uid == 0, "이미 쓰러진 유닛에게 돌아서지는 않음")


func test_arrow_shower_sends_one_arrow_each() -> void:
	var sim: BattleSim = _sim()
	var data: UnitData = _still(ROWAN, false)
	data.mana_skill = ROWAN.mana_skill
	var rowan: BattleUnit = sim._add_unit(data, false, CENTER)
	rowan.mana = data.mana_max
	for i: int in 8:
		sim._add_unit(_still(SKELETON, true), true, CENTER + Vector2(-140.0 + 40.0 * i, -300.0))
	sim.step()
	var targets: Array = sim.flying.map(func(shot: Shot) -> int: return shot.target.uid)
	check(targets.size() == ROWAN.mana_skill.target_count, "정한 수만큼 날아감 (%d)" % targets.size())
	check(targets.all(func(uid: int) -> bool: return targets.count(uid) == 1), "한 명에게 하나씩")


func test_new_battle_starts_with_nothing_flying() -> void:
	var sim: BattleSim = _sim()
	sim._add_unit(_still(RANGED, false), false, CENTER)
	sim._add_unit(_still(SKELETON, true), true, CENTER - Vector2(0.0, 300.0))
	sim.step()
	check(not sim.flying.is_empty(), "날아가는 중")
	sim.setup([], WaveData.new(), 1)
	check(sim.flying.is_empty(), "새 전투에는 남지 않음")
