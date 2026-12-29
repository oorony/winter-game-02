class_name TownBuilding
extends BaseButton
## 마을에 있는 건물 하나의 누르는 곳과 이름, 인원. 건물 그림은 TownArt가 그린다. 누르면 pressed가 나온다. disabled면 까닭(note)을 적는다.

const FONT_SIZE: int = 24
## 아래쪽에 이름과 인원을 적는 높이
const LABEL_HEIGHT: float = 64.0
## 이름이 길면 건물의 양옆으로 이만큼 더 나온다
const TEXT_ROOM: float = 150.0
const PICK_COLOR: Color = Color(1.0, 0.9, 0.55)
const EMPTY_COLOR: Color = Color(0.0, 0.0, 0.0, 0.45)

@export var kind: Buildings.Kind = Buildings.Kind.CASTLE

## 누를 수 없을 때 이름 옆에 적는 까닭
var note: String = "준비 중"
## 아직 짓지 않은 빈터인지
var is_lot: bool = false
## 짓는 중인지
var is_site: bool = false
## 가 볼 일이 있다고 느낌표를 띄울지
var is_calling: bool = false
## 묘지의 이름 옆에 적는 죽은 수
var graves: int = 0
var _count: int = 0
## 배정할 수 있는 사람 수. 0이면 인원을 그리지 않는다
var _room: int = 0


func _ready() -> void:
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


## body: 건물 그림이 놓이는 네모. 이름은 그 아래에 적는다
func stand(body: Rect2) -> void:
	position = body.position
	size = body.size + Vector2(0.0, LABEL_HEIGHT)


func show_workers(count: int, room: int) -> void:
	_count = count
	_room = room
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	queue_redraw()


func _draw() -> void:
	var body: Rect2 = Rect2(Vector2.ZERO, size - Vector2(0.0, LABEL_HEIGHT))
	var is_lit: bool = is_hovered() and not disabled
	if is_lot and not is_site:
		# 주택 위에 더하기 표시와 이름만 띄운다
		if not disabled:
			var middle: Vector2 = body.get_center()
			draw_circle(middle, 22.0, Color(0.0, 0.0, 0.0, 0.7))
			draw_rect(Rect2(middle - Vector2(14.0, 3.0), Vector2(28.0, 6.0)), Color.WHITE if is_lit else PICK_COLOR)
			draw_rect(Rect2(middle - Vector2(3.0, 14.0), Vector2(6.0, 28.0)), Color.WHITE if is_lit else PICK_COLOR)
		_draw_text(Buildings.NAMES[kind] + (" (%s)" % note if disabled else ""), is_lit)
		return
	if kind == Buildings.Kind.GRAVE:
		_draw_text("%s (%d명)" % [Buildings.NAMES[kind], graves] if graves > 0 else Buildings.NAMES[kind], is_lit)
		return
	_draw_text(Buildings.NAMES[kind] + (" (%s)" % note if disabled else ""), is_lit)
	if is_calling:
		var mark: Vector2 = Vector2(body.size.x, 20.0)
		draw_circle(mark, 20.0, Color.BLACK)
		draw_circle(mark, 18.0, PICK_COLOR)
		draw_string(get_theme_default_font(), mark + Vector2(-20.0, 9.0), "!", HORIZONTAL_ALIGNMENT_CENTER, 40.0, FONT_SIZE, Color.BLACK)
	for i: int in _room:
		var at: Vector2 = Vector2(size.x / 2.0 + (i - (_room - 1) / 2.0) * 24.0, size.y - 14.0)
		draw_circle(at, 9.0, PICK_COLOR if i < _count else EMPTY_COLOR)
		draw_arc(at, 9.0, 0.0, TAU, 20, Color.BLACK, 2.0)


func _draw_text(text: String, is_lit: bool) -> void:
	var font: Font = get_theme_default_font()
	var at: Vector2 = Vector2(-TEXT_ROOM, size.y - LABEL_HEIGHT + 30.0)
	var color: Color = Color(0.78, 0.78, 0.78) if disabled else (PICK_COLOR if is_lit else Color.WHITE)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, size.x + TEXT_ROOM * 2.0, FONT_SIZE, 6, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, size.x + TEXT_ROOM * 2.0, FONT_SIZE, color)
