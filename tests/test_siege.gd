extends TestCase
## 발리스타와 투석기 (이슈 #244, docs/defenses.md 3번)

const BALLISTA: DefenseData = preload("res://data/defenses/ballista.tres")
const CATAPULT: DefenseData = preload("res://data/defenses/catapult.tres")
const ARCHER: UnitData = preload("res://data/units/ranged.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const GOLEM: UnitData = preload("res://data/enemies/golem.tres")
const SLIME: UnitData = preload("res://data/enemies/slime.tres")


## 성벽의 가운데 칸에 시설 하나를 세운 전투. 적은 나오지 않는다
func _sim(data: DefenseData, crew: UnitData = ARCHER) -> BattleSim:
	var zone: Zone = Zone.new()
	zone.kind = Combat.ZoneKind.WALL
	zone.rect = Rect2(Field.wall_cell_width() * 5.0, 960.0, Field.wall_cell_width(), 80.0)
	var defense: Defense = Defense.new(data)
	if crew != null:
		defense.board(crew)
	zone.place_defense(defense, Vector2i.ZERO)
	var sim: BattleSim = BattleSim.new()
	sim.setup([zone], WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": SKELETON, "order": 0})
	return sim


## 움직이지 않는 적. up: 시설에서 위쪽으로 떨어진 거리 (몸 바깥끼리), side: 옆으로 떨어진 거리
func _foe(sim: BattleSim, data: UnitData, up: float, side: float = 0.0, place: Combat.Place = Combat.Place.GROUND) -> BattleUnit:
	var still: UnitData = data.duplicate()
	still.stats = data.stats.duplicate()
	still.stats.move_speed = 0.0
	still.place = place
	var body: BattleUnit = sim.defenses[0]
	return sim._add_unit(still, true, body.position + Vector2(side, -up - body.data.body_radius - data.body_radius))


func _run(sim: BattleSim, seconds: float) -> void:
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()


func _lost(foe: BattleUnit) -> float:
	return foe.start_hp - foe.hp


func test_power_adds_the_crew() -> void:
	# 기획서 5번 표: 레벨 1 궁병이 탔을 때 한 발의 피해 (초당 피해 x 재사용)
	var expected: Dictionary[DefenseData, Array] = {BALLISTA: [72.7, 80.0, 80.0], CATAPULT: [45.5, 25.0, 21.7]}
	for data: DefenseData in expected:
		for i: int in 3:
			var sim: BattleSim = _sim(data)
			var foe: BattleUnit = _foe(sim, [SKELETON, GOLEM, SLIME][i], 300.0)
			_run(sim, 2.0)
			check(absf(_lost(foe) - expected[data][i]) < 0.1, "%s → %s: %.1f" % [data.display_name, foe.data.display_name, _lost(foe)])
	var strong: UnitData = ARCHER.duplicate()
	strong.stats = ARCHER.stats.duplicate()
	strong.stats.ad += 20.0
	check(BALLISTA.as_unit(strong).stats.ad == BALLISTA.as_unit(ARCHER).stats.ad + 20.0, "병사가 자라면 시설도 강해짐")


func test_only_a_crewed_defense_shoots() -> void:
	for data: DefenseData in [BALLISTA, CATAPULT]:
		var empty: BattleSim = _sim(data, null)
		var foe: BattleUnit = _foe(empty, GOLEM, 300.0)
		_run(empty, 10.0)
		check(_lost(foe) == 0.0, "%s: 병사가 없으면 쏘지 않음" % data.display_name)
		var sim: BattleSim = _sim(data)
		foe = _foe(sim, GOLEM, 300.0)
		var crew: BattleUnit = sim.crews.values()[0]
		_run(sim, 2.0)
		check(crew.damage_dealt == _lost(foe) and sim.defenses[0].damage_dealt == 0.0, "준 피해는 탄 병사의 것")
		_run(sim, 60.0)
		check(foe.hp <= 0.0 and crew.kills == 1, "쓰러뜨린 수도 탄 병사의 것")


func test_catapult_cannot_aim_close() -> void:
	for up: float in [150.0, 190.0, 210.0, 690.0, 710.0]:
		var sim: BattleSim = _sim(CATAPULT)
		var foe: BattleUnit = _foe(sim, GOLEM, up)
		_run(sim, 4.0)
		check((_lost(foe) > 0.0) == (up >= 200.0 and up <= 700.0), "거리 %d" % up)
	var both: BattleSim = _sim(CATAPULT)
	var close: BattleUnit = _foe(both, GOLEM, 100.0)
	var far: BattleUnit = _foe(both, GOLEM, 400.0)
	_run(both, 3.0)
	check(_lost(close) == 0.0 and _lost(far) > 0.0, "가까운 적이 있어도 먼 적을 쏨")


func test_catapult_hits_an_area() -> void:
	var sim: BattleSim = _sim(CATAPULT)
	var center: BattleUnit = _foe(sim, GOLEM, 300.0)
	var near: BattleUnit = _foe(sim, GOLEM, 300.0, 85.0)
	var out: BattleUnit = _foe(sim, GOLEM, 300.0, -95.0)
	_run(sim, 2.0)
	check(_lost(center) > 0.0 and _lost(near) == _lost(center) and _lost(out) == 0.0, "반지름 90까지 맞음")
	var air: BattleSim = _sim(CATAPULT)
	var flyer: BattleUnit = _foe(air, GOLEM, 300.0, 0.0, Combat.Place.AIR)
	_run(air, 4.0)
	check(_lost(flyer) == 0.0, "공중은 못 때림")


func test_catapult_stuns_sometimes() -> void:
	var stunned: int = 0
	var hits: int = 0
	for random_seed: int in 200:
		var sim: BattleSim = _sim(CATAPULT)
		sim._rng.seed = random_seed
		var foe: BattleUnit = _foe(sim, SKELETON, 300.0)
		while _lost(foe) == 0.0:
			sim.step()
		hits += 1
		stunned += int(foe.has_effect(StatusEffects.STUN))
	check(stunned > hits * 0.12 and stunned < hits * 0.28, "20%%쯤 기절함 (%d / %d)" % [stunned, hits])


func test_ballista_pierces_three() -> void:
	var sim: BattleSim = _sim(BALLISTA)
	var row: Array[BattleUnit] = []
	for i: int in 4:
		row.append(_foe(sim, GOLEM, 200.0 + 80.0 * i))
	var beside: BattleUnit = _foe(sim, GOLEM, 280.0, 60.0)
	_run(sim, 2.0)
	check(row.map(func(foe: BattleUnit) -> bool: return _lost(foe) > 0.0) == [true, true, true, false], "한 줄에 4명이 있어도 가까운 3명만 맞음")
	check(_lost(beside) == 0.0, "줄에서 비킨 적은 안 맞음")


func test_ballista_brings_flyers_down() -> void:
	var sim: BattleSim = _sim(BALLISTA)
	var flyer: BattleUnit = _foe(sim, GOLEM, 300.0, 0.0, Combat.Place.AIR)
	while _lost(flyer) == 0.0 and sim._ticks < 200:
		sim.step()
	check(flyer.place == Combat.Place.GROUND and flyer.is_grounded and flyer.can_act(), "맞으면 땅에 떨어지고, 땅에서 싸울 수 있음")
	_run(sim, 2.9)
	check(flyer.place == Combat.Place.GROUND, "3초 동안 땅에 있음")
	_run(sim, 0.3)
	check(flyer.place == Combat.Place.AIR, "그 뒤에 다시 남")
	flyer.position = Vector2(Field.wall_cell_width() * 2.5, Field.WALL_Y)
	flyer.effects[StatusEffects.FALL] = 1.0
	sim._land_or_fly(flyer)
	check(flyer.on_wall and not flyer.can_act(), "성벽 위에 떨어지면 다시 날 때까지 꼼짝 못 함")
	flyer.effects.clear()
	sim._land_or_fly(flyer)
	check(flyer.place == Combat.Place.AIR, "풀리면 다시 남")
