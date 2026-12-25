class_name WaitingList
extends PanelContainer
## 아직 배치하지 않은 유닛. 구역에서 끌어다 놓으면 배치에서 빠진다.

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
	_board.move(chip.unit, chip.zone, null)


func _rebuild() -> void:
	for child: Node in chips.get_children():
		child.queue_free()
	var groups: Dictionary[UnitData, int] = _board.waiting_groups()
	for unit: UnitData in groups:
		chips.add_child(UnitChip.new(unit, null, groups[unit]))
