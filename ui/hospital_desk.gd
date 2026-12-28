class_name HospitalDesk
extends PanelContainer
## 병원 창: 아래의 다친 유닛을 누르면 침대에 눕고, 침대를 누르면 일어난다. 이름 옆 의사 자리를 누르면 의사가 앉거나 일어난다.
## 많이 다친 유닛이 앞에 있어서, 맨 앞 카드를 이어서 누르면 급한 순서로 눕는다.

## 누운 유닛이나 의사가 바뀌었다
signal changed
signal closed

const DOCTOR_SIZE: Vector2 = Vector2(96.0, 84.0)
const CARD_SIZE: Vector2 = Vector2(128.0, 156.0)

@export var doctor_slot: Container
@export var rate_label: Label
@export var beds_label: Label
@export var beds: Container
@export var cards: Container
## 다친 유닛이 없을 때만 보인다
@export var empty_label: Label
@export var close_button: Button

var _state: RunState


func _ready() -> void:
	close_button.pressed.connect(closed.emit)


func open(state: RunState) -> void:
	_state = state
	_refresh()
	show()


func _refresh() -> void:
	for box: Container in [doctor_slot, beds, cards]:
		for child: Node in box.get_children():
			box.remove_child(child)
			child.queue_free()
	var hospital: Hospital = _state.hospital
	rate_label.text = "하루에 체력 %d%% 회복  (밖에서는 %d%%)" % [roundi(hospital.bed_rate() * 100.0), roundi(_state.roster.rules.daily_heal * 100.0)]
	beds_label.text = "침대  %d / %d" % [hospital.patients.size(), hospital.rules.beds]
	_fill_doctor()
	for unit: UnitData in hospital.patients:
		var card: TrainingCard = _patient_card(unit, "%d일 남음" % hospital.days_to_heal(_state.roster.soldier_of(unit)))
		card.can_remove = true
		_add(beds, card, hospital.leave.bind(unit))
	for i: int in hospital.beds_left():
		beds.add_child(TrainingCard.new(null, CARD_SIZE))
	var hurt: Array[Soldier] = _hurt()
	for soldier: Soldier in hurt:
		var job: String = _state.where_is(soldier.unit)
		var card: TrainingCard = _patient_card(soldier.unit, "체력 %d%%" % soldier.health() if job.is_empty() else job)
		card.disabled = not job.is_empty() or not hospital.can_admit(soldier.unit)
		_add(cards, card, hospital.admit.bind(soldier.unit))
	empty_label.visible = hurt.is_empty()


func _fill_doctor() -> void:
	var hospital: Hospital = _state.hospital
	var doctor: UnitData = hospital.doctor
	var card: TrainingCard
	if doctor != null:
		card = TrainingCard.new(doctor, DOCTOR_SIZE, "+%d%%" % roundi(hospital.rules.doctor_heal * 100.0))
		card.can_remove = true
		_add(doctor_slot, card, hospital.leave.bind(doctor))
		return
	card = TrainingCard.new(null, DOCTOR_SIZE, "의사")
	for soldier: Soldier in _state.roster.all():
		if soldier.unit.trade == UnitData.Trade.DOCTOR:
			doctor = soldier.unit
	# 의사가 없거나 다른 일을 하면 누를 수 없다
	card.disabled = doctor == null or not _state.where_is(doctor).is_empty()
	_add(doctor_slot, card, hospital.seat_doctor.bind(doctor))


## 아직 눕지 않은 다친 유닛. 많이 다친 순서이고, 다른 일을 하는 유닛은 뒤로 보낸다
func _hurt() -> Array[Soldier]:
	var hurt: Array[Soldier] = _state.roster.all().filter(func(soldier: Soldier) -> bool: return soldier.health() < 100 and soldier.unit not in _state.hospital.patients)
	hurt.sort_custom(func(a: Soldier, b: Soldier) -> bool: return _order(a) < _order(b))
	return hurt


func _order(soldier: Soldier) -> Array:
	return [int(not _state.where_is(soldier.unit).is_empty()), soldier.health(), int(not soldier.unit.is_elite), -soldier.level, soldier.unit.get_instance_id()]


func _patient_card(unit: UnitData, note: String) -> TrainingCard:
	var soldier: Soldier = _state.roster.soldier_of(unit)
	return TrainingCard.new(unit, CARD_SIZE, "Lv %d\n%s" % [soldier.level, note], soldier)


## 누른 카드는 _refresh()에서 지워지므로, 누른 일이 다 끝난 뒤에 부른다.
func _add(box: Container, card: TrainingCard, action: Callable) -> void:
	card.pressed.connect(func() -> void:
		action.call()
		changed.emit()
		_refresh(), CONNECT_DEFERRED)
	box.add_child(card)
