extends TestCase
## 가고일: 날아와 성벽 위에 내려앉아 싸우고, 다시 날아 땅에 내린 뒤 왕의 건물로 걸어간다 (이슈 #187, docs/enemies.md 3번)

const GARGOYLE: UnitData = preload("res://data/enemies/gargoyle.tres")
const GOLEM: UnitData = preload("res://data/enemies/golem.tres")
const MELEE: UnitData = preload("res://data/units/melee.tres")
const RANGED: UnitData = preload("res://data/units/ranged.tres")
const AIR: Combat.Place = Combat.Place.AIR
const WALL: Combat.Place = Combat.Place.WALL
const GROUND: Combat.Place = Combat.Place.GROUND


func _sim() -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": GARGOYLE, "order": 0})
	return sim


## 제자리에 서서 아무것도 하지 않는, 아주 튼튼한 아군
func _still(sim: BattleSim, unit: UnitData, spot: Vector2, place: Combat.Place) -> BattleUnit:
	var copy: UnitData = unit.duplicate()
	copy.stats = unit.stats.duplicate()
	copy.stats.max_hp = 100000.0
	copy.stats.move_speed = 0.0
	copy.hits = 0
	copy.hits_from_wall = 0
	var ally: BattleUnit = sim._add_unit(copy, false, spot)
	ally.place = place
	return ally


func _run(sim: BattleSim, seconds: float) -> void:
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()


func _run_until(sim: BattleSim, unit: BattleUnit, place: Combat.Place) -> void:
	for i: int in 1200:
		if unit.place == place:
			return
		sim.step()


func test_air_wall_air_ground() -> void:
	var sim: BattleSim = _sim()
	var archer: BattleUnit = _still(sim, RANGED, Vector2(1000.0, Field.WALL_Y - 20.0), WALL)
	var beside: BattleUnit = _still(sim, RANGED, Vector2(1020.0, Field.WALL_Y + 20.0), WALL)
	var row: Array[float] = [archer.position.y, beside.position.y]
	var gargoyle: BattleUnit = sim._add_unit(GARGOYLE, true, Vector2(850.0, 700.0))
	check(gargoyle.place == AIR, "날아서 나타남")
	_run_until(sim, gargoyle, WALL)
	check(gargoyle.position == Vector2(1000.0, Field.WALL_Y), "가장 가까운 성벽 위의 유닛에게 내려앉음")
	var room: float = gargoyle.data.body_radius + archer.data.body_radius - 0.01
	for ally: BattleUnit in [archer, beside]:
		check(ally.position.distance_to(gargoyle.position) >= room and ally.on_wall, "겹친 유닛은 밀려나지만 성벽 위에 남음")
	check([archer.position.y, beside.position.y] == row, "옆으로만 밀림")
	_run(sim, 5.0)
	check(gargoyle.on_wall and archer.hp < archer.start_hp, "내려앉은 자리에서 때림")
	check(range(Field.WALL_CELLS).all(func(cell: int) -> bool: return sim.wall.hp_ratio(cell) == 1.0), "성벽은 치지 않음")
	archer.hp = 0.0
	beside.hp = 0.0
	_run(sim, 0.2)
	check(gargoyle.place == AIR, "때릴 유닛이 없으면 다시 남")
	_run_until(sim, gargoyle, GROUND)
	check(absf(gargoyle.position.y - (Field.WALL_Y + Field.KEEP_BASE.position.y) / 2.0) < 5.0, "성벽과 왕의 건물의 절반쯤에서 내림 (%.0f)" % gargoyle.position.y)
	var at: float = gargoyle.position.y
	while sim.keep_hp == sim.config.keep_max_hp and sim._ticks < 2000:
		sim.step()
	check(gargoyle.position.y > at and gargoyle.place == GROUND and sim.keep_hp < sim.config.keep_max_hp, "걸어가서 왕의 건물을 침")


func test_hits_the_ground_below_and_melee_hits_back() -> void:
	var sim: BattleSim = _sim()
	var below: BattleUnit = _still(sim, MELEE, Vector2(300.0, Field.WALL_Y + 45.0), GROUND)
	var guard: BattleUnit = _still(sim, MELEE, Vector2(300.0, Field.WALL_Y), WALL)
	guard.data.hits = MELEE.hits
	guard.data.hits_from_wall = MELEE.hits_from_wall
	var gargoyle: BattleUnit = sim._add_unit(GARGOYLE, true, Vector2(300.0, 900.0))
	check(not guard.can_hit(gargoyle), "날고 있으면 근접이 못 때림")
	_run_until(sim, gargoyle, WALL)
	_run(sim, 2.0)
	check(gargoyle.hp < gargoyle.start_hp, "내려앉으면 성벽 위의 근접이 때림")
	guard.hp = 0.0
	_run(sim, 2.0)
	check(gargoyle.on_wall and below.hp < below.start_hp, "성벽 아래에 닿는 유닛도 때림")
	gargoyle.has_perched = true
	gargoyle.place = AIR
	gargoyle.position = Vector2(300.0, 1395.0)
	var walker: BattleUnit = _still(sim, MELEE, Vector2(320.0, 1430.0), GROUND)
	walker.data.hits = MELEE.hits
	_run(sim, 1.0)
	check(gargoyle.place == GROUND and walker.can_hit(gargoyle) and gargoyle.blocked_by == 0, "땅에 내리면 근접이 때릴 수 있지만 붙잡지는 못함")


func test_two_do_not_sit_on_the_same_spot() -> void:
	var sim: BattleSim = _sim()
	for x: float in [700.0, 760.0]:
		_still(sim, RANGED, Vector2(x, Field.WALL_Y), WALL)
	var pair: Array[BattleUnit] = []
	for x: float in [690.0, 730.0]:
		pair.append(sim._add_unit(GARGOYLE, true, Vector2(x, 800.0)))
	for i: int in 400:
		sim.step()
		if pair.all(func(unit: BattleUnit) -> bool: return unit.on_wall):
			break
	check(pair.all(func(unit: BattleUnit) -> bool: return unit.on_wall), "둘 다 내려앉음")
	check(pair[0].distance_to(pair[1]) > 0.0, "같은 자리에 겹쳐 앉지 않음")


func test_empty_or_fallen_wall() -> void:
	var sim: BattleSim = _sim()
	var lonely: BattleUnit = sim._add_unit(GARGOYLE, true, Vector2(200.0, 950.0))
	_run_until(sim, lonely, WALL)
	check(lonely.position == Vector2(200.0, Field.WALL_Y), "성벽 위에 아무도 없으면 바로 앞에 내려앉음")
	_run(sim, 0.2)
	check(lonely.place == AIR and lonely.position.y > Field.WALL_Y, "곧 다시 날아 안으로 감")

	sim = _sim()
	_still(sim, RANGED, Vector2(220.0, Field.WALL_Y), WALL)
	var perched: BattleUnit = sim._add_unit(GARGOYLE, true, Vector2(220.0, 980.0))
	_run_until(sim, perched, WALL)
	var hp: float = perched.hp
	for cell: int in [0, 1, 2]:
		sim.wall.damage(cell, INF)
	sim.step()
	check(perched.place == AIR and perched.hp == hp, "앉은 칸이 무너지면 다치지 않고 날아오름")
	var late: BattleUnit = sim._add_unit(GARGOYLE, true, Vector2(220.0, 950.0))
	for i: int in 100:
		sim.step()
		check(not late.on_wall, "무너진 칸에는 내려앉지 않음")
	check(late.position.y > Field.WALL_Y, "그대로 넘어감")


func test_stunned_or_shot_down() -> void:
	var sim: BattleSim = _sim()
	_still(sim, RANGED, Vector2(300.0, Field.WALL_Y), WALL)
	var gargoyle: BattleUnit = sim._add_unit(GARGOYLE, true, Vector2(300.0, 700.0))
	gargoyle.effects[StatusEffects.STUN] = 1.0
	sim.step()
	check(gargoyle.place == GROUND, "날다가 기절하면 떨어짐")
	_run(sim, 1.2)
	check(gargoyle.place == AIR and not gargoyle.has_perched, "풀리면 다시 날아서 성벽으로 감")
	_run_until(sim, gargoyle, WALL)
	gargoyle.effects[StatusEffects.STUN] = 1.0
	_run(sim, 2.0)
	check(gargoyle.on_wall and not gargoyle.is_grounded, "내려앉은 뒤에 기절하면 그 자리에 있음")


func test_taunted_off_the_wall() -> void:
	var sim: BattleSim = _sim()
	_still(sim, RANGED, Vector2(300.0, Field.WALL_Y), WALL)
	var gargoyle: BattleUnit = sim._add_unit(GARGOYLE, true, Vector2(300.0, 980.0))
	_run_until(sim, gargoyle, WALL)
	var shield: BattleUnit = _still(sim, MELEE, Vector2(300.0, 850.0), GROUND)
	gargoyle.taunted_by = shield.uid
	gargoyle.effects[StatusEffects.TAUNT] = 3.0
	sim.step()
	check(gargoyle.place == AIR, "멀리서 도발하면 성벽을 걷지 않고 날아서 감")
	_run(sim, 2.8)
	check(shield.hp < shield.start_hp, "도발한 유닛을 때림")


func test_comes_with_golems() -> void:
	var state: RunState = RunState.new(RunFlow.RULES, 500.0)
	var kind: WaveEntry = RunFlow.RULES.enemies.filter(func(entry: WaveEntry) -> bool: return entry.enemy.id == GOLEM.id)[0]
	for grown: int in 8:
		var power: float = 1.0 + 0.24 * grown
		var count: int = state._count_of(kind, grown)
		var wave: WaveData = WaveData.new()
		wave.entries = state._rushes(kind, power, count, 1.0)
		var sim: BattleSim = BattleSim.new()
		sim.setup([], wave, 1)
		var mates: Array[Dictionary] = sim._spawns.filter(func(spawn: Dictionary) -> bool: return spawn["enemy"].id == GARGOYLE.id)
		check(sim._spawns.size() == count and mates.size() == roundi(count * kind.mate_share), "골렘 웨이브의 전체 수는 그대로이고 셋에 하나쯤 가고일 (%d마리 중 %d)" % [count, mates.size()])
		check(not wave.is_mixed() and is_equal_approx(mates[0]["enemy"].stats.max_hp, GARGOYLE.stats.max_hp * power), "한 유형으로 세고, 가고일도 웨이브만큼 세짐")
	check(EnemyTraits.Kind.PERCHES in EnemyTraits.of(GOLEM, 60.0), "골렘 웨이브를 정찰하면 알 수 있음")
	check(EnemyTraits.of(MELEE, 60.0).find(EnemyTraits.Kind.PERCHES) == -1 and ScoutPaper.TRAITS.has(EnemyTraits.Kind.PERCHES), "다른 유형에는 없음")


func test_never_bleeds() -> void:
	check(GARGOYLE.body.bleed_rate == 0.0 and GARGOYLE.weight == 4 and GARGOYLE.aims_at_buildings(), "출혈 면역, 무게 4, 저지 안 됨")
