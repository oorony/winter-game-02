class_name Archive
extends PanelContainer
## 지난 서류 책: 이번 판에 읽었거나 지나간 이벤트와 정찰 보고를 하루에 한 쪽씩 보여준다.
## 열면 오늘이 보이고, 왼쪽으로 넘기면 이전 날, 오른쪽으로 넘기면 다시 이후 날이다. 서류가 없던 날은 건너뛴다.

signal closed

const TITLE_COLOR: Color = Color(1.0, 0.85, 0.4)

@export var date_label: Label
@export var older_button: Button
@export var newer_button: Button
@export var scroll: ScrollContainer
@export var list: Container
@export var close_button: Button

var _letters: Array[Letter] = []
## 쪽마다의 날짜. 마지막은 언제나 오늘이다
var _dates: Array[String] = []
var _page: int = 0


func _ready() -> void:
	close_button.pressed.connect(closed.emit)
	older_button.pressed.connect(func() -> void: _turn(_page - 1))
	newer_button.pressed.connect(func() -> void: _turn(_page + 1))


## letters: 먼저 온 것이 앞에 있는 지난 서류. today: 오늘 날짜 (RunState.date())
func open(letters: Array[Letter], today: String) -> void:
	_letters = letters
	_dates.clear()
	for letter: Letter in letters:
		if letter.date not in _dates:
			_dates.append(letter.date)
	if today not in _dates:
		_dates.append(today)
	_turn(_dates.size() - 1)
	show()


func _turn(page: int) -> void:
	_page = clampi(page, 0, _dates.size() - 1)
	for child: Node in list.get_children():
		list.remove_child(child)
		child.queue_free()
	date_label.text = _dates[_page]
	older_button.disabled = _page == 0
	newer_button.disabled = _page == _dates.size() - 1
	for letter: Letter in _letters:
		if letter.date == _dates[_page]:
			_add_line(letter.title, TITLE_COLOR)
			_add_line(letter.text + "\n", Color.WHITE)
	if list.get_child_count() == 0:
		_add_line("오늘은 아직 읽은 서류가 없습니다", Color(0.7, 0.7, 0.7))
	scroll.scroll_vertical = 0


func _add_line(text: String, color: Color) -> void:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", 22)
	label.add_theme_color_override(&"font_color", color)
	list.add_child(label)
