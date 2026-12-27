class_name ScoutDesk
extends PanelContainer
## 정찰 보내기: 아래 카드를 누르면 정찰대에 들어가고, 위의 자리를 누르면 빠진다. 기간과 위험도도 고른다. 떠나보내는 일은 mission_sent를 받은 쪽이 한다.

signal mission_sent(mission: ScoutMission)
signal closed

const SLOT_SIZE: Vector2 = Vector2(87.0, 112.0)
const CARD_SIZE: Vector2 = Vector2(128.0, 130.0)
## 부대가 얼마나 위험한지 알려주는 색과 말
const RISK_COLORS: Dictionary[ScoutMission.Risk, Color] = {
	ScoutMission.Risk.SAFE: Color("7fd08a"), ScoutMission.Risk.RISKY: Color("f0c255"), ScoutMission.Risk.DEADLY: Color("ef6f61"),
}
const RISK_WORDS: Dictionary[ScoutMission.Risk, String] = {
	ScoutMission.Risk.SAFE: "모두 돌아올 것 같다", ScoutMission.Risk.RISKY: "몇 명은 돌아오지 못할 것 같다", ScoutMission.Risk.DEADLY: "많이 돌아오지 못할 것 같다",
}

@export var rules: ScoutRules

@export_group("화면")
@export var squad_label: Label
@export var squad_slots: Container
@export var cards: Container
@export var days_label: Label
@export var less_days_button: Button
@export var more_days_button: Button
@export var low_button: Button
@export var high_button: Button
@export var risk_bar: ProgressBar
@export var risk_label: Label
@export var send_button: Button
@export var close_button: Button

var _roster: Roster
## 보낼 수 있는 유닛
var _units: Array[UnitData] = []
var _squad: Array[UnitData] = []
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


## units: 보낼 수 있는 유닛. 이 순서대로 보인다. days_left: 웨이브까지 남은 날.
## 돌아온 날에 배치를 바꿀 수 있도록, 웨이브 전에 하루는 남는 기간까지만 고를 수 있다.
## days_away: 나가 있는 정찰대가 돌아올 때까지 남은 날. 0보다 크면 새로 보낼 수 없다.
func open(units: Array[UnitData], roster: Roster, days_left: int, days_away: int = 0) -> void:
	_days_away = days_away
	_units = units.duplicate()
	_roster = roster
	_squad.clear()
	_max_days = clampi(days_left - 1, 0, rules.max_days)
	_days = mini(3, _max_days)
	_danger = ScoutMission.Danger.LOW
	show()
	_refresh()


func mission() -> ScoutMission:
	return ScoutMission.new(rules, _squad, _days, _danger, _roster)


## 정찰대에 넣거나 뺀다. 자리가 없거나 정찰대가 나가 있으면 넣지 않는다.
func toggle(unit: UnitData) -> void:
	if unit in _squad:
		_squad.erase(unit)
	elif unit in _units and _squad.size() < rules.max_squad and _days_away == 0:
		_squad.append(unit)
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
	_fill_cards()
	squad_label.text = "정찰대  %d / %d명" % [now.squad.size(), rules.max_squad]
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


func _fill_cards() -> void:
	for box: Container in [squad_slots, cards]:
		for child: Node in box.get_children():
			# 바로 떼어 내야 새 카드가 옛 카드 뒤로 밀리지 않는다
			box.remove_child(child)
			child.queue_free()
	for unit: UnitData in _squad:
		_add_card(squad_slots, unit, SLOT_SIZE).can_remove = true
	for i: int in rules.max_squad - _squad.size():
		squad_slots.add_child(TrainingCard.new(null, SLOT_SIZE))
	for unit: UnitData in _units:
		if unit not in _squad:
			_add_card(cards, unit, CARD_SIZE).disabled = _squad.size() >= rules.max_squad or _days_away > 0


func _add_card(box: Container, unit: UnitData, card_size: Vector2) -> TrainingCard:
	var soldier: Soldier = _roster.soldier_of(unit)
	var card: TrainingCard = TrainingCard.new(unit, card_size, "Lv %d" % soldier.level, soldier)
	# 누른 카드는 _refresh()에서 지워지므로, 누른 일이 다 끝난 뒤에 부른다
	card.pressed.connect(toggle.bind(unit), CONNECT_DEFERRED)
	box.add_child(card)
	return card
