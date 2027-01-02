class_name TauntView
extends RefCounted
## 성문 경비병(바스티안)의 도발: 방패를 두 번 치고 포효하는 동작, 불꽃, 번지는 고리, 외침, 걸린 적의 느낌표.
## 전투에서는 스킬을 쓰는 순간 바로 걸린다. 화면에서만 고리가 닿을 때 느낌표가 뜬다. 숫자는 gate_guard.json에 적혀 있다.

const SHEET: JSON = preload("res://assets/art/units/gate_guard.json")
const SKILL: Texture2D = preload("res://assets/art/units/gate_guard_skill.png")
const WAVE: Texture2D = preload("res://assets/art/units/hits/gate_guard_wave.png")
const SHOUT: Texture2D = preload("res://assets/art/units/hits/gate_guard_shout.png")
const MARK: Texture2D = preload("res://assets/art/units/hits/taunt_mark.png")
## 고리가 끝까지 번지는 장. 갈수록 느려진다
const WAVE_SPREAD: float = 20.0
## 느낌표는 이 장에 머물다가, 도발이 풀리면 뒤의 장으로 옅어진다
const MARK_HOLD: int = 17
## 머리 위로 느낌표를 띄우는 높이 (도트)
const MARK_GAP: float = 3.0

static var _facts: Dictionary = SHEET.data["skill"]

var _view: BattleView
## 도발하는 유닛의 uid -> {"age": 지난 시간, "way": 보는 쪽}
var _roars: Dictionary[int, Dictionary] = {}
## 걸린 적의 uid -> 느낌표가 뜨고 지난 시간. 고리가 아직 안 닿았으면 음수
var _marks: Dictionary[int, float] = {}


func _init(view: BattleView) -> void:
	_view = view


func clear() -> void:
	_roars.clear()
	_marks.clear()


static func has(unit: BattleUnit) -> bool:
	return not unit.is_enemy and unit.defense == null and unit.data.id == StringName(SHEET.data["id"])


## frames장을 지나는 시간 (초)
static func time_of(frames: int) -> float:
	return _facts["times"].slice(0, frames).reduce(func(sum: float, ms: float) -> float: return sum + ms, 0.0) / 1000.0


## 포효하고 나서 고리가 offset만큼 떨어진 땅에 닿기까지 (초). 그림의 고리보다 먼 적에게는 다 번졌을 때 닿는다
static func reach_time(offset: Vector2) -> float:
	var radius: Vector2 = Vector2(_facts["wave"]["radius"][0], _facts["wave"]["radius"][1]) * Town.DOT
	return WAVE_SPREAD * (1.0 - sqrt(1.0 - minf((offset / radius).length(), 1.0))) * _facts["wave"]["ms"] / 1000.0


func start(unit: BattleUnit) -> void:
	_roars[unit.uid] = {"age": 0.0, "way": _view._ways.get(unit.uid, SoldierArt.Way.N)}


## foe가 막 도발에 걸렸다
func mark(foe: BattleUnit) -> void:
	if foe.taunted_by not in _roars or foe.uid in _marks:
		return
	var by: BattleUnit = _view._known[foe.taunted_by]
	_marks[foe.uid] = -time_of(_facts["roar"]) - reach_time(_view._feet(foe, 1.0) - _view._feet(by, 1.0))


## delta: 배속을 곱한 시간
func advance(delta: float) -> void:
	for uid: int in _roars.keys():
		_roars[uid]["age"] += delta
		if _roars[uid]["age"] >= maxf(time_of(_facts["times"].size()), time_of(_facts["roar"]) + _facts["wave"]["count"] * _facts["wave"]["ms"] / 1000.0):
			_roars.erase(uid)
	var hold: float = MARK_HOLD * _facts["mark"]["ms"] / 1000.0
	for uid: int in _marks.keys():
		var is_on: bool = _view._known[uid].has_effect(StatusEffects.TAUNT)
		_marks[uid] = minf(_marks[uid] + delta, hold) if is_on else maxf(_marks[uid], hold) + delta
		if _marks[uid] >= _facts["mark"]["count"] * _facts["mark"]["ms"] / 1000.0:
			_marks.erase(uid)


## 도발하는 동작을 보여 줄 때인지. 밀려나거나 떨어지는 동안은 아니다
func is_roaring(unit: BattleUnit) -> bool:
	return unit.uid in _roars and unit.can_act() and not _view._is_moving(unit) and _roars[unit.uid]["age"] < time_of(_facts["times"].size())


## 도발하는 동작을 보여 줄 때면 그리고 true
func draw_unit(canvas: CanvasItem, unit: BattleUnit, ratio: float) -> bool:
	if not is_roaring(unit):
		return false
	var age: float = _roars[unit.uid]["age"]
	var way: SoldierArt.Way = _roars[unit.uid]["way"]
	var feet: Vector2 = _view._feet(unit, ratio)
	var is_behind: bool = SoldierArt.Way.keys()[way] in _facts["clang"]["behind"]
	if is_behind:
		_draw_clangs(canvas, feet, way, age)
	var foot: Vector2 = Vector2(SHEET.data["foot"][0], SHEET.data["foot"][1])
	_draw_cell(canvas, SKILL, Vector2(ReactionArt.frame_at(_facts["times"], age), way), Vector2.ONE * SHEET.data["cell"], foot, feet)
	if not is_behind:
		_draw_clangs(canvas, feet, way, age)
	var shout: Dictionary = _facts["shout"]
	var late: float = (age - time_of(_facts["roar"])) * 1000.0
	if late >= 0.0 and late < shout["stay"]:
		var size: Vector2 = Vector2.ONE * shout["cell"]
		_draw_cell(canvas, SHOUT, Vector2(floori(late / shout["ms"]) % int(shout["count"]), way), size, size / 2.0, feet + _dots(shout["at"][way]))
	return true


## 방패를 친 두 번의 불꽃
func _draw_clangs(canvas: CanvasItem, feet: Vector2, way: SoldierArt.Way, age: float) -> void:
	for turn: int in _facts["knock"].size():
		HitArt.draw_clang(canvas, turn, feet + _dots(_facts["clang"]["at"][turn][way]), age - time_of(_facts["knock"][turn]))


## 땅을 타고 번지는 고리. 뒤쪽 절반은 유닛보다 먼저, 앞쪽 절반은 나중에 그린다
func draw_waves(canvas: CanvasItem, units: Array[BattleUnit], ratio: float, is_front: bool) -> void:
	var wave: Dictionary = _facts["wave"]
	for unit: BattleUnit in units:
		if unit.uid not in _roars:
			continue
		var frame: int = floori((_roars[unit.uid]["age"] - time_of(_facts["roar"])) * 1000.0 / wave["ms"])
		if frame >= 0 and frame < wave["count"]:
			var size: Vector2 = Vector2(wave["cell"][0], wave["cell"][1])
			_draw_cell(canvas, WAVE, Vector2(frame, int(is_front)), size, size / 2.0, _view._feet(unit, ratio))


## 느낌표를 따로 그리는 적인지. 아직 고리가 안 닿았어도 그렇다
func is_marked(foe: BattleUnit) -> bool:
	return foe.uid in _marks


func draw_mark(canvas: CanvasItem, foe: BattleUnit, ratio: float) -> void:
	var facts: Dictionary = _facts["mark"]
	var age: float = _marks.get(foe.uid, -1.0)
	if age >= 0.0:
		var head: Vector2 = _view._feet(foe, ratio) - Vector2(0.0, _view._size(foe).y + MARK_GAP * Town.DOT)
		_draw_cell(canvas, MARK, Vector2(mini(floori(age * 1000.0 / facts["ms"]), int(facts["count"]) - 1), 0.0), Vector2(facts["cell"][0], facts["cell"][1]), Vector2(facts["foot"][0], facts["foot"][1]), head)


static func _dots(spot: Array) -> Vector2:
	return Vector2(spot[0], spot[1]) * Town.DOT


static func _draw_cell(canvas: CanvasItem, picture: Texture2D, spot: Vector2, size: Vector2, pivot: Vector2, at: Vector2) -> void:
	canvas.draw_texture_rect_region(picture, Rect2((at - pivot * Town.DOT).round(), size * Town.DOT), Rect2(spot * size, size))
