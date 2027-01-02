class_name BookArt
## 책처럼 생긴 창을 그리는 규칙. 나무 틀, 쇠 장식, 눌린 칸, 튀어나온 단추, 막대, 글자를 여기서만 그린다.
## 도트 한 칸이 화면 2픽셀이라 자리와 크기는 모두 짝수다. 빛은 왼쪽 위에서 온다 (docs/art.md)

const INK: Color = Color("130c12")
const WOOD_DEEP: Color = Color("2c1b1e")
const WOOD_DARK: Color = Color("633d2e")
const WOOD: Color = Color("84563a")
const WOOD_LIGHT: Color = Color("9a6a40")
const PAGE: Color = Color("322628")
const PAGE_LIGHT: Color = Color("3c2e2e")
const PAGE_EDGE: Color = Color("483a3a")
const DEEP: Color = Color("211416")
const DEEP_EDGE: Color = Color("543e38")
const SLOT: Color = Color("54474a")
const GOLD_DARK: Color = Color("967238")
const GOLD: Color = Color("bb954c")
const GOLD_LIGHT: Color = Color("d8b768")
const SHINE: Color = Color("ffe88c")
const WORD: Color = Color("cec0aa")
const DIM: Color = Color("8b7b6d")
const PAPER: Color = Color("faf0de")
const RED: Color = Color("d65c4a")
const GREEN: Color = Color("7ea848")

const BIG: int = 32
const SMALL: int = 16
## 글자의 위에서 밑줄까지
const BIG_BASE: float = 26.0
const SMALL_BASE: float = 14.0
## 긴 글의 줄 사이까지 더한 한 줄의 높이
const LINE: float = 20.0

const DIGITS: Texture2D = preload("res://assets/art/ui/digits.png")
## digits.png에 있는 글자의 순서와 글자마다의 폭 (도트). 한 칸은 6x9다
const DIGIT_ORDER: String = "0123456789+-%."
const DIGIT_WIDTHS: Array[int] = [5, 3, 5, 5, 5, 5, 5, 5, 5, 5, 5, 4, 5, 1]
const DIGIT_CELL: Vector2 = Vector2(6.0, 9.0)


static func rect(canvas: CanvasItem, x: float, y: float, width: float, height: float, color: Color) -> void:
	canvas.draw_rect(Rect2(x, y, width, height).abs(), color)


## at: 글자의 왼쪽 위. 큰 글자에만 그림자가 있다. width를 주면 그 안에서 정렬한다
static func text(canvas: Control, words: String, at: Vector2, color: Color, font_size: int = BIG, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	var font: Font = canvas.get_theme_default_font()
	# 글꼴의 위쪽 여백을 빼고 글자의 몸이 at에서 시작하게 한다
	var base: Vector2 = at + Vector2(0.0, BIG_BASE if font_size >= BIG else SMALL_BASE)
	if font_size >= BIG:
		canvas.draw_string(font, base + Vector2.ONE * Town.DOT, words, align, width, font_size, INK)
	canvas.draw_string(font, base, words, align, width, font_size, color)


static func width_of(canvas: Control, words: String, font_size: int = BIG) -> float:
	return canvas.get_theme_default_font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## 낱말 가운데에서 끊지 않고 width 안에 들어가게 줄을 나눈다. 작은 글자에 쓴다
static func wrap(canvas: Control, words: String, width: float) -> PackedStringArray:
	var lines: PackedStringArray = []
	for paragraph: String in words.split("\n"):
		var line: String = ""
		for word: String in paragraph.split(" ", false):
			var longer: String = word if line.is_empty() else line + " " + word
			if not line.is_empty() and width_of(canvas, longer, SMALL) > width:
				lines.append(line)
				longer = word
			line = longer
		lines.append(line)
	return lines


## 글꼴에 없는 18픽셀 높이의 숫자. right: 오른쪽 끝
static func digits(canvas: CanvasItem, words: String, right: float, y: float, color: Color) -> void:
	var left: float = right + Town.DOT
	for letter: String in words:
		left -= (DIGIT_WIDTHS[DIGIT_ORDER.find(letter)] + 1) * Town.DOT
	for letter: String in words:
		var index: int = DIGIT_ORDER.find(letter)
		var from: Rect2 = Rect2(Vector2(index * DIGIT_CELL.x, 0.0), DIGIT_CELL)
		canvas.draw_texture_rect_region(DIGITS, Rect2(Vector2(left, y) + Vector2.ONE * Town.DOT, DIGIT_CELL * Town.DOT), from, INK)
		canvas.draw_texture_rect_region(DIGITS, Rect2(Vector2(left, y), DIGIT_CELL * Town.DOT), from, color)
		left += (DIGIT_WIDTHS[index] + 1) * Town.DOT


static func picture(canvas: CanvasItem, art: Texture2D, at: Vector2) -> void:
	canvas.draw_texture_rect(art, Rect2(at, art.get_size() * Town.DOT), false)


## 눌려 들어간 칸
static func well(canvas: CanvasItem, box: Rect2, fill: Color = DEEP) -> void:
	_notched(canvas, box)
	canvas.draw_rect(box.grow(-2.0), fill)
	rect(canvas, box.position.x + 2.0, box.end.y - 4.0, box.size.x - 4.0, 2.0, DEEP_EDGE)


## 튀어나온 단추
static func plate(canvas: CanvasItem, box: Rect2, dark: Color = WOOD_DARK, middle: Color = WOOD, light: Color = WOOD_LIGHT) -> void:
	var inside: Rect2 = box.grow(-2.0)
	_notched(canvas, box)
	canvas.draw_rect(inside, middle)
	rect(canvas, inside.position.x, inside.position.y, inside.size.x, 2.0, light)
	rect(canvas, inside.position.x, inside.position.y, 2.0, inside.size.y, light)
	rect(canvas, inside.position.x, inside.end.y - 4.0, inside.size.x, 4.0, dark)
	rect(canvas, inside.end.x - 2.0, inside.position.y + 2.0, 2.0, inside.size.y - 2.0, dark)


## 모서리의 도트 한 칸씩을 뺀 검은 바탕
static func _notched(canvas: CanvasItem, box: Rect2) -> void:
	canvas.draw_rect(box.grow_individual(-2.0, 0.0, -2.0, 0.0), INK)
	canvas.draw_rect(box.grow_individual(0.0, -2.0, 0.0, -2.0), INK)


## rate: 0~1
static func bar(canvas: CanvasItem, box: Rect2, rate: float, color: Color) -> void:
	canvas.draw_rect(box, INK)
	var inside: Rect2 = box.grow(-2.0)
	canvas.draw_rect(inside, DEEP)
	inside.size.x = snappedf(inside.size.x * clampf(rate, 0.0, 1.0), Town.DOT)
	canvas.draw_rect(inside, color)
	rect(canvas, inside.position.x, inside.position.y, inside.size.x, 2.0, color.lerp(Color.WHITE, 0.35))
	if box.size.y > 10.0:
		rect(canvas, inside.position.x, inside.end.y - 2.0, inside.size.x, 2.0, color.darkened(0.3))


## 초상화를 네 면 모두 감싸는 테두리
static func ring(canvas: CanvasItem, box: Rect2, color: Color) -> void:
	var light: Color = color.lerp(Color.WHITE, 0.35)
	var dark: Color = color.darkened(0.35)
	canvas.draw_rect(box.grow(-2.0), color, false, 4.0)
	rect(canvas, box.position.x, box.position.y, box.size.x, 2.0, light)
	rect(canvas, box.position.x, box.position.y, 2.0, box.size.y, light)
	rect(canvas, box.position.x, box.end.y - 2.0, box.size.x, 2.0, dark)
	rect(canvas, box.end.x - 2.0, box.position.y, 2.0, box.size.y, dark)


## 체력이 절반 아래면 빨갛다
static func health_color(soldier: Soldier) -> Color:
	return GREEN if soldier.health() >= 50 else RED


## 창 전체의 나무 틀과 제목 줄, 네 모서리의 쇠 장식
static func frame(canvas: CanvasItem, size: Vector2) -> void:
	rect(canvas, -2.0, -2.0, size.x + 4.0, size.y + 4.0, INK)
	rect(canvas, 0.0, 0.0, size.x, size.y, WOOD_DARK)
	rect(canvas, 0.0, 0.0, size.x, 2.0, WOOD_LIGHT)
	rect(canvas, 0.0, 0.0, 2.0, size.y, WOOD_LIGHT)
	rect(canvas, 2.0, 2.0, size.x - 4.0, 6.0, WOOD)
	rect(canvas, 2.0, 2.0, 6.0, size.y - 4.0, WOOD)
	rect(canvas, 0.0, size.y - 2.0, size.x, 2.0, WOOD_DEEP)
	rect(canvas, size.x - 2.0, 0.0, 2.0, size.y, WOOD_DEEP)
	rect(canvas, 10.0, 10.0, size.x - 20.0, size.y - 20.0, INK)
	rect(canvas, 12.0, 12.0, size.x - 24.0, size.y - 24.0, PAGE)
	rect(canvas, 12.0, 12.0, size.x - 24.0, 54.0, WOOD_DEEP)
	rect(canvas, 12.0, 64.0, size.x - 24.0, 2.0, GOLD_DARK)
	rect(canvas, 12.0, 66.0, size.x - 24.0, 2.0, INK)
	for side: Vector2 in [Vector2(1.0, 1.0), Vector2(-1.0, 1.0), Vector2(1.0, -1.0), Vector2(-1.0, -1.0)]:
		var corner: Vector2 = Vector2(-2.0 if side.x > 0.0 else size.x + 2.0, -2.0 if side.y > 0.0 else size.y + 2.0)
		for piece: Array in [
			[0, 0, 40, 16, INK], [0, 0, 16, 40, INK], [2, 2, 36, 12, GOLD], [2, 2, 12, 36, GOLD], [2, 2, 36, 2, GOLD_LIGHT], [2, 2, 2, 36, GOLD_LIGHT],
			[6, 12, 32, 2, GOLD_DARK], [12, 12, 2, 26, GOLD_DARK], [6, 6, 4, 4, WOOD_DEEP], [30, 6, 4, 4, WOOD_DEEP], [6, 30, 4, 4, WOOD_DEEP],
		]:
			rect(canvas, corner.x + piece[0] * side.x, corner.y + piece[1] * side.y, piece[2] * side.x, piece[3] * side.y, piece[4])
