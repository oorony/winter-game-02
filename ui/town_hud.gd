class_name TownHud
extends Control
## 마을 위에 얹는 할 일 버튼, 이벤트 아이콘, 진행 중인 일, 재화. 마을 그림과 따로 두어 town.tscn을 고치지 않는다. 규칙은 docs/town-ui.md

## 그 자리에서 창을 열겠다고 했다
signal opened(kind: TownTodo.Kind)
## 할 일이 더 없어서 하루를 보낸다
signal ended
## index번째 이벤트 아이콘을 눌렀다
signal event_opened(index: int)

const LOOKS: Dictionary[TownTodo.Kind, TownIcon.Look] = {
	TownTodo.Kind.INN: TownIcon.Look.INN,
	TownTodo.Kind.TRAINING: TownIcon.Look.TRAINING, TownTodo.Kind.PAPERS: TownIcon.Look.PAPERS, TownTodo.Kind.SCOUT: TownIcon.Look.SCOUT,
	TownTodo.Kind.FORGE: TownIcon.Look.FORGE, TownTodo.Kind.BUILDER: TownIcon.Look.BUILDER,
}
## 할 일이 있는 건물. 정찰은 건물이 없어서 성문으로 간다
const PLACES: Dictionary[TownTodo.Kind, Buildings.Kind] = {
	TownTodo.Kind.INN: Buildings.Kind.INN,
	TownTodo.Kind.TRAINING: Buildings.Kind.TRAINING, TownTodo.Kind.PAPERS: Buildings.Kind.CASTLE,
	TownTodo.Kind.FORGE: Buildings.Kind.FORGE, TownTodo.Kind.BUILDER: Buildings.Kind.BUILDER,
}
const OPEN_TEXTS: Dictionary[TownTodo.Kind, String] = {
	TownTodo.Kind.INN: "여관 열기",
	TownTodo.Kind.TRAINING: "훈련소 열기", TownTodo.Kind.PAPERS: "서류 읽기", TownTodo.Kind.SCOUT: "정찰 보내기",
	TownTodo.Kind.FORGE: "대장간 열기", TownTodo.Kind.BUILDER: "건설소 열기",
}

@export var passed_width: float = 52.0
@export var event_width: float = 60.0

@export_group("화면")
@export var town: Town
@export var main_button: TownIcon
## 버튼에 뜬 일의 짧은 설명. 예: "훈련 자리 4개"
@export var note_label: Label
## 스페이스바로도 누를 수 있다고 알려준다
@export var key_label: Label
@export var passed_box: Container
@export var events_box: Container
## 화면이 옮겨 간 곳에 떠서 그 창을 여는 버튼
@export var open_button: Button
@export var jobs: TownJobs
@export var resources: ResourceBar
## 건물을 들고 있는 동안 되돌리는 법을 알려준다
@export var hint_label: Label
## 건물 보기에서 지은 건물을 늘어놓는 아래쪽의 바
@export var bar: Control
@export var bar_cards: Container
## 1과 2로 볼 수 있는 것을 알려준다
@export var view_label: Label

var todo: TownTodo = TownTodo.new()
var _notes: Dictionary[TownTodo.Kind, String] = {}
## 지금 보러 간 일. 없으면 -1
var _visiting: int = -1
var _state: RunState
var _soldiers: int = 0


func _ready() -> void:
	main_button.pressed.connect(_on_main_pressed)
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
	jobs.show_jobs(state)
	_show_goods()


func _show_goods() -> void:
	resources.show_state(_state, _soldiers)


## notes: 지금 할 수 있는 일과 그 설명, events: 읽지 않은 이벤트의 그림
func show_day(notes: Dictionary[TownTodo.Kind, String], events: Array[TownIcon.Look]) -> void:
	_notes = notes
	todo.update(notes.keys())
	for old: Node in events_box.get_children():
		events_box.remove_child(old)
		old.queue_free()
	for i: int in events.size():
		var icon: TownIcon = TownIcon.small(events[i], event_width)
		icon.pressed.connect(event_opened.emit.bind(i))
		events_box.add_child(icon)
	if _visiting not in notes:
		leave()
	_refresh()


func new_day() -> void:
	todo.new_day()
	leave()
	_refresh()


## 건물을 들고 있는 동안에는 마을을 가리지 않고, 다른 창도 열리지 않게 버튼을 치운다.
func _on_carrying_changed(is_carrying: bool) -> void:
	leave()
	if is_carrying:
		_show_view(Town.View.PLAIN)
	for button: Control in [main_button, note_label, key_label, passed_box, events_box, jobs, view_label]:
		button.visible = not is_carrying
	hint_label.visible = is_carrying


## 보러 간 곳의 여는 버튼을 치운다.
func leave() -> void:
	_visiting = -1
	open_button.hide()


func _refresh() -> void:
	var kind: int = todo.current()
	main_button.look = TownIcon.Look.END if kind < 0 else LOOKS[kind]
	note_label.text = "" if kind < 0 else _notes[kind]
	for old: Node in passed_box.get_children():
		passed_box.remove_child(old)
		old.queue_free()
	for passed: TownTodo.Kind in todo.left_behind():
		var icon: TownIcon = TownIcon.small(LOOKS[passed], passed_width)
		icon.pressed.connect(_visit.bind(passed))
		passed_box.add_child(icon)


## 보기를 바꾼다. 하나를 켜면 다른 하나는 꺼진다.
func _show_view(view: Town.View) -> void:
	town.view = view
	bar.visible = view == Town.View.BUILDINGS
	# 바가 뜬 동안에는 그 자리의 작은 아이콘을 치운다
	passed_box.visible = not bar.visible
	view_label.visible = not bar.visible
	_fill_bar()
	if view == Town.View.FIELDS:
		town.go_to_fields()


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


## 단축키: 스페이스바는 할 일 버튼을 누른 것과 같고, 1은 건물 보기, 2는 밭 보기, Esc는 보기 끄기.
## 다른 버튼에 초점이 있어도 이것이 먼저다. 창이 떠 있거나 건물을 들고 있으면 듣지 않는다.
func _input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or town.is_still or not main_button.is_visible_in_tree():
		return
	var action: Callable
	match key.keycode:
		KEY_SPACE:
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


func _on_main_pressed() -> void:
	var kind: int = todo.current()
	if kind < 0:
		leave()
		ended.emit()
	else:
		_visit(kind)


func _visit(kind: TownTodo.Kind) -> void:
	_visiting = kind
	todo.pass_by(kind)
	town.go_to(_spot_of(kind))
	open_button.text = OPEN_TEXTS[kind]
	open_button.reset_size()
	open_button.show()
	_refresh()


func _on_open_pressed() -> void:
	var kind: int = _visiting
	leave()
	opened.emit(kind)


## 할 일 버튼으로 보러 간 것이 아니므로 여는 버튼은 치운다.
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


func _spot_of(kind: TownTodo.Kind) -> Vector2:
	return town.middle_of(PLACES[kind]) if kind in PLACES else TownWall.front_rect().get_center()


## 여는 버튼은 화면이 움직여도 그 건물의 한가운데에 붙어 있다.
func _process(_delta: float) -> void:
	if open_button.visible:
		open_button.position = (town.on_screen(_spot_of(_visiting)) - open_button.size / 2.0).clamp(Vector2.ZERO, size - open_button.size)
