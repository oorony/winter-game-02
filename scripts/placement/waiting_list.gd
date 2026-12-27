class_name WaitingList
extends PanelContainer
## 아직 배치하지 않은 유닛을 종류별 카드로 보여준다. 누르면 켜지고, 다시 누르면 꺼진다.
## 병종 카드를 켜면 그 병종의 병사가 위의 줄에 한 명씩 레벨, 체력과 함께 뜬다. 거기서 한 명을 골라 놓을 수도 있다.
## 배치한 유닛을 여기에 끌어다 놓으면 배치에서 빠진다. 배치한 자리에서 눌러도 빠진다 (ZoneView).

@export var chips: Container
@export var scroll: ScrollContainer
## 켠 병종의 병사가 한 명씩 뜨는 위의 줄
@export var soldier_panel: Control
@export var soldier_chips: Container
@export var soldier_scroll: ScrollContainer

var _board: PlacementBoard
## 위의 줄에 보이는 병종. 다른 병종으로 바뀌면 줄을 처음으로 되돌린다
var _shown: UnitData


func show_board(board: PlacementBoard) -> void:
	_board = board
	_board.changed.connect(_rebuild)
	soldier_panel.set_drag_forwarding(Callable(), _can_drop_data, _drop_data)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	var chip: UnitChip = data as UnitChip
	return chip != null and chip.zone != null


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	var chip: UnitChip = data as UnitChip
	_board.move(chip.unit, chip.zone, null, Zone.NO_CELL, chip.cell)


func _rebuild() -> void:
	_clear(chips)
	_clear(soldier_chips)
	for group: Array in _board.waiting_groups():
		_add_card(group)
	soldier_panel.visible = _board.opened != null
	if _board.opened == null:
		_shown = null
		return
	if _shown == null or not _board.is_opened(_shown):
		soldier_scroll.scroll_horizontal = 0
	_shown = _board.opened
	for unit: UnitData in _board.opened_soldiers():
		_add_soldier(unit)


## 같은 병종을 묶은 카드, 또는 정예 한 명의 카드
func _add_card(group: Array) -> void:
	var unit: UnitData = group[0]
	var chip: UnitChip = UnitChip.new(unit, null, group.size(), Zone.NO_CELL, _board.picked == unit or _board.is_opened(unit))
	var hurt: Array = group.filter(func(one: UnitData) -> bool: return _board.soldier_of(one) != null and _board.soldier_of(one).health() < 100)
	chip.show_soldier(_board.soldier_of(unit), false, hurt.size())
	_connect_click(chip, _board.pick)
	chips.add_child(chip)


func _add_soldier(unit: UnitData) -> void:
	var chip: UnitChip = UnitChip.new(unit, null, 1, Zone.NO_CELL, _board.is_one_chosen and _board.picked == unit)
	chip.show_soldier(_board.soldier_of(unit), true)
	_connect_click(chip, _board.choose)
	soldier_chips.add_child(chip)


func _connect_click(chip: UnitChip, action: Callable) -> void:
	chip.gui_input.connect(func(event: InputEvent) -> void:
		if ZoneView.is_click(event, chip.size):
			action.call(chip.unit))


func _clear(box: Container) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()
