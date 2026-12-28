extends TestCase
## 특별 행동과 적의 사기 (이슈 #164). 규칙은 docs/combat.md 5번. 실제 적이 아니라 시험용 유닛에 끼워 본다

const MELEE: UnitData = preload("res://data/units/melee.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const CONFIG: BattleConfig = preload("res://data/battle.tres")
const Move: Dictionary = BattleUnit.Move


## 아무리 맞아도 쓰러지지 않고, 때려도 아프지 않은 복사본
func _tough(unit: UnitData, parts: Behavior = null) -> UnitData:
	var copy: UnitData = unit.duplicate()
	copy.mana_skill = null
	copy.stats = unit.stats.duplicate()
	copy.stats.max_hp = 100000.0
	copy.stats.ad = 1.0
	copy.behavior = parts
	return copy


## 제자리에 서 있기만 하는 아군. block이 0이면 붙잡지 않는다
func _dummy(block: int = 0, weight: int = 2) -> UnitData:
	var copy: UnitData = _tough(MELEE)
	copy.stats.move_speed = 0.0
	copy.block = block
	copy.weight = weight
	copy.hits = Combat.Place.GROUND if block > 0 else 0
	return copy


func _sim() -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": SKELETON, "order": 0})
	return sim


func _run(sim: BattleSim, seconds: float) -> void:
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()


## done이 참이 될 때까지 돌린다. 끝내 참이 되지 않으면 false
func _run_until(sim: BattleSim, done: Callable, seconds: float = 20.0) -> bool:
	for i: int in roundi(seconds / BattleSim.TICK):
		if done.call():
			return true
		sim.step()
	return done.call()


func _charger() -> Behavior:
	var parts: Behavior = Behavior.new()
	parts.charge_range = 250.0
	parts.charge_ready_time = 0.5
	parts.charge_rest_time = 5.0
	parts.charge_speed_rate = 5.0
	parts.charge_power = 3.0
	parts.charge_push = 120.0
	return parts


# --- 돌진 ---

func test_charge_waits_then_runs_and_shoves() -> void:
	var sim: BattleSim = _sim()
	var ally: BattleUnit = sim._add_unit(_dummy(), false, Vector2(800.0, 600.0))
	var enemy: BattleUnit = sim._add_unit(_tough(SKELETON, _charger()), true, Vector2(800.0, 300.0))
	check(_run_until(sim, func() -> bool: return enemy.move == Move.READY), "가까워지면 돌진을 준비함")
	var start: Vector2 = enemy.position
	_run(sim, 0.4)
	check(enemy.position == start and ally.hp == ally.start_hp, "달리기 전에 잠깐 멈춤")
	check(_run_until(sim, func() -> bool: return enemy.move == Move.CHARGE, 1.0), "멈춘 뒤 달림")
	var before: Vector2 = enemy.position
	sim.step()
	check_near(enemy.position.distance_to(before), 65.0 * 5.0 * BattleSim.TICK, 0.1, "다섯 배로 빠르게 달림")
	check(_run_until(sim, func() -> bool: return ally.hp < ally.start_hp, 2.0) and enemy.move == Move.NONE, "부딪히면 치고 멈춤")
	_run(sim, 0.5)
	check_near(ally.position.y, 660.0, 1.0, "무게 2인 상대를 절반인 60만큼 밀쳐냄")
	check(enemy.charge_wait > 0.0 and enemy.move == Move.NONE, "바로 다시 돌진하지 않음")


func test_running_unit_is_not_blocked() -> void:
	var sim: BattleSim = _sim()
	var goal: BattleUnit = sim._add_unit(_dummy(), false, Vector2(800.0, 600.0))
	var blocker: BattleUnit = sim._add_unit(_dummy(3), false, Vector2(840.0, 520.0))
	var parts: Behavior = _charger()
	parts.aims = [Behavior.Aim.WEAKEST]
	goal.hp = 50000.0
	var enemy: BattleUnit = sim._add_unit(_tough(SKELETON, parts), true, Vector2(800.0, 380.0))
	var was_blocked: bool = false
	for i: int in 60:
		sim.step()
		was_blocked = was_blocked or (enemy.move == Move.CHARGE and enemy.blocked_by != 0)
		if goal.hp < 50000.0:
			break
	check(goal.hp < 50000.0 and not was_blocked and blocker.blocking == 0, "붙잡는 유닛 곁을 달려서 지나감")


func test_fast_charge_does_not_skip_over() -> void:
	var sim: BattleSim = _sim()
	var ally: BattleUnit = sim._add_unit(_dummy(), false, Vector2(800.0, 500.0))
	var parts: Behavior = _charger()
	parts.charge_speed_rate = 60.0
	sim._add_unit(_tough(SKELETON, parts), true, Vector2(800.0, 300.0))
	_run(sim, 1.0)
	check(ally.hp < ally.start_hp, "한 step에 상대를 지나칠 만큼 빨라도 부딪힘")


func test_charge_stops_at_the_wall() -> void:
	var sim: BattleSim = _sim()
	var ally: BattleUnit = sim._add_unit(_dummy(), false, Vector2(300.0, 960.0))
	var enemy: BattleUnit = sim._add_unit(_tough(SKELETON, _charger()), true, Vector2(300.0, 780.0))
	_run_until(sim, func() -> bool: return enemy.move == Move.CHARGE)
	ally.position.x = 1200.0
	_run(sim, 3.0)
	check(enemy.position.y <= Field.WALL_Y - CONFIG.wall_contact and enemy.move != Move.CHARGE, "빗나가도 성벽을 뚫고 가지 않음")


# --- 스쳐지나가기, 밀어내기 ---

func test_dodger_hits_leaves_and_returns() -> void:
	var sim: BattleSim = _sim()
	var parts: Behavior = Behavior.new()
	parts.dodge_time = 1.0
	parts.aims = [Behavior.Aim.WEAKEST]
	var ally: BattleUnit = sim._add_unit(_dummy(3), false, Vector2(800.0, 600.0))
	var enemy: BattleUnit = sim._add_unit(_tough(SKELETON, parts), true, Vector2(800.0, 400.0))
	check(_run_until(sim, func() -> bool: return ally.hp < ally.start_hp), "먼저 때림")
	var first: float = ally.hp
	_run(sim, 0.9)
	check(enemy.distance_to(ally) > 45.0 and enemy.blocked_by == 0 and ally.hp == first, "붙잡는 유닛에게서도 빠져나옴 (%.0f)" % enemy.distance_to(ally))
	check(_run_until(sim, func() -> bool: return ally.hp < first, 5.0), "다시 와서 때림")


func test_push_moves_light_units_farther() -> void:
	var moved: Array[float] = []
	for weight: int in [1, 3, 5]:
		var sim: BattleSim = _sim()
		var parts: Behavior = Behavior.new()
		parts.push = 60.0
		var ally: BattleUnit = sim._add_unit(_dummy(1, weight), false, Vector2(800.0, 600.0))
		sim._add_unit(_tough(SKELETON, parts), true, Vector2(800.0, 570.0))
		_run_until(sim, func() -> bool: return ally.hp < ally.start_hp, 3.0)
		_run(sim, 0.3)
		moved.append(ally.position.y - 600.0)
	check_near(moved[0], 60.0, 1.0, "무게 1은 그대로 밀림")
	check_near(moved[1], 20.0, 1.0, "무게 3은 3분의 1만 밀림")
	check_near(moved[2], 12.0, 1.0, "무게 5는 5분의 1만 밀림")


func test_push_stops_at_walls_and_spares_the_wall_top() -> void:
	var sim: BattleSim = _sim()
	var pusher: BattleUnit = sim._add_unit(_tough(SKELETON), true, Vector2(300.0, 900.0))
	var ground: BattleUnit = sim._add_unit(_dummy(), false, Vector2(300.0, 930.0))
	var top: BattleUnit = sim._add_unit(_dummy(), false, Vector2(500.0, 990.0))
	top.place = Combat.Place.WALL
	sim._push(pusher, ground, 1000.0)
	sim._push(pusher, top, 1000.0)
	for i: int in 20:
		sim._slide_pushed()
	check(ground.position.y > 930.0 and ground.position.y <= Field.WALL_Y - CONFIG.wall_contact and ground.pushed == Vector2.ZERO, "성벽에 막히면 멈춤")
	check(top.position == Vector2(500.0, 990.0), "성벽 위의 유닛은 밀리지 않음")


# --- 뒷줄로 뛰기 ---

func _leaper() -> Behavior:
	var parts: Behavior = Behavior.new()
	parts.leap_range = 300.0
	parts.leap_speed = 400.0
	return parts


func test_leaps_over_the_front_row_once() -> void:
	var sim: BattleSim = _sim()
	for x: float in [770.0, 800.0, 830.0]:
		sim._add_unit(_dummy(1), false, Vector2(x, 600.0))
	var back: BattleUnit = sim._add_unit(_dummy(), false, Vector2(800.0, 720.0))
	var enemy: BattleUnit = sim._add_unit(_tough(SKELETON, _leaper()), true, Vector2(800.0, 300.0))
	check(_run_until(sim, func() -> bool: return enemy.move == Move.LEAP), "앞줄이 가까워지면 뜀")
	check(enemy.place == Combat.Place.AIR and enemy.blocked_by == 0, "뛰는 동안은 공중")
	check(_run_until(sim, func() -> bool: return enemy.move == Move.NONE, 2.0) and enemy.place == Combat.Place.GROUND, "내려오면 지상")
	check(enemy.position.y > 650.0 and enemy.distance_to(back) < 1.0, "앞줄을 넘어 뒤의 유닛 곁에 내림")
	enemy.position = Vector2(800.0, 450.0)
	var leapt: bool = _run_until(sim, func() -> bool: return enemy.move == Move.LEAP, 3.0)
	check(not leapt, "한 번만 뜀")


func test_does_not_leap_without_a_back_row() -> void:
	var sim: BattleSim = _sim()
	for x: float in [770.0, 800.0, 830.0]:
		sim._add_unit(_dummy(1), false, Vector2(x, 600.0))
	# 성벽 너머의 유닛에게는 뛰지 못한다
	sim._add_unit(_dummy(), false, Vector2(800.0, 1050.0))
	var enemy: BattleUnit = sim._add_unit(_tough(SKELETON, _leaper()), true, Vector2(800.0, 480.0))
	_run(sim, 3.0)
	check(not enemy.has_leapt and enemy.blocked_by != 0, "나란히 선 앞줄뿐이면 뛰지 않고 싸움")


func test_stunned_leaper_falls_and_stays_down() -> void:
	var sim: BattleSim = _sim()
	sim._add_unit(_dummy(), false, Vector2(800.0, 600.0))
	sim._add_unit(_dummy(), false, Vector2(800.0, 720.0))
	var enemy: BattleUnit = sim._add_unit(_tough(SKELETON, _leaper()), true, Vector2(800.0, 470.0))
	_run_until(sim, func() -> bool: return enemy.move == Move.LEAP)
	enemy.effects[StatusEffects.STUN] = 0.5
	_run(sim, 0.1)
	check(enemy.place == Combat.Place.GROUND and enemy.move == Move.NONE, "뛰다가 기절하면 떨어짐")
	_run(sim, 1.0)
	check(enemy.place == Combat.Place.GROUND, "풀려도 다시 날지 않음")


# --- 도망과 사기 ---

func test_flees_once_when_hurt() -> void:
	var sim: BattleSim = _sim()
	var parts: Behavior = Behavior.new()
	parts.flee_hp = 0.3
	parts.flee_time = 2.0
	var ally: BattleUnit = sim._add_unit(_dummy(1), false, Vector2(800.0, 600.0))
	var enemy: BattleUnit = sim._add_unit(_tough(SKELETON, parts), true, Vector2(800.0, 570.0))
	_run(sim, 1.0)
	check(enemy.blocked_by == ally.uid and not enemy.has_fled, "멀쩡하면 싸움")
	enemy.hp = 29000.0
	_run(sim, 1.9)
	check(enemy.move == Move.WITHDRAW and enemy.distance_to(ally) > 80.0, "체력이 낮으면 물러남 (%.0f)" % enemy.distance_to(ally))
	check(_run_until(sim, func() -> bool: return enemy.blocked_by == ally.uid, 6.0), "다시 와서 싸움")
	_run(sim, 2.0)
	check(enemy.move == Move.NONE, "한 번만 물러남")


func _wolf(is_leader: bool = false, is_scared: bool = true) -> UnitData:
	var parts: Behavior = Behavior.new()
	parts.pack = &"wolves"
	parts.is_leader = is_leader
	parts.gets_scared = is_scared
	return _tough(SKELETON, parts)


func test_pack_backs_off_when_the_leader_dies() -> void:
	var sim: BattleSim = _sim()
	sim._add_unit(_dummy(), false, Vector2(800.0, 700.0))
	var boss: BattleUnit = sim._add_unit(_wolf(true), true, Vector2(800.0, 500.0))
	var near: BattleUnit = sim._add_unit(_wolf(), true, Vector2(900.0, 500.0))
	var far: BattleUnit = sim._add_unit(_wolf(), true, Vector2(800.0 + CONFIG.rout_radius + 100.0, 500.0))
	var brave: BattleUnit = sim._add_unit(_wolf(false, false), true, Vector2(700.0, 500.0))
	boss.hp = 0.0
	sim.step()
	var from: float = near.position.y
	check(near.move == Move.WITHDRAW and far.move == Move.NONE and brave.move == Move.NONE, "가까이 있고 사기가 있는 적만 물러남")
	_run(sim, CONFIG.rout_time - 0.1)
	check(near.move == Move.WITHDRAW and near.position.y < from - 50.0, "정한 시간 동안 물러남")
	from = near.position.y
	_run(sim, 2.0)
	check(near.move == Move.NONE and near.position.y > from, "다시 옴")
	var second: BattleUnit = sim._add_unit(_wolf(true), true, near.position + Vector2(50.0, 0.0))
	second.hp = 0.0
	sim.step()
	check(near.move == Move.NONE, "한 무리에 한 번만")


func test_pack_backs_off_after_many_deaths() -> void:
	for gap: float in [0.1, CONFIG.rout_window]:
		var sim: BattleSim = _sim()
		sim._add_unit(_dummy(), false, Vector2(800.0, 700.0))
		var left: BattleUnit = sim._add_unit(_wolf(), true, Vector2(800.0, 300.0))
		for i: int in CONFIG.rout_deaths:
			var other: BattleUnit = sim._add_unit(_wolf(), true, Vector2(850.0, 300.0))
			other.hp = 0.0
			if i == CONFIG.rout_deaths - 1:
				check(left.move == Move.NONE, "모자라면 물러나지 않음")
			sim.step()
			_run(sim, gap if i < CONFIG.rout_deaths - 1 else 0.0)
		check((left.move == Move.WITHDRAW) == (gap < 1.0), "짧은 시간에 많이 죽을 때만 물러남")


func test_taunt_stops_special_moves() -> void:
	var sim: BattleSim = _sim()
	var ally: BattleUnit = sim._add_unit(_dummy(), false, Vector2(800.0, 700.0))
	var enemy: BattleUnit = sim._add_unit(_tough(SKELETON, _charger()), true, Vector2(800.0, 500.0))
	enemy.start_move(Move.WITHDRAW, 5.0)
	enemy.effects[StatusEffects.TAUNT] = 1.0
	enemy.taunted_by = ally.uid
	var from: float = enemy.position.y
	sim.step()
	check(enemy.move == Move.NONE and enemy.position.y > from, "물러나다가도 도발에 걸리면 돌아섬")


func test_same_seed_gives_the_same_battle() -> void:
	var ends: Array[Array] = []
	var parts: Behavior = _charger()
	parts.dodge_time = 0.5
	parts.push = 30.0
	parts.leap_range = 200.0
	parts.leap_speed = 300.0
	parts.flee_hp = 0.3
	parts.flee_time = 1.0
	parts.gets_scared = true
	for i: int in 2:
		var sim: BattleSim = _sim()
		for x: int in 12:
			@warning_ignore("integer_division")
			sim._add_unit(MELEE, false, Vector2(700.0 + 40.0 * (x % 6), 700.0 + 60.0 * (x / 6)))
		var beast: UnitData = SKELETON.duplicate()
		beast.behavior = parts
		for x: int in 20:
			sim._add_unit(beast, true, Vector2(500.0 + 30.0 * x, 200.0))
		_run(sim, 30.0)
		check(sim.units.all(func(unit: BattleUnit) -> bool: return Rect2(Vector2.ZERO, Field.SIZE).has_point(unit.position) and unit.position.is_finite()), "전장을 벗어나지 않음")
		ends.append(sim.units.map(func(unit: BattleUnit) -> Array: return [unit.uid, unit.position, unit.hp]))
	check(ends[0] == ends[1] and not ends[0].is_empty(), "결과가 같음")
