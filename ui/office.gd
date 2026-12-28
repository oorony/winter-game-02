class_name Office
extends Control
## 집무실: 변경백이 내려다본 책상. 물건을 누르면 신호를 보낼 뿐, 하루나 자원은 모른다.

## 촛불을 껐다. 하루를 마무리한다
signal day_ended
## 하루를 끝내기 전에 물어볼 것이 있는데 촛불을 눌렀다. 그래도 끝내려면 end_day()를 부른다
signal end_asked
signal papers_opened
signal map_opened
signal compass_opened
signal chess_opened
signal pen_opened
signal book_opened

## 촛불을 끄고 다음 날이 밝기까지 어두운 시간 (초)
@export var night_time: float = 0.6
## 마을에서 하루를 보내면, 켜진 촛불과 꺼진 촛불을 이만큼씩 보여준 뒤 어두워진다 (초)
@export var candle_time: float = 0.35
@export var desk_color: Color = Color("5a3d26")
@export var desk_line_color: Color = Color("4a311e")

@export_group("화면")
@export var candle: DeskItem
@export var papers: DeskItem
@export var map: DeskItem
@export var compass: DeskItem
@export var chess: DeskItem
@export var pen: DeskItem
@export var book: DeskItem
@export var day_label: Label
@export var jobs_label: Label
@export var night: ColorRect

## 켜져 있으면 촛불을 눌러도 바로 끝내지 않고 end_asked를 보낸다
var asks_first: bool = false


func _ready() -> void:
	candle.pressed.connect(_on_candle_pressed)
	papers.pressed.connect(papers_opened.emit)
	map.pressed.connect(map_opened.emit)
	compass.pressed.connect(compass_opened.emit)
	chess.pressed.connect(chess_opened.emit)
	pen.pressed.connect(pen_opened.emit)
	book.pressed.connect(book_opened.emit)
	resized.connect(queue_redraw)
	# 만들어진 기능만 set_ready(true)로 연다
	for item: DeskItem in [papers, map, compass, chess, pen, book]:
		item.set_ready(false)
	# 이 씬만 따로 열었을 때 볼 예시
	if get_tree().current_scene == self:
		show_day(1, 7, [])


## 오늘이 며칠째이고 하고 있는 일이 무엇인지 보여준다. note는 그 아래에 한 줄 더 적을 말
func show_day(day: int, days_left: int, jobs: Array[DayJob], note: String = "") -> void:
	day_label.text = "%d일째  (웨이브까지 %d일)" % [day, days_left]
	var lines: PackedStringArray = []
	for job: DayJob in jobs:
		lines.append("%s: %d일 남음" % [job.title, job.days_left])
	jobs_label.text = "하고 있는 일 없음" if lines.is_empty() else "\n".join(lines)
	if not note.is_empty():
		jobs_label.text += "\n" + note


func _on_candle_pressed() -> void:
	if asks_first and not night.visible:
		end_asked.emit()
	else:
		end_day()


## 어두워졌을 때 하루를 넘기고 다시 밝힌다. 그동안 night가 화면을 덮어 다른 물건을 누를 수 없다.
## shows_candle: 촛불이 꺼지는 것을 잠깐 보여줄지. 촛불을 직접 끄지 않고 마을에서 하루를 보낼 때 쓴다
func end_day(shows_candle: bool = false) -> void:
	if night.visible:
		return
	night.show()
	night.color.a = 0.0
	var tween: Tween = create_tween()
	if shows_candle:
		tween.tween_interval(candle_time)
	tween.tween_callback(candle.set.bind(&"is_out", true))
	if shows_candle:
		tween.tween_interval(candle_time)
	tween.tween_property(night, ^"color:a", 1.0, night_time / 2.0)
	tween.tween_callback(day_ended.emit)
	tween.tween_callback(candle.set.bind(&"is_out", false))
	tween.tween_property(night, ^"color:a", 0.0, night_time / 2.0)
	tween.tween_callback(night.hide)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), desk_color)
	var step: float = 120.0
	var y: float = step
	while y < size.y:
		draw_line(Vector2(0.0, y), Vector2(size.x, y), desk_line_color, 3.0)
		y += step
