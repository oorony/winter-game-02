extends TestCase
## 겹치지 않기와 길 찾기 (docs/combat.md 2번)

const CONFIG: BattleConfig = preload("res://data/battle.tres")
const MELEE: UnitData = preload("res://data/units/melee.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const SLIME: UnitData = preload("res://data/enemies/slime.tres")
const GOLEM: UnitData = preload("res://data/enemies/golem.tres")
## 이만큼까지 겹친 것은 눈에 보이지 않는다 (px)
const UNSEEN: float = 1.0


func _tough(unit: UnitData, damage: float = 0.0) -> UnitData:
	var copy: UnitData = unit.duplicate()
	copy.stats = unit.stats.duplicate()
	copy.stats.max_hp = 100000.0
	copy.stats.ad = damage
	return copy


func _zone(kind: Combat.ZoneKind, unit: UnitData, count: int, y: float) -> Zone:
	var zone: Zone = Zone.new()
	zone.kind = kind
	zone.rect = Rect2(0.0, y, Field.SIZE.x, 80.0)
	for i: int in count:
		zone.add(unit)
	return zone


## 적이 한꺼번에 나온 전투
func _sim(zones: Array[Zone], enemy: UnitData, count: int, random_seed: int = 1) -> BattleSim:
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy = enemy
	entry.count = count
	entry.interval = 0.0
	var wave: WaveData = WaveData.new()
	wave.entries = [entry]
	var sim: BattleSim = BattleSim.new()
	sim.setup(zones, wave, random_seed)
	sim.step()
	return sim


func _enemies(sim: BattleSim) -> Array[BattleUnit]:
	return sim.units.filter(func(unit: BattleUnit) -> bool: return unit.is_enemy)


func _run(sim: BattleSim, seconds: float) -> void:
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()


## 땅 위의 유닛 가운데 가장 많이 겹친 둘이 겹친 거리 (px)
func _worst(sim: BattleSim) -> float:
	var worst: float = 0.0
	for a: BattleUnit in sim.units:
		for b: BattleUnit in sim.units:
			if a.uid < b.uid and not a.on_wall and not b.on_wall:
				worst = maxf(worst, a.data.body_radius + b.data.body_radius - a.position.distance_to(b.position))
	return worst


func test_ten_enemies_do_not_overlap_on_one_unit() -> void:
	# 모두 붙잡아야 지나가지 않고 둘러싼다
	var holder: UnitData = _tough(MELEE)
	holder.block = 10
	var sim: BattleSim = _sim([_zone(Combat.ZoneKind.GATE, holder, 1, 600.0)], _tough(SKELETON), 10)
	for i: int in 10:
		_enemies(sim)[i].position = Vector2(700.0 + 25.0 * i, 500.0)
	var worst: float = 0.0
	for i: int in 300:
		sim.step()
		worst = maxf(worst, _worst(sim))
	check(worst < UNSEEN, "열 마리가 한 명에게 몰려도 겹치지 않음 (%.2f)" % worst)
	var ally: BattleUnit = sim.units[0]
	var fighting: int = _enemies(sim).filter(func(enemy: BattleUnit) -> bool: return enemy.distance_to(ally) <= enemy.reach()).size()
	check(fighting >= 4, "뒤에 온 적은 옆으로 돌아 자리를 찾음 (%d마리)" % fighting)


func test_fighting_units_in_one_spot_are_pushed_apart() -> void:
	# 싸우는 유닛은 걷지 않으므로, 밀어내지 않으면 계속 겹쳐 있다
	var sim: BattleSim = _sim([_zone(Combat.ZoneKind.GATE, _tough(MELEE), 1, 600.0)], _tough(SKELETON), 4)
	for enemy: BattleUnit in _enemies(sim):
		enemy.position = sim.units[0].position + Vector2(0.0, -30.0)
	_run(sim, 2.0)
	check(_worst(sim) < UNSEEN, "한 점에 겹쳐 싸우고 있어도 떨어짐 (%.2f)" % _worst(sim))


func test_big_enemies_take_more_room() -> void:
	var widths: Array[float] = []
	for enemy: UnitData in [SKELETON, SLIME, GOLEM]:
		var sim: BattleSim = _sim([], _tough(enemy), 2)
		for i: int in 2:
			_enemies(sim)[i].position = Vector2(800.0 + i, 300.0)
		_run(sim, 2.0)
		widths.append(_enemies(sim)[0].position.distance_to(_enemies(sim)[1].position))
	check(widths[0] < widths[1] and widths[1] < widths[2], "해골, 슬라임, 골렘 순서로 넓게 섬")


func test_crowd_waits_behind_the_wall_without_entering_it() -> void:
	var sim: BattleSim = _sim([], _tough(SLIME), 80)
	_run(sim, 25.0)
	check(_worst(sim) < UNSEEN, "80마리가 성벽에 몰려도 겹치지 않음 (%.2f)" % _worst(sim))
	check(_enemies(sim).all(func(enemy: BattleUnit) -> bool: return enemy.position.y <= Field.WALL_Y - CONFIG.wall_contact), "멀쩡한 성벽 속으로 밀려 들어가지 않음")


func test_crowd_goes_through_a_new_hole() -> void:
	var sim: BattleSim = _sim([], _tough(SKELETON), 12)
	for i: int in 12:
		_enemies(sim)[i].position = Vector2(300.0 + 25.0 * (i % 6), 900.0 + 25.0 * (i / 6))
	_run(sim, 3.0)
	check(_enemies(sim).all(func(enemy: BattleUnit) -> bool: return enemy.position.y < Field.WALL_Y), "뚫린 곳이 없으면 앞의 성벽을 침")
	sim.wall.damage(2, INF)
	var worst: float = 0.0
	for i: int in 800:
		sim.step()
		worst = maxf(worst, _worst(sim))
		for enemy: BattleUnit in _enemies(sim):
			if absf(enemy.position.y - Field.WALL_Y) < CONFIG.wall_contact:
				check(sim.wall.is_open(BattleWall.cell_at(enemy.position.x)), "구멍으로만 지나감")
	check(_enemies(sim).all(func(enemy: BattleUnit) -> bool: return enemy.position.y > Field.WALL_Y), "구멍이 생기면 다시 길을 찾아 모두 들어옴")
	check(worst < UNSEEN, "좁은 구멍에서도 겹치지 않음 (%.2f)" % worst)


func test_everyone_gets_home_after_a_fight() -> void:
	var sim: BattleSim = _sim([_zone(Combat.ZoneKind.GATE, _tough(MELEE, 30.0), 60, 800.0)], SKELETON, 20)
	sim._spawns.append({"time": 1000.0, "enemy": SKELETON, "order": 0})
	for i: int in 20:
		_enemies(sim)[i].position = Vector2(500.0 + 30.0 * i, 650.0)
	var farthest: float = 0.0
	while not _enemies(sim).is_empty() and sim.result == Combat.Result.RUNNING:
		sim.step()
		farthest = sim.units.reduce(func(most: float, unit: BattleUnit) -> float: return maxf(most, unit.position.distance_to(unit.home)), farthest)
	_run(sim, 15.0)
	var lost: int = sim.units.filter(func(unit: BattleUnit) -> bool: return unit.position.distance_to(unit.home) > UNSEEN).size()
	check(farthest > 30.0 and lost == 0, "빽빽한 줄에서도 모두 제자리로 돌아옴 (못 돌아온 유닛 %d)" % lost)


func test_golem_is_not_stopped_by_a_line_inside() -> void:
	var sim: BattleSim = _sim([_zone(Combat.ZoneKind.GATE, _tough(MELEE), 66, 1400.0)], _tough(GOLEM), 1)
	var golem: BattleUnit = _enemies(sim)[0]
	golem.position = Vector2(800.0, 1200.0)
	var slowest: float = INF
	while golem.position.distance_to(Field.KEEP) > CONFIG.keep_radius + golem.data.body_radius + golem.reach() + 5.0 and sim.result == Combat.Result.RUNNING:
		var before: Vector2 = golem.position
		sim.step()
		slowest = minf(slowest, before.distance_to(golem.position))
	check(sim.result == Combat.Result.RUNNING and slowest > GOLEM.stats.move_speed * BattleSim.TICK * 0.9, "골렘은 유닛을 밀치고 왕의 건물로 감")
	# 막 맞아서 밀린 유닛은 잠깐 겹칠 수 있다
	_run(sim, 1.0)
	check(_worst(sim) < UNSEEN, "밀린 유닛은 비켜 서서 겹치지 않음 (%.2f)" % _worst(sim))


func test_same_crowd_same_result() -> void:
	var ends: Array = [3, 3, 4].map(func(random_seed: int) -> Array:
		var sim: BattleSim = _sim([_zone(Combat.ZoneKind.GATE, MELEE, 20, 800.0)], SKELETON, 30, random_seed)
		_run(sim, 25.0)
		return sim.units.map(func(unit: BattleUnit) -> Vector2: return unit.position))
	check(ends[0] == ends[1] and ends[0] != ends[2], "같은 번호면 비켜 서는 것도 똑같음")


func test_every_unit_takes_room_and_can_still_reach() -> void:
	var enemies: Array[UnitData] = [SKELETON, SLIME, GOLEM]
	for file: String in ResourceLoader.list_directory("res://data/units"):
		var unit: UnitData = load("res://data/units/" + file)
		check(unit.body_radius > 0.0, "%s: 자리를 차지함" % unit.display_name)
		for enemy: UnitData in enemies:
			check(unit.longest_reach() > 0.0 and enemy.longest_reach() > 0.0, "%s, %s: 붙으면 서로 때릴 수 있음" % [unit.display_name, enemy.display_name])
	check(enemies.all(func(enemy: UnitData) -> bool: return enemy.body_radius > 0.0), "적도 자리를 차지함")
