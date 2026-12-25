class_name ZoneView
extends Control
## 배치 구역 하나를 전장 위에 그리고, 끌어온 유닛을 받는다.

## 놓을 수 없는 이유. 빈 글자면 지우라는 뜻
signal hint_changed(text: String)

const IDLE_COLOR: Color = Color(1.0, 1.0, 1.0, 0.18)
const OK_COLOR: Color = Color(0.4, 1.0, 0.5, 0.4)
const FULL_COLOR: Color = Color(1.0, 0.3, 0.3, 0.45)

var _board: PlacementBoard
var _zone: Zone
var _title: String
var _color: Color = IDLE_COLOR


func _init(board: PlacementBoard, zone: Zone, title: String) -> void:
	_board = board
	_zone = zone
	_title = title
	position = zone.rect.position
	size = zone.rect.size
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_exited.connect(_set_color.bind(IDLE_COLOR))
	_board.changed.connect(_rebuild)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_set_color(IDLE_COLOR)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	var chip: UnitChip = data as UnitChip
	if chip == null or chip.zone == _zone:
		return false
	var fits: bool = _board.has_room(chip.unit, _zone)
	_set_color(OK_COLOR if fits else FULL_COLOR)
	hint_changed.emit("" if fits else "자리가 모자랍니다 (필요한 자리 %d, 남은 자리 %d)" % [
		chip.unit.slot_cost, Zone.CAPACITY - _zone.used_slots()])
	return fits


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	var chip: UnitChip = data as UnitChip
	_board.move(chip.unit, chip.zone, _zone)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), _color)
	draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 1.0, 1.0, 0.7), false, 2.0)
	var text: String = "%s  %d / %d" % [_title, _zone.used_slots(), Zone.CAPACITY]
	draw_string_outline(get_theme_default_font(), Vector2(0.0, -8.0), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, 6, Color.BLACK)
	draw_string(get_theme_default_font(), Vector2(0.0, -8.0), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22)


func _set_color(color: Color) -> void:
	_color = color
	queue_redraw()


## 자리를 많이 쓰는 유닛부터 놓는다. 그래야 두 줄짜리 정예 사이에 빈칸이 안 생겨 20자리가 딱 맞는다.
func _rebuild() -> void:
	for child: Node in get_children():
		child.queue_free()
	var elites: Array[UnitData] = _zone.units.filter(func(unit: UnitData) -> bool: return unit.slot_cost > 1)
	var normals: Array[UnitData] = _zone.units.filter(func(unit: UnitData) -> bool: return unit.slot_cost == 1)
	var x: float = 0.0
	for unit: UnitData in elites:
		x += _add_chip(unit, Vector2(x, 0.0)).size.x
	for i: int in normals.size():
		@warning_ignore("integer_division")
		var column: int = i / UnitChip.ROWS
		_add_chip(normals[i], Vector2(x, 0.0) + UnitChip.CELL * Vector2(column, i % UnitChip.ROWS))
	queue_redraw()


func _add_chip(unit: UnitData, spot: Vector2) -> UnitChip:
	var chip: UnitChip = UnitChip.new(unit, _zone)
	chip.position = spot
	add_child(chip)
	return chip
