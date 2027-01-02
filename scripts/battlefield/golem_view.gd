class_name GolemView
extends RefCounted
## 골렘의 도트 그림. 해골(EnemyArt)과 달리 맞는 동작이 없고, 양손을 번갈아 내려치고, 걸을 때마다 흙먼지가 난다. 숫자는 golem.json에 적혀 있다.
## 그림을 모두 올리면 메모리를 많이 쓰므로, 골렘이 나오는 전투에서만 불러오고 전투 화면을 닫으면 놓는다.
## BattleView가 부르고, 전투(BattleSim)의 값은 읽기만 한다.

const SHEET: JSON = preload("res://assets/art/units/enemies/golem.json")
const KIND: UnitData = preload("res://data/enemies/golem.tres")
const FOLDER: String = "res://assets/art/units/enemies/golem_%s.png"
const PICTURES: Array[String] = ["stand", "walk", "attack_right", "attack_left", "death", "step", "blow", "blow_ground", "blow_brace", "chip", "fall"]
const HANDS: Array[String] = ["right", "left"]
## 여럿에게 한꺼번에 맞아도 돌 조각은 이 간격으로만 튄다 (초)
const CHIP_GAP: float = 0.12
## 그림자는 병사의 것을 이만큼 키운 크기다. 도트가 커지지 않게 네모로 겹쳐 그린다 (px)
const SHADOW: Array[Vector2] = [Vector2(108.0, 16.0), Vector2(92.0, 28.0), Vector2(64.0, 36.0)]
const SHADOW_COLOR: Color = Color(0.0, 0.0, 0.0, 0.13)

var _view: BattleView
## 불러온 그림. 이름은 PICTURES
var _pictures: Dictionary[String, Texture2D] = {}
## 골렘의 uid -> 지금까지 친 수, 마지막으로 치고 지난 시간
var _blows: Dictionary[int, int] = {}
var _struck: Dictionary[int, float] = {}
## 골렘의 uid -> 마지막으로 맞은 쪽(EnemyArt.side_of), 돌 조각이 튀고 지난 시간
var _sides: Dictionary[int, int] = {}
var _chipped: Dictionary[int, float] = {}


func _init(view: BattleView) -> void:
	_view = view


func clear() -> void:
	_blows.clear()
	_struck.clear()
	_sides.clear()
	_chipped.clear()


## 골렘이 나오는 웨이브면 그림을 미리 불러온다
func prepare(wave: WaveData) -> void:
	if wave.entries.any(func(entry: WaveEntry) -> bool: return entry.enemy.id == KIND.id):
		for title: String in PICTURES:
			_picture(title)


func release() -> void:
	_pictures.clear()


## 보스 골렘은 자리를 더 차지한다. 도트는 키우지 않으므로 보통 골렘만 그린다
static func has(unit: UnitData) -> bool:
	return unit.id == KIND.id and unit.slot_cost == KIND.slot_cost


static func body() -> Vector2:
	return _pair(SHEET.data["body"]) * Town.DOT


## delta: 배속을 곱한 시간
func advance(delta: float) -> void:
	for times: Dictionary in [_struck, _chipped]:
		for uid: int in times:
			times[uid] += delta


## 골렘이 막 쳤다. 걸어가며 스친 것이면 걷는 동작을 그대로 하고, 서서 쳤으면 친 자리가 갈라진다
func strike(unit: BattleUnit) -> void:
	var hand: int = _blows.get(unit.uid, 0) % HANDS.size()
	_blows[unit.uid] = _blows.get(unit.uid, 0) + 1
	if _view._is_moving(unit):
		return
	_struck[unit.uid] = 0.0
	var way: SoldierArt.Way = _view._ways.get(unit.uid, SoldierArt.Way.S)
	var feet: Vector2 = _view._feet(unit, 1.0)
	var facts: Dictionary = SHEET.data["attack"]
	var title: String = HANDS[hand]
	_show(unit, "blow_ground", Vector2(0.0, hand), feet + _pair(facts["ground"][title][way]) * Town.DOT, true)
	_show(unit, "blow_brace", Vector2(0.0, hand), feet + _pair(facts["brace"][title][way]) * Town.DOT, true)
	_show(unit, "blow", Vector2(0.0, hand * SoldierArt.Way.size() + way), feet + _pair(facts["spot"][title][way]) * Town.DOT, facts["behind"][title][way])


## 서서 친 지 얼마 안 됐는지. 그동안은 맞은 자리의 선을 따로 그리지 않는다
func has_struck(unit: BattleUnit) -> bool:
	return is_zero_approx(_struck.get(unit.uid, 1.0))


## 발을 디뎠다. count: 지금까지 디딘 수. 짝수면 오른손이다
func tread(unit: BattleUnit, count: int) -> void:
	_show(unit, "step", Vector2(0.0, (count % HANDS.size()) * SoldierArt.Way.size() + _view._ways.get(unit.uid, SoldierArt.Way.S)), _view._feet(unit, 1.0), true)


## 맞은 쪽에서 돌 조각이 튄다. origin: 맞은 것이 날아온 자리 (px)
func take_blow(unit: BattleUnit, origin: Vector2) -> void:
	var way: SoldierArt.Way = _view._ways.get(unit.uid, SoldierArt.Way.S)
	_sides[unit.uid] = EnemyArt.side_of(HitArt.way_of(_view._spot(unit, 1.0) - origin), way)
	if _chipped.get(unit.uid, CHIP_GAP) < CHIP_GAP:
		return
	_chipped[unit.uid] = 0.0
	var facts: Dictionary = SHEET.data["chip"]
	var side: String = facts["sides"][_sides[unit.uid]]
	_show(unit, "chip", Vector2(0.0, facts["rows"][side][way]), _view._feet(unit, 1.0) + _pair(facts["spot"][side][way]) * Town.DOT, facts["behind"][side][way])


## 쓰러진다. 마지막으로 맞은 쪽에 따라 넘어지는 쪽이 다르다
func fall(unit: BattleUnit) -> void:
	_view._effects.append({"type": &"golem_death", "age": 0.0, "at": _view._feet(unit, 1.0), "row": death_row(_sides.get(unit.uid, 0), _view._ways.get(unit.uid, SoldierArt.Way.S)), "layer": BattleView._layer_of(unit)})


## 쓰러지는 그림의 줄. 비스듬히 맞은 것은 가까운 쪽에 넣는다
static func death_row(side: int, way: SoldierArt.Way) -> int:
	var sides: Dictionary = SHEET.data["death"]["sides"]
	return int(sides[["f", "f", "r", "b", "b", "b", "l", "f"][side]]) * SoldierArt.Way.size() + way


## 지금 그릴 그림의 이름과 칸: [이름, 장]
func frame_of(unit: BattleUnit, ratio: float) -> Array:
	if not unit.can_act() or _view.sim.result != Combat.Result.RUNNING:
		return ["stand", 0]
	if _view._is_moving(unit):
		return ["walk", walk_frame(unit.trodden - _view._spot(unit, 1.0).distance_to(_view._spot(unit, ratio)))]
	if is_zero_approx(unit.cooldowns[0]):
		return ["stand", 0]
	return attack_frame(maxf(unit.cooldowns[0] - BattleSim.TICK * ratio, 0.001), unit.data.skills[0].cooldown, _blows.get(unit.uid, 0))


## 걸은 거리에 맞는 장. 발을 디디는 장은 전투에서 발을 구르는 순간(Behavior.step_length마다)과 같다
static func walk_frame(walked: float) -> int:
	var facts: Dictionary = SHEET.data["walk"]
	return posmod(floori(walked / facts["stride"] * facts["count"] + 0.001), int(facts["count"]))


## 다시 치기까지 left초 남았을 때의 [이름, 장]. 막 친 손이 제자리로 돌아온 뒤 다른 손을 든다. blows: 지금까지 친 수
static func attack_frame(left: float, cooldown: float, blows: int) -> Array:
	var times: Array = SHEET.data["attack"]["times"]
	var hit: int = int(SHEET.data["attack"]["hit"])
	var at: float = (1.0 - left / cooldown) * _sum(times)
	var after: float = _sum(times.slice(hit))
	if at < after:
		return ["attack_" + HANDS[posmod(blows - 1, HANDS.size())], hit + ReactionArt.frame_at(times.slice(hit), at)]
	return ["attack_" + HANDS[posmod(blows, HANDS.size())], ReactionArt.frame_at(times.slice(0, hit), at - after)]


func draw_unit(canvas: CanvasItem, unit: BattleUnit, ratio: float) -> void:
	var frame: Array = frame_of(unit, ratio)
	# 맞는 장은 그림에서 0.15초 멈춰 있다. 그동안 몸이 떨린다
	var shake: Vector2 = EnemyArt.shake_at(_struck.get(unit.uid, INF), SHEET.data["attack"]["times"][SHEET.data["attack"]["hit"]] / 1000.0)
	_draw_cell(canvas, frame[0], Vector2(frame[1], _view._ways.get(unit.uid, SoldierArt.Way.S)), SHEET.data["cell"], SHEET.data["foot"], _view._feet(unit, ratio) + shake)


static func draw_shadow(canvas: CanvasItem, feet: Vector2) -> void:
	for size: Vector2 in SHADOW:
		canvas.draw_rect(Rect2((feet - size / 2.0).round(), size), SHADOW_COLOR)


## 먼지, 갈라진 땅, 튀는 돌
func draw_effect(canvas: CanvasItem, effect: Dictionary) -> void:
	var facts: Dictionary = SHEET.data[effect["picture"]]
	var frame: int = ReactionArt.frame_at(facts["times"], effect["age"])
	_draw_cell(canvas, effect["picture"], effect["cell"] + Vector2(frame, 0.0), facts["cell"], facts["ground"] if facts.has("ground") else facts["middle"], effect["at"])


## 쓰러지는 몸과, 땅에 닿을 때의 흙먼지
func draw_death(canvas: CanvasItem, effect: Dictionary) -> void:
	var facts: Dictionary = SHEET.data["death"]
	var late: float = effect["age"] - _sum(facts["times"].slice(0, int(facts["land"])))
	var dust: Dictionary = SHEET.data["fall"]
	if late >= 0.0 and late < _sum(dust["times"]):
		_draw_cell(canvas, "fall", Vector2(ReactionArt.frame_at(dust["times"], late), 0.0), dust["cell"], dust["ground"], effect["at"])
	if effect["age"] < _sum(facts["times"]):
		_draw_cell(canvas, "death", Vector2(ReactionArt.frame_at(facts["times"], effect["age"]), effect["row"]), SHEET.data["cell"], SHEET.data["foot"], effect["at"])


static func time_of(effect: Dictionary) -> float:
	if effect["type"] == &"golem_death":
		var facts: Dictionary = SHEET.data["death"]
		return maxf(_sum(facts["times"]), _sum(facts["times"].slice(0, int(facts["land"]))) + _sum(SHEET.data["fall"]["times"]))
	return _sum(SHEET.data[effect["picture"]]["times"])


## is_under: 몸보다 먼저 그린다
func _show(unit: BattleUnit, picture: String, cell: Vector2, at: Vector2, is_under: bool) -> void:
	_view._effects.append({"type": &"golem", "age": 0.0, "picture": picture, "cell": cell, "at": at, "is_under": is_under, "layer": BattleView._layer_of(unit)})


func _picture(title: String) -> Texture2D:
	if title not in _pictures:
		_pictures[title] = load(FOLDER % title)
	return _pictures[title]


## ms를 더해 초로
static func _sum(times: Array) -> float:
	return times.reduce(func(sum: float, ms: float) -> float: return sum + ms, 0.0) / 1000.0


static func _pair(numbers: Array) -> Vector2:
	return Vector2(numbers[0], numbers[1])


func _draw_cell(canvas: CanvasItem, title: String, spot: Vector2, cell: Array, pivot: Array, at: Vector2) -> void:
	var size: Vector2 = _pair(cell)
	canvas.draw_texture_rect_region(_picture(title), Rect2((at - _pair(pivot) * Town.DOT).round(), size * Town.DOT), Rect2(spot * size, size))
