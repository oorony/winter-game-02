class_name DeskItem
extends BaseButton
## 집무실 책상 위의 물건. 누르면 pressed가 나온다. disabled면 어둡게 그리고 누를 수 없는 까닭을 적는다.
## 그림은 임시로 코드에서 그린다. 에셋이 정해지면 바꾼다.

enum Kind { CANDLE, PAPERS, MAP, COMPASS, CHESS, PEN, BOOK }

const FONT_SIZE: int = 32
## 이름이 물건보다 길 때 쓰는 크기
const SMALL_FONT_SIZE: int = 16
## 아래쪽에 글자를 적는 높이
const LABEL_HEIGHT: float = 40.0
const HOVER_COLOR: Color = Color(1.0, 0.9, 0.55)
const INK: Color = Color("3a2a1c")
const PAPER: Color = Color("e9dcc0")
const BRASS: Color = Color("c79a3f")

@export var kind: Kind = Kind.CANDLE
## 물건 아래에 적는, 누르면 하는 일
@export var action: String = ""

## 오른쪽 위에 빨간 동그라미로 보여줄 수. 0이면 없다
var badge: int = 0:
	set(value):
		badge = value
		queue_redraw()
## 촛불이 꺼졌는지. 하루를 끝낼 때 잠깐 켜진다
var is_out: bool = false:
	set(value):
		is_out = value
		queue_redraw()
var _why_not: String = "준비 중"


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


## why_not: 누를 수 없을 때 이름 옆에 적는 까닭
func set_ready(is_ready: bool, why_not: String = "준비 중") -> void:
	disabled = not is_ready
	_why_not = why_not
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if is_ready else Control.CURSOR_ARROW
	queue_redraw()


func _draw() -> void:
	# 물건은 200 x 200 안에 그리고 크기에 맞춰 늘린다
	var room: Vector2 = size - Vector2(0.0, LABEL_HEIGHT)
	var rate: float = minf(room.x, room.y) / 200.0
	var shade: Color = Color(0.45, 0.45, 0.45) if disabled else Color.WHITE
	draw_set_transform(room / 2.0, 0.0, Vector2.ONE * rate)
	if is_hovered() and not disabled:
		draw_circle(Vector2.ZERO, 98.0, Color(HOVER_COLOR, 0.2))
	match kind:
		Kind.CANDLE:
			_draw_candle(shade)
		Kind.PAPERS:
			_draw_papers(shade)
		Kind.MAP:
			_draw_map(shade)
		Kind.COMPASS:
			_draw_compass(shade)
		Kind.CHESS:
			_draw_chess(shade)
		Kind.PEN:
			_draw_pen(shade)
		Kind.BOOK:
			_draw_book(shade)
	if badge > 0:
		draw_circle(Vector2(72.0, -78.0), 22.0, Color("c23b3b"))
		draw_string(get_theme_default_font(), Vector2(50.0, -68.0), str(badge), HORIZONTAL_ALIGNMENT_CENTER, 44.0, 32)
	draw_set_transform(Vector2.ZERO)
	var text: String = action + (" (%s)" % _why_not if disabled else "")
	var color: Color = Color(1.0, 1.0, 1.0, 0.5) if disabled else (HOVER_COLOR if is_hovered() else Color.WHITE)
	var font: Font = get_theme_default_font()
	var is_long: bool = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x > size.x
	var font_size: int = SMALL_FONT_SIZE if is_long else FONT_SIZE
	draw_string_outline(font, Vector2(0.0, size.y - 12.0), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, 6, Color.BLACK)
	draw_string(font, Vector2(0.0, size.y - 12.0), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, color)


func _draw_candle(shade: Color) -> void:
	draw_circle(Vector2(0.0, 44.0), 52.0, BRASS * shade)
	draw_circle(Vector2(0.0, 44.0), 40.0, BRASS.darkened(0.25) * shade)
	draw_rect(Rect2(-20.0, -20.0, 40.0, 70.0), PAPER * shade)
	draw_line(Vector2(0.0, -20.0), Vector2(0.0, -34.0), INK, 4.0)
	if is_out:
		# 꺼진 심지에서 오르는 연기
		draw_polyline([Vector2(0.0, -38.0), Vector2(8.0, -54.0), Vector2(-4.0, -70.0), Vector2(6.0, -88.0)], Color(1.0, 1.0, 1.0, 0.5), 4.0)
	elif not disabled:
		draw_circle(Vector2(0.0, -50.0), 40.0, Color(1.0, 0.75, 0.3, 0.2))
		draw_colored_polygon([Vector2(0.0, -88.0), Vector2(15.0, -50.0), Vector2(0.0, -30.0), Vector2(-15.0, -50.0)], Color("ffb63d"))
		draw_colored_polygon([Vector2(0.0, -66.0), Vector2(7.0, -46.0), Vector2(0.0, -34.0), Vector2(-7.0, -46.0)], Color("fff1b0"))


func _draw_papers(shade: Color) -> void:
	for i: int in 3:
		var sheet: Rect2 = Rect2(-62.0 + i * 10.0, -78.0 + i * 8.0, 110.0, 146.0)
		draw_rect(sheet, PAPER.darkened(0.16 - i * 0.08) * shade)
		draw_rect(sheet, INK * shade, false, 2.0)
	for i: int in 6:
		draw_line(Vector2(-28.0, -38.0 + i * 18.0), Vector2(54.0 - (i % 3) * 16.0, -38.0 + i * 18.0), INK * shade, 3.0)
	draw_circle(Vector2(46.0, 68.0), 13.0, Color("a83232") * shade)


func _draw_map(shade: Color) -> void:
	var sheet: Rect2 = Rect2(-94.0, -66.0, 188.0, 132.0)
	draw_rect(sheet, PAPER * shade)
	draw_rect(sheet, INK * shade, false, 3.0)
	draw_polyline([Vector2(-94.0, -30.0), Vector2(-40.0, -6.0), Vector2(20.0, -22.0), Vector2(94.0, 12.0)], Color("5b86a8") * shade, 7.0)
	draw_line(Vector2(-78.0, 22.0), Vector2(78.0, 22.0), Color("77716a") * shade, 9.0)
	draw_rect(Rect2(-12.0, 14.0, 24.0, 16.0), Color("6b4526") * shade)
	for spot: Vector2 in [Vector2(-54.0, 42.0), Vector2(-20.0, 46.0), Vector2(40.0, 42.0)]:
		draw_rect(Rect2(spot, Vector2(15.0, 13.0)), Color("a5532f") * shade)


func _draw_compass(shade: Color) -> void:
	draw_circle(Vector2.ZERO, 78.0, BRASS * shade)
	draw_circle(Vector2.ZERO, 64.0, PAPER * shade)
	for i: int in 8:
		var way: Vector2 = Vector2.UP.rotated(TAU / 8.0 * i)
		draw_line(way * (50.0 if i % 2 == 0 else 56.0), way * 62.0, INK * shade, 4.0)
	var tip: Vector2 = Vector2.UP.rotated(0.5)
	var side: Vector2 = tip.orthogonal() * 10.0
	draw_colored_polygon([tip * 48.0, side, -side], Color("a83232") * shade)
	draw_colored_polygon([-tip * 48.0, side, -side], INK * shade)
	draw_circle(Vector2.ZERO, 6.0, BRASS * shade)


func _draw_chess(shade: Color) -> void:
	for i: int in 2:
		var at: Vector2 = Vector2(-36.0 + i * 72.0, 6.0 + i * 20.0)
		var color: Color = (PAPER if i == 0 else Color("6b5a4a")) * shade
		draw_rect(Rect2(at + Vector2(-30.0, 44.0), Vector2(60.0, 14.0)), color)
		draw_colored_polygon([at + Vector2(-12.0, -18.0), at + Vector2(12.0, -18.0), at + Vector2(22.0, 44.0), at + Vector2(-22.0, 44.0)], color)
		draw_circle(at + Vector2(0.0, -34.0), 20.0, color)


## 사람을 적어 둔 펼친 책
func _draw_book(shade: Color) -> void:
	draw_rect(Rect2(-92.0, -60.0, 184.0, 126.0), Color("6b2f2a") * shade)
	for side: int in 2:
		var page: Rect2 = Rect2(-84.0 + side * 86.0, -66.0, 82.0, 122.0)
		draw_rect(page, PAPER.darkened(side * 0.06) * shade)
		draw_rect(page, INK * shade, false, 2.0)
		for i: int in 3:
			var at: Vector2 = page.position + Vector2(18.0, 24.0 + i * 36.0)
			draw_circle(at + Vector2(0.0, -6.0), 7.0, INK * shade)
			draw_rect(Rect2(at + Vector2(-9.0, 2.0), Vector2(18.0, 10.0)), INK * shade)
			draw_line(at + Vector2(18.0, 0.0), at + Vector2(54.0 - i * 6.0, 0.0), INK * shade, 3.0)


## 잉크병에 꽂힌 깃펜
func _draw_pen(shade: Color) -> void:
	draw_colored_polygon([Vector2(8.0, 30.0), Vector2(24.0, -40.0), Vector2(66.0, -92.0), Vector2(62.0, -34.0), Vector2(16.0, 32.0)], PAPER * shade)
	draw_line(Vector2(4.0, 44.0), Vector2(62.0, -84.0), INK * shade, 4.0)
	draw_rect(Rect2(-18.0, 26.0, 40.0, 14.0), INK.lightened(0.2) * shade)
	draw_colored_polygon([Vector2(-44.0, 86.0), Vector2(-40.0, 46.0), Vector2(44.0, 46.0), Vector2(48.0, 86.0)], INK * shade)
