class_name BattleSim
extends RefCounted
## 자동 전투 계산. 화면 없이 돌아가고, 같은 배치와 같은 seed면 결과가 항상 같다.
## 규약은 docs/architecture.md 2번.

## 한 번 step()에 흐르는 시간 (1초에 20번)
const TICK: float = 0.05
## 바리케이드를 비껴갈 때: 이만큼 앞부터 돌기 시작하고, 붙잡히는 거리보다 이만큼 더 떨어지고, 반대쪽이 이만큼 넘게 가까워져야 도는 쪽을 바꾼다 (px)
const SIDESTEP_SIGHT: float = 200.0
const SIDESTEP_ROOM: float = 4.0
const SIDESTEP_KEEP: float = 20.0
## 성벽 윗길의 가운데에서 가장자리까지 (px). 배치하는 두 줄이 가장자리다
const WALL_TOP_HALF: float = 20.0

## 살아 있는 아군과 적
var units: Array[BattleUnit] = []
## 세워 둔 방어시설. 부서진 것도 남아 있다. 서 있는 동안은 units에도 들어 있다
var defenses: Array[BattleUnit] = []
## 방어시설 -> 거기 탄 병사. 쓰러진 병사도 남아 있다
var crews: Dictionary[Defense, BattleUnit] = {}
## 이번 step에 일어난 일
var events: Array[Dictionary] = []
## 날아가고 있는 화살과 마법
var flying: Array[Shot] = []
## 주인을 떠나 날고 있는 새
var birds: Array[Bird] = []
## 아군에게 날아가고 있는 물약
var potions: Array[Potion] = []
var result: Combat.Result = Combat.Result.RUNNING
## 왕의 건물 체력
var keep_hp: float = 0.0
## 성벽 11칸. setup()에 앞 전투의 성벽을 넘기면 그 상태로 시작한다
var wall: BattleWall
## 쓰러진 아군이 끼고 있던 아이템. 웨이브를 막으면 전리품으로 돌려준다
var dropped_items: Array[ItemData] = []
## 적이 한 번이라도 성벽 안으로 들어왔는지
var was_breached: bool = false
## 적이 한 번이라도 왕의 건물을 쳤는지
var was_keep_hit: bool = false
var config: BattleConfig = preload("res://data/battle.tres")
var status_rules: StatusRules = preload("res://data/status.tres")

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _ticks: int = 0
var _next_uid: int = 1
## 아직 안 나온 적. 나올 시간 순서: {"time": float, "enemy": UnitData}
var _spawns: Array[Dictionary] = []
## 이번 step에 맞은 기술: {"unit": BattleUnit, "skill": SkillData, "scale": float}
var _hits: Array[Dictionary] = []
## 이번 step에 건 도발: {"unit": 걸린 유닛, "by": 도발한 유닛의 uid, "seconds": 시간}
var _taunts: Array[Dictionary] = []
## 이번 step에 성벽이 받은 피해: 칸 번호 -> 피해
var _wall_hits: Dictionary[int, float] = {}
## 성벽 칸마다 마지막으로 기름을 부은 때 (step 번호)
var _poured_ticks: Dictionary[int, int] = {}
## 맞은 유닛의 uid -> 마지막으로 친 유닛. 화상이나 출혈로 쓰러져도 누가 쓰러뜨렸는지 안다
var _last_hitter: Dictionary[int, BattleUnit] = {}
## 무리(Flock.pack_of) -> 최근에 쓰러진 동료: {"tick": int, "at": Vector2}
var _losses: Dictionary[StringName, Array] = {}
## 이미 한 번 겁을 먹은 무리
var _routed: Dictionary[StringName, bool] = {}
var _crowd: Crowd = Crowd.new()
var _flock: Flock = Flock.new(config.flock_radius)
## 살아 있는 유닛을 uid로 찾는다. 유닛이 서로를 직접 들고 있으면 전투가 끝나도 메모리에 남는다
var _by_uid: Dictionary[int, BattleUnit] = {}


## old_wall: 앞 전투의 성벽. 넘긴 것은 바꾸지 않고 복사해서 쓴다. null이면 멀쩡한 성벽으로 시작한다
func setup(zones: Array[Zone], wave: WaveData, random_seed: int, old_wall: BattleWall = null) -> void:
	units.clear()
	defenses.clear()
	crews.clear()
	_by_uid.clear()
	events.clear()
	flying.clear()
	birds.clear()
	potions.clear()
	result = Combat.Result.RUNNING
	keep_hp = config.keep_max_hp
	wall = BattleWall.new(config) if old_wall == null else old_wall.copy()
	dropped_items.clear()
	was_breached = false
	was_keep_hit = false
	_wall_hits.clear()
	_poured_ticks.clear()
	_last_hitter.clear()
	_losses.clear()
	_routed.clear()
	_rng.seed = random_seed
	_ticks = 0
	_next_uid = 1
	for zone: Zone in zones:
		_place_zone(zone)
	for zone: Zone in zones:
		_place_defenses(zone)
	_plan_spawns(wave)


func step() -> void:
	events.clear()
	if result != Combat.Result.RUNNING:
		return
	_spawn_due()
	_ticks += 1
	_crowd.gather(units)
	_flock.gather(units.filter(func(unit: BattleUnit) -> bool: return unit.data.behavior != null and unit.data.behavior.flocks() and unit.is_walking and not _is_fighting(unit)))
	_update_blocks()
	# 이번 step에 쓰러진 유닛도 끝까지 행동한다. 먼저 계산된 쪽이 유리하지 않게 하기 위해서다.
	for unit: BattleUnit in units:
		unit.cool_down(TICK * _pace_of(unit))
		unit.is_walking = false
		unit.is_returning = false
		if unit.defense != null:
			_act_defense(unit)
			continue
		if _is_busy_crew(unit):
			continue
		if not unit.can_act():
			unit.move = BattleUnit.Move.NONE
			continue
		if unit.brew != null and unit.brew_left <= 0.0001:
			_throw_potion(unit)
		if unit.rest_left > 0.0001:
			continue
		if unit.data.behavior != null and _act_special(unit):
			unit.targets_keep = false
			continue
		_try_taunt(unit)
		_try_cure(unit)
		if unit.rest_left > 0.0001:
			# 방금 도발했거나 물약을 꺼냈다
			continue
		_try_bird(unit)
		if unit.is_enemy:
			_act_enemy(unit)
		else:
			_act_ally(unit)
	_move_shots()
	_move_birds()
	_move_potions()
	_slide_pushed()
	_push_apart()
	_update_status()
	_update_wall()
	_update_records()
	_remove_dead()
	_check_result()


# --- 준비 ---

## 배치 화면에 보인 자리(Zone.spots) 그대로 세운다.
func _place_zone(zone: Zone) -> void:
	var spots: Array[Vector2] = zone.spots()
	for i: int in zone.units.size():
		var unit: BattleUnit = _add_unit(zone.units[i], false, spots[i])
		if zone.kind == Combat.ZoneKind.WALL:
			unit.place = Combat.Place.WALL
		# 앞 전투에서 이미 무너진 칸이면 설 곳이 없으므로, 다치지 않고 아래에서 시작한다
		if unit.on_wall and wall.state_of(BattleWall.cell_at(unit.position.x)) == BattleWall.State.COLLAPSED:
			_get_down(unit)


## 방어시설과 탄 병사를 유닛 다음에 세운다. 그래서 units의 앞쪽은 배치한 유닛 그대로다.
func _place_defenses(zone: Zone) -> void:
	var spots: Array[Vector2] = zone.defense_spots()
	for i: int in zone.defenses.size():
		var defense: Defense = zone.defenses[i]
		var is_on_wall: bool = zone.kind == Combat.ZoneKind.WALL
		# 앞 전투에서 이미 무너진 칸이면 시설은 서지 못하고, 병사만 아래에서 시작한다
		var is_gone: bool = is_on_wall and wall.state_of(BattleWall.cell_at(spots[i].x)) == BattleWall.State.COLLAPSED
		var body: BattleUnit = null
		if not is_gone:
			body = _add_unit(defense.data.as_unit(defense.crew), false, spots[i])
			body.place = Combat.Place.WALL if is_on_wall else Combat.Place.GROUND
			body.defense = defense
			body.start_with(defense.hp)
			defenses.append(body)
		if defense.crew == null:
			continue
		var crew: BattleUnit = _add_unit(defense.crew, false, spots[i])
		crew.is_crew = true
		crew.place = Combat.Place.WALL
		crews[defense] = crew
		if is_gone:
			_get_down(crew)
		else:
			crew.covered_by = body.uid


## 시설을 다루느라 자기 공격을 하지 못하는 병사인지. 시설이 부서지면 다시 싸운다.
func _is_busy_crew(unit: BattleUnit) -> bool:
	return unit.covered_by != 0 and not _by_uid[unit.covered_by].defense.data.crew_fights


func _plan_spawns(wave: WaveData) -> void:
	_spawns.clear()
	for entry: WaveEntry in wave.entries:
		var mates: int = roundi(entry.count * entry.mate_share) if entry.enemy.mate != null else 0
		for i: int in entry.count:
			var enemy: UnitData = entry.leader if i == 0 and entry.leader != null else entry.enemy
			if i >= entry.count - mates:
				enemy = entry.enemy.mate
			_spawns.append({"time": entry.start_time + entry.interval * i, "enemy": enemy, "order": _spawns.size()})
	_spawns.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["order"] < b["order"] if a["time"] == b["time"] else a["time"] < b["time"])


func _spawn_due() -> void:
	while not _spawns.is_empty() and _spawns[0]["time"] <= _ticks * TICK:
		var spawn: Dictionary = _spawns.pop_front()
		var x: float = _rng.randf_range(config.spawn_margin, Field.SIZE.x - config.spawn_margin)
		_add_unit(spawn["enemy"], true, Vector2(x, Field.SPAWN_Y))


func _add_unit(data: UnitData, is_enemy: bool, spot: Vector2) -> BattleUnit:
	var unit: BattleUnit = BattleUnit.new(_next_uid, data, is_enemy, spot)
	_next_uid += 1
	units.append(unit)
	_by_uid[unit.uid] = unit
	return unit


# --- 행동 ---

## 공격 속도의 배율. 기름을 지키는 병사는 부을 때까지 느리다
func _pace_of(unit: BattleUnit) -> float:
	var post: BattleUnit = _by_uid.get(unit.covered_by)
	return post.defense.data.crew_pace if post != null and not post.has_poured else 1.0


## 병사가 탄 시설은 사거리 안의 적을 쏜다. 너무 가까운 적과, 대포라면 성벽 안의 적은 노리지 못한다. 기름솥은 쏘지 않고 붓는다. 병사가 없으면 쏠 기술도 없다.
func _act_defense(unit: BattleUnit) -> void:
	if unit.data.skills.is_empty() or _owner_of(unit).hp <= 0.0:
		return
	if unit.defense.data.pour_gap > 0.0:
		_pour(unit)
		return
	var nearest: float = unit.data.skills[0].min_range
	_strike(unit, func(foe: BattleUnit) -> bool: return unit.distance_to(foe) >= nearest and not _is_behind(unit, foe))


## 성벽 밖을 보고 있는 대포가 안쪽으로 돌지 못해서 맞힐 수 없는 상대인지
func _is_behind(unit: BattleUnit, foe: BattleUnit) -> bool:
	return unit.defense != null and unit.defense.data.only_outside and _is_inside(foe.position)


## 솥 바로 앞의 성벽 밑에 적이 있으면 그 자리의 적 모두에게 붓는다. 같은 칸에서 조금 전에 부었으면 기다린다.
func _pour(unit: BattleUnit) -> void:
	var cell: int = BattleWall.cell_at(unit.position.x)
	if unit.has_poured or (cell in _poured_ticks and _ticks - _poured_ticks[cell] < roundi(unit.defense.data.pour_gap / TICK)):
		return
	var skill: SkillData = unit.data.skills[0]
	var spot: Vector2 = Vector2(unit.position.x, _wall_front())
	var foes: Array[BattleUnit] = units.filter(func(foe: BattleUnit) -> bool:
		return foe.is_enemy and foe.hp > 0.0 and unit.can_hit(foe) and not _is_inside(foe.position) and foe.position.distance_to(spot) <= skill.radius)
	if foes.is_empty():
		return
	unit.has_poured = true
	_poured_ticks[cell] = _ticks
	events.append({"type": &"pour", "uid": unit.uid, "at": spot, "skill": skill})
	for foe: BattleUnit in foes:
		_hit(unit, foe, skill, 1.0, _power_rate(unit))


## 준 피해와 쓰러뜨린 수를 가져갈 유닛. 시설이 한 일은 탄 병사의 것이다
func _owner_of(unit: BattleUnit) -> BattleUnit:
	return crews.get(unit.defense, unit) if unit.defense != null else unit


## 알아챈 적에게 다가가 싸운다. 없으면 잠깐 기다렸다가 제자리로 돌아가고, 돌아가다가도 적을 알아채면 다시 싸운다.
func _act_ally(unit: BattleUnit) -> void:
	if _pursue(unit) or _fight(unit, func(foe: BattleUnit) -> bool: return _notices(unit, foe)):
		unit.idle_time = 0.0
		return
	if unit.on_wall and (unit.position == unit.home or not _is_wall_whole(unit.position.x, unit.home.x)):
		return
	unit.idle_time += TICK
	if unit.position != unit.home and unit.idle_time < config.return_delay:
		return
	unit.is_returning = true
	_walk(unit, unit.home)


## 도발에 걸렸으면 도발한 유닛과, 붙잡혔으면 붙잡은 유닛과 싸운다. 아니면 성벽 밖에서는 땅 위의 유닛을 지나쳐 구멍이나 성벽으로 가고, 안에서는 _act_inside()를 따른다.
## 건물만 노리는 적은 도발에 걸렸을 때 말고는 멈추지 않고 왕의 건물로 간다.
func _act_enemy(unit: BattleUnit) -> void:
	unit.targets_keep = false
	var taunter: BattleUnit = _taunter_of(unit)
	if taunter != null:
		if unit.on_wall and not _in_reach(unit, taunter) and not (taunter.on_wall and _is_wall_whole(unit.position.x, taunter.position.x)):
			_take_off(unit)
		_engage_or_strike(unit, taunter)
		return
	if _act_percher(unit):
		return
	var blocker: BattleUnit = _by_uid.get(unit.blocked_by)
	if blocker != null:
		_engage(unit, blocker)
		return
	# 왕의 건물을 치다가 맞아서 돌아선 적은 때린 유닛이 먼저다
	if unit.angry_uid == 0 and (_catch_up(unit) or _pursue(unit)):
		return
	var inside: bool = _is_inside(unit.position)
	if not unit.data.aims_at_buildings():
		if inside:
			_act_inside(unit)
			return
		if _strike(unit, func(foe: BattleUnit) -> bool: return foe.place != Combat.Place.GROUND or _keeps_range(unit)):
			return
	var before: Vector2 = unit.position
	_advance(unit, inside)
	# 저지하지 못하는 유닛이라도 길을 막고 서 있으면 친다
	if not inside and unit.is_walking and unit.position == before and not unit.data.aims_at_buildings():
		_strike(unit, func(_foe: BattleUnit) -> bool: return true, true)


## 성벽 안에서 노릴 상대를 정한다: 왕의 건물을 노리다가 맞았으면 때린 유닛, 아니면 노리던 유닛, 그것도 없으면 알아챈 유닛과 왕의 건물 가운데 가까운 쪽 (docs/combat.md 2번)
func _act_inside(unit: BattleUnit) -> void:
	var hitter: BattleUnit = _by_uid.get(unit.angry_uid)
	if hitter != null and _can_turn_to(unit, hitter):
		_engage_or_strike(unit, hitter)
		return
	unit.angry_uid = 0
	var can_chase: Callable = func(foe: BattleUnit) -> bool: return _in_reach(unit, foe) or (_is_inside(foe.position) and _notices(unit, foe))
	var target: BattleUnit = _by_uid.get(unit.target_uid)
	if target == null or target.hp <= 0.0 or not unit.can_hit(target) or not can_chase.call(target) or unit.chase_time >= config.chase_limit:
		var to_keep: float = _keep_distance(unit)
		target = _pick_foe(unit, func(foe: BattleUnit) -> bool: return unit.distance_to(foe) <= to_keep and can_chase.call(foe))
		if target == null:
			unit.target_uid = 0
			unit.targets_keep = true
			var start: Vector2 = unit.position
			_attack_keep(unit)
			_break_through(unit, start)
			return
		unit.target_uid = target.uid
		unit.chase_time = 0.0
	var before: Vector2 = unit.position
	_fight(unit, can_chase)
	_break_through(unit, before)


## 걸으려 했지만 바리케이드에 막혀 한 걸음도 못 갔으면, 닿는 바리케이드를 친다. before: 걷기 전의 자리
func _break_through(unit: BattleUnit, before: Vector2) -> void:
	if unit.is_walking and unit.position == before:
		_strike(unit, func(foe: BattleUnit) -> bool: return foe.is_barricade(), true)


## 왕의 건물을 노리다가 이 유닛에게 맞으면 돌아서는지. 성벽 위나 성벽 밖의 유닛에게 맞은 것은 무시한다.
func _can_turn_to(unit: BattleUnit, hitter: BattleUnit) -> bool:
	return hitter.hp > 0.0 and hitter.place != Combat.Place.WALL and _is_inside(hitter.position) and unit.can_hit(hitter)


## 구멍, 성벽, 왕의 건물로 간다.
func _advance(unit: BattleUnit, inside: bool) -> void:
	if inside:
		_attack_keep(unit)
	elif unit.place == Combat.Place.AIR or _sees_hole(unit):
		_march(unit, Field.KEEP)
	elif unit.position.y < _wall_front() or _wall_spot_x(unit) != unit.position.x:
		_march(unit, Vector2(_wall_spot_x(unit), _wall_front()))
	else:
		_attack_wall(unit)


## 상대를 정해서 때리거나 다가간다. 상대가 없으면 false.
## 노리던 상대가 사거리 안이면 계속 때린다. 벗어났으면 바로 때릴 수 있는 상대로 바꾸고, 그런 상대도 없을 때만 따라간다.
## can_chase: 사거리 밖이어도 다가갈 상대인지
func _fight(unit: BattleUnit, can_chase: Callable) -> bool:
	var target: BattleUnit = _by_uid.get(unit.target_uid)
	if target == null or target.hp <= 0.0 or not unit.can_hit(target):
		target = null
	if target == null or not _in_reach(unit, target):
		var near: BattleUnit = _pick_foe(unit, func(foe: BattleUnit) -> bool: return _in_reach(unit, foe))
		if near != null:
			target = near
		elif target == null or unit.chase_time >= config.chase_limit or not can_chase.call(target):
			target = _pick_foe(unit, can_chase)
			unit.chase_time = 0.0
	if target == null:
		unit.target_uid = 0
		return false
	_engage(unit, target)
	return true


## 다가가지 않고, 사거리 안에 있는 상대만 친다. 없으면 false. with_barricades: 바리케이드도 고를지
func _strike(unit: BattleUnit, accepts: Callable, with_barricades: bool = false) -> bool:
	var target: BattleUnit = _by_uid.get(unit.target_uid)
	if target == null or target.hp <= 0.0 or not unit.can_hit(target) or not _in_reach(unit, target) or not accepts.call(target):
		target = _pick_foe(unit, func(foe: BattleUnit) -> bool: return _in_reach(unit, foe) and accepts.call(foe), with_barricades)
	if target == null:
		return false
	_engage(unit, target)
	return true


## 사거리 안이면 때리고, 아니면 다가간다.
func _engage(unit: BattleUnit, target: BattleUnit) -> void:
	unit.target_uid = target.uid
	if _in_reach(unit, target):
		unit.chase_time = 0.0
		_attack(unit, target)
		if _keeps_range(unit):
			_back_off(unit)
	else:
		unit.chase_time += TICK
		_walk(unit, _spot_beside(unit, target), target)


## 이 상대와 싸우되, 길이 막혀 다가가지 못하면 닿는 유닛이라도 친다.
func _engage_or_strike(unit: BattleUnit, target: BattleUnit) -> void:
	var before: Vector2 = unit.position
	_engage(unit, target)
	if unit.is_walking and unit.position == before:
		_strike(unit, func(_foe: BattleUnit) -> bool: return true, true)


## 마나가 가득 찬 유닛이 주변에 도발할 상대가 있으면 도발한다. 효과는 모두 행동한 뒤 _update_status()에서 건다.
func _try_taunt(unit: BattleUnit) -> void:
	if not unit.is_skill_ready() or unit.data.mana_skill.taunt_time <= 0.0:
		return
	var foes: Array[BattleUnit] = units.filter(func(foe: BattleUnit) -> bool: return unit.distance_to(foe) <= unit.data.mana_skill.attack_range and _can_taunt(unit, foe))
	if foes.is_empty():
		return
	var skill: SkillData = unit.use_taunt()
	events.append({"type": &"skill", "uid": unit.uid, "skill": skill})
	for foe: BattleUnit in foes:
		_taunts.append({"unit": foe, "by": unit.uid, "seconds": skill.taunt_time})


## 마나가 가득 찬 유닛이 사거리 안에 나을 수 있는 아군이 있으면 물약을 꺼낸다. 없으면 마나를 채운 채 평타만 친다.
func _try_cure(unit: BattleUnit) -> void:
	if not unit.is_skill_ready() or unit.data.mana_skill.cure == null:
		return
	var ally: BattleUnit = _neediest(unit)
	if ally != null:
		events.append({"type": &"skill", "uid": unit.uid, "skill": unit.use_cure(ally)})


## 사거리 안에서 체력의 비율이 가장 낮은 아군. 자기도 센다. 이번 전투에서 잃은 체력이 없는 아군은 낫지 않으므로 뺀다. 같으면 먼저 나온 쪽, 없으면 null
func _neediest(unit: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	for ally: BattleUnit in units:
		if ally.is_enemy == unit.is_enemy and _takes_cure(ally) and ally.is_curable() and unit.distance_to(ally) <= unit.data.mana_skill.attack_range \
				and (best == null or ally.hp / ally.data.stats.max_hp < best.hp / best.data.stats.max_hp):
			best = ally
	return best


## 방어시설과 거기 탄 병사는 낫지 않는다.
func _takes_cure(unit: BattleUnit) -> bool:
	return unit.defense == null and unit.covered_by == 0


## 손에서 물약이 떠난다. 노린 아군이 지금 서 있는 자리로 던진다. 그사이 쓰러졌으면 다른 아군을 고르고, 아무도 없으면 마나를 되돌려 받는다.
func _throw_potion(unit: BattleUnit) -> void:
	var ally: BattleUnit = _by_uid.get(unit.brew_uid)
	if ally == null or ally.hp <= 0.0:
		ally = _neediest(unit)
	if ally == null:
		unit.mana = unit.data.mana_max
	else:
		potions.append(Potion.new(unit, ally, unit.brew))
	unit.brew = null


## 모두 행동한 뒤에 물약이 날아간다. 던진 유닛이 먼저 쓰러져도 계속 날아간다.
func _move_potions() -> void:
	var left: Array[Potion] = []
	for potion: Potion in potions:
		if potion.fly(TICK):
			_burst(potion)
		else:
			left.append(potion)
	potions = left


## 터지는 순간 범위 안에 있는 아군이 모두 낫기 시작한다. 나중에 들어온 아군은 받지 못한다. 이미 낫는 중이면 시간만 처음부터 다시 센다.
func _burst(potion: Potion) -> void:
	events.append({"type": &"burst", "uid": potion.thrower.uid, "at": potion.goal, "place": potion.place, "skill": potion.skill})
	for ally: BattleUnit in units:
		if ally.is_enemy == potion.thrower.is_enemy and ally.hp > 0.0 and ally.place == potion.place and _takes_cure(ally) \
				and ally.position.distance_to(potion.goal) <= potion.skill.radius:
			ally.cure = potion.skill.cure
			ally.effects[StatusEffects.CURE] = ally.cure.time
			events.append({"type": &"status", "uid": ally.uid, "name": StatusEffects.CURE})


## 마나가 가득 찼고 전장에 적이 있으면 새를 날려 보낸다. 나는 하던 대로 싸운다.
func _try_bird(unit: BattleUnit) -> void:
	if not unit.can_send_bird() or _weakest_foe(unit) == null:
		return
	var skill: SkillData = unit.use_bird()
	events.append({"type": &"skill", "uid": unit.uid, "skill": skill})
	birds.append(Bird.new(unit, skill, _power_rate(unit)))


## 전장 전체에서 지금 체력이 가장 낮은 적. 새가 노리므로 어디에 있든 닿는다. 같으면 먼저 나온 쪽, 없으면 null
func _weakest_foe(unit: BattleUnit) -> BattleUnit:
	var weakest: BattleUnit = null
	for foe: BattleUnit in units:
		if foe.is_enemy != unit.is_enemy and foe.hp > 0.0 and foe.defense == null and foe.covered_by == 0 and (weakest == null or foe.hp < weakest.hp):
			weakest = foe
	return weakest


## 모두 행동한 뒤에 새가 난다. 맞힌 적이 쓰러졌으면 다시 올라가 다음 적을 고르고, 아니면 주인에게 돌아온다.
## 주인이 쓰러지면 내리꽂던 것만 마치고 끝난다. 그 뒤의 모습은 화면이 그린다.
func _move_birds() -> void:
	for bird: Bird in birds:
		if bird.owner.hp <= 0.0 and bird.phase not in [Bird.Phase.DIVE, Bird.Phase.HIT]:
			bird.phase = Bird.Phase.DONE
		elif bird.fly(TICK):
			_turn_bird(bird)
	birds = birds.filter(func(bird: Bird) -> bool: return bird.phase != Bird.Phase.DONE)


## 새가 하던 일을 마치고 다음 일을 한다.
func _turn_bird(bird: Bird) -> void:
	match bird.phase:
		Bird.Phase.CLIMB, Bird.Phase.RISE:
			bird.start(Bird.Phase.HOVER, bird.goal)
		Bird.Phase.HOVER:
			bird.target = _weakest_foe(bird.owner)
			bird.is_from_top = bird.target == null
			if bird.target == null:
				bird.start(Bird.Phase.HOME, bird.owner.position)
			else:
				bird.start(Bird.Phase.DIVE, bird.target.position)
		Bird.Phase.DIVE:
			# 내리꽂는 사이에 남이 먼저 쓰러뜨렸으면 맞힌 것으로 세지 않고 다음 적을 고른다
			if bird.target.hp > 0.0:
				_hit(bird.owner, bird.target, bird.skill, 1.0, bird.power * bird.rate)
				bird.dives += 1
				bird.rate *= bird.skill.bird.redive_rate
			var way: Vector2 = bird.beyond()
			bird.start(Bird.Phase.HIT, bird.goal)
			bird.pass_spot = way
		Bird.Phase.HIT:
			bird.start(Bird.Phase.RISE if bird.target.hp <= 0.0 else Bird.Phase.PASS, bird.pass_spot)
		Bird.Phase.PASS:
			bird.start(Bird.Phase.HOME, bird.owner.position)
		Bird.Phase.HOME:
			_welcome(bird)
			bird.phase = Bird.Phase.DONE


## 돌아온 새에게서 힘을 받는다. 내리꽂은 수만큼 평타가 강해지고, 받는 동안은 서 있는다.
func _welcome(bird: Bird) -> void:
	var unit: BattleUnit = bird.owner
	unit.is_bird_out = false
	if bird.dives == 0:
		return
	unit.charges += bird.dives
	unit.rest_left = maxf(unit.rest_left, bird.skill.bird.charge_time)
	events.append({"type": &"charge", "uid": unit.uid, "count": bird.dives})


## 강해진 평타를 치며 상대의 오른쪽 뒤로 돌아간다. 성벽 위에 있거나 그 자리에 설 수 없으면 제자리에서 친다.
func _circle_behind(unit: BattleUnit, target: BattleUnit) -> void:
	var start: Vector2 = unit.position
	var way: Vector2 = start.direction_to(target.position)
	# 몸이 큰 상대는 겹치지 않을 만큼 더 떨어져서 돈다
	var gap: float = maxf(unit.data.mana_skill.bird.sidestep, (unit.data.body_radius + target.data.body_radius + 1.0) / sqrt(2.0))
	var spot: Vector2 = target.position + (way - way.orthogonal()) * gap
	if not unit.on_wall and target.place == unit.place and spot.y >= 0.0 and _is_inside(spot) == _is_inside(start) and not _is_under_wall(spot) and _can_stand(unit, spot):
		unit.position = spot
	events.append({"type": &"circle", "uid": unit.uid, "to": target.uid, "from": start})


## 도발에 걸리면 나를 때리러 올 수 있는 상대인지. 유닛을 노리지 않는 골렘도 땅 위의 나에게는 온다. 멀쩡한 성벽 건너편은 걸리지 않는다.
func _can_taunt(unit: BattleUnit, foe: BattleUnit) -> bool:
	if foe.is_enemy == unit.is_enemy or foe.hp <= 0.0:
		return false
	if not foe.can_hit(unit) and not (foe.data.aims_at_buildings() and unit.place == Combat.Place.GROUND):
		return false
	return _is_inside(unit.position) == _is_inside(foe.position) or wall.is_open(BattleWall.cell_at(foe.position.x))


## 지금 이 유닛을 도발하고 있는 유닛. 없으면 null
func _taunter_of(unit: BattleUnit) -> BattleUnit:
	var taunter: BattleUnit = _by_uid.get(unit.taunted_by) if unit.has_effect(StatusEffects.TAUNT) else null
	return taunter if taunter != null and taunter.hp > 0.0 else null


## 누가 누구를 붙잡고 있는지 다시 센다. 붙잡힌 적은 풀릴 때까지 그대로이고, 새로 닿은 적은 닿은 유닛들의 남은 저지 수를 더해 충분하면 붙잡는다.
func _update_blocks() -> void:
	for unit: BattleUnit in units:
		unit.blocking = 0
	var free: Array[BattleUnit] = []
	for unit: BattleUnit in units:
		# 도발에 걸린 적은 도발한 유닛에게 가야 하므로 저지 수를 차지하지 않는다
		if not unit.is_enemy or unit.data.aims_at_buildings() or unit.place != Combat.Place.GROUND or unit.slips_by() or _taunter_of(unit) != null:
			_let_go(unit)
		elif not unit.blockers.is_empty() and unit.blockers.keys().all(func(uid: int) -> bool: return _can_block(_by_uid.get(uid), unit)):
			for uid: int in unit.blockers:
				_by_uid[uid].blocking += unit.blockers[uid]
		else:
			# 함께 붙잡던 유닛이 하나라도 빠지면 풀린다. 남은 유닛으로 충분하면 아래에서 바로 다시 붙잡힌다
			_let_go(unit)
			free.append(unit)
	var allies: Array[BattleUnit] = units.filter(func(unit: BattleUnit) -> bool: return not unit.is_enemy and unit.blocking < unit.data.block)
	for unit: BattleUnit in free:
		_catch(unit, allies)


func _let_go(enemy: BattleUnit) -> void:
	enemy.blocked_by = 0
	enemy.blockers.clear()


## 닿은 유닛들의 남은 저지 수를 가까운 유닛부터 쓴다. 모두 더해도 모자라면 붙잡지 못한다.
func _catch(enemy: BattleUnit, allies: Array[BattleUnit]) -> void:
	var touching: Array[BattleUnit] = []
	var room: int = 0
	for ally: BattleUnit in allies:
		if ally.blocking < ally.data.block and _can_block(ally, enemy):
			touching.append(ally)
			room += ally.data.block - ally.blocking
	if room < enemy.data.block_cost:
		return
	touching.sort_custom(func(a: BattleUnit, b: BattleUnit) -> bool:
		var to_a: float = a.position.distance_squared_to(enemy.position)
		var to_b: float = b.position.distance_squared_to(enemy.position)
		return a.uid < b.uid if to_a == to_b else to_a < to_b)
	enemy.blocked_by = touching[0].uid
	var need: int = enemy.data.block_cost
	for ally: BattleUnit in touching:
		if need == 0:
			break
		var share: int = mini(need, ally.data.block - ally.blocking)
		enemy.blockers[ally.uid] = share
		ally.blocking += share
		need -= share


## 이 적에게 닿아서 붙잡을 수 있는지: 평타가 닿고, 멀쩡한 성벽이 사이에 없어야 한다. 남은 저지 수는 보지 않는다.
func _can_block(ally: BattleUnit, enemy: BattleUnit) -> bool:
	if ally == null or ally.place != Combat.Place.GROUND or not ally.can_act() or ally.distance_to(enemy) > ally.basic_reach():
		return false
	return _is_inside(ally.position) == _is_inside(enemy.position) or wall.is_open(BattleWall.cell_at(enemy.position.x))


## 건물 쪽으로 간다. 건물만 노리는 적은 걸어가며 닿는 유닛을 약하게 치고, 바리케이드가 길을 막으면 건물로 보고 멈춰서 부순다.
func _march(unit: BattleUnit, goal: Vector2) -> void:
	if unit.data.aims_at_buildings():
		var barricade: BattleUnit = _barricade_ahead(unit, goal)
		if barricade != null:
			_attack(unit, barricade)
			return
		var near: BattleUnit = _touched(unit)
		if near != null:
			_attack(unit, near, config.rush_hit_rate)
	_walk(unit, goal)


## 가려는 쪽의 길을 막고 있는, 닿는 바리케이드 가운데 가장 가까운 것. 옆에 비켜 서 있는 것은 세지 않는다. 없으면 null.
func _barricade_ahead(unit: BattleUnit, goal: Vector2) -> BattleUnit:
	var nearest: BattleUnit = null
	for barricade: BattleUnit in defenses:
		if barricade.hp <= 0.0 or barricade.place != unit.place or not _in_reach(unit, barricade):
			continue
		var way: Vector2 = unit.position.direction_to(_next_spot(unit, goal, null))
		var gap: Vector2 = barricade.position - unit.position
		if gap.dot(way) > 0.0 and absf(gap.cross(way)) < unit.data.body_radius + barricade.data.body_radius \
				and (nearest == null or gap.length_squared() < unit.position.distance_squared_to(nearest.position)):
			nearest = barricade
	return nearest


## 걸어가는 적에게 닿은, 같은 곳에 있는 가장 가까운 아군
func _touched(unit: BattleUnit) -> BattleUnit:
	var nearest: BattleUnit = null
	for foe: BattleUnit in units:
		if foe.is_enemy != unit.is_enemy and not foe.is_barricade() and foe.place == unit.place and foe.hp > 0.0 and _in_reach(unit, foe) \
				and (nearest == null or unit.position.distance_squared_to(foe.position) < unit.position.distance_squared_to(nearest.position)):
			nearest = foe
	return nearest


## 몸 바깥부터 왕의 건물 가장자리까지의 거리
func _keep_distance(unit: BattleUnit) -> float:
	return maxf(unit.position.distance_to(Field.nearest_keep_spot(unit.position)) - unit.data.body_radius, 0.0)


## 왕의 건물이 사거리 안이면 치고, 아니면 다가간다.
func _attack_keep(unit: BattleUnit) -> void:
	var distance: float = _keep_distance(unit)
	if distance > unit.reach():
		_march(unit, Field.nearest_keep_spot(unit.position))
		return
	var skill: SkillData = _swing(unit, distance)
	if skill != null:
		was_keep_hit = true
		keep_hp = maxf(keep_hp - _raw_power(unit, skill), 0.0)


## 앞이 뚫려 있거나, 옆으로 몰려들 만큼 가까운 곳에 구멍이 있는지
func _sees_hole(unit: BattleUnit) -> bool:
	var x: float = unit.position.x
	if unit.data.aims_at(Behavior.Aim.HOLE) and wall.nearest_gap(x, false) != INF:
		return true
	return wall.is_open(BattleWall.cell_at(x)) or absf(wall.nearest_gap(x, false) - x) <= unit.data.hole_sight


## 성벽을 치러 설 자리의 x. 성문만 치는 적은 성문 앞, 나머지는 지금 있는 곳
func _wall_spot_x(unit: BattleUnit) -> float:
	var x: float = unit.position.x
	if unit.data.behavior == null or not unit.data.behavior.gate_only or Field.is_gate_cell(BattleWall.cell_at(x)):
		return x
	var left: float = Field.wall_cell_width() * Field.GATE_FIRST_CELL
	return clampf(x, left + config.gap_margin, left + Field.wall_cell_width() * Field.GATE_CELLS - config.gap_margin)


## 앞에 있는 칸을 친다. 피해는 모두 행동한 뒤 _update_wall()에서 준다.
func _attack_wall(unit: BattleUnit) -> void:
	var skill: SkillData = _swing(unit, 0.0)
	if skill != null:
		var cell: int = BattleWall.cell_at(unit.position.x)
		_wall_hits[cell] = _wall_hits.get(cell, 0.0) + _raw_power(unit, skill)


## 평타를 치고 마나를 채운다. 아직 칠 수 없으면 null.
func _swing(unit: BattleUnit, distance: float) -> SkillData:
	var skill: SkillData = unit.use_skill(distance)
	if skill != null:
		unit.gain_mana(config.mana_per_attack)
	return skill


## 이어서 치는 중이면 다음 한 번을, 마나가 가득 찼으면 스킬을, 아니면 평타를 쓴다. rate: 피해만의 배율
func _attack(unit: BattleUnit, target: BattleUnit, rate: float = 1.0) -> void:
	var distance: float = unit.distance_to(target)
	var skill: SkillData = null
	if unit.shots_left > 0:
		skill = unit.use_next_shot(distance)
		if skill != null:
			_release(unit, target, skill, _power_rate(unit) * _gang_rate(unit, target) * rate)
			_dodge(unit)
		return
	skill = unit.use_mana_skill(distance)
	if skill != null:
		events.append({"type": &"skill", "uid": unit.uid, "skill": skill})
		if skill.aim_time > 0.0:
			# 조준이 끝나면 이어서 치는 것과 같이 나간다
			return
		if skill.aims_at_toughest:
			target = _toughest_in(unit, skill)
	else:
		skill = _swing(unit, distance)
	if skill == null:
		return
	_release(unit, target, skill, _power_rate(unit) * _gang_rate(unit, target) * rate)
	if unit.is_charged(skill):
		_circle_behind(unit, target)
	_dodge(unit)


## 날아가는 기술이면 쏘고, 아니면 바로 맞힌다. 가까운 여럿을 맞히는 기술은 한 명에게 하나씩 간다. 대포는 쏠 때 밑의 성벽이 닳는다.
func _release(unit: BattleUnit, target: BattleUnit, skill: SkillData, power: float) -> void:
	if unit.defense != null and unit.on_wall and unit.defense.data.recoil > 0.0:
		var cell: int = BattleWall.cell_at(unit.position.x)
		_wall_hits[cell] = _wall_hits.get(cell, 0.0) + unit.defense.data.recoil
		events.append({"type": &"recoil", "uid": unit.uid, "to": target.uid, "cell": cell})
	var targets: Array[BattleUnit] = [target]
	if skill.form == Combat.Form.NEAREST:
		targets.append_array(_nearest_others(unit, target, skill))
	for foe: BattleUnit in targets:
		if skill.flight_speed > 0.0:
			flying.append(Shot.new(unit, foe, skill, power))
		else:
			_land(unit, foe, skill, power)


## 모두 행동한 뒤에 화살과 마법이 상대를 따라 날아간다. 닿으면 맞고, 그 전에 상대가 쓰러지면 사라진다. 쏜 유닛이 먼저 쓰러져도 계속 날아간다.
func _move_shots() -> void:
	var left: Array[Shot] = []
	for shot: Shot in flying:
		if shot.target.hp <= 0.0:
			continue
		if shot.fly(TICK):
			_land(shot.shooter, shot.target, shot.skill, shot.power)
		else:
			left.append(shot)
	flying = left


## 기술의 모양대로 상대와 그 옆을 맞힌다.
func _land(unit: BattleUnit, target: BattleUnit, skill: SkillData, power: float) -> void:
	_hit(unit, target, skill, 1.0, power)
	match skill.form:
		Combat.Form.AREA:
			for neighbor: BattleUnit in _neighbors(target, skill.radius):
				_hit(unit, neighbor, skill, 1.0, power)
		Combat.Form.CHAIN:
			_chain(unit, target, skill, power)
		Combat.Form.LINE:
			for neighbor: BattleUnit in _in_line(unit, target, skill):
				_hit(unit, neighbor, skill, 1.0, power)
	if skill.school == Combat.School.LIGHTNING and target.status[Combat.Status.WET] >= status_rules.spread_wet:
		for neighbor: BattleUnit in _neighbors(target, status_rules.spread_radius).slice(0, status_rules.spread_count):
			_hit(unit, neighbor, skill, status_rules.spread_rate, power)


## 이 기술이 닿고 때릴 수 있는 상대. 먼저 나온 쪽부터
func _reachable(unit: BattleUnit, skill: SkillData) -> Array[BattleUnit]:
	return units.filter(func(foe: BattleUnit) -> bool:
		return foe.is_enemy != unit.is_enemy and foe.hp > 0.0 and unit.can_hit(foe) and unit.distance_to(foe) <= skill.attack_range)


## 닿는 상대 가운데 지금 체력이 가장 많은 하나. 같으면 먼저 나온 쪽
func _toughest_in(unit: BattleUnit, skill: SkillData) -> BattleUnit:
	return _reachable(unit, skill).reduce(func(best: BattleUnit, foe: BattleUnit) -> BattleUnit: return foe if foe.hp > best.hp else best)


## 상대 쪽으로 곧게 뻗은 줄에 몸이 걸치는 나머지 상대. 줄은 내 몸 바깥에서 사거리만큼 뻗는다. 최대 수가 있으면 가까운 상대부터 채운다.
func _in_line(unit: BattleUnit, target: BattleUnit, skill: SkillData) -> Array[BattleUnit]:
	var way: Vector2 = unit.position.direction_to(target.position)
	var others: Array[BattleUnit] = _reachable(unit, skill).filter(func(foe: BattleUnit) -> bool:
		var gap: Vector2 = foe.position - unit.position
		return foe != target and foe.place == target.place and gap.dot(way) > 0.0 and absf(gap.cross(way)) <= skill.radius + foe.data.body_radius)
	return others if skill.line_limit <= 0 else _closest(unit, others, skill.line_limit - 1)


## 노린 상대 말고, 나와 가까운 순서로 정한 수를 채울 만큼
func _nearest_others(unit: BattleUnit, target: BattleUnit, skill: SkillData) -> Array[BattleUnit]:
	return _closest(unit, _reachable(unit, skill).filter(func(foe: BattleUnit) -> bool: return foe != target), skill.target_count - 1)


## others 가운데 나와 가까운 순서로 count명까지. 거리가 같으면 먼저 나온 쪽
func _closest(unit: BattleUnit, others: Array[BattleUnit], count: int) -> Array[BattleUnit]:
	others.sort_custom(func(a: BattleUnit, b: BattleUnit) -> bool:
		var to_a: float = unit.distance_to(a)
		var to_b: float = unit.distance_to(b)
		return a.uid < b.uid if to_a == to_b else to_a < to_b)
	return others.slice(0, count)


## 아직 맞지 않은 가장 가까운 상대로 옮겨 가며, 갈수록 약해진다.
func _chain(unit: BattleUnit, first: BattleUnit, skill: SkillData, power: float) -> void:
	var done: Array[BattleUnit] = [first]
	var scale: float = 1.0
	for i: int in skill.chain_count:
		var next: Array[BattleUnit] = _neighbors(done.back(), skill.radius).filter(func(foe: BattleUnit) -> bool: return foe not in done)
		if next.is_empty():
			return
		scale *= skill.chain_rate
		done.append(next[0])
		_hit(unit, next[0], skill, scale, power)


## 피해를 주고 기록한다. 상태와 맞은 쪽의 마나는 모두 행동한 뒤 _update_status()에서 쌓는다.
## scale: 피해와 상태의 배율, power: 피해만의 배율
func _hit(unit: BattleUnit, target: BattleUnit, skill: SkillData, scale: float, power: float) -> void:
	# 범위에 걸친 적도, 포탄이 나는 동안 안으로 들어간 적도 맞지 않는다
	if _is_behind(unit, target):
		return
	var damage: float = 0.0
	if skill.damage_kind == Combat.DamageKind.MAGIC:
		damage = DamageCalc.magic(unit.data, target.data, skill, target.extra_toughness()) * scale * power
	else:
		damage = DamageCalc.physical(unit.data, target.data, skill, target.status[Combat.Status.CRACK], target.extra_toughness()) * scale * power
	damage *= target.damage_rate()
	var owner: BattleUnit = _owner_of(unit)
	owner.damage_dealt += clampf(target.hp, 0.0, damage)
	target.damage_blocked += _raw_power(unit, skill) * scale * power
	target.hp -= damage
	_last_hitter[target.uid] = owner
	if target.targets_keep and target.angry_uid == 0 and _can_turn_to(target, unit):
		target.angry_uid = unit.uid
	if unit.data.behavior != null:
		_push(unit, target, unit.data.behavior.push)
	_push(unit, target, skill.push)
	events.append({"type": &"attack", "from": unit.uid, "to": target.uid, "skill": skill})
	_hits.append({"unit": target, "skill": skill, "scale": scale})


## 피해의 배율: 옆에 있는 같은 편의 특성(겹치면 가장 큰 것 하나만)
func _power_rate(unit: BattleUnit) -> float:
	var best: float = 0.0
	for other: BattleUnit in units:
		if other.data.aura_power > best and other != unit and other.is_enemy == unit.is_enemy and other.hp > 0.0 \
				and other.position.distance_to(unit.position) <= other.data.aura_radius:
			best = other.data.aura_power
	return 1.0 + best


## center의 옆에 있는 같은 편. 가까운 순서이고, 거리가 같으면 먼저 나온 쪽. 성벽 위와 아래처럼 다른 곳에 있으면 서로 옆이 아니다.
func _neighbors(center: BattleUnit, radius: float) -> Array[BattleUnit]:
	var near: Array[BattleUnit] = units.filter(func(unit: BattleUnit) -> bool:
		return unit != center and unit.is_enemy == center.is_enemy and unit.place == center.place and unit.hp > 0.0 and unit.covered_by == 0 \
			and unit.position.distance_to(center.position) <= radius)
	near.sort_custom(func(a: BattleUnit, b: BattleUnit) -> bool:
		var to_a: float = a.position.distance_squared_to(center.position)
		var to_b: float = b.position.distance_squared_to(center.position)
		return a.uid < b.uid if to_a == to_b else to_a < to_b)
	return near


## 왕의 건물과 성벽은 방어력이 없다.
func _raw_power(unit: BattleUnit, skill: SkillData) -> float:
	var stats: StatBlock = unit.data.stats
	return (stats.ap if skill.damage_kind == Combat.DamageKind.MAGIC else stats.ad) * skill.coefficient


## 멀쩡한 성벽은 지나갈 수 없으므로, 반대편으로 가려면 가장 가까운 구멍을 거친다. 아군은 성문도 지나간다. 나는 유닛은 성벽 위로 곧장 간다.
## chased: 이 유닛을 쫓아가는 길이면 그 상대
func _walk(unit: BattleUnit, goal: Vector2, chased: BattleUnit = null) -> void:
	unit.is_walking = true
	var start: Vector2 = unit.position
	if unit.on_wall:
		_step_toward(unit, _on_wall_top(goal), _speed_of(unit) * TICK)
		unit.heading = start.direction_to(unit.position)
		return
	var next: Vector2 = _next_spot(unit, goal, chased)
	var in_gap: bool = _is_in_gap(unit)
	var speed: float = _speed_of(unit)
	# 성문 자리는 넓어서 느려지지 않는다
	if in_gap and not Field.is_gate_cell(BattleWall.cell_at(unit.position.x)):
		speed *= config.hole_speed_rate
	_step_toward(unit, next, speed * TICK)
	unit.heading = start.direction_to(unit.position)
	_tread(unit, start.distance_to(unit.position))


## 땅으로 부서진 칸이나 성문을 지나는 중인지
func _is_in_gap(unit: BattleUnit) -> bool:
	return unit.place == Combat.Place.GROUND and _is_under_wall(unit.position)


## goal로 가려고 지금 향할 자리
func _next_spot(unit: BattleUnit, goal: Vector2, chased: BattleUnit) -> Vector2:
	if _is_in_gap(unit):
		# 지나는 중이면 옆 칸으로 새지 않게 곧장 빠져나간다
		return Vector2(unit.position.x, _beside_wall(goal))
	if unit.place != Combat.Place.AIR and _is_inside(unit.position) != _is_inside(goal):
		var gap: float = wall.nearest_gap(unit.position.x, not unit.is_enemy)
		var beside: float = _beside_wall(unit.position)
		if is_equal_approx(gap, unit.position.x) and is_equal_approx(unit.position.y, beside):
			return Vector2(gap, _beside_wall(goal))
		return _sidestep(unit, _steer(unit, Vector2(gap, beside), null))
	return _sidestep(unit, _steer(unit, goal, chased))


## 바리케이드를 비껴가는 적이면, 앞길을 막은 것에 붙잡히지 않을 만큼 옆으로 꺾은 자리. 비껴갈 것이 없거나 너무 멀리 돌아야 하면 next 그대로.
## 사이로 빠져나갈 수 없게 나란히 선 바리케이드는 하나로 본다.
func _sidestep(unit: BattleUnit, next: Vector2) -> Vector2:
	var parts: Behavior = unit.data.behavior
	if parts == null or parts.sidestep_reach <= 0.0 or unit.place != Combat.Place.GROUND:
		return next
	var way: Vector2 = unit.position.direction_to(next)
	var row: Array[BattleUnit] = _row_ahead(unit, next)
	if row.is_empty():
		unit.sidestep_side = 0.0
		return next
	var best_angle: float = 0.0
	var best_width: float = parts.sidestep_reach
	for side: float in [unit.detour_side, -unit.detour_side]:
		var width: float = 0.0
		var angle: float = 0.0
		for barricade: BattleUnit in row:
			var gap: Vector2 = barricade.position - unit.position
			var room: float = _clear_of(unit, barricade)
			width = maxf(width, way.cross(gap) * side + room)
			angle = maxf(angle, way.angle_to(gap) * side + asin(minf(room / maxf(gap.length(), 1.0), 1.0)))
		# 한번 고른 쪽을 지켜서 앞에서 갈팡질팡하지 않게 한다
		var kept: float = SIDESTEP_KEEP if side == unit.sidestep_side else 0.0
		var beside: float = (unit.position + way.orthogonal() * -side * width).x
		if width - kept <= best_width and beside >= 0.0 and beside <= Field.SIZE.x:
			best_width = width - kept
			best_angle = minf(angle, PI / 2.0) * side
	if best_angle == 0.0:
		return next
	unit.sidestep_side = signf(best_angle)
	return _stay_on_side(unit, unit.position + (next - unit.position).rotated(best_angle))


## 바리케이드에 붙잡히지 않고 지나가려면 가운데끼리 떨어져야 하는 거리
func _clear_of(unit: BattleUnit, barricade: BattleUnit) -> float:
	return barricade.basic_reach() + barricade.data.body_radius + unit.data.body_radius + SIDESTEP_ROOM


## next로 가는 길을 막은 바리케이드와, 그 옆에 빈틈없이 이어진 것까지 모두
func _row_ahead(unit: BattleUnit, next: Vector2) -> Array[BattleUnit]:
	var way: Vector2 = unit.position.direction_to(next)
	var sight: float = minf(SIDESTEP_SIGHT, unit.position.distance_to(next))
	var row: Array[BattleUnit] = []
	var others: Array[BattleUnit] = []
	for barricade: BattleUnit in defenses:
		if barricade.hp <= 0.0 or not barricade.is_barricade() or _is_inside(barricade.position) != _is_inside(unit.position):
			continue
		var gap: Vector2 = barricade.position - unit.position
		var ahead: float = gap.dot(way)
		if ahead > 0.0 and ahead < sight and absf(gap.cross(way)) < _clear_of(unit, barricade):
			row.append(barricade)
		else:
			others.append(barricade)
	# 도는 동안 row가 늘어나므로, 이어진 것에 또 이어진 것도 찾는다
	for one: BattleUnit in row:
		for other: BattleUnit in others.duplicate():
			if one.position.distance_to(other.position) < _clear_of(unit, one) + _clear_of(unit, other):
				row.append(other)
				others.erase(other)
	return row


func _speed_of(unit: BattleUnit) -> float:
	return unit.data.stats.move_speed * (status_rules.slow_speed_rate if unit.has_effect(StatusEffects.SLOW) else 1.0)


## 겹치지 않게 한 걸음 간다. 막혔으면 옆으로 돌아 보고, 그래도 막혔으면 기다린다.
func _step_toward(unit: BattleUnit, next: Vector2, distance: float) -> void:
	var others: Array[BattleUnit] = _crowd.around(unit).filter(func(other: BattleUnit) -> bool: return not _makes_way(other, unit))
	var straight: Vector2 = unit.position.move_toward(next, distance)
	if Crowd.is_free(unit, straight, others):
		unit.position = straight
		return
	var way: Vector2 = unit.position.direction_to(next) * distance
	for angle: float in config.detour_angles:
		for side: float in [unit.detour_side, -unit.detour_side]:
			var spot: Vector2 = unit.position + way.rotated(deg_to_rad(angle * side))
			if _can_stand(unit, spot) and Crowd.is_free(unit, spot, others):
				unit.position = spot
				unit.detour_side = side
				return


## unit이 지나갈 때 other가 길을 비켜 주는지. 훨씬 무거우면 상대를 밀치고, 우리끼리는 제자리로 돌아갈 때 서로 비켜 준다.
func _makes_way(other: BattleUnit, unit: BattleUnit) -> bool:
	if unit.is_enemy != other.is_enemy:
		return unit.data.weight - other.data.weight >= config.shove_gap
	return unit.is_returning and other.is_returning


## 겹친 유닛을 떼어 놓는다. 한꺼번에 나타나거나, 떨어지거나, 비켜 줄 때 겹친다.
func _push_apart() -> void:
	for pair: Array[BattleUnit] in _crowd.overlaps(units):
		var a: BattleUnit = pair[0]
		var b: BattleUnit = pair[1]
		var share: float = 0.5
		if a.defense != null or b.defense != null:
			# 바리케이드는 밀리지 않는다
			share = 0.0 if a.defense != null else 1.0
		elif _makes_way(a, b) != _makes_way(b, a):
			share = 1.0 if _makes_way(a, b) else 0.0
		elif a.is_walking != b.is_walking:
			share = 1.0 if a.is_walking else 0.0
		var gap: Vector2 = Crowd.push_between(a, b)
		_shove(a, -gap * share)
		_shove(b, gap * (1.0 - share))


func _shove(unit: BattleUnit, move: Vector2) -> void:
	var spot: Vector2 = _on_wall_top(unit.position + move) if unit.on_wall else unit.position + move
	if unit.defense == null and _can_stand(unit, spot):
		unit.position = spot


## 전장 안이고, 멀쩡한 성벽 속이 아닌지. 성벽 위의 유닛은 무너지지 않은 성벽의 윗길 안인지
func _can_stand(unit: BattleUnit, spot: Vector2) -> bool:
	if spot.x < 0.0 or spot.x > Field.SIZE.x:
		return false
	if unit.on_wall:
		return _is_standing(spot.x) and spot == _on_wall_top(spot)
	return unit.place == Combat.Place.AIR or not _is_under_wall(spot) or is_equal_approx(wall.nearest_gap(spot.x, not unit.is_enemy), spot.x)


## 성벽 윗길의 폭 안으로 고친 자리
func _on_wall_top(spot: Vector2) -> Vector2:
	return Vector2(spot.x, clampf(spot.y, Field.WALL_Y - WALL_TOP_HALF, Field.WALL_Y + WALL_TOP_HALF))


## 두 곳 사이에 무너진 칸이 없어서 성벽 위로 걸어갈 수 있는지
func _is_wall_whole(from_x: float, to_x: float) -> bool:
	var cells: Array[int] = [BattleWall.cell_at(from_x), BattleWall.cell_at(to_x)]
	for cell: int in range(cells.min(), cells.max() + 1):
		if wall.state_of(cell) == BattleWall.State.COLLAPSED:
			return false
	return true


## 성벽에 붙어 서는 높이. spot과 같은 쪽을 돌려준다.
func _beside_wall(spot: Vector2) -> float:
	return Field.WALL_Y + config.wall_contact_inside if _is_inside(spot) else _wall_front()


func _wall_front() -> float:
	return Field.WALL_Y - config.wall_contact


## 성벽 안쪽(마을)인지
func _is_inside(spot: Vector2) -> bool:
	return spot.y > Field.WALL_Y


## 성벽이 막고 있는 두께 안인지. 여기서는 옆으로 가지 못하고 곧장 빠져나간다
func _is_under_wall(spot: Vector2) -> bool:
	return spot.y > _wall_front() and spot.y < Field.WALL_Y + config.wall_contact_inside


func _in_reach(unit: BattleUnit, foe: BattleUnit) -> bool:
	return unit.distance_to(foe) <= unit.reach()


## 다가가서 싸울 만큼 가까이 있는지. 성벽 위에서는 걸어서 갈 수 있는 성벽 위의 상대만 알아챈다. 우리 유닛은 제자리에서 재서, 멀리 끌려가지 않는다.
func _notices(unit: BattleUnit, foe: BattleUnit) -> bool:
	var sight: float = unit.data.notice_range
	if unit.on_wall:
		var post: Vector2 = unit.position if unit.is_enemy else unit.home
		return unit.covered_by == 0 and sight > 0.0 and foe.on_wall and _is_wall_whole(unit.position.x, foe.position.x) \
				and post.distance_to(foe.position) - unit.data.body_radius - foe.data.body_radius <= sight
	if _guards_keep_from(unit, foe):
		return true
	return unit.distance_to(foe) <= sight and _way_to(unit, foe) <= sight


## 왕의 건물을 때리는 적에게는 멀어도 달려가는지. 왕의 건물 앞에 놓인, 다가가서 싸우는 유닛만 그렇게 한다.
func _guards_keep_from(unit: BattleUnit, foe: BattleUnit) -> bool:
	return not unit.is_enemy and not unit.on_wall and unit.data.notice_range > 0.0 and _is_inside(unit.home) and _is_inside(unit.position) \
			and _is_inside(foe.position) and _keep_distance(foe) <= foe.reach()


## 몸 바깥끼리 떨어진 거리. 성벽 건너편의 상대는 문이나 구멍으로 돌아가는 길을 잰다.
## 곧은 거리로 재면, 돌아가는 동안 멀어져서 상대를 놓쳤다가 다시 노리기를 되풀이한다.
func _way_to(unit: BattleUnit, foe: BattleUnit) -> float:
	var near_wall: bool = _is_under_wall(unit.position)
	if unit.place == Combat.Place.AIR or near_wall or _is_inside(unit.position) == _is_inside(foe.position):
		return unit.distance_to(foe)
	var gap: float = wall.nearest_gap(unit.position.x, not unit.is_enemy)
	var enter: Vector2 = Vector2(gap, _beside_wall(unit.position))
	var leave: Vector2 = Vector2(gap, _beside_wall(foe.position))
	var way: float = unit.position.distance_to(enter) + enter.distance_to(leave) + leave.distance_to(foe.position)
	return maxf(way - unit.data.body_radius - foe.data.body_radius, 0.0)


## 몇 번째 거리 띠에 있는지 (docs/combat.md 2번). 따라가는 유닛은 때리는 사거리가 첫째 띠이고, 나머지는 처음부터 같은 폭으로 나눈다.
func _band_of(unit: BattleUnit, distance: float) -> int:
	var reach: float = unit.basic_reach()
	if unit.data.notice_range > reach:
		return maxi(ceili((distance - reach) / config.chaser_band), 0)
	return maxi(ceili(distance / config.shooter_band), 1)


## 때릴 수 있고 조건에 맞는 상대 가운데 가장 가까운 띠에서 고른다. 그 띠에 탱커가 있으면 탱커, 없으면 가장 가까운 상대. 거리가 같으면 먼저 나온 쪽.
## 바리케이드는 붙잡히거나 길이 막힌 적만 치므로, with_barricades를 켜야 고른다.
func _pick_foe(unit: BattleUnit, accepts: Callable, with_barricades: bool = false) -> BattleUnit:
	var best: BattleUnit = null
	var best_band: int = 0
	var shortest: float = INF
	for foe: BattleUnit in units:
		if foe.is_enemy == unit.is_enemy or foe.hp <= 0.0 or not unit.can_hit(foe) or (foe.is_barricade() and not with_barricades) or not accepts.call(foe):
			continue
		var distance: float = unit.distance_to(foe) if _in_reach(unit, foe) else _way_to(unit, foe)
		var band: int = _band_of(unit, distance)
		var is_better: bool = distance < shortest
		if best != null and band != best_band:
			is_better = band < best_band
		elif best != null and foe.data.draws_attacks() != best.data.draws_attacks():
			is_better = foe.data.draws_attacks()
		if is_better:
			best = foe
			best_band = band
			shortest = distance
	return best


# --- 행동 부품 (docs/combat.md 5번) ---

## 부품이 따로 정한 상대가 있으면 그 상대와 싸운다. 한번 고른 상대는 쓰러지거나 갈 수 없게 될 때까지 바꾸지 않고, 길이 막히기 전까지 다른 유닛은 지나친다. 노릴 상대가 없으면 false.
func _pursue(unit: BattleUnit) -> bool:
	if unit.data.behavior == null:
		return false
	var target: BattleUnit = _by_uid.get(unit.aim_uid)
	if target == null or not _can_aim(unit, target):
		target = _pick_aim(unit)
	unit.aim_uid = 0 if target == null else target.uid
	if target != null:
		_engage_or_strike(unit, target)
	return target != null


## 부품에 적힌 순서대로 노릴 상대를 찾는다. 체력이나 거리가 같으면 먼저 나온 쪽. 없으면 null.
func _pick_aim(unit: BattleUnit) -> BattleUnit:
	for aim: Behavior.Aim in unit.data.behavior.aims:
		var score: Callable
		match aim:
			Behavior.Aim.WEAKEST:
				score = func(foe: BattleUnit) -> float: return foe.hp
			Behavior.Aim.TOUGHEST:
				score = func(foe: BattleUnit) -> float: return -foe.hp
			Behavior.Aim.WALL_TOP:
				score = func(foe: BattleUnit) -> float: return unit.distance_to(foe) if foe.on_wall else INF
			Behavior.Aim.NEAREST:
				return null
			_:
				continue
		var best: BattleUnit = null
		var lowest: float = INF
		for foe: BattleUnit in units:
			if foe.is_enemy != unit.is_enemy and score.call(foe) < lowest and _can_aim(unit, foe):
				best = foe
				lowest = score.call(foe)
		if best != null:
			return best
	return null


## 부품으로 노릴 수 있는 상대인지: 때릴 수 있고, 찾는 거리 안에 있고, 걸어서 닿을 수 있어야 한다.
func _can_aim(unit: BattleUnit, foe: BattleUnit) -> bool:
	if foe.hp <= 0.0 or foe.is_barricade() or not unit.can_hit(foe):
		return false
	if _in_reach(unit, foe):
		return true
	# 아군은 멀리까지 쫓아가지 않는다
	if not unit.is_enemy:
		return _notices(unit, foe)
	var sight: float = unit.data.behavior.aim_range
	if sight > 0.0 and unit.distance_to(foe) > sight:
		return false
	if unit.place == Combat.Place.AIR:
		return true
	if foe.on_wall:
		var gap: float = _spot_beside(unit, foe).distance_to(foe.position) - unit.data.body_radius - foe.data.body_radius
		return gap <= unit.reach()
	return _is_inside(unit.position) == _is_inside(foe.position) or wall.nearest_gap(unit.position.x, false) != INF


## 상대에게 다가갈 때 향하는 자리. 성벽 위의 상대에게는 그 아래로 간다.
func _spot_beside(unit: BattleUnit, target: BattleUnit) -> Vector2:
	if target.on_wall and unit.place == Combat.Place.GROUND:
		return Vector2(target.position.x, _beside_wall(unit.position))
	return target.position


## 대장에게서 너무 멀어졌으면 대장에게 간다. 싸우고 있거나 따를 대장이 없으면 false.
func _catch_up(unit: BattleUnit) -> bool:
	var parts: Behavior = unit.data.behavior
	if parts == null or parts.is_leader or parts.follow_distance <= 0.0:
		return false
	var target: BattleUnit = _by_uid.get(unit.target_uid)
	if target != null and target.hp > 0.0 and unit.can_hit(target) and _in_reach(unit, target):
		return false
	var leader: BattleUnit = _leader_of(unit)
	if leader == null or unit.distance_to(leader) <= parts.follow_distance:
		return false
	if unit.place != Combat.Place.AIR and _is_inside(unit.position) != _is_inside(leader.position) and wall.nearest_gap(unit.position.x, false) == INF:
		return false
	_march(unit, leader.position)
	return true


## 같은 무리의 살아 있는 대장 가운데 가장 가까운 하나. 없으면 null.
func _leader_of(unit: BattleUnit) -> BattleUnit:
	var nearest: BattleUnit = null
	for other: BattleUnit in units:
		if other.data.behavior != null and other.data.behavior.is_leader and other.is_enemy == unit.is_enemy and other.hp > 0.0 \
				and Flock.pack_of(other) == Flock.pack_of(unit) \
				and (nearest == null or unit.position.distance_squared_to(other.position) < unit.position.distance_squared_to(nearest.position)):
			nearest = other
	return nearest


## 거리를 두고 쏘는 중인지. 붙잡히거나 도발에 걸리거나 성벽 위에 있으면 물러나지 못한다.
func _keeps_range(unit: BattleUnit) -> bool:
	var parts: Behavior = unit.data.behavior
	return parts != null and parts.approach == Behavior.Approach.KEEP_RANGE and unit.blocked_by == 0 and not unit.on_wall and _taunter_of(unit) == null


## 같은 곳에 있는 상대가 너무 가까우면 반대쪽으로 물러난다. 성벽이나 전장의 끝에 몰리면 더 물러나지 못한다.
func _back_off(unit: BattleUnit) -> void:
	var closest: BattleUnit = null
	var shortest: float = unit.data.behavior.keep_distance
	for foe: BattleUnit in units:
		if foe.is_enemy != unit.is_enemy and foe.hp > 0.0 and foe.place == unit.place and unit.distance_to(foe) < shortest:
			closest = foe
			shortest = unit.distance_to(foe)
	if closest != null:
		_walk_away(unit, closest)


## 성벽을 넘지 않고 상대의 반대쪽으로 간다.
func _walk_away(unit: BattleUnit, foe: BattleUnit) -> void:
	var away: Vector2 = foe.position.direction_to(unit.position) * unit.data.stats.move_speed
	_walk(unit, _stay_on_side(unit, unit.position + away))


## 싸우고 있거나, 싸우러 다가갈 만큼 상대가 가까운지. 이때는 무리의 힘을 끈다.
func _is_fighting(unit: BattleUnit) -> bool:
	var target: BattleUnit = _by_uid.get(unit.target_uid)
	return unit.blocked_by != 0 or (target != null and unit.distance_to(target) <= maxf(unit.data.notice_range, unit.reach()))


## 부품에 따라 가는 방향을 꺾는다. next에 가까워질수록 덜 꺾어서 제자리에 닿게 한다. 부품이 없으면 next 그대로.
func _steer(unit: BattleUnit, next: Vector2, chased: BattleUnit) -> Vector2:
	var parts: Behavior = unit.data.behavior
	var distance: float = unit.position.distance_to(next)
	if parts == null or unit.is_returning or is_zero_approx(distance):
		return next
	# 1초 안에 닿을 거리부터 줄인다
	var ease_in: float = minf(distance / maxf(unit.data.stats.move_speed, 1.0), 1.0)
	var straight: Vector2 = unit.position.direction_to(next)
	var way: Vector2 = straight
	if parts.approach == Behavior.Approach.FLANK and chased != null and parts.flank_width > 0.0:
		var width: float = parts.flank_width * minf(distance / (parts.flank_width * 2.0), 1.0)
		way = unit.position.direction_to(next + straight.rotated(PI / 2.0) * _flank_side(unit, chased) * width)
	elif parts.approach == Behavior.Approach.WANDER:
		# 유닛마다 다른 때에 꺾여야 한 줄로 춤추지 않는다
		var phase: float = _ticks * TICK / parts.wander_time * TAU + unit.uid * 2.4
		way = way.rotated(deg_to_rad(parts.wander_angle) * sin(phase) * ease_in)
	if parts.flocks() and not _is_fighting(unit):
		way += _flock.pull(unit) * ease_in
		# 무리에 끌려 뒤로 가지는 않는다
		way -= straight * minf(way.dot(straight), 0.0)
	if way.is_zero_approx() or way.is_equal_approx(straight):
		return next
	return _stay_on_side(unit, unit.position + way.normalized() * distance)


## 상대가 적은 쪽. 유닛에서 노리는 상대까지 이은 선의 양쪽을 세고, 같으면 유닛마다 다르다. 노리는 상대가 바뀔 때만 다시 센다.
func _flank_side(unit: BattleUnit, target: BattleUnit) -> float:
	if unit.flank_uid != target.uid:
		unit.flank_uid = target.uid
		var way: Vector2 = target.position - unit.position
		var balance: float = 0.0
		for foe: BattleUnit in units:
			if foe.is_enemy != unit.is_enemy and foe != target and foe.hp > 0.0:
				balance += signf(way.cross(foe.position - unit.position))
		unit.flank_side = unit.detour_side if is_zero_approx(balance) else -signf(balance)
	return unit.flank_side


## 전장 안이고, 걷는 유닛이면 성벽의 지금 있는 쪽으로 고친 자리
func _stay_on_side(unit: BattleUnit, spot: Vector2) -> Vector2:
	var fixed: Vector2 = spot.clamp(Vector2.ZERO, Field.SIZE)
	if unit.place != Combat.Place.AIR:
		var edge: float = _beside_wall(unit.position)
		fixed.y = maxf(fixed.y, edge) if _is_inside(unit.position) else minf(fixed.y, edge)
	return fixed


## 여럿이 물기: 곁의 같은 무리가 같은 상대를 노리고 있으면 커지는 피해의 배율. 물고 빠져 있는 동료도 센다.
func _gang_rate(unit: BattleUnit, target: BattleUnit) -> float:
	var parts: Behavior = unit.data.behavior
	if parts == null or parts.gang_power <= 0.0:
		return 1.0
	var pack: StringName = Flock.pack_of(unit)
	var others: int = 0
	for other: BattleUnit in units:
		if other != unit and other.target_uid == target.uid and other.hp > 0.0 and other.is_enemy == unit.is_enemy \
				and unit.position.distance_to(other.position) <= parts.gang_radius and Flock.pack_of(other) == pack:
			others += 1
	return 1.0 + parts.gang_power * mini(others, parts.gang_limit)


# --- 특별 행동과 적의 사기 (docs/combat.md 5번) ---

## 하던 특별 행동을 이어 가거나 새로 시작한다. 이번 step을 여기에 썼으면 true. 도발에 걸리면 뛰는 중이 아닌 한 그만두고 도발한 유닛에게 간다.
func _act_special(unit: BattleUnit) -> bool:
	if unit.move == BattleUnit.Move.LEAP:
		_fly_on(unit)
		return true
	if unit.on_wall or _taunter_of(unit) != null:
		unit.move = BattleUnit.Move.NONE
		return false
	var parts: Behavior = unit.data.behavior
	if not unit.has_fled and unit.hp < unit.data.stats.max_hp * parts.flee_hp:
		unit.has_fled = true
		unit.start_move(BattleUnit.Move.WITHDRAW, parts.flee_time)
	if unit.move == BattleUnit.Move.NONE and not _start_leap(unit) and not _start_charge(unit):
		return false
	match unit.move:
		BattleUnit.Move.LEAP:
			_fly_on(unit)
			return true
		BattleUnit.Move.CHARGE:
			_charge(unit)
		BattleUnit.Move.WITHDRAW:
			var foe: BattleUnit = _closest_foe(unit)
			if foe != null:
				_walk_away(unit, foe)
	unit.move_left -= TICK
	# 0.05를 여러 번 빼며 생기는 아주 작은 오차 때문에 한 step 길어지지 않게 한다
	if unit.move_left < 0.001:
		_finish_move(unit)
	return true


## 멈춰 있던 시간이 끝나면 상대가 있던 쪽으로 달리기 시작한다. 나머지는 끝난다.
func _finish_move(unit: BattleUnit) -> void:
	var foe: BattleUnit = _charge_target(unit) if unit.move == BattleUnit.Move.READY else null
	unit.move = BattleUnit.Move.NONE
	if foe != null:
		var parts: Behavior = unit.data.behavior
		unit.move_goal = unit.position.direction_to(foe.position)
		unit.start_move(BattleUnit.Move.CHARGE, parts.charge_range / maxf(unit.data.stats.move_speed * parts.charge_speed_rate, 1.0))


func _closest_foe(unit: BattleUnit) -> BattleUnit:
	var closest: BattleUnit = null
	for foe: BattleUnit in units:
		if foe.is_enemy != unit.is_enemy and not foe.is_barricade() and foe.hp > 0.0 \
				and (closest == null or unit.position.distance_squared_to(foe.position) < unit.position.distance_squared_to(closest.position)):
			closest = foe
	return closest


## 성벽을 사이에 두지 않고 땅 위에 있는, 때릴 수 있는 상대인지. 돌진과 뛰기는 이런 상대에게만 한다.
func _is_open_to(unit: BattleUnit, foe: BattleUnit) -> bool:
	return foe.is_enemy != unit.is_enemy and foe.hp > 0.0 and foe.place == Combat.Place.GROUND and unit.can_hit(foe) and _is_inside(foe.position) == _is_inside(unit.position)


## 돌진할 상대: 노리던 상대가 닿는 거리에 있으면 그 상대, 아니면 가까운 상대. 없으면 null.
func _charge_target(unit: BattleUnit) -> BattleUnit:
	var accepts: Callable = func(foe: BattleUnit) -> bool: return _is_open_to(unit, foe) and unit.distance_to(foe) <= unit.data.behavior.charge_range
	var aimed: BattleUnit = _by_uid.get(unit.aim_uid)
	return aimed if aimed != null and accepts.call(aimed) else _pick_foe(unit, accepts)


## 이미 때릴 수 있거나 붙잡혀 있으면 돌진하지 않는다.
func _start_charge(unit: BattleUnit) -> bool:
	var parts: Behavior = unit.data.behavior
	if parts.charge_range <= 0.0 or unit.charge_wait > 0.0 or unit.blocked_by != 0 or unit.place != Combat.Place.GROUND:
		return false
	var foe: BattleUnit = _charge_target(unit)
	if foe == null or _in_reach(unit, foe):
		return false
	unit.charge_wait = parts.charge_ready_time + parts.charge_rest_time
	unit.start_move(BattleUnit.Move.READY, parts.charge_ready_time)
	return true


## 곧게 달리다가 처음 부딪힌 상대를 치고 밀쳐낸다. 성벽이나 전장의 끝에 막히면 멈춘다.
func _charge(unit: BattleUnit) -> void:
	var parts: Behavior = unit.data.behavior
	var next: Vector2 = unit.position + unit.move_goal * _speed_of(unit) * parts.charge_speed_rate * TICK
	var struck: BattleUnit = null
	var shortest: float = INF
	for foe: BattleUnit in units:
		if not _is_open_to(unit, foe):
			continue
		# 빨라서 지나쳐 버리지 않게, 이번에 지나온 길 전체에서 부딪혔는지 본다
		var spot: Vector2 = Geometry2D.get_closest_point_to_segment(foe.position, unit.position, next)
		if spot.distance_to(foe.position) <= unit.data.body_radius + foe.data.body_radius and unit.position.distance_to(foe.position) < shortest:
			struck = foe
			shortest = unit.position.distance_to(foe.position)
	unit.is_walking = true
	unit.heading = unit.move_goal
	if struck != null:
		_hit(unit, struck, unit.data.skills[0], 1.0, _power_rate(unit) * parts.charge_power)
		_push(unit, struck, parts.charge_push)
		unit.move_left = 0.0
		return
	if _can_stand(unit, next) and Rect2(Vector2.ZERO, Field.SIZE).has_point(next):
		unit.position = next
	else:
		unit.move_left = 0.0


## 앞줄이 가까워지면 그 뒤의 유닛에게 뛴다. 노리던 상대가 뒤에 있으면 그 상대, 아니면 가장 먼 상대. 뒤에 아무도 없으면 뛰지 않고 기다린다.
func _start_leap(unit: BattleUnit) -> bool:
	var parts: Behavior = unit.data.behavior
	if parts.leap_range <= 0.0 or unit.has_leapt or unit.place != Combat.Place.GROUND:
		return false
	var near: Array[BattleUnit] = units.filter(func(foe: BattleUnit) -> bool: return _is_open_to(unit, foe) and unit.distance_to(foe) <= parts.leap_range)
	var front: BattleUnit = null
	for foe: BattleUnit in near:
		if front == null or unit.distance_to(foe) < unit.distance_to(front):
			front = foe
	if front == null or unit.distance_to(front) > parts.leap_range / 2.0:
		return false
	var ahead: Vector2 = unit.position.direction_to(front.position)
	var goal: BattleUnit = null
	for foe: BattleUnit in near:
		# 앞줄에 나란히 선 유닛은 뒤에 있는 것이 아니다. 바리케이드에게는 뛰지 않는다
		if foe.is_barricade() or (foe.position - front.position).dot(ahead) < front.data.body_radius + foe.data.body_radius:
			continue
		if foe.uid == unit.aim_uid:
			goal = foe
			break
		if goal == null or unit.distance_to(foe) > unit.distance_to(goal):
			goal = foe
	if goal == null:
		return false
	var spot: Vector2 = goal.position.move_toward(unit.position, unit.data.body_radius + goal.data.body_radius)
	if not _can_stand(unit, spot):
		return false
	unit.has_leapt = true
	unit.move_goal = spot
	unit.target_uid = goal.uid
	unit.place = Combat.Place.AIR
	unit.start_move(BattleUnit.Move.LEAP, 0.0)
	return true


func _fly_on(unit: BattleUnit) -> void:
	unit.is_walking = true
	unit.heading = unit.position.direction_to(unit.move_goal)
	unit.position = unit.position.move_toward(unit.move_goal, unit.data.behavior.leap_speed * TICK)
	if unit.position == unit.move_goal:
		unit.move = BattleUnit.Move.NONE
		unit.place = Combat.Place.GROUND


func _perches(unit: BattleUnit) -> bool:
	return unit.data.behavior != null and unit.data.behavior.perches


## 내려앉는 적의 차례: 성벽까지 날아가 앉고, 성벽 위의 상대를 따라가며 싸우고, 없으면 다시 날아 성벽과 왕의 건물 사이에 내린다. 땅에 있으면 false이고, 다른 적처럼 걸어간다.
func _act_percher(unit: BattleUnit) -> bool:
	if not _perches(unit) or unit.place == Combat.Place.GROUND:
		return false
	if unit.on_wall:
		var before: Vector2 = unit.position
		if _fight(unit, func(foe: BattleUnit) -> bool: return _notices(unit, foe)):
			if unit.is_walking and unit.position == before:
				_strike(unit, func(_foe: BattleUnit) -> bool: return true)
			return true
		_take_off(unit)
	if not unit.has_perched and not _is_inside(unit.position):
		var spot: Vector2 = _perch_spot(unit)
		if _is_standing(spot.x):
			_walk(unit, spot)
			if unit.position == spot:
				_perch(unit)
			return true
	# 앉을 성벽이 없으면 그대로 넘어간다
	unit.has_perched = true
	var keep: Vector2 = Field.nearest_keep_spot(unit.position)
	if unit.position.y >= lerpf(Field.WALL_Y, Field.KEEP_BASE.position.y, unit.data.behavior.land_at):
		unit.place = Combat.Place.GROUND
		return false
	_walk(unit, keep)
	return true


## 내려앉을 자리: 때릴 수 있는 가장 가까운 성벽 위의 상대. 시설이면 그 옆이고, 다른 적이 먼저 앉은 곳은 뺀다. 없으면 바로 앞의 성벽
func _perch_spot(unit: BattleUnit) -> Vector2:
	var best: Vector2 = Vector2(unit.position.x, Field.WALL_Y)
	var shortest: float = INF
	for foe: BattleUnit in units:
		if foe.is_enemy == unit.is_enemy or not foe.on_wall or foe.hp <= 0.0 or not unit.can_hit(foe) or unit.distance_to(foe) >= shortest:
			continue
		var spot: Vector2 = Vector2(foe.position.x, Field.WALL_Y)
		if foe.defense != null:
			spot.x += (unit.data.body_radius + foe.data.body_radius) * (1.0 if unit.position.x > foe.position.x else -1.0)
		if spot.x < 0.0 or spot.x > Field.SIZE.x or not _is_standing(spot.x) or _is_perch_taken(unit, spot):
			continue
		best = spot
		shortest = unit.distance_to(foe)
	return best


func _is_perch_taken(unit: BattleUnit, spot: Vector2) -> bool:
	return units.any(func(other: BattleUnit) -> bool:
		return other != unit and other.is_enemy == unit.is_enemy and other.on_wall and other.hp > 0.0 \
				and other.position.distance_to(spot) < unit.data.body_radius + other.data.body_radius)


## 이 자리의 성벽 위에 설 수 있는지. 구멍만 난 칸은 위가 남아 있다
func _is_standing(x: float) -> bool:
	return wall.state_of(BattleWall.cell_at(x)) != BattleWall.State.COLLAPSED


## 성벽 위에 내려앉으며, 겹친 상대를 옆으로 밀어낸다. 시설은 밀리지 않고, 무너진 칸으로는 밀지 않는다.
func _perch(unit: BattleUnit) -> void:
	unit.place = Combat.Place.WALL
	for foe: BattleUnit in units:
		if foe.is_enemy == unit.is_enemy or not foe.on_wall or foe.defense != null or foe.covered_by != 0:
			continue
		var room: float = unit.data.body_radius + foe.data.body_radius
		var gap: Vector2 = foe.position - unit.position
		if gap.length() >= room:
			continue
		var side: float = signf(gap.x) if gap.x != 0.0 else foe.detour_side
		var x: float = unit.position.x + side * sqrt(room * room - gap.y * gap.y)
		if x >= 0.0 and x <= Field.SIZE.x and _is_standing(x):
			foe.position.x = x


func _take_off(unit: BattleUnit) -> void:
	unit.has_perched = true
	unit.target_uid = 0
	unit.place = Combat.Place.AIR


## 스쳐지나가는 유닛은 때린 뒤에 빠진다. 도발에 걸렸거나 성벽 위에 있으면 빠지지 못한다.
func _dodge(unit: BattleUnit) -> void:
	if unit.data.behavior != null and unit.data.behavior.dodge_time > 0.0 and not unit.on_wall and _taunter_of(unit) == null:
		unit.start_move(BattleUnit.Move.WITHDRAW, unit.data.behavior.dodge_time)


## 상대를 때린 유닛의 반대쪽으로 민다. 무거울수록 덜 밀린다. 움직이는 것은 모두 행동한 뒤 _slide_pushed()가 한다.
func _push(unit: BattleUnit, target: BattleUnit, distance: float) -> void:
	if distance > 0.0 and not target.on_wall and target.defense == null:
		target.pushed += unit.position.direction_to(target.position) * distance / target.data.weight


## 무거운 적이 walked만큼 걸었다. step_length를 지날 때마다 발을 디뎌서 둘레의 상대를 조금 민다. 성벽 위의 유닛과 방어시설은 밀리지 않는다.
func _tread(unit: BattleUnit, walked: float) -> void:
	var parts: Behavior = unit.data.behavior
	if parts == null or parts.step_length <= 0.0 or unit.place != Combat.Place.GROUND:
		return
	var before: int = floori(unit.trodden / parts.step_length)
	unit.trodden += walked
	var steps: int = floori(unit.trodden / parts.step_length)
	if steps == before:
		return
	events.append({"type": &"step", "uid": unit.uid, "count": steps})
	for other: BattleUnit in units:
		if other.is_enemy != unit.is_enemy and other.hp > 0.0 and other.place == Combat.Place.GROUND and other.covered_by == 0 \
				and other.position.distance_to(unit.position) <= parts.step_radius:
			_push(unit, other, parts.step_push)


## 밀린 유닛이 미끄러진다. 성벽이나 전장의 끝에 닿으면 멈춘다. 뛰는 중에는 밀리지 않는다.
func _slide_pushed() -> void:
	for unit: BattleUnit in units:
		if unit.pushed == Vector2.ZERO:
			continue
		var slide: Vector2 = unit.pushed.limit_length(config.push_speed * TICK)
		var spot: Vector2 = unit.position + slide
		if unit.move == BattleUnit.Move.LEAP or not _can_stand(unit, spot) or not Rect2(Vector2.ZERO, Field.SIZE).has_point(spot):
			unit.pushed = Vector2.ZERO
			continue
		unit.position = spot
		unit.pushed -= slide


## 동료가 쓰러졌다. 대장이었거나, 가까운 곳에서 짧은 시간에 많이 쓰러졌으면 둘레의 무리가 물러난다. 한 무리에 한 번만 일어난다.
func _mourn(dead: BattleUnit) -> void:
	var parts: Behavior = dead.data.behavior
	if not dead.is_enemy or parts == null or not (parts.is_leader or parts.gets_scared):
		return
	var pack: StringName = Flock.pack_of(dead)
	if _routed.has(pack):
		return
	var losses: Array = _losses.get(pack, []).filter(func(loss: Dictionary) -> bool: return (_ticks - loss["tick"]) * TICK <= config.rout_window)
	losses.append({"tick": _ticks, "at": dead.position})
	_losses[pack] = losses
	var near: int = losses.reduce(func(count: int, loss: Dictionary) -> int: return count + int(loss["at"].distance_to(dead.position) <= config.rout_radius), 0)
	if not parts.is_leader and near < config.rout_deaths:
		return
	for unit: BattleUnit in units:
		if unit.is_enemy and unit.hp > 0.0 and unit.data.behavior != null and unit.data.behavior.gets_scared and Flock.pack_of(unit) == pack \
				and unit.move != BattleUnit.Move.LEAP and unit.position.distance_to(dead.position) <= config.rout_radius:
			unit.start_move(BattleUnit.Move.WITHDRAW, config.rout_time)
			_routed[pack] = true


# --- 마무리 ---

## 모두 행동한 뒤에 상태를 바꾼다. 먼저 계산된 유닛이 상대를 기절시켜 이번 공격을 막지 못하게 하기 위해서다.
func _update_status() -> void:
	for unit: BattleUnit in units:
		# 이번 step에 쓰러질 만큼 맞은 유닛은 낫지 않는다. 마지막 step까지 낫도록 시간이 줄기 전에 한다
		unit.heal_for(TICK)
		_wear_down(unit, StatusEffects.pass_time(unit, TICK, status_rules))
	for hit: Dictionary in _hits:
		var unit: BattleUnit = hit["unit"]
		# 방어시설에는 상태가 걸리지 않는다
		if unit.hp <= 0.0 or unit.defense != null:
			continue
		unit.gain_mana(config.mana_per_hit)
		for effect: StringName in StatusEffects.hit(unit, hit["skill"], hit["scale"], status_rules, _rng.randf(), _rng.randf()):
			events.append({"type": &"status", "uid": unit.uid, "name": effect})
	_hits.clear()
	for taunt: Dictionary in _taunts:
		var foe: BattleUnit = taunt["unit"]
		foe.effects[StatusEffects.TAUNT] = taunt["seconds"]
		foe.taunted_by = taunt["by"]
		events.append({"type": &"status", "uid": foe.uid, "name": StatusEffects.TAUNT})
	_taunts.clear()
	for unit: BattleUnit in units:
		_land_or_fly(unit)


## 나는 유닛은 얼거나 기절하거나 발리스타에 맞으면 떨어지고, 풀리면 다시 난다. 멀쩡한 성벽 바로 위였으면 성벽 위에 떨어진다.
func _land_or_fly(unit: BattleUnit) -> void:
	var is_down: bool = not unit.can_act() or unit.has_effect(StatusEffects.FALL)
	if unit.place == Combat.Place.AIR and is_down:
		if unit.has_effect(StatusEffects.FALL):
			unit.move = BattleUnit.Move.NONE
		# 뛰던 유닛은 그 자리에 떨어지고 다시 날지 않는다
		unit.is_grounded = unit.data.place == Combat.Place.AIR
		var over_wall: bool = _is_under_wall(unit.position) and not wall.is_open(BattleWall.cell_at(unit.position.x))
		unit.place = Combat.Place.WALL if over_wall else Combat.Place.GROUND
	elif unit.is_grounded and not is_down:
		unit.is_grounded = false
		unit.place = Combat.Place.AIR


## 화상과 출혈의 피해. 마지막으로 친 유닛이 준 것으로 센다. 그 유닛이 먼저 쓰러졌어도 센다.
func _wear_down(unit: BattleUnit, damage: float) -> void:
	if damage > 0.0 and unit.uid in _last_hitter:
		_last_hitter[unit.uid].damage_dealt += clampf(unit.hp, 0.0, damage)
	unit.hp -= damage


## 모두 행동한 뒤에 성벽이 부서진다. 그래서 같은 step에 친 적은 순서와 상관없이 똑같이 다음 step부터 들어온다.
func _update_wall() -> void:
	for cell: int in _wall_hits:
		for broken: int in wall.damage(cell, _wall_hits[cell]):
			events.append({"type": &"wall_break", "cell": broken})
	_wall_hits.clear()
	for cell: int in wall.collapse():
		events.append({"type": &"wall_collapse", "cell": cell})
		for unit: BattleUnit in units:
			if not unit.on_wall or BattleWall.cell_at(unit.position.x) != cell:
				continue
			if _perches(unit) and unit.can_act():
				# 날개가 있어서 떨어지지 않는다
				_take_off(unit)
			else:
				_fall(unit)


## 발밑이 무너졌다. 방어시설은 부서진다. 유닛은 죽지 않으면 크게 다친 채 성벽 안쪽 아래로 떨어지고, 그때부터는 공격도 받는다.
func _fall(unit: BattleUnit) -> void:
	if unit.defense != null:
		unit.hp = 0.0
		return
	var full: float = unit.data.stats.max_hp
	if unit.hp <= full * config.fall_death_hp or _rng.randf() < config.fall_death_chance:
		unit.hp = 0.0
		return
	unit.hp = full * _rng.randf_range(config.fall_hp_min, config.fall_hp_max)
	_get_down(unit)


## 성벽 위에서 성벽 안쪽 아래로 옮긴다.
func _get_down(unit: BattleUnit) -> void:
	unit.place = Combat.Place.GROUND
	# 앞줄과 뒷줄이 같은 자리에 겹치지 않게, 뒷줄은 조금 더 안쪽에 떨어진다
	unit.position.y = Field.WALL_Y + config.wall_contact_inside + maxf(unit.position.y - Field.WALL_Y, 0.0)
	unit.home = unit.position


## 전투 결과에는 영향이 없는 기록. 전투가 끝난 뒤 경험치와 밭의 단계를 정할 때 쓴다.
func _update_records() -> void:
	for unit: BattleUnit in units:
		unit.lowest_hp = minf(unit.lowest_hp, unit.hp)
		was_breached = was_breached or (unit.is_enemy and not unit.on_wall and _is_inside(unit.position))
		if unit.hp <= 0.0 and unit.uid in _last_hitter:
			_last_hitter[unit.uid].kills += 1


func _remove_dead() -> void:
	var alive: Array[BattleUnit] = []
	var burst: Array[BattleUnit] = []
	for unit: BattleUnit in units:
		if unit.hp > 0.0:
			alive.append(unit)
		else:
			_by_uid.erase(unit.uid)
			_mourn(unit)
			events.append({"type": &"death", "uid": unit.uid})
			if not unit.is_enemy:
				dropped_items.append_array(unit.data.items)
			if unit.data.split_count > 0 and not unit.has_effect(StatusEffects.FREEZE):
				burst.append(unit)
	units = alive
	for crew: BattleUnit in crews.values():
		# 시설만 부서지면 탄 병사는 그 자리에 남아 싸운다
		if not _by_uid.has(crew.covered_by):
			crew.covered_by = 0
	for unit: BattleUnit in burst:
		_split(unit)


## 쓰러진 자리에서 작은 유닛 여럿으로 갈라진다. 겹치지 않게 벌어지는 일은 _push_apart()가 한다.
func _split(dead: BattleUnit) -> void:
	var data: UnitData = dead.data.split_piece()
	for i: int in dead.data.split_count:
		# 모두 똑같은 자리에 있으면 벌어질 쪽을 정할 수 없으므로 1px씩 옆에 둔다
		var piece: BattleUnit = _add_unit(data, dead.is_enemy, dead.position + Vector2(i - (dead.data.split_count - 1) / 2.0, 0.0))
		piece.place = dead.place


func _check_result() -> void:
	if keep_hp <= 0.0 or _ticks * TICK >= config.time_limit:
		result = Combat.Result.LOSE
	elif _spawns.is_empty() and not units.any(func(unit: BattleUnit) -> bool: return unit.is_enemy):
		result = Combat.Result.WIN
