class_name ZoneView
extends Control
## 배치 구역 하나를 전장 위에 그린다. 칸을 누르거나 유닛을 끌어다 놓으면 배치판(PlacementBoard)을 바꾼다.
## 놓인 유닛은 한 번 누르면 빠지고, 끌면 옮겨진다.
## 방어시설은 한 번 누르면 탄 병사가 내리고, 비어 있으면 거둬진다. 고른 병사를 빈 시설에 놓으면 탄다.
## 일반 병사의 카드를 켰으면 누른 채로 지나가는 칸마다 놓는다.

## 놓을 수 없는 이유. 빈 글자면 지우라는 뜻
signal hint_changed(text: String)

const IDLE_COLOR: Color = Color(1.0, 1.0, 1.0, 0.18)
const OK_COLOR: Color = Color(0.4, 1.0, 0.5, 0.4)
const FULL_COLOR: Color = Color(1.0, 0.3, 0.3, 0.45)
## 구역 이름의 높이. 뒷줄에 선 병사의 머리보다 위다
const TITLE_Y: float = -33.0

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
## 왼쪽 버튼을 누른 칸. 여기서 떼야 놓인 유닛이 빠진다
var _pressed_cell: Vector2i = Zone.NO_CELL


func _init(board: PlacementBoard, zone: Zone, title: String) -> void:
	_board = board
	_zone = zone
	_title = title
	position = FieldSpot.zone_rect(zone).position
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


## 놓인 유닛을 누르면 빼고, 빈칸을 누르면 고른 유닛을 놓는다.
func _gui_input(event: InputEvent) -> void:
	if _handle_stroke(event):
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and _board.picked != null:
		var cell: Vector2i = _cell_for(_board.picked, motion.position)
		if not _show_seat(_board.picked, motion.position):
			_show_target(_board.picked, cell, _board.can_move(_board.picked, null, _zone, cell))
	elif motion != null and _board.picked_defense != null:
		_show_defense(_board.waiting_defenses(_board.picked_defense)[0], motion.position)
	if not is_click(event, size):
		return
	var spot: Vector2 = (event as InputEventMouseButton).position
	var defense: Defense = PlacementBoard.defense_at(_zone, _cell_at(spot))
	if defense != null:
		if _board.picked != null and defense.data.needs_crew and defense.crew == null:
			# 정예처럼 탈 수 없는 유닛이면 아무 일도 없다. 까닭은 마우스를 올렸을 때 나온다
			_board.seat(_board.picked, null, defense)
		elif _cell_at(spot) == _pressed_cell and not _board.unseat(defense):
			_board.take_out_defense(defense)
	elif _zone.unit_at(_cell_at(spot)) < 0:
		if _board.picked_defense != null:
			var next: Defense = _board.waiting_defenses(_board.picked_defense)[0]
			_board.place_defense(next, _zone, _corner_for(next.data.size, spot))
		elif _board.picked != null:
			_board.place_picked(_zone, _cell_for(_board.picked, spot))
	elif _cell_at(spot) == _pressed_cell:
		_board.take_out(_zone, _pressed_cell)


## 칠하는 중이라 이 입력을 다 썼으면 true. 누른 곳의 구역이 입력을 계속 받으므로, 다른 구역까지 지나가도 여기서 처리한다.
func _handle_stroke(event: InputEvent) -> bool:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if not button.pressed:
			var has_placed: bool = _is_stroking and _stroke_count > 0
			_is_stroking = false
			return has_placed
		_pressed_cell = _cell_at(button.position)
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
	_stroke_count += _board.paint(position + _stroke_from, position + at_position, FieldSpot.to_field)
	_stroke_from = at_position


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if data is DefenseChip:
		return _show_defense((data as DefenseChip).defense, at_position)
	var chip: UnitChip = data as UnitChip
	if chip == null:
		return false
	if _show_seat(chip.unit, at_position):
		return _target_fits
	var cell: Vector2i = _cell_for(chip.unit, at_position)
	var fits: bool = _board.can_move(chip.unit, chip.zone, _zone, cell, chip.cell)
	_show_target(chip.unit, cell, fits)
	return fits


func _drop_data(at_position: Vector2, data: Variant) -> void:
	if data is DefenseChip:
		var moved: Defense = (data as DefenseChip).defense
		_board.place_defense(moved, _zone, _corner_for(moved.data.size, at_position))
		return
	var chip: UnitChip = data as UnitChip
	var defense: Defense = PlacementBoard.defense_at(_zone, _cell_at(at_position))
	if defense != null:
		_board.seat(chip.unit, chip.zone, defense, chip.cell)
		return
	_board.move(chip.unit, chip.zone, _zone, _cell_for(chip.unit, at_position), chip.cell)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), IDLE_COLOR)
	_draw_slots()
	var slot: Vector2 = _zone.slot_size()
	draw_rect(Rect2(Vector2(_target.position) * slot, Vector2(_target.size) * slot), OK_COLOR if _target_fits else FULL_COLOR)
	draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 1.0, 1.0, 0.7), false, 2.0)
	var text: String = "%s  %d / %d" % [_title, _zone.used_slots(), _zone.capacity()]
	draw_string_outline(get_theme_default_font(), Vector2(0.0, TITLE_Y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, 6, Color.BLACK)
	draw_string(get_theme_default_font(), Vector2(0.0, TITLE_Y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16)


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
	return _corner_for(Zone.span_of(unit), at_position)


func _corner_for(span: Vector2i, at_position: Vector2) -> Vector2i:
	var corner: Vector2 = at_position / _zone.slot_size() - Vector2(span - Vector2i.ONE) / 2.0
	return Vector2i(corner.floor()).clamp(Vector2i.ZERO, Vector2i(_zone.columns(), Zone.ROWS) - span)


func _show_target(unit: UnitData, cell: Vector2i, fits: bool) -> void:
	_target = Rect2i(cell, Zone.span_of(unit))
	_target_fits = fits
	hint_changed.emit("" if fits else "여기에는 놓을 수 없습니다 (빈 칸 %d개 필요)" % unit.slot_cost)
	queue_redraw()


## 마우스가 방어시설 위에 있으면 이 유닛이 탈 수 있는지 보여주고 true.
func _show_seat(unit: UnitData, at_position: Vector2) -> bool:
	var defense: Defense = PlacementBoard.defense_at(_zone, _cell_at(at_position))
	if defense == null:
		return false
	_target = Rect2i(_zone.defense_cells[_zone.defenses.find(defense)], defense.data.size)
	_target_fits = defense.can_board(unit)
	var why: String = "이미 병사가 타 있습니다"
	if not defense.data.needs_crew:
		why = "%s에는 병사가 타지 않습니다" % defense.data.display_name
	elif unit.is_elite:
		why = "정예는 방어시설에 타지 않습니다"
	hint_changed.emit("" if _target_fits else why)
	queue_redraw()
	return true


## 이 방어시설이 놓일 칸을 보여준다. 놓을 수 있으면 true
func _show_defense(defense: Defense, at_position: Vector2) -> bool:
	var cell: Vector2i = _corner_for(defense.data.size, at_position)
	var why: String = _board.why_not(defense, _zone, cell)
	_target = Rect2i(cell, defense.data.size)
	_target_fits = why.is_empty()
	hint_changed.emit(why)
	queue_redraw()
	return _target_fits


func _clear_target() -> void:
	_target = Rect2i()
	queue_redraw()


func _on_mouse_exited() -> void:
	_clear_target()
	# 손을 떼면 마우스가 유닛 위로 옮겨 간 것으로 처리된다. 그때는 안내를 지우지 않는다
	if get_viewport().gui_is_dragging() or _board.picked != null or _board.picked_defense != null:
		hint_changed.emit("")


## 전투가 시작될 때 설 자리(Zone.spots)에 그대로 그린다.
func _rebuild() -> void:
	for child: Node in get_children():
		child.queue_free()
	_target = Rect2i()
	var spots: Array[Vector2] = _zone.spots()
	for i: int in spots.size():
		var chip: UnitChip = UnitChip.new(_zone.units[i], _zone, 1, _zone.cells[i])
		chip.show_soldier(_board.soldier_of(_zone.units[i]), _board.is_opened(_zone.units[i]))
		chip.is_training = _board.is_training(_zone.units[i])
		chip.position = spots[i] - _zone.rect.position - chip.size / 2.0
		# 앞줄이 뒷줄을 가린다
		chip.z_index = _zone.cells[i].y
		if _board.is_painting():
			# 놓인 유닛 위에서 시작해도 끌리지 않고 이어서 칠해지게 한다
			chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(chip)
	var defense_spots: Array[Vector2] = _zone.defense_spots()
	for i: int in defense_spots.size():
		var post: DefenseChip = DefenseChip.new(_zone.defenses[i], _zone, _zone.defense_cells[i])
		post.position = defense_spots[i] - _zone.rect.position - post.size / 2.0
		post.z_index = _zone.defense_cells[i].y + _zone.defenses[i].data.size.y - 1
		if _board.is_painting():
			post.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(post)
	queue_redraw()
