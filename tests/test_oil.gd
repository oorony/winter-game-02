extends TestCase
## 기름솥 (이슈 #245, docs/defenses.md 3번 "기름솥이 공격하는 법")

const OIL: DefenseData = preload("res://data/defenses/oil.tres")
const ARCHER: UnitData = preload("res://data/units/ranged.tres")
const SKELETON: UnitData = preload("res://data/enemies/skeleton.tres")
const GOLEM: UnitData = preload("res://data/enemies/golem.tres")
const CELL: int = 2


func _zone(count: int = 1, crew: UnitData = ARCHER) -> Zone:
	var zone: Zone = Zone.new()
	zone.kind = Combat.ZoneKind.WALL
	zone.rect = Rect2(Field.wall_cell_width() * CELL, 960.0, Field.wall_cell_width(), 80.0)
	for i: int in count:
		var oil: Defense = Defense.new(OIL)
		if crew != null:
			oil.board(crew.duplicate())
		check(zone.place_defense(oil, Vector2i(i, 0)), "앞줄에 %d개째 놓음" % (i + 1))
	return zone


func _sim(zone: Zone) -> BattleSim:
	var sim: BattleSim = BattleSim.new()
	sim.setup([zone], WaveData.new(), 1)
	# 적이 없는 순간에 이긴 것으로 끝나지 않게 한다
	sim._spawns.append({"time": 10000.0, "enemy": SKELETON, "order": 0})
	return sim


## 첫 솥이 붓는 자리에서 offset만큼 떨어진 곳에 서 있는, 걷지도 때리지도 않고 잘 죽지 않는 적
func _foe(sim: BattleSim, data: UnitData = SKELETON, offset: Vector2 = Vector2.ZERO) -> BattleUnit:
	var still: UnitData = data.duplicate()
	still.stats = data.stats.duplicate()
	still.stats.move_speed = 0.0
	still.stats.ad = 0.0
	still.stats.max_hp = 100000.0
	return sim._add_unit(still, true, Vector2(sim.defenses[0].position.x, sim._wall_front()) + offset)


func _pours(sim: BattleSim) -> int:
	return sim.events.filter(func(event: Dictionary) -> bool: return event["type"] == &"pour").size()


## seconds초 동안 부은 때 (초)
func _pour_times(sim: BattleSim, seconds: float) -> Array[float]:
	var times: Array[float] = []
	for i: int in roundi(seconds / BattleSim.TICK):
		sim.step()
		for n: int in _pours(sim):
			times.append(snappedf(i * BattleSim.TICK, 0.01))
	return times


func _oil_damage(sim: BattleSim, foe: BattleUnit) -> bool:
	return sim.events.any(func(event: Dictionary) -> bool: return event["type"] == &"attack" and event["from"] == sim.defenses[0].uid and event["to"] == foe.uid)


func test_pours_on_everyone_under_the_wall() -> void:
	var sim: BattleSim = _sim(_zone())
	var near: BattleUnit = _foe(sim)
	var golem: BattleUnit = _foe(sim, GOLEM, Vector2(30.0, -40.0))
	var far: BattleUnit = _foe(sim, SKELETON, Vector2(0.0, -75.0))
	var inside: BattleUnit = _foe(sim, SKELETON, Vector2(0.0, 40.0))
	var flying: BattleUnit = _foe(sim, SKELETON, Vector2(-20.0, 0.0))
	flying.place = Combat.Place.AIR
	var ally: BattleUnit = sim._add_unit(ARCHER, false, near.position + Vector2(20.0, 0.0))
	check(sim._is_inside(inside.position), "성벽 안에 있음")
	sim.step()
	check(_pours(sim) == 1 and _oil_damage(sim, near) and _oil_damage(sim, golem), "원 안의 땅 위의 적은 모두 맞음")
	check(not _oil_damage(sim, far) and not _oil_damage(sim, inside) and not _oil_damage(sim, flying), "먼 적, 성벽 안의 적, 공중의 적은 안 맞음")
	check(ally.hp == ally.start_hp, "우리 유닛은 안 다침")
	check(near.has_effect(StatusEffects.BURN) and golem.has_effect(StatusEffects.BURN), "화상을 입음")
	var post: BattleUnit = sim.defenses[0]
	for data: UnitData in [SKELETON, GOLEM]:
		var expected: float = 20.0 + ARCHER.stats.ad
		check(is_equal_approx(DamageCalc.magic(post.data, data, OIL.attack), expected), "%s에게 %.0f (%.1f)" % [data.display_name, expected, DamageCalc.magic(post.data, data, OIL.attack)])
	check(sim.crews.values()[0].damage_dealt >= 60.0, "피해는 탄 병사의 것으로 셈")


func test_pours_once_and_waits_for_someone() -> void:
	var sim: BattleSim = _sim(_zone())
	check(_pour_times(sim, 3.0).is_empty(), "아무도 없으면 안 부음")
	_foe(sim, SKELETON, Vector2(0.0, -300.0))
	check(_pour_times(sim, 3.0).is_empty(), "멀리 있으면 안 부음")
	_foe(sim)
	check(_pour_times(sim, 10.0).size() == 1, "한 전투에 한 번만 부음")
	var empty: BattleSim = _sim(_zone(1, null))
	_foe(empty)
	check(_pour_times(empty, 3.0).is_empty(), "병사가 없으면 안 부음")


func test_one_cell_pours_one_by_one() -> void:
	var sim: BattleSim = _sim(_zone(4))
	# 네 솥의 원이 모두 겹치는 칸의 가운데
	_foe(sim, GOLEM, Vector2((sim.defenses[3].position.x - sim.defenses[0].position.x) / 2.0, 0.0))
	check(_pour_times(sim, 10.0) == [0.0, 2.0, 4.0, 6.0], "네 솥이 2초마다 하나씩")


func test_crew_is_slow_until_the_oil_is_gone() -> void:
	var counts: Array[int] = []
	for spot: Vector2 in [Vector2(0.0, -200.0), Vector2.ZERO]:
		var sim: BattleSim = _sim(_zone())
		_foe(sim, SKELETON, spot)
		var crew: BattleUnit = sim.crews.values()[0]
		var shots: int = 0
		for i: int in roundi(ARCHER.skills[0].cooldown * 20.0 / BattleSim.TICK):
			sim.step()
			shots += sim.events.filter(func(event: Dictionary) -> bool: return event["type"] == &"attack" and event["from"] == crew.uid).size()
		counts.append(shots)
	check(absi(counts[0] - 16) <= 1 and absi(counts[1] - 20) <= 1, "20번 쏠 동안 붓기 전에는 16번, 부은 뒤에는 20번 (%s)" % [counts])
	var broken: BattleSim = _sim(_zone())
	var archer: BattleUnit = broken.crews.values()[0]
	check(broken._pace_of(archer) == 0.8, "솥이 있으면 느림")
	broken.defenses[0].hp = 0.0
	broken.step()
	check(broken._pace_of(archer) == 1.0, "솥이 부서지면 원래대로")


func test_used_oil_is_gone_after_the_battle() -> void:
	for is_used: bool in [true, false]:
		var zone: Zone = _zone()
		var forge: Forge = Forge.new(load("res://data/forge.tres"), Village.new(RunFlow.VILLAGE), [], [])
		forge.defenses = zone.defenses.duplicate()
		var sim: BattleSim = _sim(zone)
		if is_used:
			_foe(sim)
		sim.step()
		forge.finish_battle(sim, [zone])
		check(forge.defenses.size() == (0 if is_used else 1), "부은 솥은 사라지고, 안 부은 솥은 남음")
		check(zone.units.size() == (1 if is_used else 0), "솥이 사라진 자리에 병사가 섬")


func test_the_forge_makes_it_after_slime() -> void:
	var rules: ForgeRules = load("res://data/forge.tres")
	check(OIL in rules.defenses and OIL.opens_with == DefenseData.Opening.SLIME, "대장간 목록에 있고 점액을 얻으면 열림")
