class_name TownHud
extends Control
## 마을 위에 얹는 할 일과 이벤트의 바퀴, 날짜, 진행 중인 일, 재화. 마을 그림과 따로 두어 town.tscn을 고치지 않는다. 규칙은 docs/town-ui.md

## 그 자리에서 창을 열겠다고 했다
signal opened(kind: TownTodo.Kind)
## 할 일이 더 없어서 하루를 보낸다
signal ended
## 이 이벤트를 읽겠다고 했다
signal event_opened(news: TownNews)

## 할 일이 있는 건물. 정찰은 건물이 없어서 성문으로 간다
const PLACES: Dictionary[TownTodo.Kind, Buildings.Kind] = {
	TownTodo.Kind.INN: Buildings.Kind.INN,
	TownTodo.Kind.TRAINING: Buildings.Kind.TRAINING,
	TownTodo.Kind.FORGE: Buildings.Kind.FORGE, TownTodo.Kind.BUILDER: Buildings.Kind.BUILDER,
}
const OPEN_TEXTS: Dictionary[TownTodo.Kind, String] = {
	TownTodo.Kind.INN: "여관 열기",
	TownTodo.Kind.TRAINING: "훈련소 열기", TownTodo.Kind.SCOUT: "정찰 보내기",
	TownTodo.Kind.FORGE: "대장간 열기", TownTodo.Kind.BUILDER: "건설소 열기",
}


## 건물 보기에서 바퀴가 비켜나는 시간(초)과, 비켜난 바퀴의 양옆에 적어도 남길 틈(px)
@export var slide_time: float = 0.25
@export var wheel_gap: float = 16.0

@export_group("화면")
@export var town: Town
@export var wheel: TodoWheel
@export var day_tag: DayTag
## 화면이 옮겨 간 곳에 떠서 그 창을 여는 버튼
@export var open_button: Button
@export var jobs: TownJobs
@export var resources: ResourceBar
## 건물을 들고 있는 동안 되돌리는 법을 알려준다
@export var hint_label: Label
## 건물 보기에서 지은 건물을 늘어놓는 아래쪽의 바
@export var bar: Control
@export var bar_cards: BoxContainer
## 카드가 자리보다 많으면 슬라이드 바로 옆으로 넘긴다
@export var bar_slider: ScrollContainer
## 1과 2로 볼 수 있는 것을 알려준다
@export var view_label: Label

var todo: TownTodo = TownTodo.new()
var _notes: Dictionary[TownTodo.Kind, String] = {}
## 오늘 온 이벤트. 번호는 TownTodo.EVENT부터이고, 읽은 것도 하루가 끝날 때까지 남는다
var _news: Dictionary[int, TownNews] = {}
## 지금 보러 간 일. 없으면 -1
var _visiting: int = -1
var _state: RunState
var _soldiers: int = 0
var _slide: Tween


func _ready() -> void:
	wheel.center.pressed.connect(_on_main_pressed)
	wheel.picked.connect(_on_picked)
	open_button.pressed.connect(_on_open_pressed)
	open_button.hide()
	hint_label.hide()
	town.visibility_changed.connect(_show_view.bind(Town.View.PLAIN))
	_show_view(Town.View.PLAIN)
	town.carrying_changed.connect(_on_carrying_changed)
	jobs.job_pressed.connect(func(job: DayJob) -> void: _look_at(_spot_of_job(job)))
	jobs.training_pressed.connect(func() -> void: _look_at(town.middle_of(Buildings.Kind.TRAINING)))


## 진행 중인 일과 재화를 다시 보여준다. soldiers에는 정예와 기술자도 든다.
func show_state(state: RunState, soldiers: int) -> void:
	if _state != state:
		if _state != null:
			_state.village.changed.disconnect(_show_goods)
		_state = state
		_state.village.changed.connect(_show_goods)
	_soldiers = soldiers
	_fill_bar()
	if bar.visible:
		_slide_wheel()
	day_tag.show_day(state.day, state.days_left())
	jobs.show_jobs(state)
	_show_goods()


func _show_goods() -> void:
	resources.show_state(_state, _soldiers)


## notes: 지금 할 수 있는 일과 그 설명, news: 아직 읽지 않은 이벤트
func show_day(notes: Dictionary[TownTodo.Kind, String], news: Array[TownNews]) -> void:
	_notes = notes
	var ready_now: Array[int] = []
	ready_now.assign(notes.keys())
	for one: TownNews in news:
		ready_now.append(_number_of(one))
	todo.update(ready_now)
	if _visiting not in ready_now:
		leave()
	_refresh()


## 오늘 이미 온 이벤트면 그 번호를, 처음이면 새 번호를 준다.
func _number_of(one: TownNews) -> int:
	for number: int in _news:
		if _news[number].source == one.source:
			return number
	var fresh: int = TownTodo.EVENT + _news.size()
	_news[fresh] = one
	return fresh


## 어제의 것을 걷는다. 이어서 show_day()가 새로 놓는다.
func new_day() -> void:
	todo.new_day()
	wheel.clear()
	_news.clear()
	leave()


## 건물을 들고 있는 동안에는 마을을 가리지 않고, 다른 창도 열리지 않게 버튼을 치운다.
func _on_carrying_changed(is_carrying: bool) -> void:
	leave()
	if is_carrying:
		_show_view(Town.View.PLAIN)
	for button: Control in [wheel, jobs, view_label]:
		button.visible = not is_carrying
	hint_label.visible = is_carrying


## 보러 간 곳의 여는 버튼을 치운다.
func leave() -> void:
	_visiting = -1
	open_button.hide()


func _refresh() -> void:
	wheel.show_todo(todo, _notes, _news)


## 보기를 바꾼다. 하나를 켜면 다른 하나는 꺼진다.
func _show_view(view: Town.View) -> void:
	town.view = view
	bar.visible = view == Town.View.BUILDINGS
	view_label.visible = not bar.visible
	_fill_bar()
	_slide_wheel()
	if view == Town.View.FIELDS:
		town.go_to_fields()


## 건물 카드가 뜨면 할 일 바퀴가 밀려나듯 오른쪽으로 비켜나고, 꺼지면 가운데로 돌아온다.
## 비켜난 자리는 카드가 꽉 찼을 때의 끝과 화면 오른쪽 끝의 한가운데다. 카드가 적어도 같은 자리에 선다.
func _slide_wheel() -> void:
	var middle: float = size.x / 2.0
	var goal: float = 0.0
	if bar.visible:
		goal = (bar.position.x + _bar_width(_most_cards()) + size.x) / 2.0 - middle
	if _slide != null:
		_slide.kill()
	_slide = create_tween()
	_slide.tween_method(_put_wheel, wheel.offset_left + wheel.size.x / 2.0, goal, slide_time if is_visible_in_tree() else 0.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


## 화면 가운데에서 오른쪽으로 shift만큼 떨어진 곳에 둔다. 도트가 어긋나지 않게 짝수 자리에만 놓는다.
func _put_wheel(shift: float) -> void:
	var at: float = roundf(shift / TodoWheel.DOT) * TodoWheel.DOT
	var half: float = wheel.size.x / 2.0
	wheel.offset_left = at - half
	wheel.offset_right = at + half


## 다 지은 건물만 나온다.
func _fill_bar() -> void:
	if not bar.visible or _state == null:
		return
	for old: Node in bar_cards.get_children():
		bar_cards.remove_child(old)
		old.queue_free()
	for kind: Buildings.Kind in _state.buildings.built:
		var card: BuildingCard = BuildingCard.new(kind)
		card.pressed.connect(func() -> void: _look_at(town.middle_of(kind)))
		bar_cards.add_child(card)
	_fit_bar()


## 비켜난 바퀴가 화면 안에 다 들어가고 남는 폭에 카드를 몇 장 보일지 정한다. 반쯤 잘린 카드는 없다.
func _fit_bar() -> void:
	var count: int = bar_cards.get_child_count()
	var most: int = _most_cards()
	bar_slider.custom_minimum_size.x = _bar_width(clampi(count, 1, most)) - bar.get_theme_stylebox(&"panel").get_minimum_size().x
	bar_slider.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS if count > most else ScrollContainer.SCROLL_MODE_DISABLED
	bar.reset_size()


## 한 번에 보일 수 있는 카드의 수
func _most_cards() -> int:
	var room: float = size.x - wheel.reach() * 2.0 - wheel_gap * 2.0 - bar.position.x - _bar_width(0)
	return maxi(floori(room / (_bar_width(1) - _bar_width(0))), 1)


## 카드를 count장 보일 때 바의 폭
func _bar_width(count: int) -> float:
	var gap: float = bar_cards.get_theme_constant(&"separation")
	return bar.get_theme_stylebox(&"panel").get_minimum_size().x + count * (BuildingCard.CARD_SIZE.x + gap) - gap


## 단축키: 스페이스바는 가운데 두루마리를 누른 것과 같고, 1은 건물 보기, 2는 밭 보기, Esc는 보기 끄기.
## 다른 버튼에 초점이 있어도 이것이 먼저다. 창이 떠 있거나 건물을 들고 있으면 듣지 않는다.
func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or town.is_still or hint_label.visible or not is_visible_in_tree():
		return
	var action: Callable
	match key.keycode:
		KEY_SPACE when wheel.visible:
			action = _on_main_pressed
		KEY_1, KEY_KP_1:
			action = _toggle_view.bind(Town.View.BUILDINGS)
		KEY_2, KEY_KP_2:
			action = _toggle_view.bind(Town.View.FIELDS)
		KEY_ESCAPE when town.view != Town.View.PLAIN:
			action = _show_view.bind(Town.View.PLAIN)
		_:
			return
	get_viewport().set_input_as_handled()
	# 꾹 누르고 있으면 같은 입력이 이어서 온다
	if not key.echo:
		action.call()


func _toggle_view(view: Town.View) -> void:
	_show_view(Town.View.PLAIN if town.view == view else view)


func _on_picked(kind: int) -> void:
	todo.pick(kind)
	_refresh()


func _on_main_pressed() -> void:
	wheel.skip()
	var kind: int = todo.current()
	if kind == TownTodo.END:
		leave()
		ended.emit()
	elif todo.is_done(kind):
		# 끝낸 일을 가운데에 두고 눌렀으면 다음 할 일로 넘어간다
		todo.pass_by(kind)
		_refresh()
	else:
		_visit(kind)


func _visit(kind: int) -> void:
	_visiting = kind
	todo.pass_by(kind)
	town.go_to(_spot_of(kind))
	open_button.text = OPEN_TEXTS[kind] if kind in OPEN_TEXTS else "상인 만나기" if _news[kind].source is Peddler else "서류 읽기"
	open_button.reset_size()
	open_button.show()
	_refresh()


func _on_open_pressed() -> void:
	var kind: int = _visiting
	leave()
	wheel.open(kind)
	if kind in _news:
		event_opened.emit(_news[kind])
	else:
		opened.emit(kind)


## 할 일을 보러 간 것이 아니므로 여는 버튼은 치운다.
func _look_at(spot: Vector2) -> void:
	leave()
	town.go_to(spot)


func _spot_of_job(job: DayJob) -> Vector2:
	match job.kind:
		DayJob.Kind.BUILD:
			return town.middle_of(job.place if job.place >= 0 else Buildings.Kind.BUILDER)
		DayJob.Kind.REPAIR:
			return TownWall.middle_of(job.place) if job.place >= 0 else town.middle_of(Buildings.Kind.BUILDER)
		DayJob.Kind.SCOUT:
			return _spot_of(TownTodo.Kind.SCOUT)
		DayJob.Kind.STRANGER:
			# 가둔 사람은 본성 지하에 있다
			return TownWall.middle_of(job.place) if job.place >= 0 else town.castle.get_rect().get_center()
	return town.middle_of(Buildings.Kind.FORGE)


func _spot_of(kind: int) -> Vector2:
	# 서류와 상인은 본성에 있다
	if kind >= TownTodo.EVENT:
		return town.middle_of(Buildings.Kind.CASTLE)
	return town.middle_of(PLACES[kind]) if kind in PLACES else TownWall.front_rect().get_center()


## 여는 버튼은 화면이 움직여도 그 건물의 한가운데에 붙어 있다.
func _process(_delta: float) -> void:
	wheel.is_waiting = town.is_still
	if open_button.visible:
		open_button.position = (town.on_screen(_spot_of(_visiting)) - open_button.size / 2.0).clamp(Vector2.ZERO, size - open_button.size)
