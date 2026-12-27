class_name VillagePanel
extends PanelContainer
## 지금 인구, 식량, 금화와 하루를 끝냈을 때의 변화를 보여주고 식량을 판다.

## 한 번 누를 때 받는 금화
const SELL_GOLD: int = 10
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
@export var sell_button: Button

var _village: Village
var _soldiers: int = 0
var _morale: Morale


func _ready() -> void:
	sell_button.pressed.connect(func() -> void: _village.sell_food(SELL_GOLD))
	# 이 씬만 따로 열었을 때 볼 예시
	if get_tree().current_scene == self:
		show_village(Village.new(load("res://data/village_rules.tres")), 12, Morale.new(load("res://data/morale.tres")))


## 병사 수나 사기가 바뀌면 다시 부른다.
func show_village(village: Village, soldiers: int, morale: Morale) -> void:
	_morale = morale
	if _village != village:
		if _village != null:
			_village.changed.disconnect(_refresh)
		_village = village
		_village.changed.connect(_refresh)
	_soldiers = soldiers
	_refresh()


func _refresh() -> void:
	var harvest: int = _village.harvest()
	var meals: int = _village.meals(_soldiers)
	var short: int = _village.shortage(_soldiers)
	var change: int = _village.people_change(_soldiers)
	people_label.text = "인구 %d (농사 %d, 건물 %d)   오늘 %+d" % [_village.people, _village.farmers(), _village.workers, change]
	food_label.text = "식량 %d   오늘 %+d (만듦 %d, 먹음 %d)" % [_village.food, maxi(harvest - meals, -_village.food), harvest, mini(meals, _village.food + harvest)]
	gold_label.text = "금화 %d" % _village.gold
	reason_label.text = _reason(harvest, meals, short)
	reason_label.modulate = CALM_COLOR if harvest >= meals else WARNING_COLOR
	morale_label.text = "사기: %s %d" % [MOODS[_morale.mood()], roundi(_morale.value)]
	if _morale.last_reason != Morale.Reason.NONE:
		morale_label.text += " (%s)" % REASONS[_morale.last_reason]
	morale_label.modulate = WARNING_COLOR if _morale.mood() <= Morale.Mood.UNEASY else CALM_COLOR
	var cost: int = SELL_GOLD * _village.rules.food_per_gold
	sell_button.text = "식량 %d 팔고 금화 %d 받기" % [cost, SELL_GOLD]
	sell_button.disabled = _village.food < cost


## 인구가 왜 늘거나 주는지 한 줄로 알려준다.
func _reason(harvest: int, meals: int, short: int) -> String:
	if short == 0:
		return "식량이 넉넉해서 인구가 조금씩 늘어남" if harvest >= meals else "먹는 양이 더 많아서 모아 둔 식량이 줄어듦"
	if float(short) / meals < _village.rules.hunger_limit:
		return "식량이 %d 모자라서 인구가 덜 늘어남" % short
	return "식량이 %d 모자라서 인구가 줄어듦" % short
