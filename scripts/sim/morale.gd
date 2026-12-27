class_name Morale
extends RefCounted
## 마을의 사기 하나와, 정예마다 따로인 사기. 화면에는 숫자 대신 Mood와 Reason을 말이나 표정으로 보여준다.

signal changed

enum Mood { DESPAIR, UNEASY, CALM, EAGER }
## 마지막으로 오르내린 까닭
enum Reason { NONE, HUNGER, FED, WON, DEATHS, EVENT }

const LOWEST: float = 0.0
const HIGHEST: float = 100.0

var rules: MoraleRules
var value: float
var last_reason: Reason = Reason.NONE
## 마지막으로 바뀐 양. 양수면 오름
var last_change: float = 0.0
## 정예의 id -> 그 정예의 사기
var _elites: Dictionary[StringName, float] = {}


func _init(new_rules: MoraleRules) -> void:
	rules = new_rules
	value = rules.normal


## 정예가 합류했다. 보통 값에서 시작한다.
func join(elite: UnitData) -> void:
	_elites[elite.id] = rules.normal


func leave(elite: UnitData) -> void:
	_elites.erase(elite.id)


## 하루를 끝낸다. 오늘 모자란 식량을 봐야 하므로 village.end_day()보다 먼저 부른다.
func end_day(village: Village, soldiers: int) -> void:
	var hunger: float = float(village.shortage(soldiers)) / maxi(village.meals(soldiers), 1)
	if hunger > 0.0:
		change(-rules.hunger_drop * hunger, Reason.HUNGER)
		return
	# 배불리 먹으면 높든 낮든 보통 값으로 조금씩 돌아간다
	for id: StringName in _elites:
		_elites[id] = move_toward(_elites[id], rules.normal, rules.daily_return * rules.elite_rate)
	_set_value(move_toward(value, rules.normal, rules.daily_return), Reason.FED)


## 웨이브를 막았다. 많이 잃을수록 기쁨보다 슬픔이 커진다.
func win_wave(dead: int, total: int) -> void:
	var loss: float = rules.death_drop * dead / maxi(total, 1)
	change(rules.win_gain - loss, Reason.WON if rules.win_gain >= loss else Reason.DEATHS)


## 마을 전체에 생긴 일. 정예도 elite_rate만큼 함께 바뀐다.
func change(amount: float, reason: Reason = Reason.EVENT) -> void:
	for id: StringName in _elites:
		_elites[id] = clampf(_elites[id] + amount * rules.elite_rate, LOWEST, HIGHEST)
	_set_value(clampf(value + amount, LOWEST, HIGHEST), reason)


## 정예 한 명에게만 생긴 일. 마을의 사기는 그대로다.
func change_elite(elite: UnitData, amount: float) -> void:
	if elite.id in _elites:
		_elites[elite.id] = clampf(_elites[elite.id] + amount, LOWEST, HIGHEST)
		changed.emit()


## 이 유닛이 주는 피해의 배율. 정예는 자기 사기를, 나머지는 마을의 사기를 따른다.
func power_of(unit: UnitData) -> float:
	return _rate(_value_of(unit), rules.power_lowest, rules.power_highest)


## 이주해 오는 인구의 배율
func people_rate() -> float:
	return _rate(value, rules.people_lowest, rules.people_highest)


func mood() -> Mood:
	return _mood_at(value)


func mood_of(unit: UnitData) -> Mood:
	return _mood_at(_value_of(unit))


func _value_of(unit: UnitData) -> float:
	return _elites.get(unit.id, rules.normal) if unit.is_elite else value


func _mood_at(at: float) -> Mood:
	if at < rules.despair_below:
		return Mood.DESPAIR
	if at < rules.uneasy_below:
		return Mood.UNEASY
	return Mood.EAGER if at >= rules.good_from else Mood.CALM


func _rate(at: float, lowest: float, highest: float) -> float:
	if at < rules.normal:
		return remap(at, LOWEST, rules.normal, lowest, 1.0)
	return remap(at, rules.normal, HIGHEST, 1.0, highest)


## 바뀐 것이 없으면 전에 알린 까닭을 그대로 둔다.
func _set_value(new_value: float, reason: Reason) -> void:
	if new_value != value:
		last_change = new_value - value
		last_reason = reason
		value = new_value
	changed.emit()
