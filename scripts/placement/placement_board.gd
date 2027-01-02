class_name PlacementBoard
extends RefCounted
## 누가 어디에 있는지만 관리한다. 화면은 이것을 보고 다시 그린다.
## 자리를 가리킬 때 구역이 null이면 대기 목록, 칸이 Zone.NO_CELL이면 아무 칸이나를 뜻한다.

signal changed

## 근접과 원거리를 나누는 사거리. 자동 채우기가 놓을 곳을 고를 때 쓴다
const MELEE_REACH: float = 100.0
## 칠하듯 놓을 때 지나간 길을 살피는 간격. 가장 좁은 칸보다 작아야 칸을 건너뛰지 않는다
const PAINT_STEP: float = 12.0

## 병사마다의 레벨과 체력. null이면 모두 1레벨이고 다치지 않은 것으로 본다
var roster: Roster
## 훈련소. 훈련하는 유닛은 내보내면 훈련이 끊기므로 맨 뒤에 놓고, 자동 채우기는 건너뛴다. null이면 아무도 훈련하지 않는다
var training: TrainingGround
var waiting: Array[UnitData] = []
var zones: Array[Zone] = []
## 다음에 놓을 유닛. 정예를 골랐거나 병종 카드를 켰을 때 있고, 없으면 null
var picked: UnitData
## 카드를 켠 병종의 유닛. 켠 동안 그 병종의 병사가 한 명씩 보인다. 없으면 null
var opened: UnitData
## 켠 병종에서 picked를 직접 골랐는지. 그 한 명을 놓을 때까지는 칠하지 않는다
var is_one_chosen: bool = false
## 만들어 둔 방어시설 모두. 놓은 것도 들어 있다. 대장간(Forge.defenses)과 함께 쓴다
var defenses: Array[Defense] = []
## 카드를 켠 방어시설의 종류. 칸을 누를 때마다 하나씩 놓인다. 없으면 null
var picked_defense: DefenseData
## 지금까지 온 종류의 순서. 병사가 드나들어도 카드의 자리가 바뀌지 않게 한다
var _kinds: Array[StringName] = []


## 놓을 수 없거나 from에 그 유닛이 없으면 아무것도 바꾸지 않고 false.
func move(unit: UnitData, from: Zone, to: Zone, cell: Vector2i = Zone.NO_CELL, from_cell: Vector2i = Zone.NO_CELL) -> bool:
	var index: int = _index_of(unit, from, from_cell)
	if index < 0 or (from == to and cell == Zone.NO_CELL) or not _fits(unit, from, index, to, cell):
		return false
	if from == null:
		waiting.remove_at(index)
	else:
		from.remove_at(index)
	if to == null:
		waiting.append(unit)
	elif cell == Zone.NO_CELL:
		to.add(unit)
	else:
		to.place(unit, cell)
	_pick_next()
	changed.emit()
	return true


func can_move(unit: UnitData, from: Zone, to: Zone, cell: Vector2i = Zone.NO_CELL, from_cell: Vector2i = Zone.NO_CELL) -> bool:
	var index: int = _index_of(unit, from, from_cell)
	return index >= 0 and _fits(unit, from, index, to, cell)


## 이 칸의 유닛을 대기 목록으로 뺀다. 켜 둔 카드는 그대로라 이어서 놓을 수 있다. 빈칸이면 false.
func take_out(zone: Zone, cell: Vector2i) -> bool:
	var index: int = zone.unit_at(cell)
	if index < 0:
		return false
	waiting.append(zone.units[index])
	zone.remove_at(index)
	changed.emit()
	return true


## 아직 놓지 않은 방어시설. 덜 다친 것이 앞에 온다. data를 주면 그 종류만
func waiting_defenses(data: DefenseData = null) -> Array[Defense]:
	var left: Array[Defense] = defenses.filter(func(one: Defense) -> bool: return zone_of(one) == null and (data == null or one.data == data))
	left.sort_custom(func(a: Defense, b: Defense) -> bool: return a.hp > b.hp)
	return left


func zone_of(defense: Defense) -> Zone:
	for zone: Zone in zones:
		if defense in zone.defenses:
			return zone
	return null


## 이 칸에 있는 방어시설. 없으면 null
static func defense_at(zone: Zone, cell: Vector2i) -> Defense:
	for i: int in zone.defenses.size():
		if Rect2i(zone.defense_cells[i], zone.defenses[i].data.size).has_point(cell):
			return zone.defenses[i]
	return null


## 방어시설의 카드를 켠다. 켠 것을 다시 누르면 끈다.
func pick_defense(data: DefenseData) -> void:
	var was_on: bool = picked_defense == data
	forget_pick()
	picked_defense = null if was_on else data
	changed.emit()


## 놓을 수 없는 까닭. 놓을 수 있으면 비어 있다
func why_not(defense: Defense, to: Zone, cell: Vector2i) -> String:
	if zone_of(defense) == null and not Defense.has_room_for(defense.data, zones):
		return "%s는 한 전투에 %d개까지 놓습니다" % [defense.data.display_name, defense.data.max_placed]
	if to.kind not in defense.data.zone_kinds:
		return "%s 놓는 시설입니다" % ("성벽 위에" if Combat.ZoneKind.WALL in defense.data.zone_kinds else "성벽 앞과 왕의 건물 앞에")
	if defense.data.is_front_only and cell.y != 0:
		return "앞줄에만 놓습니다"
	return "" if to.can_place_defense(defense.data, cell, defense) else "여기에는 놓을 수 없습니다 (빈 칸 %d x %d 필요)" % [defense.data.size.x, defense.data.size.y]


## 방어시설을 놓거나 옮긴다. 탄 병사도 함께 옮겨진다. 놓을 수 없으면 아무것도 바꾸지 않고 false.
func place_defense(defense: Defense, to: Zone, cell: Vector2i) -> bool:
	if not why_not(defense, to, cell).is_empty():
		return false
	var from: Zone = zone_of(defense)
	if from != null and from != to:
		from.remove_defense(defense)
	to.place_defense(defense, cell)
	if picked_defense != null and waiting_defenses(picked_defense).is_empty():
		picked_defense = null
	changed.emit()
	return true


## 놓은 방어시설을 거둔다. 탄 병사는 대기 목록으로 간다.
func take_out_defense(defense: Defense) -> void:
	_unload(defense)
	zone_of(defense).remove_defense(defense)
	changed.emit()


## 방어시설에 탄 병사만 내린다. 아무도 없으면 false.
func unseat(defense: Defense) -> bool:
	if not _unload(defense):
		return false
	changed.emit()
	return true


func _unload(defense: Defense) -> bool:
	var unit: UnitData = defense.leave()
	if unit != null:
		waiting.append(unit)
	return unit != null


## 대기 목록(from이 null)이나 칸에 있는 병사를 방어시설에 태운다. 탈 수 없으면 아무것도 바꾸지 않고 false.
func seat(unit: UnitData, from: Zone, defense: Defense, from_cell: Vector2i = Zone.NO_CELL) -> bool:
	var index: int = _index_of(unit, from, from_cell)
	if index < 0 or not defense.board(unit):
		return false
	if from == null:
		waiting.remove_at(index)
	else:
		from.remove_at(index)
	_pick_next()
	changed.emit()
	return true


## 방어시설에 탄 병사 모두
func crew() -> Array[UnitData]:
	var aboard: Array[UnitData] = []
	for defense: Defense in defenses:
		if defense.crew != null:
			aboard.append(defense.crew)
	return aboard


## 대기 목록의 카드를 켠다. 켠 것을 다시 누르면 끈다. 병종 카드면 먼저 놓을 병사부터 이어서 놓인다.
func pick(unit: UnitData) -> void:
	var was_on: bool = picked == unit if unit.is_elite else is_opened(unit)
	forget_pick()
	if not was_on:
		picked = unit
		if not unit.is_elite:
			opened = unit
			_pick_next()
	changed.emit()


## 켠 병종에서 한 명을 직접 고른다. 다시 고르면 정해진 순서로 돌아간다.
func choose(unit: UnitData) -> void:
	if is_one_chosen and picked == unit:
		_pick_next()
	else:
		picked = unit
		is_one_chosen = true
	changed.emit()


## 이 유닛의 병종 카드가 켜져 있는지
func is_opened(unit: UnitData) -> bool:
	return opened != null and is_same_kind(opened, unit)


## 켠 병종의 대기 중인 병사. 먼저 놓을 병사가 앞에 온다
func opened_soldiers() -> Array[UnitData]:
	return _best_first(waiting.filter(is_opened))


## 고른 유닛을 놓는다. 병종 카드를 켰으면 다음 병사를 이어서 고른다.
func place_picked(to: Zone, cell: Vector2i) -> bool:
	return picked != null and move(picked, null, to, cell)


## 일반 병사의 카드를 켠 상태인지. 누른 채로 칸을 지나가면 이어서 놓인다
func is_painting() -> bool:
	return picked != null and opened != null and not is_one_chosen


## field_of: from과 to 사이의 자리를 전장의 좌표로 바꾸는 함수. 비우면 그대로 쓴다
## 켜 둔 병사를 from에서 to까지 지나간 빈칸과 빈 방어시설마다 한 명씩, 안 다치고 레벨이 높은 순서로 놓는다. 놓은 수를 돌려준다.
func paint(from: Vector2, to: Vector2, field_of: Callable = Callable()) -> int:
	if not is_painting():
		return 0
	var placed: int = 0
	var steps: int = maxi(ceili(from.distance_to(to) / PAINT_STEP), 1)
	for i: int in steps + 1:
		var spot: Vector2 = from.lerp(to, float(i) / steps)
		if field_of.is_valid():
			spot = field_of.call(spot)
		for zone: Zone in zones:
			if picked == null or not zone.rect.has_point(spot):
				continue
			var cell: Vector2i = Vector2i(((spot - zone.rect.position) / zone.slot_size()).floor())
			var defense: Defense = defense_at(zone, cell)
			if defense.board(picked) if defense != null else zone.place(picked, cell):
				waiting.erase(picked)
				_pick_next()
				placed += 1
	if placed > 0:
		changed.emit()
	return placed


## 훈련하지 않는 남은 유닛을 한 번에 놓는다. 병사가 없는 방어시설에 레벨이 낮은 병사부터 태우고, 근접은 성벽 앞, 원거리는 성벽 위부터. 이미 놓은 유닛은 건드리지 않는다.
func fill() -> void:
	for defense: Defense in defenses:
		if zone_of(defense) == null:
			continue
		for unit: UnitData in _weakest_first(_idle()):
			if defense.board(unit):
				waiting.erase(unit)
				break
	var order: Array[UnitData] = _best_first(_idle())
	# 자리가 큰 정예부터, 그다음은 앞줄에 서야 하는 사거리가 짧은 순서로
	order = _sorted(order, func(unit: UnitData) -> Array: return [-unit.slot_cost, unit.longest_reach()])
	for unit: UnitData in order:
		for zone: Zone in _fill_order(unit):
			if zone.add(unit):
				waiting.erase(unit)
				break
	forget_pick()
	changed.emit()


## 모두 비우고 새 유닛을 대기 목록에 넣는다.
func reset(units: Array[UnitData]) -> void:
	for zone: Zone in zones:
		zone.clear()
	refill(units)


## 놓은 유닛은 그대로 두고 대기 목록만 바꾼다.
func refill(units: Array[UnitData]) -> void:
	waiting = units.duplicate()
	for unit: UnitData in waiting:
		if unit.id not in _kinds:
			_kinds.append(unit.id)
	forget_pick()
	changed.emit()


## 칸에 놓은 유닛과 방어시설에 탄 병사의 수
func placed_count() -> int:
	var total: int = crew().size()
	for zone: Zone in zones:
		total += zone.units.size()
	return total


## 놓은 유닛과 대기 중인 유닛을 더한 수
func unit_count() -> int:
	return placed_count() + waiting.size()


## 정찰을 보낼 수 있는 유닛. 놓은 유닛도 들어간다. 정예가 앞에 오고,
## 그다음은 잃어도 덜 아까운, 대기 중이고 레벨이 낮은 병사부터다.
## is_busy: 유닛을 받아 지금 보낼 수 없는지 알려주는 함수
func scout_units(is_busy: Callable = func(_unit: UnitData) -> bool: return false) -> Array[UnitData]:
	var free: Array[UnitData] = _weakest_first(waiting) + _weakest_first(placed_units() + crew())
	free = free.filter(func(unit: UnitData) -> bool: return not is_busy.call(unit))
	return free.filter(func(unit: UnitData) -> bool: return unit.is_elite) + free.filter(func(unit: UnitData) -> bool: return not unit.is_elite)


## 놓은 유닛, 방어시설에 탄 병사, 대기 중인 유닛 모두
func all_units() -> Array[UnitData]:
	return waiting + placed_units() + crew()


## 칸에 놓은 유닛. 방어시설에 탄 병사는 칸을 쓰지 않아서 빠진다
func placed_units() -> Array[UnitData]:
	var placed: Array[UnitData] = []
	for zone: Zone in zones:
		placed.append_array(zone.units)
	return placed


## units가 모두 대기 목록에 있도록, 모자란 만큼만 놓은 유닛을 거둬들인다. changed는 보내지 않는다.
func call_back(units: Array[UnitData]) -> void:
	var free: Array[UnitData] = waiting.duplicate()
	for unit: UnitData in units:
		if unit in free:
			free.erase(unit)
			continue
		for zone: Zone in zones:
			var index: int = zone.units.find(unit)
			if index >= 0:
				zone.remove_at(index)
				waiting.append(unit)
				break
		for defense: Defense in defenses:
			if defense.crew == unit:
				_unload(defense)


## units가 마을을 떠난다. 놓은 곳에서도 대기 목록에서도 빠진다.
func dismiss(units: Array[UnitData]) -> void:
	call_back(units)
	for unit: UnitData in units:
		waiting.erase(unit)
	changed.emit()


## 대기 유닛을 종류별로 묶는다. 묶음마다 먼저 놓을 병사가 앞에 온다. 정예는 한 명씩 따로다.
func waiting_groups() -> Array[Array]:
	return _group(_best_first(waiting))


func soldier_of(unit: UnitData) -> Soldier:
	return null if roster == null else roster.soldier_of(unit)


func is_training(unit: UnitData) -> bool:
	return training != null and training.has(unit)


## 대기 목록에서 훈련하지 않는 유닛
func _idle() -> Array[UnitData]:
	return waiting.filter(func(unit: UnitData) -> bool: return not is_training(unit))


## 카드 한 장으로 묶는 사이인지
static func is_same_kind(a: UnitData, b: UnitData) -> bool:
	return a == b or (a.id == b.id and not a.id.is_empty() and not a.is_elite and not b.is_elite)


func _group(units: Array[UnitData]) -> Array[Array]:
	var groups: Array[Array] = []
	for unit: UnitData in units:
		var home: int = groups.find_custom(func(group: Array) -> bool: return is_same_kind(group[0], unit))
		if home < 0:
			groups.append([unit])
		else:
			groups[home].append(unit)
	groups.sort_custom(func(a: Array, b: Array) -> bool: return _card_order(a[0]) < _card_order(b[0]))
	return groups


## 일반 병사의 카드가 앞, 정예가 뒤. 저마다 처음 온 순서
func _card_order(unit: UnitData) -> int:
	return _kinds.find(unit.id) + (_kinds.size() if unit.is_elite else 0)


## 켠 병종에서 다음에 놓을 병사를 고른다. 다 놓았으면 카드를 끈다.
func _pick_next() -> void:
	var left: Array[UnitData] = opened_soldiers()
	is_one_chosen = false
	picked = null if left.is_empty() else left[0]
	if picked == null:
		opened = null


## 안 다친 유닛부터, 그중 레벨이 높은 순서. 다친 유닛끼리는 덜 다친 순서. 훈련하는 유닛은 맨 뒤
func _best_first(units: Array[UnitData]) -> Array[UnitData]:
	return _sorted(units, func(unit: UnitData) -> Array:
		var soldier: Soldier = soldier_of(unit)
		return [int(is_training(unit))] + ([0, 0] if soldier == null else [-soldier.health(), -soldier.level]))


func _weakest_first(units: Array[UnitData]) -> Array[UnitData]:
	return _sorted(units, func(unit: UnitData) -> Array:
		var soldier: Soldier = soldier_of(unit)
		return [0] if soldier == null else [soldier.level])


## 유닛마다 key가 돌려준 값을 앞에서부터 견주어 작은 순서로. 모두 같으면 원래 순서를 지킨다
func _sorted(units: Array[UnitData], key: Callable) -> Array[UnitData]:
	var rows: Array[Array] = []
	for i: int in units.size():
		rows.append(key.call(units[i]) + [i])
	rows.sort()
	var result: Array[UnitData] = []
	for row: Array in rows:
		result.append(units[row.back()])
	return result


func _index_of(unit: UnitData, from: Zone, cell: Vector2i) -> int:
	if from == null:
		return waiting.find(unit)
	if cell == Zone.NO_CELL:
		return from.units.find(unit)
	var index: int = from.unit_at(cell)
	return index if index >= 0 and from.units[index] == unit else -1


func _fits(unit: UnitData, from: Zone, index: int, to: Zone, cell: Vector2i) -> bool:
	if to == null:
		return true
	if cell == Zone.NO_CELL:
		return to.can_add(unit)
	return to.can_place(unit, cell, index if from == to else -1)


## 자동 채우기가 이 유닛을 넣어 볼 구역의 순서. 성벽 위는 성문에서 가까운 칸부터
func _fill_order(unit: UnitData) -> Array[Zone]:
	var kinds: Array[Combat.ZoneKind] = [Combat.ZoneKind.GATE, Combat.ZoneKind.KEEP, Combat.ZoneKind.WALL]
	if unit.longest_reach() >= MELEE_REACH:
		kinds = [Combat.ZoneKind.WALL, Combat.ZoneKind.GATE, Combat.ZoneKind.KEEP]
	var result: Array[Zone] = []
	for kind: Combat.ZoneKind in kinds:
		var same: Array[Zone] = zones.filter(func(zone: Zone) -> bool: return zone.kind == kind)
		same.sort_custom(func(a: Zone, b: Zone) -> bool:
			return absf(a.rect.get_center().x - Field.GATE_X) < absf(b.rect.get_center().x - Field.GATE_X))
		result.append_array(same)
	return result


func forget_pick() -> void:
	picked = null
	opened = null
	is_one_chosen = false
	picked_defense = null
