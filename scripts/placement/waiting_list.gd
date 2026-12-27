class_name WaitingList
extends PanelContainer
## 아직 배치하지 않은 유닛을 종류별 카드로 보여준다. 누르면 켜지고, 다시 누르면 꺼진다.
## 배치한 유닛을 고른 채 여기를 누르거나, 끌어다 놓으면 배치에서 빠진다.

@export var chips: Container

var _board: PlacementBoard


func show_board(board: PlacementBoard) -> void:
	_board = board
	_board.changed.connect(_rebuild)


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
	if ZoneView.is_click(event, chip.size) and _board.picked_zone == null:
		_board.pick(chip.unit, null)


func _rebuild() -> void:
	for child: Node in chips.get_children():
		child.queue_free()
	var groups: Dictionary[UnitData, int] = _board.waiting_groups()
	for unit: UnitData in groups:
		var chosen: bool = _board.picked == unit and _board.picked_zone == null
		var chip: UnitChip = UnitChip.new(unit, null, groups[unit], Zone.NO_CELL, chosen)
		chip.gui_input.connect(_on_chip_input.bind(chip))
		chips.add_child(chip)
