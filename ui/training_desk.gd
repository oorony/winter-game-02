class_name TrainingDesk
extends PanelContainer
## 훈련소 창: 아래 카드를 누르면 위의 대기열에 들어가고, 대기열을 누르면 빠진다. 하루를 끝내야 결과가 나온다.
## 새 병사와 이미 있는 병사가 한 목록에 있고, 있는 병사는 병종별로 묶어 보거나 한 명씩 볼 수 있다.

## 훈련할 사람이 바뀌었다. 인구와 식량 표시를 고칠 때 쓴다
signal changed
signal closed

enum Tab { TRAIN, RESULT }

const SLOT_SIZE: Vector2 = Vector2(104.0, 112.0)
const SLOT_GAP: float = 8.0
const TEACHER_SIZE: Vector2 = Vector2(96.0, 84.0)
const SOLDIER_SIZE: Vector2 = Vector2(128.0, 130.0)
const STAT_NAMES: Dictionary[StringName, String] = {
	&"max_hp": "체력", &"ad": "AD", &"ap": "AP", &"armor_pen": "방어관통력",
	&"attack_range": "사거리", &"bleed": "출혈", &"shock": "충격", &"cooldown": "공격 간격",
}

## 이름 옆의 교관 자리와, 누르면 뜨는 교관 고르는 창
@export var teacher_slots: Container
@export var teacher_label: Label
@export var picker: Control
@export var picker_title: Label
@export var picker_cards: Container
@export var picker_remove: Button
@export var picker_close: Button
@export var money_label: Label
@export var queue_label: Label
@export var queue: Container
@export var tab_buttons: Array[Button] = []
@export var group_button: Button
@export var repeat_button: Button
@export var scroll: ScrollContainer
@export var cards: Container
@export var result_label: Label
@export var hint_label: Label
@export var close_button: Button

## 마지막 날의 훈련 결과
var report: String = ""
var _state: RunState
var _units: Array[UnitData] = []
var _tab: Tab = Tab.TRAIN
## 묶어 볼 때 펼친 병종. 없으면 null
var _opened: UnitData
## 고르고 있는 교관 자리
var _slot: int = 0


func _ready() -> void:
	for i: int in tab_buttons.size():
		tab_buttons[i].pressed.connect(show_tab.bind(i))
	group_button.toggled.connect(func(_is_on: bool) -> void: _open_kind(null))
	repeat_button.pressed.connect(_repeat)
	close_button.pressed.connect(closed.emit)
	picker_close.pressed.connect(picker.hide)
	picker_remove.pressed.connect(_choose_teacher.bind(null))


## units: 훈련소에 올 수 있는 유닛. 정찰을 나간 유닛은 빼고 준다.
func open(state: RunState, units: Array[UnitData]) -> void:
	_state = state
	_units = units.duplicate()
	picker.hide()
	show_tab(Tab.TRAIN)
	show()


func show_tab(tab: Tab) -> void:
	_tab = tab
	_opened = null
	_units.sort_custom(func(a: UnitData, b: UnitData) -> bool: return _order(a) < _order(b))
	scroll.scroll_vertical = 0
	_refresh()


## 결과를 한 줄로. 예: "어제 훈련: 새 병사 3명, 레벨 오름 2명, 다침 1명". 훈련하지 않았으면 빈 글자
static func summary(results: Array[TrainingGround.Result]) -> String:
	if results.is_empty():
		return ""
	var counts: Array[int] = [0, 0, 0, 0]
	for result: TrainingGround.Result in results:
		counts[0] += int(result.is_new)
		counts[1] += int(not result.is_new)
		counts[2] += int(result.levels > 0)
		counts[3] += int(result.hp_lost > 0.0)
	var parts: PackedStringArray = []
	for i: int in counts.size():
		if counts[i] > 0:
			parts.append("%s %d명" % [["새 병사", "다시 훈련", "레벨 오름", "다침"][i], counts[i]])
	return "어제 훈련: " + ", ".join(parts)


## 한 명마다 무엇이 얼마나 올랐는지 숫자로 적는다. 바로 다음 전투에서 또 자라므로 하루가 끝났을 때 불러 둔다.
static func details(results: Array[TrainingGround.Result]) -> String:
	var lines: PackedStringArray = []
	for result: TrainingGround.Result in results:
		var soldier: Soldier = result.soldier
		var line: String = soldier.unit.display_name
		if result.is_new:
			lines.append("%s: 새 병사 (잠재력 %d)" % [line, soldier.potential])
			continue
		if result.levels > 0:
			line += " Lv %d → %d:" % [soldier.level - result.levels, soldier.level]
			var gains: PackedStringArray = []
			for stat: StringName in result.gained:
				gains.append("%s %s%s" % [STAT_NAMES.get(stat, stat), "+" if result.gained[stat] > 0.0 else "", UnitInfo._number(result.gained[stat])])
			line += " " + ", ".join(gains)
		else:
			line += " Lv %d: 경험치 +%d" % [soldier.level, roundi(result.experience)]
		if result.hp_lost > 0.0:
			line += "   다쳐서 체력 -%d" % ceili(result.hp_lost)
		lines.append(line)
	return "\n".join(lines) if not lines.is_empty() else "어제는 훈련한 사람이 없습니다"


## 작을수록 앞에 온다: 즐겨찾기, 정예, 레벨이 높은 순서. 누르는 동안 카드가 움직이지 않게 탭을 열 때만 정한다.
func _order(unit: UnitData) -> Array:
	var soldier: Soldier = _state.roster.soldier_of(unit)
	return [int(unit not in _state.favorites), int(not unit.is_elite), -(soldier.level if soldier != null else 0), String(unit.id), unit.get_instance_id()]


func _refresh() -> void:
	var ground: TrainingGround = _state.training
	money_label.text = "금화 %d   식량 %d   농사짓는 사람 %d" % [_state.village.gold, _state.village.food, _state.village.farmers()]
	queue_label.text = "오늘 훈련할 사람  %d / %d" % [ground.rules.daily_limit - ground.places_left(), ground.rules.daily_limit]
	var bonus: int = roundi((ground.exp_rate() - 1.0) * 100.0)
	teacher_label.text = "훈련 경험치 +%d%%" % bonus if bonus > 0 else ""
	for i: int in tab_buttons.size():
		tab_buttons[i].set_pressed_no_signal(i == _tab)
	group_button.visible = _tab == Tab.TRAIN
	repeat_button.visible = _tab == Tab.TRAIN and not _repeatable().is_empty()
	result_label.visible = _tab == Tab.RESULT
	result_label.text = report if not report.is_empty() else "아직 훈련한 날이 없습니다"
	_fill_teachers()
	_fill_queue()
	_fill_cards()
	# 펼친 병종을 다 고르면 _fill_cards()가 처음 목록으로 돌아가므로 그 뒤에 적는다
	hint_label.text = _hint()


func _fill_teachers() -> void:
	_clear(teacher_slots)
	var teachers: Array[UnitData] = _state.training.teachers
	for i: int in _state.training.rules.max_teachers:
		var card: TrainingCard = TrainingCard.new(teachers[i] if i < teachers.size() else null, TEACHER_SIZE, "" if i < teachers.size() else "교관")
		card.pressed.connect(_open_picker.bind(i), CONNECT_DEFERRED)
		teacher_slots.add_child(card)


## 교관을 고르는 작은 창. 오늘 훈련하는 병사와 이미 교관인 병사는 빠진다.
func _open_picker(slot: int) -> void:
	_slot = slot
	_clear(picker_cards)
	var ground: TrainingGround = _state.training
	picker_title.text = "교관 고르기" if slot >= ground.teachers.size() else "교관 바꾸기: %s" % ground.teachers[slot].display_name
	picker_remove.visible = slot < ground.teachers.size()
	for unit: UnitData in _units:
		var soldier: Soldier = _state.roster.soldier_of(unit)
		if soldier == null or ground.has(unit):
			continue
		var card: TrainingCard = TrainingCard.new(unit, SOLDIER_SIZE, "Lv %d +%d%%" % [soldier.level, roundi(ground.rules.bonus_of(soldier) * 100.0)], soldier)
		card.pressed.connect(_choose_teacher.bind(unit), CONNECT_DEFERRED)
		picker_cards.add_child(card)
	picker.show()


## 고른 자리의 교관을 바꾼다. null이면 비운다.
func _choose_teacher(unit: UnitData) -> void:
	var ground: TrainingGround = _state.training
	if _slot < ground.teachers.size():
		ground.leave(ground.teachers[_slot])
	if unit != null and ground.teach(unit):
		# 새 교관은 맨 뒤에 들어가므로 누른 자리로 옮긴다
		ground.teachers.erase(unit)
		ground.teachers.insert(mini(_slot, ground.teachers.size()), unit)
	picker.hide()
	_after_change()


func _fill_queue() -> void:
	_clear(queue)
	var ground: TrainingGround = _state.training
	for kind: UnitData in ground.recruits:
		_add_queued(TrainingCard.new(kind, SLOT_SIZE, "새 병사"), ground.cancel_recruit.bind(kind))
	for unit: UnitData in ground.trainees:
		# 정예는 네 칸을 차지한다
		var width: float = unit.slot_cost * (SLOT_SIZE.x + SLOT_GAP) - SLOT_GAP
		var soldier: Soldier = _state.roster.soldier_of(unit)
		_add_queued(TrainingCard.new(unit, Vector2(width, SLOT_SIZE.y), "Lv %d" % soldier.level, soldier), ground.leave.bind(unit))
	for i: int in ground.places_left():
		queue.add_child(TrainingCard.new(null, SLOT_SIZE))


func _add_queued(card: TrainingCard, action: Callable) -> void:
	card.can_remove = true
	_on_press(card, action)
	queue.add_child(card)


func _fill_cards() -> void:
	_clear(cards)
	if _tab == Tab.RESULT:
		return
	var ground: TrainingGround = _state.training
	# 훈련하는 병사와 교관은 위에 따로 보이므로 목록에서 뺀다
	var free: Array[UnitData] = _units.filter(func(unit: UnitData) -> bool: return _state.roster.soldier_of(unit) != null and not ground.has(unit))
	var opened: Array[UnitData] = free.filter(func(unit: UnitData) -> bool: return _opened != null and PlacementBoard.is_same_kind(unit, _opened))
	if not opened.is_empty():
		cards.add_child(_make_back_button())
		for unit: UnitData in opened:
			cards.add_child(_soldier_card(unit))
		return
	# 펼친 병종이 모두 대기열로 갔으면 처음 목록으로 돌아간다
	_opened = null
	for kind: UnitData in ground.rules.kinds:
		var card: TrainingCard = TrainingCard.new(kind, SOLDIER_SIZE, "새로 금화 %d" % ground.next_gold())
		card.disabled = not ground.can_recruit()
		_on_press(card, ground.recruit.bind(kind))
		cards.add_child(card)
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
	var card: TrainingCard = TrainingCard.new(unit, SOLDIER_SIZE, "Lv %d" % soldier.level, soldier)
	card.disabled = not ground.can_train(unit)
	_on_press(card, ground.train.bind(unit))
	card.add_child(_make_star(unit))
	return card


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


## 누른 카드는 _refresh()에서 지워지므로, 누른 일이 다 끝난 뒤에 부른다.
func _on_press(card: TrainingCard, action: Callable) -> void:
	card.pressed.connect(func() -> void:
		action.call()
		_after_change(), CONNECT_DEFERRED)


## 어제 훈련한 병사를 오늘도 고른다. 자리나 식량이 모자라면 되는 만큼만.
func _repeat() -> void:
	for unit: UnitData in _repeatable():
		_state.training.train(unit)
	_after_change()


func _repeatable() -> Array[UnitData]:
	return _state.last_trained.filter(func(unit: UnitData) -> bool: return unit in _units and _state.training.can_train(unit))


func _after_change() -> void:
	changed.emit()
	_refresh()


func _clear(box: Container) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _hint() -> String:
	var ground: TrainingGround = _state.training
	var rules: TrainingRules = ground.rules
	if _tab == Tab.RESULT:
		return ""
	if ground.places_left() == 0:
		return "대기열이 다 찼습니다. 하루를 끝내면 훈련이 끝납니다"
	var again: String = "있던 병사는 식량 %d을 더 먹고, %d%% 확률로 다칩니다" % [rules.extra_food, roundi(rules.hurt_chance * 100.0)]
	if _opened != null:
		return again
	if _state.village.gold < ground.next_gold():
		return "금화가 모자라 새 병사를 뽑을 수 없습니다. " + again
	if _state.village.farmers() == 0:
		return "농사짓는 사람이 없어 새 병사를 뽑을 수 없습니다. " + again
	return "새 병사는 농사짓던 사람이 되고, %d명에 금화 1입니다. %s" % [rules.recruits_per_gold, again]
