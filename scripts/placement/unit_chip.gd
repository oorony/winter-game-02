class_name UnitChip
extends Control
## 유닛 네모. 구역에서는 한 명, 대기 목록에서는 같은 종류를 묶은 카드다. 누르는 것은 부모(구역, 대기 목록)가 받는다.
## 구역에서 정예는 가로세로 두 배다. 대기 목록의 일반 병사 카드는 켜고 끄기만 하고 끌리지 않는다.

## 한 자리를 쓰는 유닛의 크기. 가장 좁은 구역(성벽 앞)의 한 자리와 같아서 가득 차도 겹치지 않는다
const SLOT_SIZE: Vector2 = Vector2(24.0, 40.0)
const INFO: PackedScene = preload("res://ui/unit_info.tscn")
const FONT_SIZE: int = 22
const SMALL_FONT_SIZE: int = 11
const PADDING: float = 24.0
## 대기 목록 카드의 가장 작은 크기
const CARD_SIZE: Vector2 = Vector2(100.0, 92.0)
const ELITE_CARD_SIZE: Vector2 = Vector2(72.0, 92.0)
const PICKED_COLOR: Color = Color(1.0, 0.85, 0.2)

var unit: UnitData
## 지금 있는 구역. null이면 대기 목록
var zone: Zone
## 구역에서 쓰는 칸
var cell: Vector2i
## 카드에 묶인 수
var count: int = 1
## 눌러서 고른 유닛인지. 노란 테두리를 그린다
var picked: bool = false


func _init(new_unit: UnitData, new_zone: Zone, new_count: int = 1, new_cell: Vector2i = Zone.NO_CELL, new_picked: bool = false) -> void:
	unit = new_unit
	zone = new_zone
	count = new_count
	cell = new_cell
	picked = new_picked
	custom_minimum_size = SLOT_SIZE * (2.0 if unit.slot_cost > 1 else 1.0)
	if zone == null:
		custom_minimum_size = ELITE_CARD_SIZE if unit.is_elite else CARD_SIZE
		# 이름이 다 보이게 넓힌다
		custom_minimum_size.x = maxf(custom_minimum_size.x, _text_width(unit.display_name, FONT_SIZE) + PADDING)
	size = custom_minimum_size
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tooltip_text = UnitInfo.text_of(unit)
	# 휠은 카메라로, 놓기는 부모(구역, 대기 목록)로 넘긴다
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## 마우스를 올리면 뜨는 능력치. 전투에서 유닛을 눌렀을 때와 같은 창이다
func _make_custom_tooltip(for_text: String) -> Object:
	var info: UnitInfo = INFO.instantiate()
	info.label.text = for_text
	return info


func _get_drag_data(_at_position: Vector2) -> Variant:
	if zone == null and not unit.is_elite:
		return null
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
	if picked:
		draw_rect(box, PICKED_COLOR, false, 5.0)
	if zone == null and not unit.is_elite:
		_draw_line(unit.display_name, FONT_SIZE, size.y * 0.32)
		_draw_line("x%d" % count, FONT_SIZE, size.y * 0.7)
		return
	var text: String = unit.display_name
	var font_size: int = FONT_SIZE
	if _text_width(text, font_size) > size.x:
		# 좁으면 이름을 작게, 그래도 안 들어가면 첫 글자만 크게 보여준다
		if _text_width(text, SMALL_FONT_SIZE) <= size.x:
			font_size = SMALL_FONT_SIZE
		else:
			text = text.left(1)
	_draw_line(text, font_size, size.y / 2.0)


func _draw_line(text: String, font_size: int, middle: float) -> void:
	draw_string(_font(), Vector2(0.0, middle + font_size / 2.0 - 2.0), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, Color.BLACK)


func _text_width(text: String, font_size: int) -> float:
	return _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _font() -> Font:
	return ThemeDB.get_project_theme().default_font if ThemeDB.get_project_theme() != null else ThemeDB.fallback_font
