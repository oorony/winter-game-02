extends TestCase
## 대포 (이슈 #246, docs/defenses.md 3번)

const CANNON: DefenseData = preload("res://data/defenses/cannon.tres")
const CATAPULT: DefenseData = preload("res://data/defenses/catapult.tres")
const ARCHER: UnitData = preload("res://data/units/ranged.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const GOLEM: UnitData = preload("res://data/enemies/golem.tres")
const SLIME: UnitData = preload("res://data/enemies/slime.tres")
const CELL: int = 2


## 성벽 한 칸에 병사가 탄 시설 여러 대를 세운 전투. 적은 나오지 않는다
func _sim(data: DefenseData = CANNON, count: int = 1, crew: UnitData = ARCHER, old_wall: BattleWall = null) -> BattleSim:
	var zone: Zone = Zone.new()
	zone.kind = Combat.ZoneKind.WALL
	zone.rect = Rect2(Field.wall_cell_width() * CELL, 960.0, Field.wall_cell_width(), 80.0)
	for i: int in count:
		var defense: Defense = Defense.new(data)
		if crew != null:
			defense.board(crew.duplicate())
		check(zone.place_defense(defense, Vector2i(i % 2 * 2, floori(i / 2.0))), "한 칸에 %d대째 놓음" % (i + 1))
	var sim: BattleSim = BattleSim.new()
	sim.setup([zone], WaveData.new(), 1, old_wall)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": SKELETON, "order": 0})
	return sim


## 걷지 않고 잘 죽지 않는 적. up: 시설에서 위쪽으로 떨어진 거리 (몸 바깥끼리)
func _foe(sim: BattleSim, data: UnitData, up: float, side: float = 0.0, max_hp: float = 100000.0) -> BattleUnit:
	var still: UnitData = data.duplicate()
	still.stats = data.stats.duplicate()
	still.stats.move_speed = 0.0
	still.stats.max_hp = max_hp
	var body: BattleUnit = sim.defenses[0]
	return sim._add_unit(still, true, body.position + Vector2(side, -up - body.data.body_radius - data.body_radius))


func _run(sim: BattleSim, seconds: float) -> void:
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()


func _lost(foe: BattleUnit) -> float:
	return foe.start_hp - foe.hp


func test_damage() -> void:
	# 기획서 5번 표의 초당 피해 x 8초
	var expected: Dictionary[UnitData, float] = {SKELETON: 13.8, GOLEM: 9.8, SLIME: 8.1}
	for enemy: UnitData in expected:
		var sim: BattleSim = _sim()
		var foe: BattleUnit = _foe(sim, enemy, 300.0)
		_run(sim, 4.0)
		check(absf(_lost(foe) / 8.0 - expected[enemy]) < 0.06, "%s에게 초당 %.2f" % [enemy.display_name, _lost(foe) / 8.0])
		_run(sim, 8.0)
		check(absf(_lost(foe) / 16.0 - expected[enemy]) < 0.06, "8초마다 한 번 쏨")


func test_reach_and_area() -> void:
	for up: float in [10.0, 440.0, 460.0]:
		var sim: BattleSim = _sim()
		var foe: BattleUnit = _foe(sim, GOLEM, up)
		_run(sim, 2.0)
		check((_lost(foe) > 0.0) == (up <= 450.0), "거리 %d" % up)
	var many: BattleSim = _sim()
	var center: BattleUnit = _foe(many, GOLEM, 300.0)
	var near: BattleUnit = _foe(many, GOLEM, 300.0, 75.0)
	var out: BattleUnit = _foe(many, GOLEM, 300.0, -85.0)
	_run(many, 2.0)
	check(_lost(center) > 0.0 and _lost(near) == _lost(center) and _lost(out) == 0.0, "반지름 80까지 맞음")
	var empty: BattleSim = _sim(CANNON, 1, null)
	var foe: BattleUnit = _foe(empty, GOLEM, 300.0)
	_run(empty, 10.0)
	check(_lost(foe) == 0.0 and empty.wall.hp_ratio(CELL) == 1.0, "병사가 없으면 쏘지 않고 성벽도 그대로")


func test_heavy_enemies_slide_less() -> void:
	var slides: Array[float] = []
	for enemy: UnitData in [SKELETON, GOLEM]:
		var sim: BattleSim = _sim()
		var foe: BattleUnit = _foe(sim, enemy, 200.0)
		var before: Vector2 = foe.position
		_run(sim, 3.0)
		check(foe.position.y < before.y and absf(foe.position.x - before.x) < 1.0, "%s: 대포의 반대쪽으로 밀림" % enemy.display_name)
		slides.append(before.distance_to(foe.position))
		check(absf(slides.back() - CANNON.attack.push / enemy.weight) < 1.0, "무게로 나눈 만큼 밀림 (%.0f)" % slides.back())
	check(slides[1] < slides[0], "무거운 적은 덜 밀림")
	var stone: BattleSim = _sim(CATAPULT)
	var still: BattleUnit = _foe(stone, SKELETON, 300.0)
	var spot: Vector2 = still.position
	_run(stone, 3.0)
	check(_lost(still) > 0.0 and still.position == spot, "투석기는 밀지 않음")


func test_half_are_stunned() -> void:
	var stunned: int = 0
	for random_seed: int in 200:
		var sim: BattleSim = _sim()
		sim._rng.seed = random_seed
		var foe: BattleUnit = _foe(sim, SKELETON, 100.0)
		while _lost(foe) == 0.0 and sim._ticks < 200:
			sim.step()
		stunned += int(foe.has_effect(StatusEffects.STUN))
	check(stunned > 75 and stunned < 125, "절반쯤 기절함 (%d / 200)" % stunned)


func test_the_wall_wears_down() -> void:
	var full: float = BattleSim.new().config.wall_cell_hp
	for count: int in [1, 4]:
		var sim: BattleSim = _sim(CANNON, count)
		_foe(sim, GOLEM, 200.0)
		_run(sim, 2.0)
		check(is_equal_approx((1.0 - sim.wall.hp_ratio(CELL)) * full, 5.0 * count), "%d대가 한 번씩 쏘면 %d 닳음" % [count, 5 * count])
		check(sim.wall.hp_ratio(CELL - 1) == 1.0 and sim.wall.hp_ratio(CELL + 1) == 1.0, "옆 칸은 그대로")
		_run(sim, 8.0)
		check(is_equal_approx((1.0 - sim.wall.hp_ratio(CELL)) * full, 10.0 * count), "쏠 때마다 닳음")
	var stone: BattleSim = _sim(CATAPULT)
	_foe(stone, GOLEM, 300.0)
	_run(stone, 2.0)
	check(stone.wall.hp_ratio(CELL) == 1.0, "투석기는 성벽이 닳지 않음")


func test_a_worn_wall_breaks_but_the_cannon_stays() -> void:
	var worn: BattleWall = BattleWall.new(BattleSim.new().config)
	worn.damage(CELL, BattleSim.new().config.wall_cell_hp - 5.0)
	var sim: BattleSim = _sim(CANNON, 1, ARCHER, worn)
	var foe: BattleUnit = _foe(sim, GOLEM, 200.0)
	_run(sim, 2.0)
	check(sim.wall.state_of(CELL) == BattleWall.State.BROKEN, "다 닳으면 구멍이 남")
	var before: float = foe.hp
	_run(sim, 8.0)
	check(sim.defenses[0].hp > 0.0 and foe.hp < before, "구멍만 났으면 대포는 계속 쏨")


## 성벽 안의 적은 노리지도, 범위로 맞히지도 못한다
func test_enemies_inside_are_safe() -> void:
	for data: DefenseData in [CANNON, CATAPULT]:
		var sim: BattleSim = _sim(data)
		var inside: BattleUnit = _foe(sim, GOLEM, 0.0)
		inside.position = sim.defenses[0].position + Vector2(0.0, 300.0)
		check(sim._is_inside(inside.position), "성벽 안에 있음")
		_run(sim, 4.0)
		check((_lost(inside) > 0.0) == (data == CATAPULT), "%s: 성벽 안의 적" % data.display_name)
		check(sim.wall.hp_ratio(CELL) == 1.0, "쏠 상대가 없으면 성벽도 안 닳음")
	var both: BattleSim = _sim()
	var out: BattleUnit = _foe(both, GOLEM, 300.0)
	var near: BattleUnit = _foe(both, GOLEM, 300.0)
	var edge: float = Field.WALL_Y
	out.position = Vector2(both.defenses[0].position.x, edge - 35.0)
	near.position = Vector2(both.defenses[0].position.x, edge + 35.0)
	var spot: Vector2 = near.position
	both._land(both.defenses[0], out, CANNON.attack, 1.0)
	check(_lost(out) > 0.0 and _lost(near) == 0.0 and near.pushed == Vector2.ZERO and near.position == spot, "포탄의 범위에 걸친 안쪽의 적은 안 맞고 안 밀림")
	both._land(both.defenses[0], near, CANNON.attack, 1.0)
	check(_lost(near) == 0.0, "나는 동안 안으로 들어간 적도 안 맞음")


func test_the_forge_makes_it_after_iron() -> void:
	var rules: ForgeRules = load("res://data/forge.tres")
	check(CANNON in rules.defenses and CANNON.opens_with == DefenseData.Opening.IRON, "대장간 목록에 있고 철 연구로 열림")
