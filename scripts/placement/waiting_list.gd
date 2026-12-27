class_name WaitingList
extends PanelContainer
## 아직 배치하지 않은 유닛을 종류별 카드로 보여준다. 누르면 켜지고, 다시 누르면 꺼진다.
## 편집을 켜고 병종을 누르면 그 병종의 병사가 한 명씩 레벨, 체력과 함께 보인다.
## 배치한 유닛을 고른 채 여기를 누르거나, 끌어다 놓으면 배치에서 빠진다.

const BACK_SIZE: Vector2 = Vector2(64.0, 92.0)

@export var chips: Container
@export var scroll: ScrollContainer
@export var title: Label
@export var edit_button: Button

var _board: PlacementBoard
## 편집 중에 한 명씩 펼쳐 보는 병종의 유닛. 없으면 null
var _opened: UnitData


func show_board(board: PlacementBoard) -> void:
	_board = board
	_board.changed.connect(_rebuild)
	edit_button.toggled.connect(_board.set_editing)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	var chip: UnitChip = data as UnitChip
	return chip != null and chip.zone != null


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	var chip: UnitChip = data as UnitChip
	_board.move(chip.unit, chip.zone, null, Zone.NO_CELL, chip.cell)


func _gui_input(event: InputEvent) -> void:
	if ZoneView.is_click(event, size) and _board.picked_zone != null:
		_board.move_picked(null)


func _on_chip_input(event: InputEvent, chip: UnitChip) -> void:
	# 배치한 유닛을 고른 채면 빼려는 것이므로 _gui_input에 맡긴다
	if not ZoneView.is_click(event, chip.size) or _board.picked_zone != null:
		return
	if _board.is_editing and not chip.is_single and not chip.unit.is_elite:
		_open(chip.unit)
	else:
		_board.pick(chip.unit, null)


## 병종 하나를 펼친다. null이면 병종 카드로 돌아간다.
func _open(unit: UnitData) -> void:
	_opened = unit
	scroll.scroll_horizontal = 0
	_rebuild()


func _rebuild() -> void:
	for child: Node in chips.get_children():
		child.queue_free()
	edit_button.set_pressed_no_signal(_board.is_editing)
	var opened: Array = []
	var groups: Array[Array] = _board.waiting_groups()
	if _board.is_editing and _opened != null:
		for group: Array in groups:
			if PlacementBoard.is_same_kind(group[0], _opened):
				opened = group
	if opened.is_empty():
		# 편집을 껐거나 그 병종을 다 놓았으면 병종 카드로 돌아간다
		_opened = null
		title.text = "병종을\n고르세요" if _board.is_editing else "대기 중"
		for group: Array in groups:
			_add_chip(group[0], group)
		return
	title.text = "%s\n%d명" % [_opened.display_name, opened.size()]
	_add_back_button()
	for unit: UnitData in opened:
		_add_chip(unit, [])


## group이 비어 있으면 한 명짜리 카드다.
func _add_chip(unit: UnitData, group: Array) -> void:
	var chosen: bool = _board.picked == unit and _board.picked_zone == null
	var chip: UnitChip = UnitChip.new(unit, null, group.size(), Zone.NO_CELL, chosen)
	var hurt: Array = group.filter(func(one: UnitData) -> bool: return _board.soldier_of(one) != null and _board.soldier_of(one).health() < 100)
	chip.show_soldier(_board.soldier_of(unit), group.is_empty(), hurt.size())
	chip.gui_input.connect(_on_chip_input.bind(chip))
	chips.add_child(chip)


func _add_back_button() -> void:
	var button: Button = Button.new()
	button.text = "뒤로"
	button.custom_minimum_size = BACK_SIZE
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override(&"font_size", UnitChip.FONT_SIZE)
	button.pressed.connect(func() -> void:
		_board.forget_pick()
		_open(null))
	chips.add_child(button)
