class_name ReactionView
extends RefCounted
## 그림이 있는 아군이 맞는 동작과 쓰러진 몸. 규칙은 설오(MagpieView)와 같다: 공격을 끊지 않고, 쓰러진 몸은 전투가 끝날 때까지 남는다.
## BattleView가 부르고, 전투(BattleSim)의 값은 읽기만 한다.

var _view: BattleView
## uid -> 하고 있는 맞는 동작: {"age": 지난 시간, "side": 맞은 쪽}. 끝나도 HURT_GAP이 지날 때까지 남아서, 이어서 맞아도 다시 하지 않는다
var _hurts: Dictionary[int, Dictionary] = {}
## uid -> 마지막으로 맞은 쪽. 쓰러질 때 본다
var _sides: Dictionary[int, int] = {}


func _init(view: BattleView) -> void:
	_view = view


func clear() -> void:
	_hurts.clear()
	_sides.clear()


static func has(unit: BattleUnit) -> bool:
	return not unit.is_enemy and unit.defense == null and ReactionArt.has(unit.data)


func take_blow(from: BattleUnit, to: BattleUnit) -> void:
	var way: SoldierArt.Way = HitArt.way_of(_view._spot(to, 1.0) - _view._spot(from, 1.0))
	_sides[to.uid] = EnemyArt.side_of(way, _view._ways.get(to.uid, SoldierArt.Way.N))
	if to.uid not in _hurts and _is_free(to, 1.0) and to.data.skills[0].cooldown - to.cooldowns[0] >= MagpieView.SWUNG:
		_hurts[to.uid] = {"age": 0.0, "side": _sides[to.uid]}


## 쓰러진 몸을 남긴다
func fall(dead: BattleUnit) -> void:
	var feet: Vector2 = _view._feet(dead, 1.0)
	if dead.place == Combat.Place.GROUND:
		# 무너진 성벽에서 떨어지던 중이었으면 땅까지 내린다
		feet.y += _view._lift_of(dead)
	var body: Dictionary = {"id": dead.data.id, "way": _view._ways.get(dead.uid, SoldierArt.Way.N), "side": _sides.get(dead.uid, 0), "age": 0.0}
	_view._fallen.append({"at": feet, "mark": feet, "size": _view._size(dead), "layer": BattleView._layer_of(dead), "cell": BattleWall.cell_at(dead.position.x), "body": body})


## delta: 배속을 곱한 시간
func advance(delta: float) -> void:
	for uid: int in _hurts.keys():
		_hurts[uid]["age"] += delta
		if _hurts[uid]["age"] >= MagpieView.HURT_GAP:
			_hurts.erase(uid)
	for fallen: Dictionary in _view._fallen:
		if fallen.has("body"):
			fallen["body"]["age"] += delta


## 맞는 동작을 보여 줄 때면 그리고 true
func draw_hurt(canvas: CanvasItem, unit: BattleUnit, ratio: float) -> bool:
	if not is_reeling(unit, ratio):
		return false
	var hurt: Dictionary = _hurts[unit.uid]
	ReactionArt.draw(canvas, unit.data.id, ReactionArt.HURT, _view._feet(unit, ratio) + _view._lean_of(unit), _view._ways.get(unit.uid, SoldierArt.Way.N), hurt["side"], hurt["age"])
	return true


func is_reeling(unit: BattleUnit, ratio: float) -> bool:
	return unit.uid in _hurts and _hurts[unit.uid]["age"] < ReactionArt.length_of(ReactionArt.HURT) and _is_free(unit, ratio)


func draw_fallen(canvas: CanvasItem, fallen: Dictionary) -> void:
	var body: Dictionary = fallen["body"]
	ReactionArt.draw(canvas, body["id"], ReactionArt.DEATH, fallen["mark"], body["way"], body["side"], body["age"])


## 걷지도, 조준하지도, 곧 때리지도 않는지
func _is_free(unit: BattleUnit, ratio: float) -> bool:
	if not unit.can_act() or unit.covered_by != 0 or unit.shots_left > 0 or PotionView.is_throwing(unit) or _view._is_moving(unit):
		return false
	var left: float = unit.cooldowns[0]
	return is_zero_approx(left) or left - BattleSim.TICK * ratio >= MagpieView.ROOM
