class_name Journal
extends PanelContainer
## 활동 일지: 이벤트, 정찰 보고, 하루 보고, 막아 낸 웨이브를 한 페이지에 쭉 보여준다. 새것이 위에 있고, 날마다 제목으로 나뉜다.
## 골라야 하는 이벤트는 맨 위에 뜨고, 그 자리에서 단추로 고른다. 고르지 않고 닫으면 책상에 남는다.

## choice: 고른 단추의 번호. 0부터
signal answered(letter: Letter, choice: int)
## 와 있는 떠돌이 상인의 물건을 보겠다고 했다
signal peddler_asked
signal glossary_asked
signal closed

const TEXT_SIZE: int = 32
const ICON_WIDTH: float = 72.0
const TITLE_COLOR: Color = Color(1.0, 0.85, 0.4)
const NEW_COLOR: Color = Color("8fe388")
const SHORT_COLOR: Color = Color("ff8c73")
const EDGE_COLOR: Color = Color(0.78, 0.6, 0.25)
const DATE_COLOR: Color = Color("3b2230")
const BACK_COLORS: Dictionary[Letter.Kind, Color] = {
	Letter.Kind.NEWS: Color("33232f"), Letter.Kind.SCOUT: Color("1f2f38"), Letter.Kind.DAY: Color("302a20"), Letter.Kind.WAVE: Color("3a211d"),
}

@export var scroll: ScrollContainer
@export var list: Container
@export var glossary_button: Button
@export var close_button: Button

var _state: RunState
## 이번에 열면서 처음 보는 것. 닫을 때까지 표시한다
var _fresh: Array[Letter] = []


func _ready() -> void:
	glossary_button.pressed.connect(glossary_asked.emit)
	close_button.pressed.connect(closed.emit)


## 읽기만 하는 서류는 여는 순간 모두 읽은 것이 된다.
func open(state: RunState) -> void:
	_state = state
	state.read_letters()
	_fresh = state.past_letters.filter(func(letter: Letter) -> bool: return not letter.is_read)
	for letter: Letter in _fresh:
		letter.is_read = true
	refresh()
	scroll.scroll_vertical = 0
	show()


## 고른 뒤에 다시 그린다. 보던 자리는 그대로다.
func refresh() -> void:
	for child: Node in list.get_children():
		list.remove_child(child)
		child.queue_free()
	var date: String = ""
	if not _state.letters.is_empty():
		date = _state.date()
		_add_date(date)
	for letter: Letter in _state.letters:
		_add_entry(letter)
	for i: int in range(_state.past_letters.size() - 1, -1, -1):
		var letter: Letter = _state.past_letters[i]
		if letter.date != date:
			date = letter.date
			_add_date(date)
		_add_entry(letter)
	if list.get_child_count() == 0:
		list.add_child(_label("아직 적힌 것이 없습니다", Color(0.7, 0.7, 0.7)))


func _add_date(date: String) -> void:
	var label: Label = _label(date, TITLE_COLOR)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_stylebox_override(&"normal", _box(DATE_COLOR, EDGE_COLOR, 6.0))
	list.add_child(label)


func _add_entry(letter: Letter) -> void:
	var is_waiting: bool = letter in _state.letters
	var entry: PanelContainer = PanelContainer.new()
	entry.mouse_filter = Control.MOUSE_FILTER_PASS
	entry.add_theme_stylebox_override(&"panel", _box(BACK_COLORS[letter.kind], TITLE_COLOR if is_waiting else Color(1.0, 1.0, 1.0, 0.15), 14.0))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 18)
	entry.add_child(row)
	var icon: TownIcon = TownIcon.small(RunFlow.look_of(letter), ICON_WIDTH)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(icon)
	var words: VBoxContainer = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	var head: HBoxContainer = HBoxContainer.new()
	words.add_child(head)
	head.add_child(_label(letter.title, TITLE_COLOR))
	if letter in _fresh:
		var mark: Label = _label("새 소식", NEW_COLOR)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		head.add_child(mark)
	words.add_child(_label(letter.text, Color.WHITE))
	if is_waiting:
		_add_choices(words, letter)
	elif letter.event != null and letter.event.peddler != null and letter.event.peddler == _state.peddler:
		var buttons: HBoxContainer = HBoxContainer.new()
		buttons.add_child(_button("물건 보기", peddler_asked.emit))
		words.add_child(buttons)
	list.add_child(entry)


func _add_choices(words: Container, letter: Letter) -> void:
	var shortage: String = _state.shortage_for(letter)
	if not shortage.is_empty():
		words.add_child(_label(shortage, SHORT_COLOR))
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 16)
	for i: int in letter.choices.size():
		var button: Button = _button(letter.choices[i], answered.emit.bind(letter, i))
		button.disabled = i == 0 and not shortage.is_empty()
		buttons.add_child(button)
	words.add_child(buttons)


func _button(text: String, action: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(220.0, 52.0)
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.add_theme_font_size_override(&"font_size", TEXT_SIZE)
	# 누른 단추는 refresh()에서 지워지므로, 누른 일이 다 끝난 뒤에 부른다
	button.pressed.connect(action, CONNECT_DEFERRED)
	return button


static func _label(text: String, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", TEXT_SIZE)
	label.add_theme_color_override(&"font_color", color)
	return label


static func _box(back: Color, edge: Color, margin: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = back
	box.border_color = edge
	box.set_border_width_all(2)
	box.set_content_margin_all(margin)
	return box
