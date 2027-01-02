class_name TrainingDesk
extends PanelContainer
## 훈련소 창: 아래의 카드를 위의 빈칸에 끌어다 놓거나 누르면 들어가고, 칸을 누르면 빠진다. 훈련이 끝난 농부의 칸을 누르면 병종을 고른다.
## 있는 병사는 병종별로 묶어 보거나 한 명씩 볼 수 있다. 결과는 하루를 끝내면 하루 보고(DayPaper)에 나온다.

## 칸이 바뀌었다. 인구와 금화 표시를 고칠 때 쓴다
signal changed
## 농부가 새 병사가 되었다. 대기 목록에 넣는다
signal graduated(unit: UnitData)
signal closed

const PLACE_SIZE: Vector2 = Vector2(230.0, 190.0)
const SOLDIER_SIZE: Vector2 = Vector2(128.0, 130.0)

@export var money_label: Label
@export var places: Container
@export var group_button: Button
@export var scroll: ScrollContainer
@export var cards: Container
@export var hint_label: Label
@export var close_button: Button
## 훈련이 끝난 농부의 병종을 고르는 작은 창
@export var kind_picker: Control
@export var kind_cards: Container
@export var news_label: Label
@export var kind_close: Button
## 훈련하던 사람을 빼기 전에 잃는 것을 알려주는 작은 창
@export var warning: Control
@export var warning_label: Label
@export var leave_button: Button
@export var stay_button: Button

var _state: RunState
var _units: Array[UnitData] = []
## 묶어 볼 때 펼친 병종. 없으면 null
var _opened: UnitData
## 작은 창이 묻고 있는 칸
var _asked: int = -1


func _ready() -> void:
	group_button.toggled.connect(func(_is_on: bool) -> void: _open_kind(null))
	close_button.pressed.connect(closed.emit)
	kind_close.pressed.connect(kind_picker.hide)
	stay_button.pressed.connect(warning.hide)
	leave_button.pressed.connect(func() -> void:
		warning.hide()
		_take_out(_asked))


## units: 훈련소에 올 수 있는 유닛. 정찰을 나간 유닛은 빼고 준다.
func open(state: RunState, units: Array[UnitData]) -> void:
	_state = state
	_units = units.duplicate()
	kind_picker.hide()
	warning.hide()
	_opened = null
	_units.sort_custom(func(a: UnitData, b: UnitData) -> bool: return _order(a) < _order(b))
	scroll.scroll_vertical = 0
	_refresh()
	show()


## 훈련이 끝난 농부가 있으면 맨 앞의 농부부터 병종을 묻는다.
func ask_ready() -> void:
	var ready_places: Array[int] = _state.training.ready_places()
	if not ready_places.is_empty():
		_ask_kind(ready_places[0])


## 작을수록 앞에 온다: 즐겨찾기, 정예, 레벨이 높은 순서. 누르는 동안 카드가 움직이지 않게 창을 열 때만 정한다.
func _order(unit: UnitData) -> Array:
	var soldier: Soldier = _state.roster.soldier_of(unit)
	return [int(unit not in _state.favorites), int(not unit.is_elite), -(soldier.level if soldier != null else 0), String(unit.id), unit.get_instance_id()]


func _refresh() -> void:
	money_label.text = "금화 %d   농사짓는 사람 %d" % [_state.village.gold, _state.village.farmers()]
	_fill_places()
	_fill_cards()
	hint_label.text = _hint()


func _fill_places() -> void:
	_clear(places)
	var ground: TrainingGround = _state.training
	for i: int in ground.places.size():
		var one: TrainingGround.Trainee = ground.places[i]
		var card: TrainingCard
		if one == null:
			card = TrainingCard.new(null, PLACE_SIZE)
			card.set_drag_forwarding(Callable(), _can_drop.bind(i), _drop.bind(i))
		elif ground.is_ready(i):
			card = TrainingCard.of_farmer(PLACE_SIZE, "병종 고르기")
			card.is_picked = true
			card.pressed.connect(_ask_kind.bind(i), CONNECT_DEFERRED)
		else:
			var left: int = ground.days_left(i)
			if one.soldier == null:
				card = TrainingCard.of_farmer(PLACE_SIZE, "병사까지 %d일" % left)
			else:
				card = TrainingCard.new(one.soldier.unit, PLACE_SIZE, "Lv %d\n레벨업까지 %d일" % [one.soldier.level, left], one.soldier)
			card.can_remove = true
			card.pressed.connect(_ask_leave.bind(i), CONNECT_DEFERRED)
		if one != null:
			card.days_done = one.days
			card.days = one.days + ground.days_left(i)
		places.add_child(card)


func _fill_cards() -> void:
	_clear(cards)
	var ground: TrainingGround = _state.training
	# 훈련하는 유닛은 위의 칸에 보이므로 목록에서 뺀다
	var free: Array[UnitData] = _units.filter(func(unit: UnitData) -> bool: return _state.roster.soldier_of(unit) != null and not ground.has(unit))
	var opened: Array[UnitData] = free.filter(func(unit: UnitData) -> bool: return _opened != null and PlacementBoard.is_same_kind(unit, _opened))
	if not opened.is_empty():
		cards.add_child(_make_back_button())
		for unit: UnitData in opened:
			cards.add_child(_soldier_card(unit))
		return
	# 펼친 병종이 모두 칸으로 갔으면 처음 목록으로 돌아간다
	_opened = null
	var farmer: TrainingCard = TrainingCard.of_farmer(SOLDIER_SIZE, "금화 %d\n%d일" % [ground.rules.farmer_gold, ground.rules.farmer_days])
	farmer.disabled = not ground.can_add_farmer()
	_make_movable(farmer, ground.add_farmer)
	cards.add_child(farmer)
	if group_button.button_pressed:
		for kind: UnitData in ground.rules.kinds:
			var same: Array[UnitData] = free.filter(func(unit: UnitData) -> bool: return PlacementBoard.is_same_kind(unit, kind))
			if not same.is_empty():
				cards.add_child(_kind_card(kind, same.size()))
				free = free.filter(func(unit: UnitData) -> bool: return unit not in same)
	for unit: UnitData in free:
		cards.add_child(_soldier_card(unit))


## 이미 있는 병사를 병종 하나로 묶은 카드. 누르면 한 명씩 펼친다
func _kind_card(kind: UnitData, count: int) -> TrainingCard:
	var card: TrainingCard = TrainingCard.new(kind, SOLDIER_SIZE, "%d명" % count)
	card.is_group = true
	card.pressed.connect(_open_kind.bind(kind), CONNECT_DEFERRED)
	return card


func _open_kind(kind: UnitData) -> void:
	_opened = kind
	scroll.scroll_vertical = 0
	_refresh()


func _make_back_button() -> Button:
	var button: Button = Button.new()
	button.text = "뒤로"
	button.custom_minimum_size = SOLDIER_SIZE
	button.add_theme_font_size_override(&"font_size", TrainingCard.FONT_SIZE)
	button.pressed.connect(_open_kind.bind(null), CONNECT_DEFERRED)
	return button


func _soldier_card(unit: UnitData) -> TrainingCard:
	var ground: TrainingGround = _state.training
	var soldier: Soldier = _state.roster.soldier_of(unit)
	var days: int = ground.days_for(unit)
	var card: TrainingCard = TrainingCard.new(unit, SOLDIER_SIZE, "Lv %d\n%s" % [soldier.level, "%d일, AP 대신 AD" % days if _trains_body(unit) else "레벨업까지 %d일" % days], soldier)
	card.disabled = not ground.can_train(unit)
	_make_movable(card, func(place: int) -> bool: return ground.train(unit, place))
	card.add_child(_make_star(unit))
	return card


## 연구소가 있어서, 훈련하다 레벨이 오르면 AP 대신 AD가 오르는 마법사인지
func _trains_body(unit: UnitData) -> bool:
	return unit.is_mage() and _state.buildings.is_built(Buildings.Kind.LAB)


## 카드 왼쪽 위의 즐겨찾기. 켜 두면 다음에 열 때 앞에 온다
func _make_star(unit: UnitData) -> Button:
	var star: Button = Button.new()
	star.flat = true
	star.text = "★" if unit in _state.favorites else "☆"
	star.size = Vector2(40.0, 40.0)
	star.add_theme_font_size_override(&"font_size", TrainingCard.FONT_SIZE)
	star.add_theme_color_override(&"font_color", TrainingCard.PICKED_COLOR if unit in _state.favorites else Color.WHITE)
	star.pressed.connect(func() -> void:
		if not _state.favorites.erase(unit):
			_state.favorites[unit] = true
		_refresh(), CONNECT_DEFERRED)
	return star


## 카드를 빈칸으로 끌 수 있게 한다. 그냥 누르면 앞의 빈칸에 들어간다. put은 칸의 번호를 받아 넣는 함수
func _make_movable(card: TrainingCard, put: Callable) -> void:
	card.put = put
	card.set_drag_forwarding(_drag.bind(card), Callable(), Callable())
	# 누른 카드는 _refresh()에서 지워지므로, 누른 일이 다 끝난 뒤에 부른다
	card.pressed.connect(func() -> void: _drop(Vector2.ZERO, card, _state.training.places.find(null)), CONNECT_DEFERRED)


func _drag(_at: Vector2, card: TrainingCard) -> Variant:
	if card.disabled:
		return null
	var copy: TrainingCard = card.copy()
	copy.position = -copy.custom_minimum_size / 2.0
	copy.modulate.a = 0.8
	var preview: Control = Control.new()
	preview.add_child(copy)
	card.set_drag_preview(preview)
	return card


func _can_drop(_at: Vector2, data: Variant, _place: int) -> bool:
	return data is TrainingCard and (data as TrainingCard).put.is_valid()


func _drop(_at: Vector2, data: Variant, place: int) -> void:
	if (data as TrainingCard).put.call(place):
		_after_change.call_deferred()


## 칸에서 빼려고 한다. 잃는 것이 있으면 먼저 알려준다.
func _ask_leave(place: int) -> void:
	var ground: TrainingGround = _state.training
	if not ground.loses_by_leaving(place):
		_take_out(place)
		return
	var one: TrainingGround.Trainee = ground.places[place]
	warning_label.text = "지금 빼면 훈련으로 얻은 경험치 %d이 사라집니다" % roundi(one.earned) if one.soldier != null else "지금 빼면 훈련한 %d일과 금화 %d이 사라집니다" % [one.days, ground.rules.farmer_gold]
	_asked = place
	warning.show()


func _take_out(place: int) -> void:
	_state.training.take_out(place)
	_after_change()


## 훈련이 끝난 농부의 병종을 고르는 창을 연다. 그사이 알아낸 적도 보여준다.
func _ask_kind(place: int) -> void:
	_clear(kind_cards)
	for kind: UnitData in _state.training.rules.kinds:
		var card: TrainingCard = TrainingCard.new(kind, SOLDIER_SIZE)
		card.pressed.connect(_graduate.bind(place, kind), CONNECT_DEFERRED)
		kind_cards.add_child(card)
	news_label.text = ScoutPaper.all_news(_state.reports)
	kind_picker.show()


func _graduate(place: int, kind: UnitData) -> void:
	kind_picker.hide()
	var unit: UnitData = _state.training.graduate(place, kind)
	if unit == null:
		return
	_units.append(unit)
	_refresh()
	graduated.emit(unit)
	# 끝난 농부가 더 있으면 이어서 묻는다
	if visible:
		ask_ready()


func _after_change() -> void:
	changed.emit()
	_refresh()


func _clear(box: Container) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _hint() -> String:
	var ground: TrainingGround = _state.training
	if not ground.ready_places().is_empty():
		return "훈련이 끝난 농부를 누르면 병종을 고릅니다"
	if ground.is_resting:
		return "오늘은 훈련소가 쉽니다. 내일부터 넣을 수 있습니다"
	if ground.free_places() == 0:
		return "칸이 다 찼습니다"
	if _state.village.farmers() == 0:
		return "농사짓는 사람이 없어 농부를 넣을 수 없습니다"
	if _state.village.gold < ground.rules.farmer_gold:
		return "금화가 모자라 농부를 넣을 수 없습니다"
	return "빈칸에 끌어다 놓으면 날마다 저절로 훈련합니다"
