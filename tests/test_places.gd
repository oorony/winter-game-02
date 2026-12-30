extends TestCase
## 있는 곳과 때릴 수 있는 곳, 노리던 상대 유지 (docs/combat.md 2번)

const MELEE: UnitData = preload("res://data/units/melee.tres")
const RANGED: UnitData = preload("res://data/units/ranged.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const GOLEM: UnitData = preload("res://data/enemies/golem.tres")
const GROUND: int = Combat.Place.GROUND
const WALL: int = Combat.Place.WALL
const AIR: int = Combat.Place.AIR
const BUILDING: int = Combat.Place.BUILDING


## 아무리 맞아도 쓰러지지 않고, 때려도 아프지 않은 복사본
func _tough(unit: UnitData) -> UnitData:
	var copy: UnitData = unit.duplicate()
	copy.stats = unit.stats.duplicate()
	copy.stats.max_hp = 100000.0
	copy.stats.ad = 1.0
	return copy


## 아직 없는, 날아다니는 적. 시험할 때만 쓴다
func _flyer(hits: int = GROUND | BUILDING) -> UnitData:
	var copy: UnitData = _tough(SKELETON)
	copy.place = Combat.Place.AIR
	copy.hits = hits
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


func _is_hurt(unit: BattleUnit) -> bool:
	return unit.hp < unit.data.stats.max_hp


func test_melee_ignores_flyers() -> void:
	var sim: BattleSim = _sim()
	var melee: BattleUnit = sim._add_unit(_tough(MELEE), false, Vector2(800.0, 500.0))
	var flyer: BattleUnit = sim._add_unit(_flyer(), true, Vector2(800.0, 490.0))
	var walker: BattleUnit = sim._add_unit(_tough(SKELETON), true, Vector2(800.0, 400.0))
	sim.step()
	check(melee.target_uid == walker.uid, "바로 옆을 나는 적을 두고 땅 위의 적을 노림")
	_run(sim, 2.0)
	check(not _is_hurt(flyer) and _is_hurt(walker), "나는 적은 때리지 못함")


func test_ranged_hits_flyers() -> void:
	var sim: BattleSim = _sim()
	sim._add_unit(_tough(RANGED), false, Vector2(800.0, 500.0))
	var flyer: BattleUnit = sim._add_unit(_flyer(), true, Vector2(800.0, 400.0))
	_run(sim, 0.5)
	check(_is_hurt(flyer), "원거리는 나는 적도 때림")


func test_melee_on_wall_hits_what_is_on_the_wall() -> void:
	for on_wall: bool in [true, false]:
		var sim: BattleSim = _sim()
		var melee: BattleUnit = sim._add_unit(_tough(MELEE), false, Vector2(800.0, Field.WALL_Y))
		melee.place = Combat.Place.WALL if on_wall else Combat.Place.GROUND
		# 성벽 위에 내려앉은 적
		var landed: BattleUnit = sim._add_unit(_flyer(), true, Vector2(810.0, Field.WALL_Y))
		landed.place = Combat.Place.WALL
		check(melee.can_hit(landed) == on_wall, "성벽 위의 적은 성벽 위의 근접만 때림")
		landed.place = Combat.Place.GROUND
		check(melee.can_hit(landed), "땅 위의 적은 어디서든 때림")
		landed.place = Combat.Place.AIR
		check(not melee.can_hit(landed), "나는 적은 어디서도 못 때림")


func test_only_some_enemies_hit_units_on_wall() -> void:
	for hits: int in [GROUND | BUILDING, GROUND | WALL | BUILDING]:
		var sim: BattleSim = _sim()
		var archer: BattleUnit = sim._add_unit(_tough(RANGED), false, Vector2(800.0, Field.WALL_Y - 10.0))
		archer.place = Combat.Place.WALL
		var enemy: UnitData = _tough(SKELETON)
		enemy.hits = hits
		sim._add_unit(enemy, true, Vector2(800.0, Field.WALL_Y - 30.0))
		sim.step()
		check(_is_hurt(archer) == (hits & WALL != 0), "때릴 수 있는 곳에 성벽 위가 있는 적만 때림")


func test_flyer_crosses_the_wall_and_other_units() -> void:
	var sim: BattleSim = _sim()
	var flyer: BattleUnit = sim._add_unit(_flyer(BUILDING), true, Vector2(300.0, 800.0))
	var below: BattleUnit = sim._add_unit(_tough(SKELETON), true, Vector2(300.0, 811.0))
	below.effects[StatusEffects.STUN] = INF
	below.status[Combat.Status.SHOCK] = 100.0
	var spot: Vector2 = below.position
	var full: float = sim.keep_hp
	var steps: int = ceili(flyer.position.distance_to(Field.KEEP) / flyer.data.stats.move_speed / BattleSim.TICK)
	for i: int in steps:
		sim.step()
	check(not sim.wall.is_open(BattleWall.cell_at(300.0)) and flyer.position.y > Field.WALL_Y, "멀쩡한 성벽을 넘어감")
	check(sim.keep_hp < full, "돌아가지 않고 곧장 왕의 건물로 감")
	check(below.position.distance_to(spot) < 1.0, "땅 위의 유닛은 밀리지 않음")


func test_frozen_or_stunned_flyer_falls_until_it_recovers() -> void:
	for effect: StringName in [StatusEffects.FREEZE, StatusEffects.STUN]:
		var sim: BattleSim = _sim()
		var melee: BattleUnit = sim._add_unit(_tough(MELEE), false, Vector2(800.0, 500.0))
		var flyer: BattleUnit = sim._add_unit(_flyer(), true, Vector2(800.0, 470.0))
		sim.step()
		check(flyer.place == Combat.Place.AIR and not _is_hurt(flyer), "%s 전에는 날고 있어서 근접이 못 때림" % effect)
		flyer.effects[effect] = 2.0
		sim.step()
		check(flyer.place == Combat.Place.GROUND, "%s: 땅에 떨어짐" % effect)
		_run(sim, 1.5)
		check(_is_hurt(flyer) and melee.target_uid == flyer.uid, "%s: 떨어져 있는 동안 근접이 때림" % effect)
		_run(sim, 1.0)
		var hp: float = flyer.hp
		_run(sim, 1.5)
		check(flyer.place == Combat.Place.AIR and flyer.hp == hp, "%s: 풀리면 다시 날아서 근접이 못 때림" % effect)


func test_flyer_over_a_whole_wall_falls_on_it() -> void:
	for is_open: bool in [false, true]:
		var sim: BattleSim = _sim()
		if is_open:
			sim.wall.damage(1, INF)
		var flyer: BattleUnit = sim._add_unit(_flyer(BUILDING), true, Vector2(Field.wall_cell_width() * 1.5, Field.WALL_Y))
		flyer.effects[StatusEffects.STUN] = 1.0
		sim.step()
		check(flyer.place == (Combat.Place.GROUND if is_open else Combat.Place.WALL), "멀쩡한 성벽이면 성벽 위에, 뚫린 칸이면 땅에 떨어짐")
		_run(sim, 1.2)
		check(flyer.place == Combat.Place.AIR, "풀리면 어디서든 다시 남")


func test_fallen_unit_is_on_the_ground() -> void:
	var sim: BattleSim = _sim()
	var archer: BattleUnit = sim._add_unit(_tough(RANGED), false, Vector2(800.0, Field.WALL_Y))
	archer.place = Combat.Place.WALL
	sim._get_down(archer)
	check(archer.place == Combat.Place.GROUND, "성벽 위에서 떨어지면 지상")


func test_keeps_target_when_a_closer_one_comes() -> void:
	var sim: BattleSim = _sim()
	var archer: BattleUnit = sim._add_unit(_tough(RANGED), false, Vector2(800.0, 900.0))
	var first: BattleUnit = sim._add_unit(_tough(SKELETON), true, Vector2(800.0, 600.0))
	sim.step()
	var closer: BattleUnit = sim._add_unit(_tough(SKELETON), true, Vector2(800.0, 800.0))
	_run(sim, 1.0)
	check(archer.target_uid == first.uid and not _is_hurt(closer), "더 가까운 적이 와도 상대를 바꾸지 않음")
	first.hp = 0.0
	_run(sim, 2.0)
	check(archer.target_uid == closer.uid and _is_hurt(closer), "상대가 쓰러지면 다음 상대를 노림")


func test_does_not_walk_past_a_foe_in_reach() -> void:
	var sim: BattleSim = _sim()
	var melee: BattleUnit = sim._add_unit(_tough(MELEE), false, Vector2(800.0, 500.0))
	var far: BattleUnit = sim._add_unit(_tough(SKELETON), true, Vector2(800.0, 350.0))
	sim.step()
	check(melee.target_uid == far.uid, "멀리 있는 적에게 다가가기 시작함")
	var near: BattleUnit = sim._add_unit(_tough(SKELETON), true, melee.position + Vector2(30.0, 0.0))
	sim.step()
	check(melee.target_uid == near.uid, "바로 때릴 수 있는 적이 생기면 지나치지 않음")


func test_gives_up_a_target_it_cannot_catch() -> void:
	var sim: BattleSim = _sim()
	var enemy: BattleUnit = sim._add_unit(_tough(SKELETON), true, Vector2(800.0, 1200.0))
	var runner: BattleUnit = sim._add_unit(_tough(RANGED), false, Vector2(800.0, 1300.0))
	sim.step()
	var other: BattleUnit = sim._add_unit(_tough(RANGED), false, Vector2(870.0, 1200.0))
	var limit: float = sim.config.chase_limit
	var kept: float = 0.0
	while enemy.target_uid == runner.uid and kept < limit * 3.0:
		# 언제나 닿지 않는 곳으로 달아난다
		runner.position = enemy.position + Vector2(0.0, 100.0)
		other.position = enemy.position + Vector2(70.0, 0.0)
		sim.step()
		kept += BattleSim.TICK
	check(enemy.target_uid == other.uid and absf(kept - limit) < 0.2, "정한 시간만큼 따라가도 닿지 않으면 가까운 상대로 바꿈 (%.1f초)" % kept)


func test_every_unit_knows_what_it_can_hit() -> void:
	for file: String in ResourceLoader.list_directory("res://data/units"):
		var unit: UnitData = load("res://data/units/" + file)
		if unit.longest_reach() > 200.0:
			check(unit.hits == GROUND | WALL | AIR, "%s: 원거리는 지상, 성벽 위, 공중" % unit.display_name)
		else:
			check(unit.hits == GROUND and unit.hits_from_wall == GROUND | WALL, "%s: 근접은 지상, 성벽 위에서는 성벽 위도" % unit.display_name)
	for file: String in ResourceLoader.list_directory("res://data/enemies"):
		var enemy: UnitData = load("res://data/enemies/" + file)
		var starts: Combat.Place = Combat.Place.AIR if enemy.behavior != null and enemy.behavior.perches else Combat.Place.GROUND
		check(enemy.hits & BUILDING != 0 and enemy.place == starts, "%s: 건물을 칠 수 있고, 내려앉는 적만 날아서 나타남" % enemy.display_name)
	check(GOLEM.aims_at_buildings() and not SKELETON.aims_at_buildings(), "건물만 노리는 적은 골렘")
