class_name ScoutDesk
extends PanelContainer
## 정찰 보내기: 보낼 유닛, 기간, 위험도를 고른다. 떠나보내는 일은 mission_sent를 받은 쪽이 한다.

signal mission_sent(mission: ScoutMission)
signal closed

const FONT_SIZE: int = 22
## 부대가 얼마나 위험한지 알려주는 색과 말
const RISK_COLORS: Dictionary[ScoutMission.Risk, Color] = {
	ScoutMission.Risk.SAFE: Color("7fd08a"), ScoutMission.Risk.RISKY: Color("f0c255"), ScoutMission.Risk.DEADLY: Color("ef6f61"),
}
const RISK_WORDS: Dictionary[ScoutMission.Risk, String] = {
	ScoutMission.Risk.SAFE: "모두 돌아올 것 같다", ScoutMission.Risk.RISKY: "몇 명은 돌아오지 못할 것 같다", ScoutMission.Risk.DEADLY: "많이 돌아오지 못할 것 같다",
}

@export var rules: ScoutRules

@export_group("화면")
@export var unit_list: Container
@export var days_label: Label
@export var less_days_button: Button
@export var more_days_button: Button
@export var low_button: Button
@export var high_button: Button
@export var risk_bar: ProgressBar
@export var risk_label: Label
@export var send_button: Button
@export var close_button: Button

## 종류별로 묶은 유닛. 앞에 있는 유닛부터 보낸다
var _groups: Array[Array] = []
## 묶음마다 보낼 수
var _chosen: Array[int] = []
var _days: int = 1
var _max_days: int = 0
## 나가 있는 정찰대가 돌아올 때까지 남은 날. 0이면 보낼 수 있다
var _days_away: int = 0
var _danger: ScoutMission.Danger = ScoutMission.Danger.LOW


func _ready() -> void:
	less_days_button.pressed.connect(func() -> void: _set_days(_days - 1))
	more_days_button.pressed.connect(func() -> void: _set_days(_days + 1))
	low_button.pressed.connect(_set_danger.bind(ScoutMission.Danger.LOW))
	high_button.pressed.connect(_set_danger.bind(ScoutMission.Danger.HIGH))
	send_button.pressed.connect(func() -> void: mission_sent.emit(mission()))
	close_button.pressed.connect(closed.emit)


## groups: 종류별로 묶은 유닛. days_left: 웨이브까지 남은 날.
## 돌아온 날에 배치를 바꿀 수 있도록, 웨이브 전에 하루는 남는 기간까지만 고를 수 있다.
## days_away: 나가 있는 정찰대가 돌아올 때까지 남은 날. 0보다 크면 새로 보낼 수 없다.
func open(groups: Array[Array], days_left: int, days_away: int = 0) -> void:
	_days_away = days_away
	_groups = groups
	_chosen.resize(groups.size())
	_chosen.fill(0)
	_max_days = clampi(days_left - 1, 0, rules.max_days)
	_days = mini(3, _max_days)
	_danger = ScoutMission.Danger.LOW
	show()
	_refresh()


func mission() -> ScoutMission:
	var squad: Array[UnitData] = []
	for i: int in _groups.size():
		squad.append_array(_groups[i].slice(0, _chosen[i]))
	return ScoutMission.new(rules, squad, _days, _danger)


## 한 번에 보낼 수 있는 수를 넘으면 그만큼만 고른다.
func choose(index: int, count: int) -> void:
	var others: int = mission().squad.size() - _chosen[index]
	_chosen[index] = clampi(count, 0, mini(_groups[index].size(), rules.max_squad - others))
	_refresh()


func _set_days(days: int) -> void:
	_days = clampi(days, 1, _max_days)
	_refresh()


func _set_danger(danger: ScoutMission.Danger) -> void:
	_danger = danger
	_refresh()


func _refresh() -> void:
	var now: ScoutMission = mission()
	var is_empty: bool = now.squad.is_empty()
	_rebuild_units(now.squad.size() >= rules.max_squad or _days_away > 0)
	send_button.text = "보내기 (%d / %d명)" % [now.squad.size(), rules.max_squad]
	days_label.text = "%d일" % _days
	less_days_button.disabled = _days <= 1
	more_days_button.disabled = _days >= _max_days
	low_button.set_pressed_no_signal(_danger == ScoutMission.Danger.LOW)
	high_button.set_pressed_no_signal(_danger == ScoutMission.Danger.HIGH)
	send_button.disabled = is_empty or _max_days < 1 or _days_away > 0
	_show_risk_bar(now, send_button.disabled)
	if _days_away > 0:
		risk_label.text = "정찰대가 나가 있다. %d일 뒤에 돌아온다" % _days_away
	elif _max_days < 1:
		risk_label.text = "웨이브가 코앞이라 보낼 수 없다"
	elif is_empty:
		risk_label.text = "보낼 유닛을 고르세요"
	else:
		risk_label.text = RISK_WORDS[now.risk()]
	risk_label.modulate = Color.WHITE if send_button.disabled else RISK_COLORS[now.risk()]


## 고른 부대로 떠나면 한 명이 죽을 확률을 막대와 숫자로 보여준다.
func _show_risk_bar(now: ScoutMission, is_empty: bool) -> void:
	risk_bar.value = 0.0 if is_empty else now.death_chance()
	var fill: StyleBoxFlat = risk_bar.get_theme_stylebox(&"fill") as StyleBoxFlat
	fill.bg_color = RISK_COLORS[now.risk()]


## is_full: 한 번에 보낼 수 있는 수를 다 골라서 더 고를 수 없는지
func _rebuild_units(is_full: bool) -> void:
	for child: Node in unit_list.get_children():
		# 바로 떼어 내야 새 줄이 옛 줄 아래로 밀리지 않는다
		unit_list.remove_child(child)
		child.queue_free()
	if _groups.is_empty():
		unit_list.add_child(_label("대기 중인 유닛이 없습니다"))
	for index: int in _groups.size():
		var count: int = _chosen[index]
		var total: int = _groups[index].size()
		var row: HBoxContainer = HBoxContainer.new()
		var name_label: Label = _label(_name_of(_groups[index][0]))
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		row.add_child(_button("-", count == 0, choose.bind(index, count - 1)))
		var count_label: Label = _label("%d / %d" % [count, total])
		count_label.custom_minimum_size.x = 90.0
		count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(count_label)
		row.add_child(_button("+", is_full or count >= total, choose.bind(index, count + 1)))
		unit_list.add_child(row)


func _name_of(unit: UnitData) -> String:
	var worn: PackedStringArray = []
	for item: ItemData in unit.items:
		worn.append(item.display_name)
	return unit.display_name + ("" if worn.is_empty() else " (%s)" % ", ".join(worn))


func _label(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", FONT_SIZE)
	return label


func _button(text: String, is_off: bool, action: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.disabled = is_off
	button.custom_minimum_size = Vector2(48.0, 44.0)
	button.add_theme_font_size_override(&"font_size", FONT_SIZE)
	# 누른 버튼은 _refresh()에서 지워지므로, 누른 일이 다 끝난 뒤에 부른다
	button.pressed.connect(action, CONNECT_DEFERRED)
	return button
