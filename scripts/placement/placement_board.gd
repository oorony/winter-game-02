class_name PlacementBoard
extends RefCounted
## 누가 어디에 있는지만 관리한다. 화면은 이것을 보고 다시 그린다.
## 자리를 가리킬 때 구역이 null이면 대기 목록, 칸이 Zone.NO_CELL이면 아무 칸이나를 뜻한다.

signal changed

## 근접과 원거리를 나누는 사거리. 자동 채우기가 놓을 곳을 고를 때 쓴다
const MELEE_REACH: float = 100.0
## 칠하듯 놓을 때 지나간 길을 살피는 간격. 가장 좁은 칸보다 작아야 칸을 건너뛰지 않는다
const PAINT_STEP: float = 12.0

var waiting: Array[UnitData] = []
var zones: Array[Zone] = []
## 눌러서 고른 유닛. 없으면 null
var picked: UnitData
var picked_zone: Zone
var picked_cell: Vector2i = Zone.NO_CELL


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
	_forget_pick()
	changed.emit()
	return true


func can_move(unit: UnitData, from: Zone, to: Zone, cell: Vector2i = Zone.NO_CELL, from_cell: Vector2i = Zone.NO_CELL) -> bool:
	var index: int = _index_of(unit, from, from_cell)
	return index >= 0 and _fits(unit, from, index, to, cell)


## 유닛을 고른다. 이미 고른 것을 다시 고르면 취소한다.
func pick(unit: UnitData, zone: Zone, cell: Vector2i = Zone.NO_CELL) -> void:
	if picked == unit and picked_zone == zone and picked_cell == cell:
		_forget_pick()
	else:
		picked = unit
		picked_zone = zone
		picked_cell = cell
	changed.emit()


## 고른 유닛을 옮긴다. 대기 중인 같은 유닛이 남았으면 이어서 놓을 수 있게 계속 고른 채로 둔다.
func move_picked(to: Zone, cell: Vector2i = Zone.NO_CELL) -> bool:
	var unit: UnitData = picked
	var from: Zone = picked_zone
	if unit == null or not move(unit, from, to, cell, picked_cell):
		return false
	if from == null and waiting.has(unit):
		pick(unit, null)
	return true


## 일반 병사의 카드를 켠 상태인지. 누른 채로 칸을 지나가면 이어서 놓인다
func is_painting() -> bool:
	return picked != null and picked_zone == null and not picked.is_elite


## 켜 둔 병사를 전장의 from에서 to까지 지나간 빈칸마다 한 명씩 놓는다. 놓은 수를 돌려준다.
func paint(from: Vector2, to: Vector2) -> int:
	if not is_painting():
		return 0
	var placed: int = 0
	var steps: int = maxi(ceili(from.distance_to(to) / PAINT_STEP), 1)
	for i: int in steps + 1:
		var spot: Vector2 = from.lerp(to, float(i) / steps)
		for zone: Zone in zones:
			if zone.rect.has_point(spot) and waiting.has(picked) \
					and zone.place(picked, Vector2i(((spot - zone.rect.position) / zone.slot_size()).floor())):
				waiting.erase(picked)
				placed += 1
	if placed > 0:
		if not waiting.has(picked):
			_forget_pick()
		changed.emit()
	return placed


## 남은 유닛을 한 번에 놓는다. 근접은 성벽 앞, 원거리는 성벽 위부터. 이미 놓은 유닛은 건드리지 않는다.
func fill() -> void:
	var order: Array[UnitData] = waiting.duplicate()
	# 자리가 큰 정예부터, 그다음은 앞줄에 서야 하는 사거리가 짧은 순서로
	order.sort_custom(func(a: UnitData, b: UnitData) -> bool:
		return a.longest_reach() < b.longest_reach() if a.slot_cost == b.slot_cost else a.slot_cost > b.slot_cost)
	for unit: UnitData in order:
		for zone: Zone in _fill_order(unit):
			if zone.add(unit):
				waiting.erase(unit)
				break
	_forget_pick()
	changed.emit()


## 모두 비우고 새 유닛을 대기 목록에 넣는다.
func reset(units: Array[UnitData]) -> void:
	for zone: Zone in zones:
		zone.clear()
	refill(units)


## 놓은 유닛은 그대로 두고 대기 목록만 바꾼다.
func refill(units: Array[UnitData]) -> void:
	waiting = units.duplicate()
	_forget_pick()
	changed.emit()


func placed_count() -> int:
	var total: int = 0
	for zone: Zone in zones:
		total += zone.units.size()
	return total


## 놓은 유닛과 대기 중인 유닛을 더한 수
func unit_count() -> int:
	return placed_count() + waiting.size()


## 놓은 유닛까지 모두 종류별로 묶는다. UnitData -> 몇 명
func all_groups() -> Dictionary[UnitData, int]:
	var groups: Dictionary[UnitData, int] = waiting_groups()
	for zone: Zone in zones:
		for unit: UnitData in zone.units:
			groups[unit] = groups.get(unit, 0) + 1
	return groups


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


## 대기 유닛을 종류별로 묶는다. 처음 나온 순서를 지킨다. UnitData -> 몇 명
func waiting_groups() -> Dictionary[UnitData, int]:
	var groups: Dictionary[UnitData, int] = {}
	for unit: UnitData in waiting:
		groups[unit] = groups.get(unit, 0) + 1
	return groups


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


func _forget_pick() -> void:
	picked = null
	picked_zone = null
	picked_cell = Zone.NO_CELL
