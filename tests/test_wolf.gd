extends TestCase
## 늑대: 대장을 따라 옆으로 돌아와, 약한 유닛을 물고 빠진다. 성벽은 부수지 못한다 (이슈 #186, docs/enemies.md 3번)

const WOLF: UnitData = preload("res://data/enemies/wolf.tres")
const LEADER: UnitData = preload("res://data/enemies/wolf_leader.tres")
const MELEE: UnitData = preload("res://data/units/melee.tres")
const RAT: UnitData = preload("res://data/enemies/rat.tres")
const SLASH: SkillData = preload("res://data/skills/slash.tres")
const CONFIG: BattleConfig = preload("res://data/battle.tres")
const Move: Dictionary = BattleUnit.Move


func _sim() -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": WOLF, "order": 0})
	return sim


## 제자리에 서서 아무것도 하지 않는, 아주 튼튼한 아군
func _still(sim: BattleSim, spot: Vector2, hp: float = 100000.0) -> BattleUnit:
	var data: UnitData = MELEE.duplicate()
	data.stats = MELEE.stats.duplicate()
	data.stats.max_hp = 100000.0
	data.stats.move_speed = 0.0
	data.hits = 0
	data.block = 0
	var unit: BattleUnit = sim._add_unit(data, false, spot)
	unit.start_with(hp)
	return unit


func _run(sim: BattleSim, seconds: float) -> void:
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()


func _run_until(sim: BattleSim, done: Callable, seconds: float) -> bool:
	for i: int in roundi(seconds / BattleSim.TICK):
		if done.call():
			return true
		sim.step()
	return done.call()


func test_breaks_only_the_gate() -> void:
	for x: float in [60.0, 1540.0, 800.0]:
		var sim: BattleSim = _sim()
		var wolf: BattleUnit = sim._add_unit(WOLF, true, Vector2(x, 850.0))
		check(_run_until(sim, func() -> bool: return sim.wall.hp_ratio(Field.GATE_FIRST_CELL) < 1.0, 20.0), "성문으로 가서 침 (x %d)" % x)
		_run(sim, 5.0)
		var is_whole: bool = range(Field.WALL_CELLS).all(func(cell: int) -> bool: return Field.is_gate_cell(cell) or sim.wall.hp_ratio(cell) == 1.0)
		check(is_whole and Field.is_gate_cell(BattleWall.cell_at(wolf.position.x)), "성벽은 치지 않음")


func test_comes_in_through_a_far_hole() -> void:
	var sim: BattleSim = _sim()
	sim.wall.damage(9, 100000.0)
	var wolf: BattleUnit = sim._add_unit(WOLF, true, Vector2(200.0, 850.0))
	_run(sim, 25.0)
	check(wolf.position.y > Field.WALL_Y and sim.wall.hp_ratio(Field.GATE_FIRST_CELL) == 1.0, "구멍이 있으면 성문을 두고 그리로 들어옴")


func test_bites_the_weakest_and_backs_off() -> void:
	var sim: BattleSim = _sim()
	var near: BattleUnit = _still(sim, Vector2(700.0, 700.0))
	var weak: BattleUnit = _still(sim, Vector2(950.0, 700.0), 50000.0)
	var wolf: BattleUnit = sim._add_unit(WOLF, true, Vector2(700.0, 300.0))
	check(_run_until(sim, func() -> bool: return weak.hp < weak.start_hp, 15.0) and near.hp == near.start_hp, "가까운 유닛을 두고 체력이 가장 낮은 유닛을 묾")
	check(wolf.move == Move.WITHDRAW, "물고 나서 물러남")
	var bitten: float = weak.hp
	_run(sim, WOLF.behavior.dodge_time - 0.1)
	check(wolf.distance_to(weak) > 40.0 and weak.hp == bitten, "빠져 있는 동안은 물지 않음 (%.0f)" % wolf.distance_to(weak))
	check(_run_until(sim, func() -> bool: return weak.hp < bitten, 4.0), "다시 와서 묾")


func test_comes_around_the_side() -> void:
	var sim: BattleSim = _sim()
	var ally: BattleUnit = _still(sim, Vector2(800.0, 800.0))
	var wolf: BattleUnit = sim._add_unit(WOLF, true, Vector2(800.0, 100.0))
	var widest: float = 0.0
	while ally.hp == ally.start_hp and wolf.position.y < 900.0:
		sim.step()
		widest = maxf(widest, absf(wolf.position.x - 800.0))
	check(widest > 80.0 and ally.hp < ally.start_hp, "곧장 오지 않고 옆으로 돌아옴 (%.0f)" % widest)


## 같은 상대를 노리는 동료가 around마리 있을 때, 한 번 물어서 준 피해
func _bite(around: int, spot: Vector2 = Vector2(740.0, 640.0)) -> float:
	var sim: BattleSim = _sim()
	var ally: BattleUnit = _still(sim, Vector2(800.0, 700.0))
	var wolf: BattleUnit = sim._add_unit(WOLF, true, Vector2(800.0, 670.0))
	for i: int in around:
		sim._add_unit(WOLF, true, spot + Vector2(30.0 * i, 0.0)).target_uid = ally.uid
	sim._attack(wolf, ally)
	return ally.start_hp - ally.hp


func test_bites_harder_together() -> void:
	var parts: Behavior = WOLF.behavior
	var alone: float = _bite(0)
	check_near(_bite(1), alone * (1.0 + parts.gang_power), 0.01, "둘이면 한 마리만큼 세짐")
	check_near(_bite(parts.gang_limit + 2), alone * (1.0 + parts.gang_power * parts.gang_limit), 0.01, "정한 수보다 많아도 더 세지지는 않음")
	check_near(_bite(1, Vector2(800.0, 300.0)), alone, 0.01, "멀리 있는 동료는 세지 않음")


func test_follows_the_leader_and_backs_off_when_it_dies() -> void:
	var sim: BattleSim = _sim()
	_still(sim, Vector2(800.0, 800.0))
	var leader: BattleUnit = sim._add_unit(LEADER, true, Vector2(300.0, 200.0))
	var wolf: BattleUnit = sim._add_unit(WOLF, true, Vector2(1100.0, 200.0))
	_run(sim, 6.0)
	check(wolf.distance_to(leader) < 300.0, "멀리 있던 늑대가 대장 곁으로 감 (%.0f)" % wolf.distance_to(leader))
	wolf.move = Move.NONE
	wolf.position = leader.position + Vector2(100.0, 0.0)
	leader.hp = 0.0
	sim.step()
	check(wolf.move == Move.WITHDRAW, "대장이 죽으면 물러남")
	_run(sim, CONFIG.rout_time + 0.1)
	check(_run_until(sim, func() -> bool: return wolf.aim_uid != 0, 1.0), "잠깐 뒤에 다시 옴")


## 늑대만 나오는 웨이브
func _wave(number: int) -> WaveData:
	var rules: RunRules = RunFlow.RULES.duplicate()
	rules.enemies = rules.enemies.filter(func(entry: WaveEntry) -> bool: return entry.enemy == WOLF)
	var state: RunState = RunState.new(rules, 100.0, 1)
	state.wave_number = number
	return state.make_wave()


func test_every_rush_has_its_own_leader() -> void:
	var wave: WaveData = _wave(4)
	check(wave.entries.size() == RunFlow.RULES.rush_shares.size() and wave.kinds().size() == 1, "대장도 같은 늑대로 셈")
	var packs: Dictionary[StringName, bool] = {}
	for entry: WaveEntry in wave.entries:
		packs[entry.leader.behavior.pack] = true
		check(entry.enemy.behavior.pack == entry.leader.behavior.pack and entry.leader.stats.max_hp > LEADER.stats.max_hp, "대장과 무리가 한 무리이고, 대장도 웨이브만큼 세짐")
	check(packs.size() == wave.entries.size() and WOLF.behavior.pack == &"", "무리마다 이름이 다르고, 원래 데이터는 그대로임")
	var sim: BattleSim = BattleSim.new()
	sim.setup([], wave, 1)
	var leaders: int = sim._spawns.filter(func(spawn: Dictionary) -> bool: return spawn["enemy"].behavior.is_leader).size()
	check(leaders == wave.entries.size() and sim._spawns[0]["enemy"].behavior.is_leader, "무리마다 대장 하나가 맨 앞에 나옴")


func test_its_bite_draws_blood() -> void:
	for wolf: UnitData in [WOLF, LEADER]:
		check(wolf.block_cost == 1 and wolf.weight == 2 and wolf.id == &"wolf", "저지 차지 1, 무게 2")
		check(wolf.skills[0].bleed > SLASH.bleed and wolf.body.bleed_rate == 1.0, "참격보다 상대의 피를 잘 나게 하고, 늑대 자신은 보통임")
		check(EnemyTraits.Kind.HITS_AND_RUNS in EnemyTraits.of(wolf, 1000.0), "정찰에서 물고 달아나는 것을 알 수 있음")
	check(RAT.skills[0].bleed == 0.0, "쥐가 무는 것은 그대로임")
	var sim: BattleSim = _sim()
	var ally: BattleUnit = _still(sim, Vector2(800.0, 700.0))
	sim._add_unit(WOLF, true, Vector2(800.0, 600.0))
	check(_run_until(sim, func() -> bool: return ally.has_effect(StatusEffects.BLEED), 40.0), "물린 병사가 피를 흘림")
	for entry: WaveEntry in RunFlow.RULES.enemies:
		if entry.enemy != WOLF:
			check(entry.enemy.color != WOLF.color and entry.enemy.color != LEADER.color, "%s과 색이 다름" % entry.enemy.display_name)
	check(LEADER.slot_cost > WOLF.slot_cost and LEADER.body_radius > WOLF.body_radius, "대장이 더 큼")
