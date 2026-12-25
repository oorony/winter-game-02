class_name BattleSim
extends RefCounted
## 전투 계산. 화면 없이 step()만 부르면 전투가 진행된다 (architecture.md 2번).

## 한 번 step()에 흐르는 시간 (1초에 20번)
const TICK: float = 0.05

var units: Array[BattleUnit] = []
## 이번 step에 일어난 일. step()마다 비우고 새로 채운다
var events: Array[Dictionary] = []
var result: Combat.Result = Combat.Result.RUNNING
## 왕의 건물 체력. setup()이 가득 채운다. 앞 웨이브에서 이어 가려면 setup() 뒤에 넣는다
var keep_hp: float = 0.0
var rules: BattleRules = preload("res://data/battle_rules.tres")

var _wave: WaveData
var _rng: RandomNumberGenerator
var _ticks: int = 0
var _next_uid: int = 1
## uid -> BattleUnit. 살아 있는 유닛만 있다
var _by_uid: Dictionary[int, BattleUnit] = {}
## 웨이브 묶음마다 지금까지 내보낸 수
var _spawned: Array[int] = []
## 이번 step에 받을 피해 (uid -> 피해량). 모두 행동한 뒤 한꺼번에 뺀다
var _pending: Dictionary[int, float] = {}


func setup(zones: Array[Zone], wave: WaveData, random_seed: int) -> void:
	units.clear()
	events.clear()
	_by_uid.clear()
	_pending.clear()
	result = Combat.Result.RUNNING
	keep_hp = rules.keep.max_hp
	_wave = wave
	_rng = RandomNumberGenerator.new()
	_rng.seed = random_seed
	_ticks = 0
	_next_uid = 1
	_spawned.clear()
	_spawned.resize(wave.entries.size())
	for zone: Zone in zones:
		_place_zone(zone)


func step() -> void:
	events.clear()
	if result != Combat.Result.RUNNING:
		return
	_spawn_enemies()
	for unit: BattleUnit in units:
		_act(unit)
	_apply_damage()
	_ticks += 1
	_update_result()


## 전투가 시작된 뒤 흐른 시간 (초)
func elapsed() -> float:
	return _ticks * TICK


# --- 배치와 등장 ---

## 구역 안에 격자로 세운다. 먼저 넣은 유닛이 앞줄(위쪽)에 선다.
func _place_zone(zone: Zone) -> void:
	var count: int = zone.units.size()
	if count == 0:
		return
	var aspect: float = zone.rect.size.x / maxf(zone.rect.size.y, 1.0)
	var columns: int = clampi(ceili(sqrt(count * aspect)), 1, count)
	var rows: int = ceili(float(count) / columns)
	var cell: Vector2 = zone.rect.size / Vector2(columns, rows)
	for i: int in count:
		@warning_ignore("integer_division")
		var slot: Vector2 = Vector2(i % columns, i / columns) + Vector2(0.5, 0.5)
		var unit: BattleUnit = _add_unit(zone.units[i], false, zone.rect.position + slot * cell)
		unit.on_wall = zone.kind == Combat.ZoneKind.WALL
		unit.zone_rect = zone.rect


func _spawn_enemies() -> void:
	for i: int in _wave.entries.size():
		var entry: WaveEntry = _wave.entries[i]
		# 0.05를 더해 가며 생기는 아주 작은 오차 때문에 한 step 늦지 않게 한다
		while _spawned[i] < entry.count and entry.start_time + entry.interval * _spawned[i] <= elapsed() + TICK * 0.01:
			var x: float = _rng.randf_range(rules.spawn_margin, Field.SIZE.x - rules.spawn_margin)
			_add_unit(entry.enemy, true, Vector2(x, Field.SPAWN_Y))
			_spawned[i] += 1


func _add_unit(data: UnitData, is_enemy: bool, position: Vector2) -> BattleUnit:
	var unit: BattleUnit = BattleUnit.new(_next_uid, data, is_enemy, position)
	_next_uid += 1
	units.append(unit)
	_by_uid[unit.uid] = unit
	return unit


# --- 행동 ---

func _act(unit: BattleUnit) -> void:
	for i: int in unit.cooldowns.size():
		unit.cooldowns[i] = maxf(unit.cooldowns[i] - TICK, 0.0)
	var target: BattleUnit = _find_target(unit)
	if target != null:
		if _gap(unit, target) > unit.reach:
			_approach(unit, target)
		_attack_unit(unit, target)
	elif unit.is_enemy:
		if _keep_gap(unit) > unit.reach:
			_walk(unit, Field.KEEP)
		_attack_keep(unit)
	elif not unit.on_wall:
		_walk(unit, unit.home)


## 싸우던 상대가 아직 싸울 만하면 그대로 두고, 아니면 가장 가까운 상대를 새로 찾는다.
func _find_target(unit: BattleUnit) -> BattleUnit:
	var current: BattleUnit = _by_uid.get(unit.target_uid)
	if current != null and _can_engage(unit, current, _gap(unit, current)):
		return current
	var nearest: BattleUnit = null
	var nearest_gap: float = INF
	for other: BattleUnit in units:
		if other.is_enemy == unit.is_enemy:
			continue
		var gap: float = _gap(unit, other)
		if gap < nearest_gap and _can_engage(unit, other, gap):
			nearest = other
			nearest_gap = gap
	unit.target_uid = nearest.uid if nearest != null else 0
	return nearest


func _can_engage(unit: BattleUnit, other: BattleUnit, gap: float) -> bool:
	if unit.reach <= 0.0:
		return false
	if unit.is_enemy:
		return gap <= rules.enemy_sight
	if not unit.on_wall:
		return gap <= unit.reach or unit.home.distance_to(other.position) <= rules.guard_range
	if unit.reach > rules.melee_range:
		return gap <= unit.reach
	# 성벽 위 근접: 자기 구역의 성벽에 붙은 적만
	var in_zone: bool = other.position.x >= unit.zone_rect.position.x and other.position.x <= unit.zone_rect.end.x
	return in_zone and absf(other.position.y - _wall_face_y(other.position)) <= unit.reach


func _approach(unit: BattleUnit, target: BattleUnit) -> void:
	if unit.on_wall:
		# 성벽 위에서는 내려오지 않고 옆으로만 움직인다
		unit.position.x = move_toward(unit.position.x, target.position.x, unit.data.stats.move_speed * TICK)
	else:
		_walk(unit, _contact_point(target, unit.position))


func _attack_unit(unit: BattleUnit, target: BattleUnit) -> void:
	var skill: SkillData = _use_skill(unit, _gap(unit, target))
	if skill == null:
		return
	var damage: float = _damage(unit, target.data.stats, skill, target.status[Combat.Status.CRACK])
	_pending[target.uid] = _pending.get(target.uid, 0.0) + damage
	events.append({"type": &"attack", "from": unit.uid, "to": target.uid, "skill": skill})


## 왕의 건물은 유닛이 아니라서 attack 이벤트를 남기지 않는다. 화면은 keep_hp가 줄어든 것을 본다.
func _attack_keep(unit: BattleUnit) -> void:
	var skill: SkillData = _use_skill(unit, _keep_gap(unit))
	if skill != null:
		keep_hp = maxf(keep_hp - _damage(unit, rules.keep, skill, 0.0), 0.0)


## 지금 쓸 수 있는 첫 번째 기술을 쓰고 돌려준다. 없으면 null
func _use_skill(unit: BattleUnit, gap: float) -> SkillData:
	for i: int in unit.cooldowns.size():
		var skill: SkillData = unit.data.skills[i]
		if unit.cooldowns[i] <= TICK * 0.01 and gap <= skill.attack_range:
			unit.cooldowns[i] = skill.cooldown
			return skill
	return null


func _damage(unit: BattleUnit, defender: StatBlock, skill: SkillData, crack: float) -> float:
	if skill.damage_kind == Combat.DamageKind.MAGIC:
		return DamageCalc.magic(unit.data.stats, defender, skill)
	return DamageCalc.physical(unit.data.stats, defender, skill, crack)


## 모두 행동한 뒤에 피해를 주므로, 목록에서 앞에 있다고 먼저 때려 이기지 않는다.
func _apply_damage() -> void:
	for uid: int in _pending:
		var unit: BattleUnit = _by_uid[uid]
		unit.hp -= _pending[uid]
		if unit.hp <= 0.0:
			_by_uid.erase(uid)
			events.append({"type": &"death", "uid": uid})
	_pending.clear()
	units = units.filter(func(unit: BattleUnit) -> bool: return unit.hp > 0.0)


func _update_result() -> void:
	if keep_hp <= 0.0:
		result = Combat.Result.LOSE
	elif _all_spawned() and not units.any(func(unit: BattleUnit) -> bool: return unit.is_enemy):
		result = Combat.Result.WIN
	elif elapsed() >= rules.max_time:
		result = Combat.Result.LOSE


func _all_spawned() -> bool:
	for i: int in _wave.entries.size():
		if _spawned[i] < _wave.entries[i].count:
			return false
	return true


# --- 거리와 길 ---

func _gap(a: BattleUnit, b: BattleUnit) -> float:
	return _contact_point(a, b.position).distance_to(_contact_point(b, a.position))


## from에 있는 상대가 이 유닛을 때리려면 닿아야 하는 곳. 성벽 위 유닛은 바로 아래 성벽 면이다.
func _contact_point(unit: BattleUnit, from: Vector2) -> Vector2:
	if unit.on_wall:
		return Vector2(unit.position.x, _wall_face_y(from))
	return unit.position


## 그 위치에서 마주 보는 성벽 면의 y. 적진 쪽이면 윗면, 마을 쪽이면 아랫면
func _wall_face_y(from: Vector2) -> float:
	if from.y < Field.WALL_Y:
		return Field.WALL_Y - rules.wall_half_thickness
	return Field.WALL_Y + rules.wall_half_thickness


func _keep_gap(unit: BattleUnit) -> float:
	return maxf(unit.position.distance_to(Field.KEEP) - rules.keep_radius, 0.0)


func _walk(unit: BattleUnit, goal: Vector2) -> void:
	unit.position = unit.position.move_toward(_next_point(unit.position, goal), unit.data.stats.move_speed * TICK)


## goal로 가려면 지금 향해야 할 곳. 성벽 건너편이면 성문을 거친다.
func _next_point(from: Vector2, goal: Vector2) -> Vector2:
	var top: float = Field.WALL_Y - rules.wall_half_thickness
	var bottom: float = Field.WALL_Y + rules.wall_half_thickness
	if (from.y <= top and goal.y <= top) or (from.y >= bottom and goal.y >= bottom):
		return goal
	var gate_x: float = clampf(from.x, Field.GATE_X - rules.gate_half_width, Field.GATE_X + rules.gate_half_width)
	if not is_equal_approx(from.x, gate_x):
		# 성문 옆에 있으면 먼저 성문 입구로 간다
		return Vector2(gate_x, top if from.y < Field.WALL_Y else bottom)
	if from.y > top and from.y < bottom and goal.y > top and goal.y < bottom:
		# 둘 다 성문 안에 있으면 바로 다가간다
		return goal
	# 성문은 똑바로 지나간다
	return Vector2(gate_x, clampf(goal.y, top, bottom))
