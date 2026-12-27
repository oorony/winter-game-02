class_name VillagePanel
extends PanelContainer
## 지금 인구, 식량, 금화와 하루를 끝냈을 때의 변화를 보여준다. 식량이 모자란 날에는 누구부터 먹일지 고르는 단추가 뜬다.

const CALM_COLOR: Color = Color.WHITE
const WARNING_COLOR: Color = Color(1.0, 0.55, 0.45)
const MOODS: Dictionary[Morale.Mood, String] = {
	Morale.Mood.DESPAIR: "절망", Morale.Mood.UNEASY: "불안", Morale.Mood.CALM: "보통", Morale.Mood.EAGER: "의욕이 넘침",
}
## 사기가 마지막으로 바뀐 까닭
const REASONS: Dictionary[Morale.Reason, String] = {
	Morale.Reason.NONE: "", Morale.Reason.HUNGER: "굶어서 내려감", Morale.Reason.FED: "배불리 먹어 평소로 돌아가는 중",
	Morale.Reason.WON: "웨이브를 막아서 오름", Morale.Reason.DEATHS: "많이 잃어서 내려감", Morale.Reason.EVENT: "일이 생겨서 바뀜",
}

@export var people_label: Label
@export var food_label: Label
@export var gold_label: Label
@export var reason_label: Label
@export var morale_label: Label
## 식량이 모자란 날에만 보인다
@export var order_box: Control
@export var army_button: Button
@export var people_button: Button

var _state: RunState
var _village: Village
var _soldiers: int = 0


func _ready() -> void:
	army_button.pressed.connect(_choose.bind(Pantry.Order.ARMY_FIRST))
	people_button.pressed.connect(_choose.bind(Pantry.Order.PEOPLE_FIRST))
	# 이 씬만 따로 열었을 때 볼 예시
	if get_tree().current_scene == self:
		show_village(RunState.new(load("res://data/run_rules.tres"), 500.0, 1, load("res://data/village_rules.tres"), load("res://data/morale.tres")), 12)


## 병사 수나 사기가 바뀌면 다시 부른다. soldiers에는 정예와 기술자도 든다.
func show_village(state: RunState, soldiers: int) -> void:
	_state = state
	if _village != state.village:
		if _village != null:
			_village.changed.disconnect(_refresh)
		_village = state.village
		_village.changed.connect(_refresh)
	_soldiers = soldiers
	_refresh()


func _choose(order: Pantry.Order) -> void:
	_state.pantry.order = order
	_refresh()


func _refresh() -> void:
	var harvest: int = _village.harvest()
	var meals: int = _village.meals(_soldiers)
	var rations: Pantry.Rations = _state.rations_for(_soldiers)
	var is_short: bool = rations.army_short + rations.people_short > 0
	var change: int = _village.people_change(_soldiers, rations.people_hunger())
	var total: int = _village.people + _soldiers
	var tax_days: int = _state.census.days_to_tax(total)
	var morale: Morale = _state.morale
	people_label.text = "인구 %d (농사 %d, 건물 %d)   오늘 %+d" % [_village.people, _village.farmers(), _village.workers, change]
	food_label.text = "식량 %d   오늘 %+d (만듦 %d, 먹음 %d)" % [_village.food, maxi(harvest - meals, -_village.food), harvest, mini(meals, _village.food + harvest)]
	gold_label.text = "금화 %d   세금 %s +%d" % [_village.gold, "오늘" if tax_days == 1 else "%d일 뒤" % (tax_days - 1), maxi(_state.census.tax_today(total), 1)]
	reason_label.text = _reason(rations, harvest >= meals)
	reason_label.modulate = CALM_COLOR if harvest >= meals else WARNING_COLOR
	morale_label.text = "사기: %s %d" % [MOODS[morale.mood()], roundi(morale.value)]
	if morale.last_reason != Morale.Reason.NONE:
		morale_label.text += " (%s)" % REASONS[morale.last_reason]
	morale_label.modulate = WARNING_COLOR if morale.mood() <= Morale.Mood.UNEASY else CALM_COLOR
	order_box.visible = is_short
	army_button.set_pressed_no_signal(_state.pantry.order == Pantry.Order.ARMY_FIRST)
	people_button.set_pressed_no_signal(_state.pantry.order == Pantry.Order.PEOPLE_FIRST)


## 오늘을 끝내면 누가 굶고 어떻게 되는지 알려준다.
func _reason(rations: Pantry.Rations, is_enough: bool) -> String:
	var lines: PackedStringArray = []
	if rations.army_short > 0:
		lines.append("병사가 굶어서 체력이 회복되지 않음")
	if rations.people_short > 0:
		lines.append("주민이 굶어서 인구가 %s" % ("덜 늘어남" if rations.people_hunger() < _village.rules.hunger_limit else "줄어듦"))
	if lines.is_empty():
		return "식량이 넉넉해서 인구가 조금씩 늘어남" if is_enough else "먹는 양이 더 많아서 모아 둔 식량이 줄어듦"
	return "\n".join(lines)
