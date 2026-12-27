class_name ZoneView
extends Control
## 배치 구역 하나를 전장 위에 그린다. 칸을 누르거나 유닛을 끌어다 놓으면 배치판(PlacementBoard)을 바꾼다.
## 일반 병사의 카드를 켰으면 누른 채로 지나가는 칸마다 놓는다.

## 놓을 수 없는 이유. 빈 글자면 지우라는 뜻
signal hint_changed(text: String)

const IDLE_COLOR: Color = Color(1.0, 1.0, 1.0, 0.18)
const OK_COLOR: Color = Color(0.4, 1.0, 0.5, 0.4)
const FULL_COLOR: Color = Color(1.0, 0.3, 0.3, 0.45)

var _board: PlacementBoard
var _zone: Zone
var _title: String
## 마우스가 가리키는, 유닛이 놓일 칸들. 크기가 0이면 없음
var _target: Rect2i = Rect2i()
var _target_fits: bool = false
## 왼쪽 버튼을 누른 채로 칠하는 중인지, 그동안 몇 명을 놓았는지, 마지막으로 지나간 자리
var _is_stroking: bool = false
var _stroke_count: int = 0
var _stroke_from: Vector2


func _init(board: PlacementBoard, zone: Zone, title: String) -> void:
	_board = board
	_zone = zone
	_title = title
	position = zone.rect.position
	size = zone.rect.size
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_exited.connect(_on_mouse_exited)
	_board.changed.connect(_rebuild)


## 왼쪽 버튼을 area 안에서 뗐는지. 끌기가 시작되면 떼는 입력은 오지 않는다
static func is_click(event: InputEvent, area: Vector2) -> bool:
	var button: InputEventMouseButton = event as InputEventMouseButton
	return button != null and button.button_index == MOUSE_BUTTON_LEFT and not button.pressed \
		and Rect2(Vector2.ZERO, area).has_point(button.position)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_clear_target()


## 고른 유닛이 있으면 누른 칸에 놓고, 없으면 누른 유닛을 고른다.
func _gui_input(event: InputEvent) -> void:
	if _handle_stroke(event):
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _board.picked != null:
		var cell: Vector2i = _cell_for(_board.picked, motion.position)
		_show_target(_board.picked, cell, _board.can_move(_board.picked, _board.picked_zone, _zone, cell, _board.picked_cell))
	if not is_click(event, size):
		return
	var spot: Vector2 = (event as InputEventMouseButton).position
	var index: int = _zone.unit_at(_cell_at(spot))
	var on_itself: bool = index >= 0 and _board.picked_zone == _zone and _board.picked_cell == _zone.cells[index]
	if not on_itself and _board.picked != null and _board.move_picked(_zone, _cell_for(_board.picked, spot)):
		return
	# 놓을 수 없는 칸에 유닛이 있으면 그 유닛으로 바꿔 고른다. 고른 유닛을 다시 누르면 취소된다
	if index >= 0:
		_board.pick(_zone.units[index], _zone, _zone.cells[index])


## 칠하는 중이라 이 입력을 다 썼으면 true. 누른 곳의 구역이 입력을 계속 받으므로, 다른 구역까지 지나가도 여기서 처리한다.
func _handle_stroke(event: InputEvent) -> bool:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if not button.pressed:
			var has_placed: bool = _is_stroking and _stroke_count > 0
			_is_stroking = false
			return has_placed
		_is_stroking = _board.is_painting()
		_stroke_count = 0
		_stroke_from = button.position
		_stroke_to(button.position)
		return _is_stroking
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion == null or not _is_stroking:
		return false
	if not motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_is_stroking = false
		return false
	_stroke_to(motion.position)
	return true


func _stroke_to(at_position: Vector2) -> void:
	_stroke_count += _board.paint(position + _stroke_from, position + at_position)
	_stroke_from = at_position


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	var chip: UnitChip = data as UnitChip
	if chip == null:
		return false
	var cell: Vector2i = _cell_for(chip.unit, at_position)
	var fits: bool = _board.can_move(chip.unit, chip.zone, _zone, cell, chip.cell)
	_show_target(chip.unit, cell, fits)
	return fits


func _drop_data(at_position: Vector2, data: Variant) -> void:
	var chip: UnitChip = data as UnitChip
	_board.move(chip.unit, chip.zone, _zone, _cell_for(chip.unit, at_position), chip.cell)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), IDLE_COLOR)
	_draw_slots()
	var slot: Vector2 = _zone.slot_size()
	draw_rect(Rect2(Vector2(_target.position) * slot, Vector2(_target.size) * slot), OK_COLOR if _target_fits else FULL_COLOR)
	draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 1.0, 1.0, 0.7), false, 2.0)
	var text: String = "%s  %d / %d" % [_title, _zone.used_slots(), _zone.capacity()]
	draw_string_outline(get_theme_default_font(), Vector2(0.0, -8.0), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, 6, Color.BLACK)
	draw_string(get_theme_default_font(), Vector2(0.0, -8.0), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22)


## 칸마다 옅은 테두리를 그려서 어디에 놓을 수 있는지 보이게 한다.
func _draw_slots() -> void:
	var slot: Vector2 = _zone.slot_size()
	for column: int in _zone.columns():
		for row: int in Zone.ROWS:
			draw_rect(Rect2(slot * Vector2(column, row), slot), Color(1.0, 1.0, 1.0, 0.2), false, 2.0)


func _cell_at(at_position: Vector2) -> Vector2i:
	return Vector2i((at_position / _zone.slot_size()).floor())


## 유닛의 가운데가 마우스에 오게 하는 칸. 구역 끝에서는 안쪽으로 당긴다
func _cell_for(unit: UnitData, at_position: Vector2) -> Vector2i:
	var span: Vector2i = Zone.span_of(unit)
	var corner: Vector2 = at_position / _zone.slot_size() - Vector2(span - Vector2i.ONE) / 2.0
	return Vector2i(corner.floor()).clamp(Vector2i.ZERO, Vector2i(_zone.columns(), Zone.ROWS) - span)


func _show_target(unit: UnitData, cell: Vector2i, fits: bool) -> void:
	_target = Rect2i(cell, Zone.span_of(unit))
	_target_fits = fits
	hint_changed.emit("" if fits else "여기에는 놓을 수 없습니다 (빈 칸 %d개 필요)" % unit.slot_cost)
	queue_redraw()


func _clear_target() -> void:
	_target = Rect2i()
	queue_redraw()


func _on_mouse_exited() -> void:
	_clear_target()
	# 손을 떼면 마우스가 유닛 위로 옮겨 간 것으로 처리된다. 그때는 안내를 지우지 않는다
	if get_viewport().gui_is_dragging() or _board.picked != null:
		hint_changed.emit("")


## 전투가 시작될 때 설 자리(Zone.spots)에 그대로 그린다.
func _rebuild() -> void:
	for child: Node in get_children():
		child.queue_free()
	_target = Rect2i()
	var spots: Array[Vector2] = _zone.spots()
	for i: int in spots.size():
		var chosen: bool = _board.picked_zone == _zone and _board.picked_cell == _zone.cells[i]
		var chip: UnitChip = UnitChip.new(_zone.units[i], _zone, 1, _zone.cells[i], chosen)
		chip.show_soldier(_board.soldier_of(_zone.units[i]), _board.is_editing)
		chip.position = spots[i] - _zone.rect.position - chip.size / 2.0
		if _board.is_painting():
			# 놓인 유닛 위에서 시작해도 끌리지 않고 이어서 칠해지게 한다
			chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(chip)
	queue_redraw()
