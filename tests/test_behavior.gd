extends TestCase
## 행동 부품: 노리는 상대, 다가가는 법, 무리 (docs/combat.md 5번). 실제 적이 아니라 시험용 유닛에 끼워 본다

const MELEE: UnitData = preload("res://data/units/melee.tres")
const RANGED: UnitData = preload("res://data/units/ranged.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const CENTER: Vector2 = Vector2(800.0, 500.0)
const BUILDING: int = Combat.Place.BUILDING
const GROUND: int = Combat.Place.GROUND
const WALL: int = Combat.Place.WALL


## 아무리 맞아도 쓰러지지 않고, 때려도 아프지 않은 복사본
func _tough(unit: UnitData, parts: Behavior = null) -> UnitData:
	var copy: UnitData = unit.duplicate()
	copy.mana_skill = null
	copy.stats = unit.stats.duplicate()
	copy.stats.max_hp = 100000.0
	copy.stats.ad = 1.0
	copy.behavior = parts
	return copy


## 제자리에 서 있기만 하고, 붙잡지 않는 아군
func _dummy(unit: UnitData = MELEE) -> UnitData:
	var copy: UnitData = _tough(unit)
	copy.stats.move_speed = 0.0
	copy.block = 0
	copy.hits = 0
	copy.hits_from_wall = 0
	return copy


func _aiming(aims: Array[Behavior.Aim]) -> Behavior:
	var parts: Behavior = Behavior.new()
	parts.aims = aims
	return parts


func _sim() -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": SKELETON, "order": 0})
	return sim


func _run(sim: BattleSim, seconds: float) -> void:
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()


func _is_hurt(unit: BattleUnit) -> bool:
	return unit.hp < unit.start_hp


# --- 노리는 상대 ---

func test_empty_parts_change_nothing() -> void:
	var ends: Array[Vector2] = []
	for parts: Behavior in [null, Behavior.new()]:
		var sim: BattleSim = _sim()
		sim._add_unit(_tough(MELEE), false, CENTER)
		var enemy: BattleUnit = sim._add_unit(_tough(SKELETON, parts), true, Vector2(850.0, 200.0))
		_run(sim, 12.0)
		ends.append(enemy.position)
	check(ends[0] == ends[1], "빈 부품을 끼우면 부품이 없을 때와 같음")


func test_goes_past_others_to_the_weakest_or_toughest() -> void:
	for aim: Behavior.Aim in [Behavior.Aim.WEAKEST, Behavior.Aim.TOUGHEST]:
		var sim: BattleSim = _sim()
		var near: BattleUnit = sim._add_unit(_dummy(), false, Vector2(780.0, 300.0))
		var goal: BattleUnit = sim._add_unit(_dummy(), false, Vector2(1000.0, 600.0))
		goal.start_with(10000.0 if aim == Behavior.Aim.WEAKEST else 200000.0)
		var enemy: BattleUnit = sim._add_unit(_tough(SKELETON, _aiming([aim])), true, Vector2(800.0, 200.0))
		_run(sim, 10.0)
		check(_is_hurt(goal) and not _is_hurt(near), "가까운 유닛을 지나쳐 노리는 상대를 때림")
		# 노리던 상대보다 더 알맞은 상대가 나와도 바꾸지 않는다
		near.hp = 1.0 if aim == Behavior.Aim.WEAKEST else 900000.0
		_run(sim, 1.0)
		check(enemy.target_uid == goal.uid, "한번 고른 상대를 계속 노림")
		goal.hp = 0.0
		_run(sim, 1.0)
		check(enemy.target_uid == near.uid, "쓰러지면 다시 고름")


func test_aim_range_limits_the_search() -> void:
	for sight: float in [100.0, 600.0]:
		var sim: BattleSim = _sim()
		var parts: Behavior = _aiming([Behavior.Aim.WEAKEST])
		parts.aim_range = sight
		sim._add_unit(_dummy(), false, CENTER)
		var enemy: BattleUnit = sim._add_unit(_tough(SKELETON, parts), true, Vector2(500.0, 200.0))
		sim.step()
		check((enemy.aim_uid != 0) == (sight > 500.0), "정한 거리 안에서만 찾음")


func test_weakest_behind_the_wall_waits_for_a_hole() -> void:
	var sim: BattleSim = _sim()
	var inside: BattleUnit = sim._add_unit(_dummy(), false, Vector2(300.0, 1200.0))
	var enemy: BattleUnit = sim._add_unit(_tough(SKELETON, _aiming([Behavior.Aim.WEAKEST])), true, Vector2(300.0, 900.0))
	_run(sim, 3.0)
	check(enemy.aim_uid == 0 and is_equal_approx(enemy.position.x, 300.0) and sim.wall.hp_ratio(2) < 1.0, "갈 길이 없으면 성벽을 침")
	sim.wall.damage(5, 10000.0)
	sim.step()
	check(enemy.aim_uid == inside.uid, "구멍이 나면 안쪽의 유닛을 노림")


func test_wall_top_first_then_the_keep() -> void:
	var sim: BattleSim = _sim()
	var giant: UnitData = _tough(SKELETON, _aiming([Behavior.Aim.WALL_TOP, Behavior.Aim.BUILDING]))
	giant.hits = GROUND | WALL | BUILDING
	var archer: BattleUnit = sim._add_unit(_dummy(RANGED), false, Vector2(1000.0, Field.WALL_Y - 20.0))
	archer.place = Combat.Place.WALL
	var enemy: BattleUnit = sim._add_unit(giant, true, Vector2(800.0, 900.0))
	_run(sim, 6.0)
	check(enemy.target_uid == archer.uid and _is_hurt(archer), "성벽 위의 유닛 아래로 가서 때림")
	check(sim.wall.hp_ratio(5) == 1.0 and sim.wall.hp_ratio(6) == 1.0, "그동안 성벽은 치지 않음")
	archer.hp = 0.0
	_run(sim, 3.0)
	check(sim.wall.hp_ratio(BattleWall.cell_at(enemy.position.x)) < 1.0, "성벽 위가 비면 성벽을 침")


func test_building_part_ignores_units_and_blocks() -> void:
	var sim: BattleSim = _sim()
	var blocker: UnitData = _tough(MELEE)
	blocker.stats.move_speed = 0.0
	var ally: BattleUnit = sim._add_unit(blocker, false, Vector2(790.0, 500.0))
	var enemy: BattleUnit = sim._add_unit(_tough(SKELETON, _aiming([Behavior.Aim.BUILDING])), true, Vector2(820.0, 400.0))
	for i: int in 200:
		sim.step()
		check(enemy.blocked_by == 0 and ally.blocking == 0, "붙잡히지 않음")
	check(enemy.position.y > 700.0, "유닛을 지나쳐 감")


func test_hole_part_runs_to_a_far_hole() -> void:
	for parts: Behavior in [null, _aiming([Behavior.Aim.HOLE])]:
		var sim: BattleSim = _sim()
		sim.wall.damage(9, 10000.0)
		var enemy: BattleUnit = sim._add_unit(_tough(SKELETON, parts), true, Vector2(200.0, 900.0))
		_run(sim, 25.0)
		check(sim._is_inside(enemy.position) == (parts != null), "옆 칸이 아니어도 구멍으로 들어감")
	var closed: BattleSim = _sim()
	closed._add_unit(_tough(SKELETON, _aiming([Behavior.Aim.HOLE])), true, Vector2(200.0, 960.0))
	_run(closed, 3.0)
	check(closed.wall.hp_ratio(1) < 1.0, "구멍이 없으면 앞의 성벽을 침")


func test_allies_can_use_aims_too() -> void:
	var sim: BattleSim = _sim()
	var archer: BattleUnit = sim._add_unit(_tough(RANGED, _aiming([Behavior.Aim.TOUGHEST])), false, CENTER)
	var still: UnitData = _dummy(SKELETON)
	sim._add_unit(still, true, Vector2(800.0, 440.0))
	var tough: BattleUnit = sim._add_unit(still, true, Vector2(800.0, 350.0))
	tough.start_with(200000.0)
	var far: BattleUnit = sim._add_unit(still, true, Vector2(100.0, 100.0))
	far.start_with(900000.0)
	_run(sim, 2.0)
	check(archer.target_uid == tough.uid and archer.position == CENTER, "사거리 안에서 가장 튼튼한 적을 때리고, 멀리 쫓아가지 않음")


# --- 다가가는 법 ---

func test_keeps_range_and_backs_off() -> void:
	var sim: BattleSim = _sim()
	var parts: Behavior = Behavior.new()
	parts.approach = Behavior.Approach.KEEP_RANGE
	parts.keep_distance = 120.0
	var shooter: UnitData = _tough(RANGED, parts)
	var ally: BattleUnit = sim._add_unit(_dummy(), false, Vector2(800.0, 700.0))
	var enemy: BattleUnit = sim._add_unit(shooter, true, Vector2(800.0, 100.0))
	while not _is_hurt(ally) and enemy.position.y < 680.0:
		sim.step()
	var spot: Vector2 = enemy.position
	check(enemy.distance_to(ally) > enemy.reach() - 5.0, "사거리 끝에서 쏘기 시작함")
	_run(sim, 3.0)
	check(enemy.position == spot, "다가가지 않고 멈춰서 쏨")
	ally.position = enemy.position + Vector2(0.0, 60.0)
	var hp: float = ally.hp
	_run(sim, 4.0)
	check(enemy.distance_to(ally) >= 120.0 - 5.0 and enemy.position.y < spot.y, "가까이 오면 물러남")
	check(ally.hp < hp, "물러나면서도 쏨")


func test_blocked_shooter_cannot_back_off() -> void:
	var sim: BattleSim = _sim()
	var parts: Behavior = Behavior.new()
	parts.approach = Behavior.Approach.KEEP_RANGE
	parts.keep_distance = 120.0
	var blocker: UnitData = _tough(MELEE)
	blocker.stats.move_speed = 0.0
	sim._add_unit(blocker, false, CENTER)
	var enemy: BattleUnit = sim._add_unit(_tough(RANGED, parts), true, CENTER - Vector2(0.0, 26.0))
	_run(sim, 2.0)
	check(enemy.blocked_by != 0 and enemy.position.distance_to(CENTER) < 40.0, "붙잡히면 멈춰서 싸움")


func test_flanks_on_the_emptier_side() -> void:
	for crowd_side: float in [-1.0, 1.0]:
		var sim: BattleSim = _sim()
		var parts: Behavior = _aiming([Behavior.Aim.WEAKEST])
		parts.approach = Behavior.Approach.FLANK
		parts.flank_width = 250.0
		var goal: BattleUnit = sim._add_unit(_dummy(), false, Vector2(800.0, 800.0))
		goal.start_with(1000.0)
		for i: int in 3:
			sim._add_unit(_dummy(), false, Vector2(800.0 + crowd_side * (60.0 + 40.0 * i), 760.0))
		var enemy: BattleUnit = sim._add_unit(_tough(SKELETON, parts), true, Vector2(800.0, 150.0))
		var farthest: float = 0.0
		for i: int in 400:
			sim.step()
			farthest = maxf(farthest, (enemy.position.x - 800.0) * -crowd_side)
		check(farthest > 80.0, "유닛이 적은 쪽으로 돌아서 옴 (%.0f)" % farthest)
		check(_is_hurt(goal), "돌아서 와도 상대에게 닿음")


func test_wanders_but_arrives() -> void:
	var sim: BattleSim = _sim()
	var parts: Behavior = Behavior.new()
	parts.approach = Behavior.Approach.WANDER
	parts.wander_angle = 50.0
	parts.wander_time = 2.0
	sim.wall.damage(5, 10000.0)
	var enemy: BattleUnit = sim._add_unit(_tough(SKELETON, parts), true, Vector2(800.0, 200.0))
	var turns: int = 0
	var last: float = 0.0
	for i: int in 200:
		var before: float = enemy.position.x
		sim.step()
		var side: float = signf(enemy.position.x - before)
		if side != 0.0 and side != last:
			turns += 1
			last = side
	check(turns >= 8, "좌우로 흔들리며 감 (%d번)" % turns)
	var full: float = sim.keep_hp
	_run(sim, 35.0)
	check(sim.keep_hp < full, "구멍을 지나 왕의 건물까지 닿음")


# --- 무리 ---

## 흩어져 나온 적 여섯이 얼마 뒤에 옆으로 퍼진 폭
func _spread_after(parts: Behavior, seconds: float) -> float:
	var sim: BattleSim = _sim()
	for i: int in 6:
		sim._add_unit(_tough(SKELETON, parts), true, Vector2(600.0 + 75.0 * i, 150.0))
	_run(sim, seconds)
	var xs: Array = sim.units.map(func(unit: BattleUnit) -> float: return unit.position.x)
	return xs.max() - xs.min()


func test_cohesion_gathers_the_pack() -> void:
	var parts: Behavior = Behavior.new()
	parts.cohere = 1.0
	var loose: float = _spread_after(Behavior.new(), 8.0)
	var tight: float = _spread_after(parts, 8.0)
	check(tight < loose * 0.6, "동료 가운데로 모임 (%.0f -> %.0f)" % [loose, tight])


func test_alignment_turns_with_the_pack() -> void:
	for strength: float in [0.0, 2.0]:
		var sim: BattleSim = _sim()
		var parts: Behavior = Behavior.new()
		parts.align = strength
		parts.pack = &"test"
		# 구멍으로 비스듬히 가는 동료들 옆에서, 혼자 곧장 내려가던 적
		sim.wall.damage(9, 10000.0)
		var runner: Behavior = _aiming([Behavior.Aim.HOLE])
		runner.pack = &"test"
		runner.align = 0.001
		for i: int in 4:
			sim._add_unit(_tough(SKELETON, runner), true, Vector2(200.0 + 30.0 * i, 700.0))
		var single: BattleUnit = sim._add_unit(_tough(SKELETON, parts), true, Vector2(250.0, 740.0))
		_run(sim, 2.0)
		check((single.position.x > 280.0) == (strength > 0.0), "정렬을 켜면 옆의 동료와 같은 쪽으로 감 (%.0f)" % single.position.x)


func test_packs_do_not_mix_and_stop_while_fighting() -> void:
	var sim: BattleSim = _sim()
	var parts: Behavior = Behavior.new()
	parts.cohere = 1.0
	var mine: BattleUnit = sim._add_unit(_tough(SKELETON, parts), true, Vector2(500.0, 200.0))
	var stranger: Behavior = parts.duplicate()
	stranger.pack = &"other"
	sim._add_unit(_tough(SKELETON, stranger), true, Vector2(560.0, 200.0))
	_run(sim, 3.0)
	check(is_equal_approx(mine.position.x, 500.0), "다른 무리에는 끌리지 않음")
	var friend: BattleUnit = sim._add_unit(_tough(SKELETON, parts), true, mine.position + Vector2(60.0, 0.0))
	sim.step()
	sim.step()
	check(mine.position.x > 500.0, "같은 무리에는 끌림")
	var ally: BattleUnit = sim._add_unit(_dummy(), false, mine.position + Vector2(0.0, 200.0))
	mine.target_uid = ally.uid
	check(sim._is_fighting(mine) and sim._steer(mine, ally.position, ally) == ally.position, "상대에게 다가가 싸울 때는 꺼짐")
	check(not sim._is_fighting(friend), "싸울 상대가 없는 동료는 그대로")


func test_follows_the_leader_until_it_dies() -> void:
	var sim: BattleSim = _sim()
	var boss_parts: Behavior = Behavior.new()
	boss_parts.is_leader = true
	boss_parts.pack = &"wolves"
	var boss_data: UnitData = _tough(SKELETON, boss_parts)
	boss_data.stats.move_speed = 0.0
	var boss: BattleUnit = sim._add_unit(boss_data, true, Vector2(400.0, 300.0))
	var parts: Behavior = Behavior.new()
	parts.pack = &"wolves"
	parts.follow_distance = 100.0
	var follower: BattleUnit = sim._add_unit(_tough(SKELETON, parts), true, Vector2(900.0, 300.0))
	_run(sim, 12.0)
	check(follower.distance_to(boss) <= 105.0, "대장 곁에 머무름 (%.0f)" % follower.distance_to(boss))
	boss.hp = 0.0
	_run(sim, 6.0)
	check(follower.position.y > 550.0, "대장이 없으면 하던 대로 성벽으로 감")


func test_same_seed_gives_the_same_battle_with_parts() -> void:
	var parts: Behavior = _aiming([Behavior.Aim.WEAKEST, Behavior.Aim.HOLE])
	parts.approach = Behavior.Approach.WANDER
	parts.wander_angle = 30.0
	parts.align = 0.5
	parts.cohere = 0.5
	var ends: Array[Array] = []
	for i: int in 2:
		var sim: BattleSim = _sim()
		for x: int in 4:
			sim._add_unit(MELEE, false, Vector2(700.0 + 60.0 * x, 800.0))
		var rat: UnitData = SKELETON.duplicate()
		rat.behavior = parts
		for x: int in 20:
			sim._add_unit(rat, true, Vector2(300.0 + 50.0 * x, 200.0))
		_run(sim, 20.0)
		ends.append(sim.units.map(func(unit: BattleUnit) -> Array: return [unit.uid, unit.position, unit.hp]))
	check(ends[0] == ends[1] and not ends[0].is_empty(), "결과가 같음")
