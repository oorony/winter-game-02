extends TestCase
## 자동 전투. 화면 없이 전투를 끝까지 돌려 본다.

const MELEE: UnitData = preload("res://data/units/melee.tres")
const RANGED: UnitData = preload("res://data/units/ranged.tres")
const RAIDER: UnitData = preload("res://data/enemies/raider.tres")


func _zone(kind: Combat.ZoneKind, unit: UnitData, count: int) -> Zone:
	var zone: Zone = Zone.new()
	zone.kind = kind
	zone.rect = Rect2(650.0, 960.0, 300.0, 80.0) if kind == Combat.ZoneKind.WALL else Rect2(650.0, 800.0, 300.0, 80.0)
	for i: int in count:
		zone.add(unit)
	return zone


func _wave(count: int, start_time: float = 0.0, interval: float = 0.5) -> WaveData:
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy = RAIDER
	entry.count = count
	entry.start_time = start_time
	entry.interval = interval
	var wave: WaveData = WaveData.new()
	wave.entries = [entry]
	return wave


func _sim(zones: Array[Zone], wave: WaveData, random_seed: int = 1) -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup(zones, wave, random_seed)
	return sim


## 끝까지 돌리고, 일어난 일을 전부 글자로 남긴다.
func _run(sim: BattleSim) -> String:
	var log: PackedStringArray = []
	var limit: int = ceili(sim.config.time_limit / BattleSim.TICK) + 1
	for i: int in limit:
		if sim.result != Combat.Result.RUNNING:
			break
		sim.step()
		for event: Dictionary in sim.events:
			log.append("%d %s %s %s" % [i, event["type"], event.get("from", event.get("uid")), event.get("to", "")])
	for unit: BattleUnit in sim.units:
		log.append("%d %s %s" % [unit.uid, unit.position, unit.hp])
	return "\n".join(log)


func _enemies(sim: BattleSim) -> Array[BattleUnit]:
	return sim.units.filter(func(unit: BattleUnit) -> bool: return unit.is_enemy)


func test_same_seed_gives_same_battle() -> void:
	var zones: Array[Zone] = [_zone(Combat.ZoneKind.WALL, RANGED, 5), _zone(Combat.ZoneKind.GATE, MELEE, 5)]
	var first: String = _run(_sim(zones, _wave(12), 7))
	check(first == _run(_sim(zones, _wave(12), 7)), "같은 배치와 seed면 모든 일이 똑같음")
	check(first != _run(_sim(zones, _wave(12), 8)), "seed가 다르면 다르게 흘러감")


func test_no_allies_loses() -> void:
	var sim: BattleSim = _sim([], _wave(1))
	_run(sim)
	check(sim.result == Combat.Result.LOSE, "적이 하나뿐이어도 아군이 없으면 패배")
	check(sim.keep_hp == 0.0, "왕의 건물이 함락됨")


func test_strong_defense_wins_with_keep_untouched() -> void:
	var sim: BattleSim = _sim([_zone(Combat.ZoneKind.WALL, RANGED, 20), _zone(Combat.ZoneKind.GATE, MELEE, 20)], _wave(10))
	_run(sim)
	check(sim.result == Combat.Result.WIN, "적을 모두 쓰러뜨리면 승리")
	check(sim.keep_hp == sim.config.keep_max_hp, "왕의 건물은 그대로")
	check(_enemies(sim).is_empty(), "남은 적이 없음")


func test_battle_always_ends() -> void:
	var harmless: UnitData = RAIDER.duplicate(true)
	harmless.stats.ad = 0.0
	var wave: WaveData = _wave(3)
	wave.entries[0].enemy = harmless
	var sim: BattleSim = _sim([], wave)
	_run(sim)
	check(sim.result == Combat.Result.LOSE, "아무도 못 이기는 전투도 제한 시간에 끝남")
	sim.step()
	check(sim.events.is_empty(), "끝난 뒤에는 아무 일도 일어나지 않음")


func test_enemies_spawn_on_schedule_and_walk_down() -> void:
	var sim: BattleSim = _sim([], _wave(2, 1.0, 1.0))
	for i: int in 20:
		sim.step()
	check(sim.units.is_empty(), "1초 전에는 아무도 없음")
	sim.step()
	check(sim.units.size() == 1, "1초에 첫 번째가 나옴")
	var start: Vector2 = sim.units[0].position
	for i: int in 20:
		sim.step()
	check(sim.units.size() == 2, "2초에 두 번째가 나옴")
	check(sim.units[0].position.y > start.y and sim.units[0].position.x == start.x, "아래로 곧게 내려옴")


func test_wall_ranged_attacks_before_enemy_reaches_wall() -> void:
	var sim: BattleSim = _sim([_zone(Combat.ZoneKind.WALL, RANGED, 1)], _wave(1))
	check(_first_attack_y(sim, 1) < Field.WALL_Y - 100.0, "성벽에 오기 전에 쏨")


func test_wall_melee_attacks_only_enemy_at_wall() -> void:
	var sim: BattleSim = _sim([_zone(Combat.ZoneKind.WALL, MELEE, 20)], _wave(6))
	var spots: Array = sim.units.map(func(unit: BattleUnit) -> Vector2: return unit.position)
	check(_first_attack_y(sim, 20) >= Field.WALL_Y - 50.0, "적이 성벽 바로 앞에 와야 공격")
	var stayed: bool = sim.units.all(func(unit: BattleUnit) -> bool: return unit.is_enemy or unit.position in spots)
	check(stayed, "성벽 위 근접은 자리를 떠나지 않음")


## uid가 allies 이하인 아군이 처음 때린 적의 y. 한 번도 못 때리면 NAN이라 비교가 항상 실패한다.
func _first_attack_y(sim: BattleSim, allies: int) -> float:
	while sim.result == Combat.Result.RUNNING:
		var before: Dictionary = {}
		sim.step()
		for unit: BattleUnit in sim.units:
			before[unit.uid] = unit.position.y
		for event: Dictionary in sim.events:
			if event["type"] == &"attack" and event["from"] <= allies and before.has(event["to"]):
				return before[event["to"]]
	return NAN


func test_gate_melee_blocks_enemies() -> void:
	var sim: BattleSim = _sim([_zone(Combat.ZoneKind.GATE, MELEE, 20)], _wave(10))
	var passed: bool = false
	while sim.result == Combat.Result.RUNNING:
		sim.step()
		for enemy: BattleUnit in _enemies(sim):
			passed = passed or enemy.position.y > Field.WALL_Y
	check(sim.result == Combat.Result.WIN, "성문 앞 근접만으로 막아 냄")
	check(not passed, "아무도 성문을 지나가지 못함")


func test_enemies_pass_only_through_gate() -> void:
	var sim: BattleSim = _sim([], _wave(10))
	var half: float = sim.config.gate_width / 2.0
	var last: Dictionary = {}
	var crossed: int = 0
	while sim.result == Combat.Result.RUNNING:
		sim.step()
		for enemy: BattleUnit in sim.units:
			if enemy.position.y > Field.WALL_Y and last.get(enemy.uid, INF) <= Field.WALL_Y:
				crossed += 1
				check(absf(enemy.position.x - Field.GATE_X) <= half + 0.01, "%d번 적이 성문으로 지나감" % enemy.uid)
			last[enemy.uid] = enemy.position.y
	check(crossed > 0, "성문을 지난 적이 있음")
