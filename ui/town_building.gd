class_name TownBuilding
extends BaseButton
## 위에서 내려다본 마을의 건물 하나. 누르면 pressed가 나온다. disabled면 어둡게 그리고 까닭(note)을 적는다.
## 그림은 임시로 코드에서 그린다. 에셋이 정해지면 바꾼다.

const FONT_SIZE: int = 22
## 아래쪽에 이름과 인원을 적는 높이
const LABEL_HEIGHT: float = 64.0
const PICK_COLOR: Color = Color(1.0, 0.9, 0.55)
const LOT_COLOR: Color = Color("6e5f42")
const EMPTY_COLOR: Color = Color(0.0, 0.0, 0.0, 0.45)

@export var kind: Buildings.Kind = Buildings.Kind.CASTLE
@export var roof_color: Color = Color("a5532f")

## 누를 수 없을 때 이름 옆에 적는 까닭
var note: String = "준비 중"
## 아직 짓지 않은 빈터인지
var is_lot: bool = false
## 가 볼 일이 있다고 느낌표를 띄울지
var is_calling: bool = false
## 묘지에 그릴 비석의 수
var graves: int = 0
var _count: int = 0
## 배정할 수 있는 사람 수. 0이면 인원을 그리지 않는다
var _room: int = 0


func _ready() -> void:
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func show_workers(count: int, room: int) -> void:
	_count = count
	_room = room
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	queue_redraw()


func _draw() -> void:
	var roof: Rect2 = Rect2(Vector2.ZERO, size - Vector2(0.0, LABEL_HEIGHT))
	if is_lot:
		var is_ready: bool = is_hovered() and not disabled
		draw_rect(roof, LOT_COLOR)
		draw_rect(roof, PICK_COLOR if is_ready else LOT_COLOR.darkened(0.4), false, 5.0 if is_ready else 3.0)
		if not disabled:
			# 지을 수 있다는 더하기 표시
			var middle: Vector2 = roof.get_center()
			draw_rect(Rect2(middle - Vector2(24.0, 5.0), Vector2(48.0, 10.0)), PICK_COLOR)
			draw_rect(Rect2(middle - Vector2(5.0, 24.0), Vector2(10.0, 48.0)), PICK_COLOR)
		_draw_text("%s (%s)" % [Buildings.NAMES[kind], note], is_ready)
		return
	if kind == Buildings.Kind.GRAVE:
		_draw_graves(roof)
		return
	var color: Color = roof_color.darkened(0.5) if disabled else roof_color
	draw_rect(Rect2(roof.position + Vector2(8.0, 8.0), roof.size), Color(0.0, 0.0, 0.0, 0.25))
	draw_rect(roof, color)
	# 위에서 본 지붕: 가운데 용마루에서 네 귀퉁이로 내려간다
	var inset: float = roof.size.y / 2.0
	var left: Vector2 = Vector2(inset, inset)
	var right: Vector2 = Vector2(roof.size.x - inset, inset)
	draw_colored_polygon([Vector2.ZERO, Vector2(roof.size.x, 0.0), right, left], color.lightened(0.15))
	for line: Array in [[left, right], [left, Vector2.ZERO], [left, Vector2(0.0, roof.size.y)], [right, Vector2(roof.size.x, 0.0)], [right, roof.size]]:
		draw_line(line[0], line[1], color.darkened(0.35), 3.0)
	var is_lit: bool = is_hovered() and not disabled
	draw_rect(roof, PICK_COLOR if is_lit else color.darkened(0.5), false, 5.0 if is_lit else 3.0)
	_draw_text(Buildings.NAMES[kind] + (" (%s)" % note if disabled else ""), is_lit)
	if is_calling:
		var mark: Vector2 = Vector2(roof.size.x, 0.0)
		draw_circle(mark, 18.0, Color.BLACK)
		draw_circle(mark, 16.0, PICK_COLOR)
		draw_string(get_theme_default_font(), mark + Vector2(-20.0, 8.0), "!", HORIZONTAL_ALIGNMENT_CENTER, 40.0, FONT_SIZE, Color.BLACK)
	for i: int in _room:
		var at: Vector2 = Vector2(size.x / 2.0 + (i - (_room - 1) / 2.0) * 24.0, size.y - 14.0)
		draw_circle(at, 9.0, PICK_COLOR if i < _count else EMPTY_COLOR)
		draw_arc(at, 9.0, 0.0, TAU, 20, Color.BLACK, 2.0)


## 지붕 대신 비석이 늘어선 빈 땅. 많이 죽어도 열 개까지만 그리고 수는 이름 옆에 적는다
func _draw_graves(yard: Rect2) -> void:
	draw_rect(yard, roof_color)
	draw_rect(yard, PICK_COLOR if is_hovered() else roof_color.darkened(0.5), false, 5.0 if is_hovered() else 3.0)
	for i: int in mini(graves, 10):
		GraveStone.draw_stone(self, Rect2(14.0 + i % 5 * 34.0, 12.0 + i / 5 * 42.0, 22.0, 30.0), GraveStone.STONE_COLOR)
	_draw_text("%s (%d명)" % [Buildings.NAMES[kind], graves] if graves > 0 else Buildings.NAMES[kind], is_hovered())


func _draw_text(text: String, is_lit: bool) -> void:
	var font: Font = get_theme_default_font()
	var at: Vector2 = Vector2(-40.0, size.y - LABEL_HEIGHT + 30.0)
	var color: Color = Color(1.0, 1.0, 1.0, 0.5) if disabled else (PICK_COLOR if is_lit else Color.WHITE)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, size.x + 80.0, FONT_SIZE, 6, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, size.x + 80.0, FONT_SIZE, color)
