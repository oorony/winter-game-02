class_name PotionView
extends RefCounted
## 약제사(콘스탄트)의 물약: 초록 물약을 던지는 동작, 날아가는 물약, 터짐과 웅덩이, 낫는 아군에게 붙는 표시.
## 서기, 걷기, 보라 물약(평타)의 동작은 다른 정예처럼 EliteArt가 그린다. 숫자는 apothecary.json에 적혀 있다.
## 웅덩이는 보이기만 한다. BattleView가 부르고, 전투(BattleSim)의 값은 읽기만 한다.

## 물약과 터짐 그림의 줄: 보라(평타), 초록(스킬)
enum Kind { PURPLE, GREEN }

const ID: StringName = &"apothecary"
const SHEET: JSON = preload("res://assets/art/units/apothecary.json")
const POTION: Texture2D = preload("res://assets/art/units/hits/apothecary_potion.png")
const BURST: Texture2D = preload("res://assets/art/units/hits/apothecary_burst.png")
const POOLS: Dictionary[Kind, Texture2D] = {
	Kind.PURPLE: preload("res://assets/art/units/hits/apothecary_pool_purple.png"), Kind.GREEN: preload("res://assets/art/units/hits/apothecary_pool_green.png"),
}
const HEAL: Texture2D = preload("res://assets/art/units/hits/apothecary_heal.png")
const GUARD: Texture2D = preload("res://assets/art/units/hits/apothecary_guard.png")
## 가까이 던지면 낮게 난다. 이 비율보다 낮아지지는 않고, FAR px부터는 그림의 높이 그대로다
const LOWEST_ARC: float = 0.4
const FAR: float = 300.0
## 내구력 표시가 머리의 오른쪽 위에서 떨어진 거리 (도트)
const GUARD_GAP: Vector2 = Vector2(5.0, 4.0)

var _view: BattleView
## 날고 있는 초록 물약 -> {"from": 떠난 손, "to": 터질 땅, "before"와 "now": 바로 전 step과 지금 얼마나 갔는지 (0~1)}
var _flying: Dictionary[Potion, Dictionary] = {}
## 물약에 맞은 아군의 uid -> {"age": 지난 시간, "out": 나은 것이 끝나고 지난 시간. 낫는 중이면 음수}
var _cures: Dictionary[int, Dictionary] = {}
## 이번 step에 보라 물약이 터진 유닛. 여럿을 맞혀도 한 번만 터진다
var _burst_by: Array[int] = []


func _init(view: BattleView) -> void:
	_view = view


func clear() -> void:
	_flying.clear()
	_cures.clear()
	_burst_by.clear()


static func throws(unit: BattleUnit) -> bool:
	return not unit.is_enemy and unit.defense == null and unit.data.id == ID


## 초록 물약을 던지는 중인지. 던진 뒤 자세를 거두는 동안도 그렇다
static func is_throwing(unit: BattleUnit) -> bool:
	return throws(unit) and (unit.brew != null or unit.rest_left > 0.0001)


## 던지는 동안 보는 쪽. 노린 아군을 보고, 던진 뒤에는 그대로 있는다
func way_of(unit: BattleUnit, before: SoldierArt.Way) -> SoldierArt.Way:
	var ally: BattleUnit = null if unit.brew == null else _view._known.get(unit.brew_uid)
	return before if ally == null or ally == unit else SoldierArt.way_of(_view._spot(ally, 1.0) - _view._spot(unit, 1.0), before)


## 초록 물약을 던지는 장. 손을 떠나는 순간은 전투가 정하고, 그림은 거기에 맞춘다
static func frame_of(unit: BattleUnit, ratio: float) -> int:
	var skill: SkillData = unit.data.mana_skill
	var times: Array = SHEET.data["skill"]["times"]
	var release: int = int(SHEET.data["skill"]["release"])
	var passed: float = BattleSim.TICK * ratio
	var frame: int = 0
	if unit.brew != null:
		frame = ReactionArt.frame_at(times.slice(0, release), _sum(times.slice(0, release)) * (1.0 - maxf(unit.brew_left - passed, 0.0) / skill.aim_time))
	else:
		frame = release + ReactionArt.frame_at(times.slice(release), _sum(times.slice(release)) * (1.0 - clampf((unit.rest_left - passed) / skill.rest_time, 0.0, 1.0)))
	return 1 + int(SHEET.data["walk"]) + EliteArt._swing_columns(ID) + frame


## 물약이 떠나는 손. 발에서 잰 거리 (px)
static func hand_of(kind: Kind, way: SoldierArt.Way) -> Vector2:
	return _dots((SHEET.data["hand"] if kind == Kind.PURPLE else SHEET.data["skill"]["hand"])[way])


## 전투가 한 step 간 뒤에 부른다
func follow(sim: BattleSim) -> void:
	_burst_by.clear()
	var left: Dictionary[Potion, Dictionary] = {}
	for potion: Potion in sim.potions:
		var flight: Dictionary = _flying.get(potion, {})
		if flight.is_empty():
			var hand: Vector2 = hand_of(Kind.GREEN, _view._ways.get(potion.thrower.uid, SoldierArt.Way.N))
			flight = {"from": _view._feet(potion.thrower, 1.0) + hand, "to": _ground_at(potion.goal, potion.place), "now": 0.0}
		flight["before"] = flight["now"]
		flight["now"] = potion.start.distance_to(potion.position) / potion.start.distance_to(potion.goal)
		left[potion] = flight
	_flying = left


## 보라 물약이 적에게 맞았다. 처음 맞은 상대가 노린 상대라서 그 발밑에서 터진다
func strike(from: BattleUnit, to: BattleUnit) -> void:
	if from.uid in _burst_by:
		return
	_burst_by.append(from.uid)
	var is_flying: bool = to.place == Combat.Place.AIR
	_show_burst(Kind.PURPLE, _view._spot(to, 1.0) if is_flying else _view._feet(to, 1.0), BattleView._layer_of(to), not is_flying)


## 초록 물약이 땅이나 성벽 위에서 터졌다
func burst(at: Vector2, place: Combat.Place) -> void:
	_show_burst(Kind.GREEN, _ground_at(at, place), BattleView.layer_at(place, at, 0.0), true)


## 아군이 물약에 맞았다. 낫는 중에 또 맞으면 표시는 이어진다
func cure(unit: BattleUnit) -> void:
	if unit.uid not in _cures or _cures[unit.uid]["out"] >= 0.0:
		_cures[unit.uid] = {"age": 0.0, "out": -1.0}


## delta: 배속을 곱한 시간
func advance(delta: float) -> void:
	for uid: int in _cures.keys():
		var mark: Dictionary = _cures[uid]
		mark["age"] += delta
		if mark["out"] >= 0.0:
			mark["out"] += delta
		elif not _view._known[uid].has_effect(StatusEffects.CURE):
			mark["out"] = 0.0
		if mark["out"] >= SHEET.data["guard"]["out"]["count"] * SHEET.data["guard"]["out"]["ms"] / 1000.0:
			_cures.erase(uid)


## 물약이 from에서 to로 progress만큼 갔을 때의 자리. 머리 위로 솟았다가 떨어진다
static func spot_at(kind: Kind, from: Vector2, to: Vector2, progress: float) -> Vector2:
	var height: float = SHEET.data["potion"][_row(kind)]["height"] * Town.DOT * clampf(from.distance_to(to) / FAR, LOWEST_ARC, 1.0)
	return from.lerp(to, progress) - Vector2(0.0, height * sin(progress * PI))


## at: 물약의 가운데 (px). is_left: 왼쪽으로 던졌으면 거꾸로 돈다
static func draw_potion(canvas: CanvasItem, kind: Kind, at: Vector2, progress: float, is_left: bool) -> void:
	var facts: Dictionary = SHEET.data["potion"]
	var turn: int = floori(progress * facts[_row(kind)]["turns"] * facts["ways"])
	var size: Vector2 = Vector2(facts["cell"][0], facts["cell"][1])
	_draw_cell(canvas, POTION, Vector2(posmod(-turn if is_left else turn, int(facts["ways"])), kind), size, size / 2.0, at)


## 날고 있는 초록 물약
func draw_flying(canvas: CanvasItem, ratio: float) -> void:
	for flight: Dictionary in _flying.values():
		var progress: float = lerpf(flight["before"], flight["now"], ratio)
		draw_potion(canvas, Kind.GREEN, spot_at(Kind.GREEN, flight["from"], flight["to"], progress), progress, flight["to"].x < flight["from"].x)


static func draw_burst(canvas: CanvasItem, kind: Kind, at: Vector2, age: float) -> void:
	var facts: Dictionary = SHEET.data["burst"]
	var frame: int = mini(floori(age * 1000.0 / facts["ms"]), int(facts["count"]) - 1)
	_draw_cell(canvas, BURST, Vector2(frame, kind), Vector2(facts["cell"][0], facts["cell"][1]), Vector2(facts["ground"][0], facts["ground"][1]), at)


## 터지고 delay가 지나야 고이기 시작한다
static func draw_pool(canvas: CanvasItem, kind: Kind, at: Vector2, age: float) -> void:
	var facts: Dictionary = SHEET.data["pool"]
	var frame: int = floori((age * 1000.0 - facts["delay"]) / facts["ms"])
	if frame >= 0 and frame < facts[_row(kind)]["count"]:
		_draw_cell(canvas, POOLS[kind], Vector2(frame, 0.0), Vector2(facts["cell"][0], facts["cell"][1]), Vector2(facts["ground"][0], facts["ground"][1]), at)


static func burst_time() -> float:
	return SHEET.data["burst"]["count"] * SHEET.data["burst"]["ms"] / 1000.0


static func pool_time(kind: Kind) -> float:
	var facts: Dictionary = SHEET.data["pool"]
	return (facts["delay"] + facts[_row(kind)]["count"] * facts["ms"]) / 1000.0


## 낫는 아군의 몸에 떠오르는 초록 십자와, 머리 옆의 작은 방패(내구력). 자리를 옮겨도 따라다닌다
func draw_cure(canvas: CanvasItem, unit: BattleUnit, ratio: float) -> void:
	if unit.uid not in _cures:
		return
	var mark: Dictionary = _cures[unit.uid]
	var box: Rect2 = _view._box(unit, ratio)
	if mark["out"] < 0.0:
		var heal: Dictionary = SHEET.data["heal"]
		var size: Vector2 = Vector2(heal["cell"][0], heal["cell"][1])
		_draw_cell(canvas, HEAL, Vector2(floori(mark["age"] * 1000.0 / heal["ms"]) % int(heal["count"]), 0.0), size, size / 2.0, box.get_center())
	var guard: Dictionary = SHEET.data["guard"]
	var cell: Vector2 = Vector2(guard["cell"][0], guard["cell"][1])
	_draw_cell(canvas, GUARD, Vector2(guard_frame(mark["age"], mark["out"]), 0.0), cell, cell / 2.0, Vector2(box.end.x, box.position.y) + GUARD_GAP * Town.DOT)


## 방패의 장: 생길 때 한 번, 낫는 동안 되풀이, 끝나면 한 번
static func guard_frame(age: float, out: float) -> int:
	var facts: Dictionary = SHEET.data["guard"]
	if out >= 0.0:
		return int(facts["out"]["first"]) + mini(floori(out * 1000.0 / facts["out"]["ms"]), int(facts["out"]["count"]) - 1)
	var opening: float = facts["in"]["count"] * facts["in"]["ms"]
	if age * 1000.0 < opening:
		return int(facts["in"]["first"]) + floori(age * 1000.0 / facts["in"]["ms"])
	return int(facts["loop"]["first"]) + floori((age * 1000.0 - opening) / facts["loop"]["ms"]) % int(facts["loop"]["count"])


func _show_burst(kind: Kind, at: Vector2, layer: BattleView.Layer, has_pool: bool) -> void:
	_view._effects.append({"type": &"potion_burst", "age": 0.0, "kind": kind, "at": at})
	if has_pool:
		_view._effects.append({"type": &"pool", "age": 0.0, "kind": kind, "at": at, "layer": layer})


static func _ground_at(at: Vector2, place: Combat.Place) -> Vector2:
	return FieldSpot.of(at, FieldSpot.WALL_LIFT if place == Combat.Place.WALL else 0.0)


static func _row(kind: Kind) -> String:
	return SHEET.data["potion"]["rows"][kind]


## ms를 더해 초로
static func _sum(times: Array) -> float:
	return times.reduce(func(sum: float, ms: float) -> float: return sum + ms, 0.0) / 1000.0


static func _dots(spot: Array) -> Vector2:
	return Vector2(spot[0], spot[1]) * Town.DOT


static func _draw_cell(canvas: CanvasItem, picture: Texture2D, spot: Vector2, size: Vector2, pivot: Vector2, at: Vector2) -> void:
	canvas.draw_texture_rect_region(picture, Rect2((at - pivot * Town.DOT).round(), size * Town.DOT), Rect2(spot * size, size))
