class_name TrainingCard
extends BaseButton
## 훈련소의 유닛 카드. 누르면 대기열에 넣거나 뺀다. 무엇을 할지는 훈련소 창이 정한다.

const FONT_SIZE: int = 22
const BAR_HEIGHT: float = 8.0
const PICKED_COLOR: Color = Color(1.0, 0.85, 0.2)
const INK: Color = Color(0.1, 0.08, 0.06)
const EMPTY_COLOR: Color = Color(0.0, 0.0, 0.0, 0.35)
const REMOVE_COLOR: Color = Color("d23b2f")
## 정예의 등급마다 다른 테두리와 이름 색
const GRADE_COLORS: Dictionary[Combat.Grade, Color] = {
	Combat.Grade.NONE: Color.WHITE, Combat.Grade.FINE: Color("9cf07a"), Combat.Grade.RARE: Color("5ff0e6"),
	Combat.Grade.HERO: Color("c58bff"), Combat.Grade.LEGEND: Color("ffb02e"),
}
const INFO: PackedScene = preload("res://ui/unit_info.tscn")

## 비어 있으면 빈칸. 말(note)이 있는 빈칸은 눌러서 고를 수 있다
var unit: UnitData
var soldier: Soldier
## 아래쪽에 적을 말. 예: "금화 10"
var note: String = ""
## 누르면 빠진다는 빨간 빼기 표시를 그린다
var can_remove: bool = false
## 여러 명을 묶은 카드. 뒤에 카드가 더 있는 것처럼 그린다
var is_group: bool = false
## 고른 카드. 노란 테두리를 그린다
var is_picked: bool = false


func _init(new_unit: UnitData, card_size: Vector2, new_note: String = "", new_soldier: Soldier = null) -> void:
	unit = new_unit
	soldier = new_soldier
	note = new_note
	custom_minimum_size = card_size
	disabled = unit == null and note.is_empty()
	mouse_filter = Control.MOUSE_FILTER_PASS
	if not disabled:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if unit != null:
		tooltip_text = UnitInfo.text_of(unit, null, null, soldier)


func _make_custom_tooltip(for_text: String) -> Object:
	var info: UnitInfo = INFO.instantiate()
	info.label.text = UnitInfo.styled(for_text)
	return info


func _draw() -> void:
	var box: Rect2 = Rect2(Vector2.ONE, size - Vector2.ONE * 2.0)
	if unit == null:
		draw_rect(box, EMPTY_COLOR)
		draw_rect(box, PICKED_COLOR if is_hovered() and not disabled else Color(1.0, 1.0, 1.0, 0.15 if disabled else 0.5), false, 2.0)
		if not note.is_empty():
			_text("+", size.y * 0.45)
			_text(note, size.y * 0.85)
		return
	var color: Color = unit.color
	if disabled:
		color = color.darkened(0.55)
	elif is_hovered():
		color = color.lightened(0.2)
	if is_group:
		draw_rect(box, color.darkened(0.45))
		draw_rect(box, INK, false, 2.0)
		box = Rect2(1.0, 9.0, size.x - 10.0, size.y - 10.0)
	draw_rect(box, color)
	draw_rect(box, GRADE_COLORS[unit.grade] if unit.is_elite else INK, false, 6.0 if unit.is_elite else 2.0)
	if is_picked:
		draw_rect(box, PICKED_COLOR, false, 6.0)
	# 글자가 놓일 아래쪽을 빼고 남은 곳에 그림을 그린다
	var lines: PackedStringArray = [unit.display_name]
	if not note.is_empty():
		lines.append_array(note.split("\n"))
	var text_height: float = lines.size() * (FONT_SIZE + 4.0) + (BAR_HEIGHT + 6.0 if soldier != null else 4.0)
	var room: Rect2 = Rect2(0.0, 6.0, size.x, size.y - text_height - 8.0)
	var side: float = minf(room.size.x, room.size.y)
	draw_weapon(self, unit, Rect2(room.get_center() - Vector2.ONE * side / 2.0, Vector2.ONE * side))
	if unit.is_elite:
		# 밝은 바탕에서도 등급 색이 보이게 이름 뒤를 어둡게 한다
		draw_rect(Rect2(box.position.x + 3.0, size.y - text_height, box.size.x - 6.0, FONT_SIZE + 4.0), Color(0.0, 0.0, 0.0, 0.6))
	for i: int in lines.size():
		_text(lines[i], size.y - text_height + (i + 1) * (FONT_SIZE + 4.0) - 6.0, GRADE_COLORS[unit.grade] if unit.is_elite and i == 0 else Color.WHITE)
	if soldier != null:
		var bar: Rect2 = Rect2(6.0, size.y - BAR_HEIGHT - 6.0, size.x - 12.0, BAR_HEIGHT)
		draw_rect(bar, Color(0.0, 0.0, 0.0, 0.7))
		bar.size.x *= soldier.hp / unit.stats.max_hp
		draw_rect(bar, Color.WHITE if soldier.health() >= 50 else REMOVE_COLOR)
	if can_remove:
		var middle: Vector2 = Vector2(size.x - 14.0, 14.0)
		draw_circle(middle, 11.0, REMOVE_COLOR)
		draw_line(middle - Vector2(6.0, 0.0), middle + Vector2(6.0, 0.0), Color.WHITE, 4.0)


## 병종을 알아보게 하는 무기 그림. 정예는 무기 대신 별을 그린다. 진짜 그림이 생기면 이것을 바꾼다
static func draw_weapon(canvas: CanvasItem, kind: UnitData, box: Rect2) -> void:
	var at: Callable = func(x: float, y: float) -> Vector2: return box.position + box.size * Vector2(x, y)
	var thick: float = maxf(box.size.x * 0.09, 3.0)
	if kind.is_elite:
		var points: PackedVector2Array = []
		for i: int in 10:
			points.append(at.call(0.5, 0.52) + Vector2.UP.rotated(TAU * i / 10.0) * box.size.x * (0.42 if i % 2 == 0 else 0.18))
		canvas.draw_colored_polygon(points, Color.WHITE)
		return
	match kind.id:
		&"slasher":
			canvas.draw_line(at.call(0.25, 0.8), at.call(0.8, 0.15), INK, thick * 1.4)
			canvas.draw_line(at.call(0.22, 0.5), at.call(0.52, 0.78), INK, thick)
		&"piercer":
			canvas.draw_line(at.call(0.15, 0.9), at.call(0.75, 0.25), INK, thick * 0.8)
			canvas.draw_colored_polygon([at.call(0.92, 0.08), at.call(0.83, 0.4), at.call(0.6, 0.18)], INK)
		&"crusher":
			canvas.draw_line(at.call(0.2, 0.88), at.call(0.62, 0.38), INK, thick)
			canvas.draw_line(at.call(0.42, 0.14), at.call(0.84, 0.5), INK, thick * 3.0)
		&"short_bowman", &"long_bowman":
			var tall: float = 0.45 if kind.id == &"long_bowman" else 0.3
			canvas.draw_arc(at.call(0.4, 0.5), box.size.y * tall, -PI / 2.0, PI / 2.0, 20, INK, thick)
			canvas.draw_line(at.call(0.4, 0.5 - tall), at.call(0.4, 0.5 + tall), INK, thick * 0.4)
			canvas.draw_line(at.call(0.12, 0.5), at.call(0.95, 0.5), INK, thick * 0.6)


func _text(text: String, baseline: float, color: Color = Color.WHITE) -> void:
	var font: Font = get_theme_default_font()
	var font_size: int = FONT_SIZE
	# 긴 이름은 잘리지 않게 글자를 줄인다
	while font_size > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x > size.x - 6.0:
		font_size -= 1
	draw_string_outline(font, Vector2(0.0, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, 6, INK)
	draw_string(font, Vector2(0.0, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, Color(0.6, 0.6, 0.6) if disabled else color)
