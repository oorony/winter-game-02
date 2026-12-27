class_name TrainingDesk
extends PanelContainer
## 훈련소 창: 인구를 병사로 뽑고, 병사와 정예를 다시 훈련하고, 교관을 정한다. 하루를 끝내야 결과가 나온다.

## 훈련할 사람이 바뀌었다. 인구와 식량 표시를 고칠 때 쓴다
signal changed
signal closed

const FONT_SIZE: int = 22
const ELITES: StringName = &"elite"
const STAT_NAMES: Dictionary[StringName, String] = {
	&"max_hp": "체력", &"ad": "AD", &"ap": "AP", &"armor_pen": "방어관통력",
	&"attack_range": "사거리", &"bleed": "출혈", &"shock": "충격", &"cooldown": "공격 간격",
}

@export var title_label: Label
@export var recruit_label: Label
@export var recruit_list: Container
@export var teacher_label: Label
@export var repeat_button: Button
@export var result_button: Button
@export var filters: Container
@export var scroll: ScrollContainer
@export var rows: Container
@export var result_label: Label
@export var hint_label: Label
@export var close_button: Button

## 마지막 날의 훈련 결과
var report: String = ""
var _state: RunState
var _units: Array[UnitData] = []
## 보여줄 병종의 id. 비어 있으면 모두
var _filter: StringName = &""
var _group: ButtonGroup = ButtonGroup.new()


func _ready() -> void:
	repeat_button.pressed.connect(_repeat)
	result_button.toggled.connect(_show_result)
	close_button.pressed.connect(closed.emit)


## units: 훈련소에 올 수 있는 유닛. 정찰을 나간 유닛은 빼고 준다.
func open(state: RunState, units: Array[UnitData]) -> void:
	_state = state
	_units = units
	_filter = &""
	_rebuild_filters()
	_rebuild_rows()
	result_button.button_pressed = false
	_show_result(false)
	show()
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


func _show_result(is_on: bool) -> void:
	result_label.text = report if not report.is_empty() else "아직 훈련한 날이 없습니다"
	result_label.visible = is_on
	rows.visible = not is_on
	filters.visible = not is_on
	scroll.scroll_vertical = 0


## 즐겨찾기, 정예, 레벨이 높은 순서. 누르는 동안 줄이 움직이지 않게 열 때와 병종을 고를 때만 정한다.
func _rebuild_rows() -> void:
	for child: Node in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	var shown: Array[UnitData] = _units.filter(func(unit: UnitData) -> bool:
		return _state.roster.soldier_of(unit) != null and (_filter.is_empty() or _filter == (ELITES if unit.is_elite else unit.id)))
	shown.sort_custom(func(a: UnitData, b: UnitData) -> bool: return _order(a) < _order(b))
	for unit: UnitData in shown:
		var row: TrainingRow = TrainingRow.new(unit, _state.roster.soldier_of(unit))
		row.favorite_pressed.connect(_toggle_favorite.bind(unit))
		row.train_pressed.connect(_toggle.bind(unit, _state.training.train))
		row.teach_pressed.connect(_toggle.bind(unit, _state.training.teach))
		rows.add_child(row)


## 작을수록 위에 온다. 끝의 번호는 나머지가 모두 같을 때 순서가 흔들리지 않게 한다
func _order(unit: UnitData) -> Array:
	return [int(unit not in _state.favorites), int(not unit.is_elite), -_state.roster.soldier_of(unit).level, _units.find(unit)]


func _rebuild_filters() -> void:
	for child: Node in filters.get_children():
		filters.remove_child(child)
		child.queue_free()
	_add_filter("모두", &"")
	for kind: UnitData in _state.training.rules.kinds:
		_add_filter(kind.display_name, kind.id)
	_add_filter("정예", ELITES)


func _add_filter(text: String, id: StringName) -> void:
	var button: Button = _make_button(text)
	button.toggle_mode = true
	button.button_group = _group
	button.set_pressed_no_signal(id == _filter)
	button.add_theme_color_override(&"font_pressed_color", TrainingRow.PICKED_COLOR)
	button.add_theme_color_override(&"font_hover_pressed_color", TrainingRow.PICKED_COLOR)
	button.pressed.connect(func() -> void:
		_filter = id
		_rebuild_rows()
		scroll.scroll_vertical = 0
		_refresh())
	filters.add_child(button)


## 훈련소에 있으면 빼고, 없으면 join(train이나 teach)으로 넣는다.
func _toggle(unit: UnitData, join: Callable) -> void:
	var was_there: bool = unit in (_state.training.trainees if join == _state.training.train else _state.training.teachers)
	if was_there:
		_state.training.leave(unit)
	else:
		join.call(unit)
	_after_change()


func _toggle_favorite(unit: UnitData) -> void:
	if not _state.favorites.erase(unit):
		_state.favorites[unit] = true
	_refresh()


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


func _refresh() -> void:
	var ground: TrainingGround = _state.training
	var village: Village = _state.village
	title_label.text = "훈련소   오늘 남은 자리 %d / %d   금화 %d   식량 %d" % [ground.places_left(), ground.rules.daily_limit, village.gold, village.food]
	recruit_label.text = "새 병사 (한 명에 인구 1)\n하루에 %d명까지 금화 1" % ground.rules.recruits_per_gold
	teacher_label.text = "교관 %d / %d명\n훈련 경험치 +%d%%" % [ground.teachers.size(), ground.rules.max_teachers, roundi((ground.exp_rate() - 1.0) * 100.0)]
	repeat_button.disabled = _repeatable().is_empty()
	for row: TrainingRow in rows.get_children():
		row.refresh(ground, row.unit in _state.favorites)
	_rebuild_recruits()
	hint_label.text = _hint()


func _rebuild_recruits() -> void:
	for child: Node in recruit_list.get_children():
		recruit_list.remove_child(child)
		child.queue_free()
	var ground: TrainingGround = _state.training
	for kind: UnitData in ground.rules.kinds:
		var row: HBoxContainer = HBoxContainer.new()
		var name_label: Label = _make_label(kind.display_name)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		row.add_child(_recruit_button("-", kind not in ground.recruits, ground.cancel_recruit.bind(kind)))
		var count: Label = _make_label(str(ground.recruits.count(kind)))
		count.custom_minimum_size.x = 40.0
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(count)
		row.add_child(_recruit_button("+", not ground.can_recruit(), ground.recruit.bind(kind)))
		recruit_list.add_child(row)


func _recruit_button(text: String, is_off: bool, action: Callable) -> Button:
	var button: Button = _make_button(text)
	button.custom_minimum_size.x = 48.0
	button.disabled = is_off
	# 누른 버튼은 _refresh()에서 지워지므로, 누른 일이 다 끝난 뒤에 부른다
	button.pressed.connect(func() -> void:
		action.call()
		_after_change(), CONNECT_DEFERRED)
	return button


func _hint() -> String:
	var ground: TrainingGround = _state.training
	if ground.places_left() == 0:
		return "오늘 자리가 다 찼습니다. 하루를 끝내면 결과가 나옵니다"
	if _state.village.gold < ground.next_gold():
		return "금화가 모자라 새 병사를 뽑을 수 없습니다"
	return "다시 훈련하면 식량 %d을 더 먹고, %d%% 확률로 다칩니다" % [ground.rules.extra_food, roundi(ground.rules.hurt_chance * 100.0)]


func _make_label(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", FONT_SIZE)
	return label


func _make_button(text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size.y = 44.0
	button.add_theme_font_size_override(&"font_size", FONT_SIZE)
	return button
