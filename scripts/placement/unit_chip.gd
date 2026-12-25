class_name UnitChip
extends Control
## 끌 수 있는 유닛 네모. 차지하는 자리만큼 넓다.

## 구역에서 한 자리의 폭. 구역 가로 480을 20자리로 나눈 값이라 가득 차도 겹치지 않는다
const SLOT_WIDTH: float = 24.0
const NORMAL_HEIGHT: float = 44.0
const ELITE_HEIGHT: float = 80.0
const FONT_SIZE: int = 22
const SMALL_FONT_SIZE: int = 11
const PADDING: float = 12.0

var unit: UnitData
## 지금 있는 구역. null이면 대기 목록
var zone: Zone
## 묶어서 보여줄 때의 수. 1이면 표시하지 않는다
var count: int = 1


func _init(new_unit: UnitData, new_zone: Zone, new_count: int = 1) -> void:
	unit = new_unit
	zone = new_zone
	count = new_count
	custom_minimum_size = Vector2(SLOT_WIDTH * unit.slot_cost, ELITE_HEIGHT if unit.slot_cost > 1 else NORMAL_HEIGHT)
	if zone == null:
		# 대기 목록은 자리가 넉넉하니 이름이 다 보이게 넓힌다
		custom_minimum_size.x = maxf(custom_minimum_size.x, _text_width(_label(), FONT_SIZE) + PADDING)
	size = custom_minimum_size
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tooltip_text = unit.display_name
	# 휠은 카메라로, 놓기는 부모(구역, 대기 목록)로 넘긴다
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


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
	var text: String = _label()
	var font_size: int = FONT_SIZE
	if _text_width(text, font_size) > size.x:
		# 좁으면 이름을 작게, 그래도 안 들어가면 첫 글자만 크게 보여준다
		if _text_width(text, SMALL_FONT_SIZE) <= size.x:
			font_size = SMALL_FONT_SIZE
		else:
			text = text.left(1)
	var baseline: float = (size.y + font_size) / 2.0 - 2.0
	draw_string(_font(), Vector2(0.0, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, Color.BLACK)


func _label() -> String:
	return unit.display_name if count == 1 else "%s x%d" % [unit.display_name, count]


func _text_width(text: String, font_size: int) -> float:
	return _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _font() -> Font:
	return ThemeDB.get_project_theme().default_font if ThemeDB.get_project_theme() != null else ThemeDB.fallback_font
