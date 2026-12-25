class_name BattleSim
extends RefCounted
## 자동 전투 계산. 화면 없이 돌아가고, 같은 배치와 같은 seed면 결과가 항상 같다.
## 규약은 docs/architecture.md 2번.

## 한 번 step()에 흐르는 시간 (1초에 20번)
const TICK: float = 0.05

## 살아 있는 아군과 적
var units: Array[BattleUnit] = []
## 이번 step에 일어난 일
var events: Array[Dictionary] = []
var result: Combat.Result = Combat.Result.RUNNING
## 왕의 건물 체력
var keep_hp: float = 0.0
var config: BattleConfig = preload("res://data/battle.tres")
var status_rules: StatusRules = preload("res://data/status.tres")

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _ticks: int = 0
var _next_uid: int = 1
## 아직 안 나온 적. 나올 시간 순서: {"time": float, "enemy": UnitData}
var _spawns: Array[Dictionary] = []
## 이번 step에 맞은 기술: {"unit": BattleUnit, "skill": SkillData, "scale": float}
var _hits: Array[Dictionary] = []


func setup(zones: Array[Zone], wave: WaveData, random_seed: int) -> void:
	units.clear()
	events.clear()
	result = Combat.Result.RUNNING
	keep_hp = config.keep_max_hp
	_rng.seed = random_seed
	_ticks = 0
	_next_uid = 1
	for zone: Zone in zones:
		_place_zone(zone)
	_plan_spawns(wave)


func step() -> void:
	events.clear()
	if result != Combat.Result.RUNNING:
		return
	_spawn_due()
	_ticks += 1
	# 이번 step에 쓰러진 유닛도 끝까지 행동한다. 먼저 계산된 쪽이 유리하지 않게 하기 위해서다.
	for unit: BattleUnit in units:
		unit.cool_down(TICK)
		if not unit.can_act():
			continue
		if unit.is_enemy:
			_act_enemy(unit)
		else:
			_act_ally(unit)
	_update_status()
	_remove_dead()
	_check_result()


# --- 준비 ---

## 구역 가로 폭에 고르게 한 줄로 세운다. 자리를 많이 쓰는 유닛은 그만큼 넓게 선다.
func _place_zone(zone: Zone) -> void:
	var total: float = zone.used_slots()
	var filled: float = 0.0
	for data: UnitData in zone.units:
		var ratio: float = (filled + data.slot_cost / 2.0) / total
		filled += data.slot_cost
		var spot: Vector2 = Vector2(zone.rect.position.x + zone.rect.size.x * ratio, zone.rect.get_center().y)
		_add_unit(data, false, spot).on_wall = zone.kind == Combat.ZoneKind.WALL


func _plan_spawns(wave: WaveData) -> void:
	_spawns.clear()
	for entry: WaveEntry in wave.entries:
		for i: int in entry.count:
			_spawns.append({"time": entry.start_time + entry.interval * i, "enemy": entry.enemy, "order": _spawns.size()})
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
	return unit


# --- 행동 ---

## 사거리 안에 적이 있으면 공격, 성벽 위면 그대로, 성문 앞이면 적에게 가거나 제자리로 돌아간다.
func _act_ally(unit: BattleUnit) -> void:
	var target: BattleUnit = _nearest_foe(unit, func(foe: BattleUnit) -> bool: return _in_reach(unit, foe))
	if target != null:
		_attack(unit, target)
		return
	if unit.on_wall:
		return
	# 성문을 지나간 적은 어디에 있든 쫓아간다
	target = _nearest_foe(unit, func(foe: BattleUnit) -> bool:
		return _is_inside(foe.position) or unit.home.distance_to(foe.position) <= config.guard_radius)
	_walk(unit, target.position if target != null else unit.home)


## 사거리 안의 아군 → 왕의 건물 → 가까운 성문 앞 유닛 → 성문 순서로 할 일을 고른다.
func _act_enemy(unit: BattleUnit) -> void:
	var target: BattleUnit = _nearest_foe(unit, func(foe: BattleUnit) -> bool: return _in_reach(unit, foe))
	if target != null:
		_attack(unit, target)
		return
	var keep_distance: float = maxf(unit.position.distance_to(Field.KEEP) - config.keep_radius, 0.0)
	if _is_inside(unit.position) and keep_distance <= unit.reach():
		var skill: SkillData = unit.use_skill(keep_distance)
		if skill != null:
			keep_hp = maxf(keep_hp - _raw_power(unit, skill), 0.0)
		return
	target = _nearest_foe(unit, func(foe: BattleUnit) -> bool:
		return not foe.on_wall and _is_inside(foe.position) == _is_inside(unit.position) \
			and unit.position.distance_to(foe.position) <= config.enemy_sight)
	if target != null:
		_walk(unit, target.position)
	elif _is_inside(unit.position) or unit.position.y >= _wall_front():
		_walk(unit, Field.KEEP)
	else:
		_walk(unit, Vector2(unit.position.x, _wall_front()))


func _attack(unit: BattleUnit, target: BattleUnit) -> void:
	var skill: SkillData = unit.use_skill(unit.position.distance_to(target.position))
	if skill == null:
		return
	_hit(unit, target, skill, 1.0)
	if skill.school == Combat.School.LIGHTNING and target.status[Combat.Status.WET] >= status_rules.spread_wet:
		for neighbor: BattleUnit in _spread_targets(target):
			_hit(unit, neighbor, skill, status_rules.spread_rate)


## 피해를 주고 기록한다. 상태는 모두 행동한 뒤 _update_status()에서 쌓는다.
func _hit(unit: BattleUnit, target: BattleUnit, skill: SkillData, scale: float) -> void:
	var attacker: StatBlock = unit.data.stats
	var defender: StatBlock = target.data.stats
	if skill.damage_kind == Combat.DamageKind.MAGIC:
		target.hp -= DamageCalc.magic(attacker, defender, skill) * scale
	else:
		target.hp -= DamageCalc.physical(attacker, defender, skill, target.status[Combat.Status.CRACK]) * scale
	events.append({"type": &"attack", "from": unit.uid, "to": target.uid, "skill": skill})
	_hits.append({"unit": target, "skill": skill, "scale": scale})


## 젖은 유닛 옆에서 번개가 옮겨 갈 같은 편. 가까운 순서이고, 거리가 같으면 먼저 나온 쪽.
func _spread_targets(center: BattleUnit) -> Array[BattleUnit]:
	var near: Array[BattleUnit] = units.filter(func(unit: BattleUnit) -> bool:
		return unit != center and unit.is_enemy == center.is_enemy and unit.hp > 0.0 \
			and unit.position.distance_to(center.position) <= status_rules.spread_radius)
	near.sort_custom(func(a: BattleUnit, b: BattleUnit) -> bool:
		var to_a: float = a.position.distance_squared_to(center.position)
		var to_b: float = b.position.distance_squared_to(center.position)
		return a.uid < b.uid if to_a == to_b else to_a < to_b)
	return near.slice(0, status_rules.spread_count)


## 왕의 건물은 방어력이 없다.
func _raw_power(unit: BattleUnit, skill: SkillData) -> float:
	var stats: StatBlock = unit.data.stats
	return (stats.ap if skill.damage_kind == Combat.DamageKind.MAGIC else stats.ad) * skill.coefficient


## 성벽을 뚫고 갈 수 없으므로, 반대편으로 가려면 성문을 거친다.
func _walk(unit: BattleUnit, goal: Vector2) -> void:
	var next: Vector2 = goal
	if _is_inside(unit.position) != _is_inside(goal):
		var half: float = config.gate_width / 2.0
		if absf(unit.position.x - Field.GATE_X) > half:
			next = Vector2(clampf(unit.position.x, Field.GATE_X - half, Field.GATE_X + half), _beside_wall(unit.position))
		else:
			next = Vector2(unit.position.x, _beside_wall(goal))
	var speed: float = unit.data.stats.move_speed
	if unit.has_effect(StatusEffects.SLOW):
		speed *= status_rules.slow_speed_rate
	unit.position = unit.position.move_toward(next, speed * TICK)


## 성벽에 붙어 서는 높이. spot과 같은 쪽을 돌려준다.
func _beside_wall(spot: Vector2) -> float:
	return Field.WALL_Y + config.wall_contact if _is_inside(spot) else _wall_front()


func _wall_front() -> float:
	return Field.WALL_Y - config.wall_contact


## 성벽 안쪽(마을)인지
func _is_inside(spot: Vector2) -> bool:
	return spot.y > Field.WALL_Y


func _in_reach(unit: BattleUnit, foe: BattleUnit) -> bool:
	return unit.position.distance_to(foe.position) <= unit.reach()


## 조건에 맞는 가장 가까운 상대. 거리가 같으면 먼저 나온 쪽.
func _nearest_foe(unit: BattleUnit, accepts: Callable) -> BattleUnit:
	var nearest: BattleUnit = null
	var shortest: float = INF
	for foe: BattleUnit in units:
		if foe.is_enemy == unit.is_enemy or foe.hp <= 0.0:
			continue
		var distance: float = unit.position.distance_squared_to(foe.position)
		if distance < shortest and accepts.call(foe):
			shortest = distance
			nearest = foe
	return nearest


# --- 마무리 ---

## 모두 행동한 뒤에 상태를 바꾼다. 먼저 계산된 유닛이 상대를 기절시켜 이번 공격을 막지 못하게 하기 위해서다.
func _update_status() -> void:
	for unit: BattleUnit in units:
		unit.hp -= StatusEffects.pass_time(unit, TICK, status_rules)
	for hit: Dictionary in _hits:
		var unit: BattleUnit = hit["unit"]
		if unit.hp <= 0.0:
			continue
		for effect: StringName in StatusEffects.hit(unit, hit["skill"], hit["scale"], status_rules):
			events.append({"type": &"status", "uid": unit.uid, "name": effect})
	_hits.clear()


func _remove_dead() -> void:
	var alive: Array[BattleUnit] = []
	for unit: BattleUnit in units:
		if unit.hp > 0.0:
			alive.append(unit)
		else:
			events.append({"type": &"death", "uid": unit.uid})
	units = alive


func _check_result() -> void:
	if keep_hp <= 0.0 or _ticks * TICK >= config.time_limit:
		result = Combat.Result.LOSE
	elif _spawns.is_empty() and not units.any(func(unit: BattleUnit) -> bool: return unit.is_enemy):
		result = Combat.Result.WIN
