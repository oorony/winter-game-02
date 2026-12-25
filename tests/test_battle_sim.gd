extends TestCase
## 자동 전투. 화면 없이 한 판을 끝까지 돌려서 확인한다.

const SOLDIER: UnitData = preload("res://data/units/soldier.tres")
const ARCHER: UnitData = preload("res://data/units/archer.tres")
const RAIDER: UnitData = preload("res://data/enemies/test_raider.tres")
const TEST_WAVE: WaveData = preload("res://data/waves/test_wave.tres")

const WALL_RECT: Rect2 = Rect2(300.0, 960.0, 300.0, 80.0)
const GATE_RECT: Rect2 = Rect2(650.0, 760.0, 300.0, 160.0)


func _zone(kind: Combat.ZoneKind, rect: Rect2, unit: UnitData, count: int) -> Zone:
	var zone: Zone = Zone.new()
	zone.kind = kind
	zone.rect = rect
	for i: int in count:
		zone.add(unit)
	return zone


## 성벽 위 궁수 20명, 성문 앞 보병 20명
func _defense() -> Array[Zone]:
	return [
		_zone(Combat.ZoneKind.WALL, WALL_RECT, ARCHER, 20),
		_zone(Combat.ZoneKind.GATE, GATE_RECT, SOLDIER, 20),
	]


func _wave(count: int, interval: float = 0.5) -> WaveData:
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy = RAIDER
	entry.count = count
	entry.interval = interval
	var wave: WaveData = WaveData.new()
	wave.entries = [entry]
	return wave


func _start(zones: Array[Zone], wave: WaveData, random_seed: int = 1) -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup(zones, wave, random_seed)
	return sim


## 끝날 때까지 돌리고, 매 step의 유닛 위치와 체력을 글자로 모아 돌려준다.
func _run_to_end(sim: BattleSim) -> String:
	var record: PackedStringArray = []
	while sim.result == Combat.Result.RUNNING:
		sim.step()
		for unit: BattleUnit in sim.units:
			record.append("%d %s %s" % [unit.uid, unit.position, unit.hp])
		record.append("%s %s" % [sim.keep_hp, sim.events.size()])
	return "\n".join(record)


func _first(sim: BattleSim, is_enemy: bool) -> BattleUnit:
	for unit: BattleUnit in sim.units:
		if unit.is_enemy == is_enemy:
			return unit
	return null


func test_same_placement_and_seed_gives_same_battle() -> void:
	var first: String = _run_to_end(_start(_defense(), TEST_WAVE, 7))
	var second: String = _run_to_end(_start(_defense(), TEST_WAVE, 7))
	var other_seed: String = _run_to_end(_start(_defense(), TEST_WAVE, 8))
	check(first == second, "seed가 같으면 처음부터 끝까지 같음")
	check(first != other_seed, "seed가 다르면 적이 나오는 곳이 다름")


func test_no_allies_loses() -> void:
	var sim: BattleSim = _start([], TEST_WAVE)
	_run_to_end(sim)
	check(sim.result == Combat.Result.LOSE, "아군이 없으면 LOSE")
	check(sim.keep_hp == 0.0, "왕의 건물 체력이 0")
	check(sim.elapsed() < sim.rules.max_time, "시간 초과가 아니라 함락으로 짐")


func test_good_defense_wins() -> void:
	var sim: BattleSim = _start(_defense(), TEST_WAVE)
	_run_to_end(sim)
	check(sim.result == Combat.Result.WIN, "궁수 20명과 보병 20명이면 WIN")
	check(sim.keep_hp > 0.0, "왕의 건물이 남아 있음")


func test_battle_always_ends_before_time_limit() -> void:
	var placements: Array = [
		[_zone(Combat.ZoneKind.WALL, WALL_RECT, SOLDIER, 5)],
		[_zone(Combat.ZoneKind.WALL, WALL_RECT, ARCHER, 5)],
		[_zone(Combat.ZoneKind.GATE, GATE_RECT, SOLDIER, 8)],
		[_zone(Combat.ZoneKind.GATE, GATE_RECT, ARCHER, 8)],
	]
	for i: int in placements.size():
		for random_seed: int in 3:
			var zones: Array[Zone] = []
			zones.assign(placements[i])
			var sim: BattleSim = _start(zones, TEST_WAVE, random_seed)
			_run_to_end(sim)
			check(sim.elapsed() < sim.rules.max_time, "배치 %d, seed %d: 서로 못 때리고 멈추지 않음" % [i, random_seed])


func test_time_limit_ends_battle_that_cannot_finish() -> void:
	var harmless: UnitData = RAIDER.duplicate()
	harmless.skills = []
	var wave: WaveData = _wave(1)
	wave.entries[0].enemy = harmless
	var sim: BattleSim = _start([], wave)
	_run_to_end(sim)
	check(sim.result == Combat.Result.LOSE, "아무도 못 때리는 전투도 끝남")


func test_wave_spawns_on_schedule() -> void:
	var sim: BattleSim = _start([], _wave(3, 1.0))
	sim.step()
	check(sim.units.size() == 1, "시작하자마자 1마리")
	check(sim.units[0].position.y >= Field.SPAWN_Y and sim.units[0].position.y < Field.SPAWN_Y + 10.0, "SPAWN_Y에서 나옴")
	for i: int in 19:
		sim.step()
	check(sim.units.size() == 1, "1초 직전까지 1마리")
	sim.step()
	check(sim.units.size() == 2, "1초 뒤 2마리")


func test_enemy_crosses_wall_only_through_gate() -> void:
	var sim: BattleSim = _start([], _wave(20, 0.0))
	var crossed: bool = false
	var outside_gate: bool = false
	while sim.result == Combat.Result.RUNNING:
		sim.step()
		for unit: BattleUnit in sim.units:
			if absf(unit.position.y - Field.WALL_Y) < sim.rules.wall_half_thickness:
				crossed = true
				if absf(unit.position.x - Field.GATE_X) > sim.rules.gate_half_width + 0.01:
					outside_gate = true
	check(crossed, "성문을 지나감")
	check(not outside_gate, "성벽을 뚫고 지나가지 않음")


func test_wall_archer_shoots_far_but_wall_soldier_waits() -> void:
	for case: Array in [[ARCHER, true], [SOLDIER, false]]:
		var data: UnitData = case[0]
		var sim: BattleSim = _start([_zone(Combat.ZoneKind.WALL, WALL_RECT, data, 1)], _wave(1))
		sim.step()
		var ally: BattleUnit = _first(sim, false)
		var enemy: BattleUnit = _first(sim, true)
		enemy.position = Vector2(ally.position.x, 700.0)
		sim.step()
		var attacked: bool = sim.events.any(func(event: Dictionary) -> bool: return event["from"] == ally.uid)
		check(attacked == case[1], "%s: 성벽에서 260 떨어진 적" % data.display_name)


func test_wall_soldier_fights_enemy_at_wall_and_stays_on_it() -> void:
	# 적이 다가와 주지 않도록 제자리에 세워 두고, 아군이 옆으로 가서 때리는지 본다
	var still: UnitData = RAIDER.duplicate()
	still.stats = RAIDER.stats.duplicate()
	still.stats.move_speed = 0.0
	var wave: WaveData = _wave(1)
	wave.entries[0].enemy = still
	var sim: BattleSim = _start([_zone(Combat.ZoneKind.WALL, WALL_RECT, SOLDIER, 1)], wave)
	sim.step()
	var ally: BattleUnit = _first(sim, false)
	var enemy: BattleUnit = _first(sim, true)
	var start_y: float = ally.position.y
	enemy.position = Vector2(WALL_RECT.position.x + 10.0, 940.0)
	var attacked: bool = false
	for i: int in 100:
		sim.step()
		attacked = attacked or sim.events.any(func(event: Dictionary) -> bool: return event.get("from") == ally.uid)
	check(attacked, "성벽에 붙은 적을 때림")
	check(ally.position.y == start_y, "성벽에서 내려오지 않음")


func test_gate_soldiers_hold_enemies_in_front_of_wall() -> void:
	var sim: BattleSim = _start([_zone(Combat.ZoneKind.GATE, GATE_RECT, SOLDIER, 20)], _wave(5))
	var passed: bool = false
	while sim.result == Combat.Result.RUNNING:
		sim.step()
		for unit: BattleUnit in sim.units:
			passed = passed or (unit.is_enemy and unit.position.y > Field.WALL_Y)
	check(sim.result == Combat.Result.WIN, "적 5마리를 막아냄")
	check(not passed, "성문을 지나간 적이 없음")


func test_both_sides_can_fall_in_same_step() -> void:
	var sim: BattleSim = _start([_zone(Combat.ZoneKind.GATE, GATE_RECT, SOLDIER, 1)], _wave(1))
	sim.step()
	var ally: BattleUnit = _first(sim, false)
	var enemy: BattleUnit = _first(sim, true)
	enemy.position = ally.position
	ally.hp = 1.0
	enemy.hp = 1.0
	sim.step()
	var deaths: Array = sim.events.filter(func(event: Dictionary) -> bool: return event["type"] == &"death")
	check(deaths.size() == 2, "동시에 때리면 둘 다 쓰러짐")
	check(sim.units.is_empty(), "쓰러진 유닛은 units에서 빠짐")


func test_enemies_meeting_inside_gate_can_reach_each_other() -> void:
	var sim: BattleSim = _start([_zone(Combat.ZoneKind.GATE, GATE_RECT, SOLDIER, 1)], _wave(1))
	sim.step()
	var ally: BattleUnit = _first(sim, false)
	var enemy: BattleUnit = _first(sim, true)
	ally.position = Vector2(Field.GATE_X - 90.0, Field.WALL_Y)
	enemy.position = Vector2(Field.GATE_X + 90.0, Field.WALL_Y)
	for i: int in 60:
		sim.step()
	check(ally.hp < SOLDIER.stats.max_hp and enemy.hp < RAIDER.stats.max_hp, "성문 안에서도 서로 다가가 때림")


func test_nothing_happens_after_battle_ends() -> void:
	var sim: BattleSim = _start([], _wave(0))
	sim.step()
	check(sim.result == Combat.Result.WIN, "적이 없는 웨이브는 WIN")
	var ended_at: float = sim.elapsed()
	sim.step()
	check(sim.elapsed() == ended_at and sim.events.is_empty(), "끝난 뒤에는 step을 불러도 그대로")
