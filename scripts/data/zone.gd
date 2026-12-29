class_name Zone
extends RefCounted
## 배치 구역 하나. 배치 화면이 채우고, 전투(BattleSim)가 읽는다.
## 칸은 앞뒤 두 줄이다. 일반 유닛은 한 칸, 정예는 가로 2 x 세로 2로 네 칸을 쓴다.
## 칸은 Vector2i(왼쪽부터 몇 번째, 줄)로 가리킨다. 0번 줄이 앞줄이다.

const ROWS: int = 2
## 구역 종류마다 한 줄에 몇 칸인지. 성벽 앞(GATE)은 전장의 너비를 채운다
const COLUMNS: Dictionary[Combat.ZoneKind, int] = {
	Combat.ZoneKind.WALL: 4,
	Combat.ZoneKind.GATE: 66,
	Combat.ZoneKind.KEEP: 20,
}
## 칸이 없거나 정하지 않았다는 뜻
const NO_CELL: Vector2i = Vector2i(-1, -1)
## 자동으로 놓을 때, 앞줄이 가운데에서 이만큼 벌어지면 뒷줄도 채운다
const FRONT_SPREAD: float = 10.0

var kind: Combat.ZoneKind = Combat.ZoneKind.WALL
## 전장에서 이 구역이 차지하는 곳
var rect: Rect2 = Rect2()
## 배치된 유닛. 같은 종류가 여러 명이면 여러 번 들어간다. 고칠 때는 place, add, remove_at, clear를 쓴다
var units: Array[UnitData] = []
## 유닛마다 쓰는 칸. units와 같은 순서이고, 정예는 왼쪽 앞 칸이다
var cells: Array[Vector2i] = []
## 놓은 방어시설과 그 왼쪽 앞 칸. 고칠 때는 place_defense, remove_defense를 쓴다
var defenses: Array[Defense] = []
var defense_cells: Array[Vector2i] = []


## 유닛이 차지하는 칸 수 (가로, 세로)
static func span_of(unit: UnitData) -> Vector2i:
	return Vector2i(2, 2) if unit.slot_cost > 1 else Vector2i.ONE


func columns() -> int:
	return COLUMNS[kind]


func capacity() -> int:
	return columns() * ROWS


func used_slots() -> int:
	var total: int = 0
	for unit: UnitData in units:
		total += unit.slot_cost
	for defense: Defense in defenses:
		total += defense.data.size.x * defense.data.size.y
	return total


## 그 칸에 놓을 수 있는지. ignored는 없는 셈 치는 유닛의 번호 (같은 구역에서 옮길 때 자기 자신)
func can_place(unit: UnitData, cell: Vector2i, ignored: int = -1) -> bool:
	return _is_free(Rect2i(cell, span_of(unit)), ignored)


## 그 칸에 방어시설을 놓을 수 있는지. moved는 없는 셈 치는 시설 (같은 구역에서 옮길 때 자기 자신)
func can_place_defense(data: DefenseData, cell: Vector2i, moved: Defense = null) -> bool:
	if kind not in data.zone_kinds or (data.is_front_only and cell.y != 0):
		return false
	return _is_free(Rect2i(cell, data.size), -1, moved)


## 놓을 수 없으면 아무것도 바꾸지 않고 false를 돌려준다. 이미 이 구역에 있으면 옮긴다.
func place_defense(defense: Defense, cell: Vector2i) -> bool:
	if not can_place_defense(defense.data, cell, defense):
		return false
	remove_defense(defense)
	defenses.append(defense)
	defense_cells.append(cell)
	return true


func remove_defense(defense: Defense) -> void:
	var index: int = defenses.find(defense)
	if index != -1:
		defenses.remove_at(index)
		defense_cells.remove_at(index)


func _is_free(wanted: Rect2i, ignored_unit: int, ignored_defense: Defense = null) -> bool:
	if not Rect2i(0, 0, columns(), ROWS).encloses(wanted):
		return false
	for i: int in units.size():
		if i != ignored_unit and wanted.intersects(Rect2i(cells[i], span_of(units[i]))):
			return false
	for i: int in defenses.size():
		if defenses[i] != ignored_defense and wanted.intersects(Rect2i(defense_cells[i], defenses[i].data.size)):
			return false
	return true


## 놓을 수 없으면 아무것도 바꾸지 않고 false를 돌려준다.
func place(unit: UnitData, cell: Vector2i) -> bool:
	if not can_place(unit, cell):
		return false
	units.append(unit)
	cells.append(cell)
	return true


func can_add(unit: UnitData) -> bool:
	return free_cell(unit) != NO_CELL


## 칸을 정하지 않고 넣는다. 자리가 모자라면 넣지 않고 false를 돌려준다.
func add(unit: UnitData) -> bool:
	return place(unit, free_cell(unit))


func remove_at(index: int) -> void:
	units.remove_at(index)
	cells.remove_at(index)


## 유닛만 치운다. 방어시설은 남는다
func clear() -> void:
	units.clear()
	cells.clear()


## 그 칸에 있는 유닛의 번호. 없으면 -1
func unit_at(cell: Vector2i) -> int:
	for i: int in units.size():
		if Rect2i(cells[i], span_of(units[i])).has_point(cell):
			return i
	return -1


## 자동으로 놓을 칸: 가운데에서 가까운 앞줄부터. 없으면 NO_CELL
func free_cell(unit: UnitData) -> Vector2i:
	var span: Vector2i = span_of(unit)
	var best: Vector2i = NO_CELL
	var best_cost: float = INF
	for row: int in ROWS:
		for column: int in columns():
			var cell: Vector2i = Vector2i(column, row)
			var cost: float = absf(column + span.x / 2.0 - columns() / 2.0) + row * FRONT_SPREAD
			# 정예는 두 칸씩 맞춰 세워서, 사이에 못 쓰는 한 칸이 남지 않게 한다
			if column % span.x != 0:
				cost += capacity()
			if cost < best_cost and can_place(unit, cell):
				best = cell
				best_cost = cost
	return best


## 한 칸의 크기
func slot_size() -> Vector2:
	return rect.size / Vector2(columns(), ROWS)


## 방어시설마다의 자리(가운데). defenses와 같은 순서다.
func defense_spots() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for i: int in defenses.size():
		result.append(rect.position + (Vector2(defense_cells[i]) + defenses[i].data.size / 2.0) * slot_size())
	return result


## 유닛마다 설 자리(가운데). units와 같은 순서다.
func spots() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for i: int in units.size():
		result.append(rect.position + (Vector2(cells[i]) + span_of(units[i]) / 2.0) * slot_size())
	return result
