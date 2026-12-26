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
	mouse_exited.connect(_on_mouse_exited)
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
		chip.unit.slot_cost, _zone.capacity() - _zone.used_slots()])
	return fits


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	var chip: UnitChip = data as UnitChip
	_board.move(chip.unit, chip.zone, _zone)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), _color)
	_draw_slots()
	draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 1.0, 1.0, 0.7), false, 2.0)
	var text: String = "%s  %d / %d" % [_title, _zone.used_slots(), _zone.capacity()]
	draw_string_outline(get_theme_default_font(), Vector2(0.0, -8.0), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, 6, Color.BLACK)
	draw_string(get_theme_default_font(), Vector2(0.0, -8.0), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22)


## 자리마다 옅은 테두리를 그려서 몇 명이 들어가는지 보이게 한다.
func _draw_slots() -> void:
	var slot: Vector2 = _zone.slot_size()
	for column: int in _zone.columns():
		for row: int in Zone.ROWS:
			draw_rect(Rect2(slot * Vector2(column, row), slot), Color(1.0, 1.0, 1.0, 0.2), false, 2.0)


func _on_mouse_exited() -> void:
	_set_color(IDLE_COLOR)
	# 손을 떼면 마우스가 유닛 위로 옮겨 간 것으로 처리된다. 그때는 안내를 지우지 않는다
	if get_viewport().gui_is_dragging():
		hint_changed.emit("")


func _set_color(color: Color) -> void:
	_color = color
	queue_redraw()


## 전투가 시작될 때 설 자리(Zone.spots)에 그대로 그린다.
func _rebuild() -> void:
	for child: Node in get_children():
		child.queue_free()
	var spots: Array[Vector2] = _zone.spots()
	for i: int in spots.size():
		var chip: UnitChip = UnitChip.new(_zone.units[i], _zone)
		chip.position = spots[i] - _zone.rect.position - chip.size / 2.0
		add_child(chip)
	queue_redraw()
