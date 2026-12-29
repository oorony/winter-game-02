class_name GraveStone
extends Control
## 묘지 창의 비석 하나. 그림은 임시로 코드에서 그린다. 에셋이 정해지면 바꾼다.

const FONT_SIZE: int = 16
const STONE_COLOR: Color = Color("8d9099")
const INK: Color = Color("24262b")

var grave: Grave


func _init(new_grave: Grave) -> void:
	grave = new_grave
	custom_minimum_size = Vector2(184.0, 170.0)
	mouse_filter = Control.MOUSE_FILTER_PASS


func _draw() -> void:
	draw_stone(self, Rect2(8.0, 4.0, size.x - 16.0, size.y - 12.0), STONE_COLOR)
	# 정예는 비석 위에 별을 새긴다
	if grave.unit.is_elite:
		_text("★", 40.0, Color("ffe08a"))
	_text(grave.unit.display_name, 76.0, INK)
	_text("Lv %d" % grave.level, 104.0, INK)
	_text("%d웨이브 %s" % [grave.wave, grave.place], 140.0, INK)


## 위가 둥근 비석. 마을의 묘지도 이것으로 그린다
static func draw_stone(canvas: CanvasItem, box: Rect2, color: Color) -> void:
	var radius: float = box.size.x / 2.0
	var shape: PackedVector2Array = [box.end, Vector2(box.position.x, box.end.y)]
	for i: int in 17:
		shape.append(box.position + Vector2(radius, radius * 0.6) + Vector2.from_angle(-PI + PI * i / 16.0) * Vector2(radius, radius * 0.6))
	canvas.draw_colored_polygon(shape, color)
	shape.append(shape[0])
	canvas.draw_polyline(shape, color.darkened(0.5), 2.0)


func _text(text: String, baseline: float, color: Color) -> void:
	draw_string(get_theme_default_font(), Vector2(0.0, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE, color)
