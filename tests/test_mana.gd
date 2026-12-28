extends TestCase
## 마나와 스킬 (docs/skills.md 1번). 스킬의 내용은 아직 없어서 시험용 스킬로 규칙만 검사한다.

const CONFIG: BattleConfig = preload("res://data/battle.tres")
const MELEE: UnitData = preload("res://data/units/melee.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const SKILL_RANGE: float = 200.0


## 오래 버티고 움직이지 않는 유닛. 평타는 1초마다 친다
func _unit(origin: UnitData, has_skill: bool) -> UnitData:
	var unit: UnitData = origin.duplicate()
	unit.stats = origin.stats.duplicate()
	unit.stats.max_hp = 100000.0
	unit.stats.move_speed = 0.0
	var swing: SkillData = origin.skills[0].duplicate()
	swing.cooldown = 1.0
	unit.skills = [swing]
	if has_skill:
		unit.mana_skill = SkillData.new()
		unit.mana_skill.coefficient = 5.0
		unit.mana_skill.attack_range = SKILL_RANGE
		unit.mana_skill.cooldown = 2.0
	return unit


func _sim() -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": SKELETON, "order": 0})
	return sim


## 이만큼 싸우는 동안 uid가 친 공격과 쓴 스킬을 순서대로 적는다.
func _watch(sim: BattleSim, uid: int, seconds: float) -> Array[Dictionary]:
	var log: Array[Dictionary] = []
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()
		for event: Dictionary in sim.events:
			if (event["type"] == &"attack" and event["from"] == uid) or (event["type"] == &"skill" and event["uid"] == uid):
				log.append({"type": event["type"], "skill": event["skill"], "tick": i})
	return log


func test_skill_comes_after_enough_attacks() -> void:
	var sim: BattleSim = _sim()
	var ally: BattleUnit = sim._add_unit(_unit(MELEE, true), false, Vector2(800.0, 500.0))
	var dummy: UnitData = _unit(SKELETON, false)
	dummy.skills = []
	sim._add_unit(dummy, true, Vector2(800.0, 470.0))
	var needed: int = ceili(ally.data.mana_max / CONFIG.mana_per_attack)
	var log: Array[Dictionary] = _watch(sim, ally.uid, needed * 2.0 + 5.0)
	var first: int = log.find_custom(func(entry: Dictionary) -> bool: return entry["type"] == &"skill")
	check(first == needed, "평타 %d번 뒤에 스킬을 씀 (%d)" % [needed, first])
	check(log[first + 1]["skill"] == ally.data.mana_skill, "스킬이 상대를 맞힘")
	check((log[first + 2]["tick"] - log[first]["tick"]) * BattleSim.TICK >= 1.9, "스킬을 쓴 뒤에는 정해진 만큼 쉼")
	var skills: Array = log.filter(func(entry: Dictionary) -> bool: return entry["type"] == &"skill")
	check(skills.size() == 2, "0부터 다시 차서 한 번씩만 씀 (%d번)" % skills.size())


func test_mana_starts_over_from_zero() -> void:
	var unit: BattleUnit = BattleUnit.new(1, _unit(MELEE, true), false, Vector2.ZERO)
	unit.gain_mana(unit.data.mana_max - 1.0)
	check(unit.use_mana_skill(0.0) == null, "조금이라도 모자라면 못 씀")
	unit.gain_mana(unit.data.mana_max)
	check(unit.mana == unit.data.mana_max, "넘치는 마나는 버림")
	check(unit.use_mana_skill(SKILL_RANGE + 1.0) == null and unit.mana == unit.data.mana_max, "닿지 않으면 마나를 쓰지 않고 기다림")
	check(unit.use_mana_skill(SKILL_RANGE) == unit.data.mana_skill and unit.mana == 0.0, "쓰면 0부터 다시")


func test_getting_hit_fills_a_little() -> void:
	var sim: BattleSim = _sim()
	var pacifist: UnitData = _unit(MELEE, true)
	pacifist.skills = []
	var ally: BattleUnit = sim._add_unit(pacifist, false, Vector2(800.0, 500.0))
	var enemy: BattleUnit = sim._add_unit(_unit(SKELETON, false), true, Vector2(800.0, 470.0))
	var hits: int = _watch(sim, enemy.uid, 5.0).size()
	check(hits > 0 and is_equal_approx(ally.mana, hits * CONFIG.mana_per_hit), "맞은 만큼 참 (%d대, %.0f)" % [hits, ally.mana])
	check(CONFIG.mana_per_hit > 0.0 and CONFIG.mana_per_hit < CONFIG.mana_per_attack, "칠 때보다는 적게 참")


func test_hitting_buildings_fills_mana() -> void:
	var sim: BattleSim = _sim()
	var boss: BattleUnit = sim._add_unit(_unit(SKELETON, true), true, Vector2(200.0, sim._wall_front()))
	sim.step()
	check(boss.mana == CONFIG.mana_per_attack, "성벽을 쳐도 평타이므로 참")


func test_ready_skill_reaches_farther_but_does_not_hold_farther() -> void:
	var sim: BattleSim = _sim()
	var ally: BattleUnit = sim._add_unit(_unit(MELEE, true), false, Vector2(800.0, 500.0))
	var enemy: BattleUnit = sim._add_unit(_unit(SKELETON, false), true, Vector2(800.0, 370.0))
	check(_watch(sim, ally.uid, 1.0).is_empty(), "평타가 닿지 않으면 못 침")
	ally.mana = ally.data.mana_max
	sim._update_blocks()
	check(sim._in_reach(ally, enemy) and enemy.blocked_by == 0, "스킬은 닿아도 멀리서 붙잡지는 못함")
	var log: Array[Dictionary] = _watch(sim, ally.uid, 1.0)
	check(log.size() == 2 and log[0]["type"] == &"skill", "스킬이 닿으면 씀")


func test_units_without_skill_fight_as_before() -> void:
	var sim: BattleSim = _sim()
	var ally: BattleUnit = sim._add_unit(_unit(MELEE, false), false, Vector2(800.0, 500.0))
	sim._add_unit(_unit(SKELETON, false), true, Vector2(800.0, 470.0))
	var log: Array[Dictionary] = _watch(sim, ally.uid, 20.0)
	check(ally.mana == 0.0 and log.size() == 20 and log.all(func(entry: Dictionary) -> bool: return entry["type"] == &"attack"), "스킬이 없으면 마나가 차지 않고 평타만 침 (%d번)" % log.size())


func test_soldiers_have_no_skill() -> void:
	for file: String in ResourceLoader.list_directory("res://data/units"):
		var unit: UnitData = load("res://data/units/" + file) as UnitData
		if unit != null and not unit.is_elite:
			check(unit.mana_skill == null, "%s: 일반 병사는 평타만 침" % unit.display_name)
