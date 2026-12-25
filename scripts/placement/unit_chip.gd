class_name UnitChip
extends Control
## 끌 수 있는 유닛 네모. 차지하는 자리만큼 크다.

## 한 자리의 크기. 구역은 가로 10칸 세로 2칸으로 20자리다
const CELL: Vector2 = Vector2(48.0, 40.0)
const ROWS: int = 2
const FONT_SIZE: int = 11

var unit: UnitData
## 지금 있는 구역. null이면 대기 목록
var zone: Zone
## 묶어서 보여줄 때의 수. 1이면 표시하지 않는다
var count: int = 1


func _init(new_unit: UnitData, new_zone: Zone, new_count: int = 1) -> void:
	unit = new_unit
	zone = new_zone
	count = new_count
	custom_minimum_size = size_for(unit)
	size = custom_minimum_size
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# 휠은 카메라로, 놓기는 부모(구역, 대기 목록)로 넘긴다
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## 1자리는 한 칸, 정예(4, 6, 10자리)는 두 줄을 채운 2, 3, 5칸
static func size_for(data: UnitData) -> Vector2:
	if data.slot_cost == 1:
		return CELL
	return Vector2(CELL.x * ceilf(data.slot_cost / float(ROWS)), CELL.y * ROWS)


func _get_drag_data(_at_position: Vector2) -> Variant:
	var preview: Control = Control.new()
	var chip: UnitChip = UnitChip.new(unit, zone)
	chip.position = -chip.size / 2.0
	chip.modulate.a = 0.8
	preview.add_child(chip)
	set_drag_preview(preview)
	return self


func _draw() -> void:
	var box: Rect2 = Rect2(Vector2.ONE, size - Vector2.ONE * 2.0)
	draw_rect(box, unit.color)
	draw_rect(box, Color.WHITE if unit.is_elite else Color(0.0, 0.0, 0.0, 0.5), false, 2.0)
	var lines: PackedStringArray = [unit.display_name]
	if count > 1:
		lines.append("x%d" % count)
	var font: Font = get_theme_default_font()
	var line_height: float = FONT_SIZE + 3.0
	var y: float = (size.y - line_height * lines.size()) / 2.0 + FONT_SIZE
	for line: String in lines:
		draw_string(font, Vector2(0.0, y), line, HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE, Color.BLACK)
		y += line_height
