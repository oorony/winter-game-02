class_name MagpieView
extends RefCounted
## 전투에서 설오와 까치가 보이는 모습. BattleView가 부르고, 전투(BattleSim)의 값은 읽기만 한다.
## 까치의 높이, 내리꽂는 줄기, 떨어지는 깃털, 강화 평타로 돌아가는 길은 여기서만 정하고 전투에는 없다.

## 어깨, 맞히는 곳, 꼭대기, 지나가며 오르는 높이 (px)
const SHOULDER: float = 54.0
const BODY: float = 26.0
const TOP: float = 392.0
const MIDWAY: float = 112.0
## 내리꽂는 동안 갈수록 빨라지는 정도. 곡선을 따라 간 거리의 비율 = 진행 비율의 이만큼 제곱
const DIVE_RUSH: float = 1.9
## 곡선의 길이를 잴 때 나누는 수
const DIVE_PARTS: int = 32
## 까치 뒤에 남는 줄기가 이어지는 시간 (초)와, 이보다 느리면 남지 않는 빠르기 (1초에 px)
const TRAIL_TIME: float = 0.085
const TRAIL_SPEED: float = 460.0
const TRAIL_PARTS: int = 26
## 꿰뚫은 자리에 보이는 선의 시간 (초)과 길이 (px)
const SPIKE_TIME: float = 0.2
const SPIKE_LENGTH: float = 150.0
## 강화 평타에 맞은 적마다 보이는 짧은 칼자국의 길이 (px)와 굵기의 비율. 검기가 한 바퀴 도는 시간 (초)에 맞춰 차례로 나온다
const NICK_LENGTH: float = 60.0
const NICK_WIDTH: float = 0.65
const SWEEP_TIME: float = 0.24
## 막는 동작은 이만큼 지나야 다시 한다. 때린 뒤 SWUNG초가 지났고 다음 공격까지 ROOM초가 남았을 때만 한다
const HURT_GAP: float = 1.2
const SWUNG: float = 0.3
const ROOM: float = 0.3
## 다음 공격이 보통 평타면, 이만큼 남았을 때 강화 평타의 동작을 끝내고 칼을 든다 (초)
const SETTLE: float = 0.14

var _view: BattleView
## 설오의 uid -> 하고 있는 동작: {"act": &"recv"나 &"spin"이나 &"hurt", "age": 지난 시간, ...}
var _acts: Dictionary[int, Dictionary] = {}
## 설오의 uid -> 마지막으로 막은 뒤 지난 시간
var _since_hurt: Dictionary[int, float] = {}
## 날고 있는 까치: {"bird": Bird, "clock": 보여 주는 때, "legs": 지나온 길, "lit": 맞힌 뒤인지, "end": 어깨에 닿는 때. 아직 모르면 INF}
var _flights: Array[Dictionary] = []
## 떨어지는 깃털, 꿰뚫은 자리의 선
var _feathers: Array[Dictionary] = []
var _spikes: Array[Dictionary] = []


func _init(view: BattleView) -> void:
	_view = view


func clear() -> void:
	_acts.clear()
	_since_hurt.clear()
	_flights.clear()
	_feathers.clear()
	_spikes.clear()


static func is_keeper(unit: BattleUnit) -> bool:
	return not unit.is_enemy and unit.defense == null and MagpieArt.has(unit.data)


# --- 전투에서 읽기 ---

## step이 끝날 때마다 부른다. 까치가 지나온 길을 적어 둔다
func follow(sim: BattleSim) -> void:
	for bird: Bird in sim.birds:
		var flight: Dictionary = _flight_of(bird)
		if flight.is_empty():
			flight = {"bird": bird, "clock": 0.0, "legs": [], "lit": false, "end": INF, "lift": _view._lift_of(bird.owner)}
			_flights.append(flight)
		_note_leg(flight)
	for flight: Dictionary in _flights:
		var bird: Bird = flight["bird"]
		if flight["end"] == INF and bird not in sim.birds:
			# 돌아왔거나, 설오가 쓰러졌다
			_note_leg(flight)
			flight["end"] = bird.age


func _note_leg(flight: Dictionary) -> void:
	var bird: Bird = flight["bird"]
	var legs: Array = flight["legs"]
	if bird.phase == Bird.Phase.DONE:
		if not legs.is_empty():
			legs[-1]["goal"] = bird.goal
		return
	if not legs.is_empty():
		# 움직이는 적과 주인을 따라가다가 끝난 자리
		legs[-1]["goal"] = bird.goal if legs[-1]["began"] == bird.began else bird.from
	if legs.is_empty() or legs[-1]["began"] != bird.began:
		var lift: float = _view._lift_of(bird.target) if bird.target != null else 0.0
		legs.append({"phase": bird.phase, "began": bird.began, "length": bird.length, "from": bird.from, "goal": bird.goal, "from_top": bird.is_from_top, "lift": lift})


func _flight_of(bird: Bird) -> Dictionary:
	for flight: Dictionary in _flights:
		if flight["bird"] == bird:
			return flight
	return {}


## 설오와 까치에게만 있는 일이면 보여 주고 true. 나머지는 BattleView가 하던 대로 한다
func show_event(event: Dictionary) -> bool:
	match event["type"]:
		&"attack":
			var from: BattleUnit = _view._known[event["from"]]
			var to: BattleUnit = _view._known[event["to"]]
			if is_keeper(to):
				_block(to, from)
			if not is_keeper(from):
				return false
			if event["skill"] == from.data.mana_skill:
				_pierce(from, to)
				return true
			if from.is_charged(event["skill"]):
				_cut(from, to, event["skill"])
				return true
		&"circle":
			_start_spin(_view._known[event["uid"]], _view._known[event["to"]])
			return true
		&"charge":
			var unit: BattleUnit = _view._known[event["uid"]]
			# 까치는 그림이 한 step 늦으므로 그만큼 기다렸다가 받는다
			_acts[unit.uid] = {"act": &"recv", "age": -BattleSim.TICK}
			var feet: Vector2 = _view._feet(unit, 1.0)
			_drop_feather(feet + Vector2(-22.0, -72.0), feet.y - 8.0, 0.05, 0.2, -1.5, 14.0, 2.1, 9.5)
			_drop_feather(feet + Vector2(-20.0, -56.0), feet.y + 6.0, 0.22, 3.4, -0.5, 9.0, 1.5, 7.0)
			return true
		&"death":
			var dead: BattleUnit = _view._known[event["uid"]]
			if is_keeper(dead):
				_fall(dead)
				return true
	return false


## 까치가 꿰뚫은 자리
func _pierce(from: BattleUnit, to: BattleUnit) -> void:
	var at: Vector2 = _view._spot(to, 1.0)
	var way: Vector2 = Vector2(0.5, 0.85)
	for flight: Dictionary in _flights:
		if flight["bird"].owner == from:
			flight["lit"] = true
			way = _heading(flight, flight["bird"].age)
	_spikes.append({"age": -BattleSim.TICK, "at": at, "way": way, "length": SPIKE_LENGTH, "width": 1.0})
	_view._effects.append({"type": &"dust", "age": 0.0, "row": 2, "at": _view._feet(to, 1.0), "layer": BattleView._layer_of(to)})
	var feet: Vector2 = _view._feet(to, 1.0)
	_drop_feather(at + Vector2(-4.0, -8.0), feet.y + 4.0, 0.0, 0.4, -1.0, 12.0, 1.9, 9.5)
	_drop_feather(at + Vector2(6.0, -8.0), feet.y - 4.0, 0.11, 2.6, 1.0, 12.0, 1.9, 9.5)
	if to.is_enemy and BattleView._has_art(to):
		_view._take_blow(from, to, from.data.mana_skill, at - way)


## 강화 평타에 맞은 자리의 짧은 칼자국. 여럿이 맞아도 어지럽지 않게 작고, 검기가 닿는 차례대로 나온다
func _cut(from: BattleUnit, to: BattleUnit, skill: SkillData) -> void:
	var stood: Vector2 = _view._previous.get(from.uid, _view._spot(from, 1.0))
	var at: Vector2 = _view._spot(to, 1.0)
	# 검기는 설오의 둘레를 시계 방향으로 돈다
	var around: float = (at - _view._spot(from, 1.0)).angle()
	var first: float = (at - stood).angle() - deg_to_rad(100.0)
	var target: BattleUnit = _view._known.get(from.target_uid)
	if target != null:
		first = (_view._spot(target, 1.0) - stood).angle() - deg_to_rad(100.0)
	_spikes.append({"age": -SWEEP_TIME * fposmod(around - first, TAU) / TAU, "at": at, "way": Vector2.from_angle(around + deg_to_rad(75.0)), "length": NICK_LENGTH, "width": NICK_WIDTH})
	if to.is_enemy and BattleView._has_art(to):
		_view._take_blow(from, to, skill, stood)


func _start_spin(unit: BattleUnit, target: BattleUnit) -> void:
	var stood: Vector2 = _view._previous.get(unit.uid, _view._spot(unit, 1.0)) + Vector2(0.0, _view._size(unit).y / 2.0)
	# 지금 자리로 미끄러져 오는 것은 강화 평타의 길을 따른다
	_acts.erase(unit.uid)
	_view._previous[unit.uid] = _view._body_spot(unit)
	var feet: Vector2 = _view._feet(unit, 1.0)
	var gap: Vector2 = _view._feet(target, 1.0) - stood
	var start: float = MagpieArt.facts(&"spin")["ring"]["start"] / 1000.0
	var way: SoldierArt.Way = SoldierArt.way_of(gap, _view._ways.get(unit.uid, SoldierArt.Way.N))
	_acts[unit.uid] = {"act": &"spin", "age": start, "way": way, "ahead": gap.normalized() if gap != Vector2.ZERO else Vector2.DOWN, "shift": feet - stood, "more": unit.charges > 0}
	_drop_feather(stood + Vector2(-8.0, -66.0), stood.y + 2.0, 0.04, 2.0 + unit.uid, 0.5, 11.0, 1.8, 8.5)
	for spot: Vector2 in [stood, feet]:
		_view._effects.append({"type": &"dust", "age": 0.0, "row": 1, "at": spot, "layer": BattleView._layer_of(unit)})


## 칼로 막으며 한 발을 뒤로 뺀다. 공격하는 동작을 끊지 않는다
func _block(unit: BattleUnit, from: BattleUnit) -> void:
	var way: SoldierArt.Way = HitArt.way_of(_view._spot(unit, 1.0) - _view._spot(from, 1.0))
	var side: int = EnemyArt.side_of(way, _view._ways.get(unit.uid, SoldierArt.Way.N))
	var left: float = unit.cooldowns[0]
	var is_free: bool = is_zero_approx(left) or (left >= ROOM and unit.data.skills[0].cooldown - left >= SWUNG)
	_view._blows_taken[unit.uid] = {"age": 0.0, "stop": 0.0, "hurt": EnemyArt.Hurt.SIDE, "side": side}
	if _acts.has(unit.uid) or not is_free or _since_hurt.get(unit.uid, INF) < HURT_GAP:
		return
	_since_hurt[unit.uid] = 0.0
	_acts[unit.uid] = {"act": &"hurt", "age": 0.0, "side": side}


## 쓰러진 몸은 전투가 끝날 때까지 남고, 까치는 한 바퀴 돌며 내려와 곁에 앉는다
func _fall(dead: BattleUnit) -> void:
	var way: SoldierArt.Way = _view._ways.get(dead.uid, SoldierArt.Way.N)
	var side: int = _view._blows_taken.get(dead.uid, {"side": 0})["side"]
	var feet: Vector2 = _view._feet(dead, 1.0)
	_acts.erase(dead.uid)
	var mourn: Dictionary = {"owner": dead, "way": way, "side": side, "age": 0.0, "bird_age": 0.0, "from": feet - Vector2(6.0, SHOULDER), "is_waiting": false}
	for flight: Dictionary in _flights:
		mourn["is_waiting"] = mourn["is_waiting"] or flight["bird"].owner == dead
	_view._fallen.append({"at": feet, "mark": feet, "size": _view._size(dead), "layer": BattleView._layer_of(dead), "cell": BattleWall.cell_at(dead.position.x), "mourn": mourn})
	_drop_feather(feet + Vector2(-6.0, -72.0), feet.y - 10.0, 0.06, 0.3, -1.2, 11.0, 1.9, 7.5)
	_drop_feather(feet + Vector2(8.0, -82.0), feet.y + 14.0, 0.23, 2.8, 1.1, 11.0, 2.3, 7.5)


# --- 시간 ---

## delta: 배속을 곱한 시간
func advance(delta: float, ratio: float) -> void:
	for uid: int in _acts.keys():
		_acts[uid]["age"] += delta
		if _acts[uid]["age"] >= MagpieArt.length_of(_acts[uid]["act"]):
			_acts.erase(uid)
	for uid: int in _since_hurt.keys():
		_since_hurt[uid] += delta
	for flight: Dictionary in _flights:
		# 유닛처럼 한 step 늦게 그려서, 바로 전 step과 지금 사이를 잇는다
		flight["clock"] = flight["clock"] + delta if flight["end"] != INF else maxf(flight["bird"].age - BattleSim.TICK * (1.0 - ratio), 0.0)
	for fallen: Dictionary in _view._fallen:
		if fallen.has("mourn"):
			_mourn(fallen, delta)
	_flights = _flights.filter(func(flight: Dictionary) -> bool: return flight["clock"] < flight["end"])
	for part: Dictionary in _feathers + _spikes:
		part["age"] += delta
	_feathers = _feathers.filter(func(feather: Dictionary) -> bool: return feather["age"] < feather["time"] + 0.35)
	_spikes = _spikes.filter(func(spike: Dictionary) -> bool: return spike["age"] < SPIKE_TIME)


## 날고 있던 까치는 하던 활공을 마친 자리에서 온다
func _mourn(fallen: Dictionary, delta: float) -> void:
	var mourn: Dictionary = fallen["mourn"]
	mourn["age"] += delta
	if mourn["is_waiting"]:
		for flight: Dictionary in _flights:
			if flight["bird"].owner == mourn["owner"]:
				mourn["from"] = _spot_at(flight, minf(flight["clock"], flight["end"]))
				if flight["clock"] < flight["end"]:
					return
		mourn["is_waiting"] = false
	mourn["bird_age"] += delta


func _drop_feather(at: Vector2, ground: float, delay: float, turn: float, side: float, swing: float, time: float, speed: float) -> void:
	_feathers.append({"age": -delay, "at": at, "ground": ground, "turn": turn, "side": side, "swing": swing, "time": time, "speed": speed})


# --- 설오 그리기 ---

## 강화 평타로 돌아가는 동안, 그림이 전투의 자리에서 비켜난 거리 (px)
func offset_of(unit: BattleUnit) -> Vector2:
	var act: Dictionary = _acts.get(unit.uid, {})
	if act.is_empty() or act["act"] != &"spin":
		return Vector2.ZERO
	var start: Vector2 = MagpieArt.went_at(MagpieArt.facts(&"spin")["ring"]["start"] / 1000.0)
	var went: Vector2 = ((MagpieArt.went_at(act["age"]) - start) / (Vector2.ONE - start)).clampf(0.0, 1.0)
	var ahead: Vector2 = act["ahead"]
	var right: Vector2 = -ahead.orthogonal()
	var shift: Vector2 = act["shift"]
	return ahead * shift.dot(ahead) * went.x + right * shift.dot(right) * went.y - shift


func draw_unit(canvas: CanvasItem, unit: BattleUnit, ratio: float) -> void:
	var feet: Vector2 = _view._feet(unit, ratio) + _view._lean_of(unit)
	var way: SoldierArt.Way = _view._ways.get(unit.uid, SoldierArt.Way.N)
	var is_away: bool = _flights.any(func(flight: Dictionary) -> bool: return flight["bird"].owner == unit)
	var is_glowing: bool = unit.charges > 0 and not is_away
	var act: Dictionary = _acts.get(unit.uid, {})
	var left: float = maxf(unit.cooldowns[0] - BattleSim.TICK * ratio, 0.0)
	var has_target: bool = unit.target_uid != 0 and left > 0.0
	if unit.can_act() and not act.is_empty() and act["age"] >= 0.0:
		match act["act"]:
			&"recv":
				MagpieArt.draw_act(canvas, &"recv", feet, way, MagpieArt.frame_at(&"recv", act["age"]))
				return
			&"spin":
				var link: float = MagpieArt.length_of(&"link")
				if is_glowing and has_target and left <= link:
					MagpieArt.draw_act(canvas, &"link", feet, way, MagpieArt.frame_at(&"link", link - left))
					return
				if is_glowing or not has_target or left > SETTLE:
					var rest: Dictionary = MagpieArt.facts(&"spin")["rest"]
					var frame: int = MagpieArt.frame_at(&"spin", act["age"])
					MagpieArt.draw_act(canvas, &"spin", feet, act["way"], frame if act["more"] or frame < rest["from"] else int(rest["first"] + frame - rest["from"]))
					return
			&"hurt":
				if not _view._is_moving(unit) and (not has_target or left > ROOM):
					var sheet: StringName = &"no_bird_hurt" if is_away else (&"glow_hurt" if is_glowing else &"hurt")
					MagpieArt.draw_act(canvas, sheet, feet, way, MagpieArt.frame_at(&"hurt", act["age"]), act["side"])
					return
	var pictures: Array = MagpieArt.NO_BIRD if is_away else (MagpieArt.GLOW if is_glowing else EliteArt.PICTURES[unit.data.id])
	var shown: int = _view._frame_of(unit, ratio)
	if is_glowing and has_target and not _view._is_moving(unit) and unit.can_act():
		# 다음이 강화 평타면 몸을 낮추며 감는다
		var wind: float = MagpieArt.facts(&"spin")["ring"]["start"] / 1000.0
		if left <= wind:
			MagpieArt.draw_act(canvas, &"spin", feet, way, MagpieArt.frame_at(&"spin", wind - left))
			return
		if EliteArt.is_winding_up(unit.data.id, left, unit.data.skills[0].cooldown, _view._blows.get(unit.uid, 0)):
			shown = SoldierArt.STAND
	EliteArt.draw(canvas, unit.data.id, feet, way, shown, pictures)


## 강화 평타의 검기. 몸의 뒤쪽 절반은 유닛보다 먼저, 앞쪽 절반은 나중에 그린다
func draw_rings(canvas: CanvasItem, units: Array[BattleUnit], ratio: float, is_front: bool) -> void:
	for unit: BattleUnit in units:
		var act: Dictionary = _acts.get(unit.uid, {})
		if not act.is_empty() and act["act"] == &"spin":
			MagpieArt.draw_ring(canvas, _view._feet(unit, ratio), act["way"], act["age"], is_front)


# --- 쓰러진 설오 ---

func draw_fallen(canvas: CanvasItem, fallen: Dictionary) -> void:
	var mourn: Dictionary = fallen["mourn"]
	var feet: Vector2 = fallen["mark"]
	MagpieArt.draw_act(canvas, &"death", feet, mourn["way"], MagpieArt.frame_at(&"death", mourn["age"]), floori(mourn["side"] / 2.0))
	var since: float = mourn["bird_age"] - _landing_time()
	if since >= 0.0:
		var perch: Dictionary = _perch_of(fallen)
		SoldierArt.draw_shadow(canvas, perch["at"], 0.6)
		# 막 앉았을 때와 가끔씩 고개를 숙인다
		var turn: float = fmod(since, 1.9)
		MagpieArt.draw_perched(canvas, perch["at"], perch["looks_right"], MagpieArt.BOW if since < 0.13 or (turn >= 0.8 and turn < 1.25) else MagpieArt.SIT)


func _landing_time() -> float:
	var mourn: Dictionary = MagpieArt.SHEET.data["bird"]["mourn"]
	return (mourn["rise"] * 0.55 + mourn["circle"]) / 1000.0


## 쓰러진 몸의 가운데, 까치가 앉을 자리(몸에 가리지 않는 화면 앞쪽), 설오를 보는 쪽
func _perch_of(fallen: Dictionary) -> Dictionary:
	var mourn: Dictionary = fallen["mourn"]
	# 맞은 쪽의 반대로 쓰러진다
	var block: int = floori(mourn["side"] / 2.0) * 2
	var way: Vector2 = -Vector2.DOWN.rotated((mourn["way"] + block) * PI / 4.0)
	var middle: Vector2 = fallen["mark"] + way * Vector2(34.0, 26.0)
	var aside: Vector2 = way.orthogonal()
	if aside.y < -0.1 or (absf(aside.y) <= 0.1 and aside.x > 0.0):
		aside = -aside
	var at: Vector2 = middle + way * Vector2(2.0, 10.0) + aside * Vector2(28.0, 20.0)
	return {"middle": middle, "at": at, "looks_right": middle.x + way.x * 28.0 > at.x}


## 놀라서 솟구쳤다가 몸 둘레를 한 바퀴 돌며 내려오는 까치의 {"ground": 땅의 자리, "height": 높이}
func _circling(fallen: Dictionary, age: float) -> Dictionary:
	var facts: Dictionary = MagpieArt.SHEET.data["bird"]["mourn"]
	var perch: Dictionary = _perch_of(fallen)
	var radius: Vector2 = Vector2(facts["radius"][0], facts["radius"][1]) * Town.DOT
	var spot: Vector2 = (perch["at"] - perch["middle"]) / radius
	var progress: float = clampf((age - facts["rise"] * 0.55 / 1000.0) / (facts["circle"] / 1000.0), 0.0, 1.0)
	var round_way: float = 1.0 - pow(1.0 - progress, 1.45)
	var angle: float = spot.angle() - TAU * (1.0 - round_way)
	var wide: float = lerpf(1.0, spot.length(), smoothstep(0.55, 1.0, progress))
	var ground: Vector2 = perch["middle"] + Vector2.from_angle(angle) * radius * wide
	var height: float = 3.0 + facts["height"] * Town.DOT * (1.0 - pow(round_way, 2.2))
	var near: float = smoothstep(0.0, 0.85, age)
	var start: Vector2 = fallen["mourn"]["from"]
	var start_height: float = fallen["mark"].y - start.y
	return {
		"ground": Vector2(start.x, fallen["mark"].y).lerp(ground, near),
		"height": lerpf(start_height, height, near) + 40.0 * pow(sin(PI * minf(age / 0.95, 1.0)), 1.3),
	}


# --- 까치와 깃털 그리기 ---

## 유닛보다 위에 그리는 것
func draw_sky(canvas: CanvasItem) -> void:
	for feather: Dictionary in _feathers:
		_draw_feather(canvas, feather)
	for flight: Dictionary in _flights:
		_draw_flight(canvas, flight)
	for spike: Dictionary in _spikes:
		_draw_spike(canvas, spike)
	for fallen: Dictionary in _view._fallen:
		if fallen.has("mourn") and not fallen["mourn"]["is_waiting"] and fallen["mourn"]["bird_age"] < _landing_time():
			_draw_circling(canvas, fallen)


func _draw_circling(canvas: CanvasItem, fallen: Dictionary) -> void:
	var age: float = fallen["mourn"]["bird_age"]
	var now: Dictionary = _circling(fallen, age)
	var before: Dictionary = _circling(fallen, maxf(age - 0.03, 0.0))
	var at: Vector2 = now["ground"] - Vector2(0.0, now["height"])
	SoldierArt.draw_shadow(canvas, now["ground"], 0.6)
	if _landing_time() - age < 0.45:
		MagpieArt.draw_perched(canvas, at, _perch_of(fallen)["looks_right"], floori(age * 45.0) % MagpieArt.FLAPS)
		return
	var is_flapping: bool = age < 0.9 or (age > 1.5 and age < 1.95)
	MagpieArt.draw_flying(canvas, at, now["ground"] - before["ground"], MagpieArt.FLY_FLAP + floori(age * (48.0 if age < 0.9 else 31.0)) % MagpieArt.FLAPS if is_flapping else MagpieArt.BANK, false)


func _draw_flight(canvas: CanvasItem, flight: Dictionary) -> void:
	var clock: float = flight["clock"]
	var leg: Dictionary = _leg_at(flight, clock)
	if leg.is_empty():
		return
	var at: Vector2 = _spot_at(flight, clock)
	var age: float = clock - leg["began"]
	var progress: float = clampf(age / leg["length"], 0.0, 1.0)
	var heading: Vector2 = _heading(flight, clock)
	var is_lit: bool = flight["lit"]
	SoldierArt.draw_shadow(canvas, _ground_at(flight, clock), 0.5)
	_draw_trail(canvas, flight, clock)
	match leg["phase"]:
		Bird.Phase.CLIMB:
			MagpieArt.draw_diving(canvas, at, Vector2.UP, MagpieArt.DIVE_FLAP + floori(age * 49.0) % MagpieArt.FLAPS, is_lit)
		Bird.Phase.HOVER:
			# 노릴 적 쪽으로 몸을 돌린다
			var foe: BattleUnit = _view.sim._weakest_foe(flight["bird"].owner)
			var look: Vector2 = Vector2.RIGHT if foe == null else foe.position - leg["goal"]
			MagpieArt.draw_flying(canvas, at, look, MagpieArt.FLY_FLAP + floori(age * 30.0) % MagpieArt.FLAPS, is_lit)
		Bird.Phase.DIVE:
			MagpieArt.draw_diving(canvas, at, heading, MagpieArt.GLIDE if progress < 0.1 else (MagpieArt.HALF if progress < 0.28 else MagpieArt.FOLD), is_lit)
		Bird.Phase.HIT:
			MagpieArt.draw_diving(canvas, at, heading, MagpieArt.GLIDE, is_lit)
		Bird.Phase.RISE, Bird.Phase.PASS:
			var is_gliding: bool = progress < 0.45 or leg["phase"] == Bird.Phase.PASS
			MagpieArt.draw_diving(canvas, at, heading, MagpieArt.GLIDE if is_gliding else MagpieArt.DIVE_FLAP + floori(age * 36.0) % MagpieArt.FLAPS, is_lit)
		Bird.Phase.HOME:
			if progress < 0.72:
				MagpieArt.draw_diving(canvas, at, heading, MagpieArt.GLIDE, is_lit)
			else:
				# 날개를 퍼덕이며 어깨에 내려앉는다
				MagpieArt.draw_perched(canvas, at, heading.x > 0.0, floori(age * 48.0) % MagpieArt.FLAPS)


## 내리꽂는 까치 뒤로 길게 뻗는 뾰족한 줄기. 빠를수록 길고 굵고, 맞힌 뒤에는 꼬리가 바로 따라붙는다
func _draw_trail(canvas: CanvasItem, flight: Dictionary, clock: float) -> void:
	var leg: Dictionary = _leg_at(flight, clock)
	if leg["phase"] in [Bird.Phase.HOVER, Bird.Phase.HOME]:
		return
	var step: float = TRAIL_TIME / TRAIL_PARTS
	var spots: PackedVector2Array = []
	for i: int in TRAIL_PARTS + 1:
		spots.append(_spot_at(flight, maxf(clock - TRAIL_TIME + step * i, 0.0)))
	for band: Array in [[MagpieArt.dark, 7.0], [MagpieArt.middle, 4.4], [MagpieArt.light, 2.0]]:
		for i: int in TRAIL_PARTS:
			var fast: float = spots[i].distance_to(spots[i + 1]) / step
			var width: float = band[1] * (i + 1) / TRAIL_PARTS * minf(fast / 1400.0, 1.0)
			if fast > TRAIL_SPEED and width >= 0.5:
				_draw_dots(canvas, spots[i], spots[i + 1], width, width, band[0])


## 날아온 쪽 그대로 적을 꿰뚫는 선. 양 끝이 뾰족하고, 가늘어지며 사라진다
func _draw_spike(canvas: CanvasItem, spike: Dictionary) -> void:
	if spike["age"] < 0.0:
		return
	var progress: float = spike["age"] / SPIKE_TIME
	var reach: Vector2 = spike["way"] * spike["length"] / 2.0 * minf(progress / 0.25, 1.0)
	var middle: Vector2 = spike["at"] + spike["way"] * progress * 16.0
	for band: Array in [[MagpieArt.dark, 7.0], [MagpieArt.middle, 4.6], [MagpieArt.light, 2.4]]:
		var width: float = band[1] * spike["width"] * (1.0 - progress)
		_draw_dots(canvas, middle - reach, middle, 0.0, width, band[0])
		_draw_dots(canvas, middle, middle + reach, width, 0.0, band[0])


## 두 점 사이를 도트로 채운다. 도트의 크기와 자리가 다른 그림과 맞는다. 폭의 단위는 도트다
func _draw_dots(canvas: CanvasItem, from: Vector2, to: Vector2, start: float, end: float, color: Color) -> void:
	var count: int = maxi(ceili(from.distance_to(to) / Town.DOT), 1)
	for i: int in count:
		var part: float = float(i) / count
		var width: float = lerpf(start, end, part)
		if width < 0.5:
			continue
		var size: Vector2 = Vector2.ONE * maxf(roundf(width), 1.0) * Town.DOT
		canvas.draw_rect(Rect2(((from.lerp(to, part) - size / 2.0) / Town.DOT).round() * Town.DOT, size), color)


## 까치의 깃털 한 장. 좌우로 흔들리며 천천히 내려와 바닥에 앉는다. 흔들림의 끝에서는 기울고 가운데에서는 눕는다
func _draw_feather(canvas: CanvasItem, feather: Dictionary) -> void:
	if feather["age"] < 0.0:
		return
	var progress: float = minf(feather["age"] / feather["time"], 1.0)
	var turn: float = sin(feather["turn"] + progress * feather["speed"])
	var wide: float = feather["swing"] * minf(progress * 5.0, 1.0) * (1.0 - progress * 0.5)
	var at: Vector2 = Vector2(feather["at"].x + feather["side"] * 18.0 * (1.0 - pow(1.0 - progress, 2.0)) + wide * turn, feather["ground"])
	if progress >= 1.0:
		MagpieArt.draw_feather(canvas, at, 0, feather["side"] < 0.0)
		return
	at.y = lerpf(feather["at"].y, feather["ground"], pow(progress, 1.15)) - 3.0 * absf(turn) * (1.0 - progress)
	var column: int = 0 if absf(turn) < 0.55 else (2 if absf(turn) > 0.93 and progress < 0.5 else 1)
	MagpieArt.draw_feather(canvas, at, column, feather["side"] < 0.0 if column == 0 else turn < 0.0)


# --- 까치의 길 ---

func _leg_at(flight: Dictionary, clock: float) -> Dictionary:
	var found: Dictionary = {}
	for leg: Dictionary in flight["legs"]:
		if leg["began"] <= clock + 0.0001 or found.is_empty():
			found = leg
	return found


## 까치 바로 아래의 땅 (px)
func _ground_at(flight: Dictionary, clock: float) -> Vector2:
	return _place_at(flight, clock)["ground"]


## 까치가 보이는 자리 (px)
func _spot_at(flight: Dictionary, clock: float) -> Vector2:
	var place: Dictionary = _place_at(flight, clock)
	return place["ground"] - Vector2(0.0, place["height"])


func _heading(flight: Dictionary, clock: float) -> Vector2:
	var leg: Dictionary = _leg_at(flight, clock)
	if leg["phase"] == Bird.Phase.HIT:
		# 꽂힌 채 멈춘 동안은 내려오던 쪽을 그대로 본다
		clock = leg["began"]
	var way: Vector2 = _spot_at(flight, clock) - _spot_at(flight, maxf(clock - 0.016, 0.0))
	return way.normalized() if way.length() > 0.1 else Vector2.DOWN


## 내리꽂는 곡선을 화면에서 share(0에서 1)만큼 따라갔을 때, 땅에서 간 비율
## way: 땅에서 갈 거리 (px), drop: 내려갈 높이 (px)
static func _along_dive(way: Vector2, drop: float, share: float) -> float:
	var lengths: PackedFloat32Array = [0.0]
	var before: Vector2 = Vector2.ZERO
	for i: int in range(1, DIVE_PARTS + 1):
		var s: float = float(i) / DIVE_PARTS
		var spot: Vector2 = way * s + Vector2(0.0, drop * (1.0 - pow(1.0 - s, 2.0)))
		lengths.append(lengths[-1] + spot.distance_to(before))
		before = spot
	var gone: float = lengths[-1] * share
	for i: int in DIVE_PARTS:
		if gone <= lengths[i + 1]:
			return (i + inverse_lerp(lengths[i], lengths[i + 1], gone)) / DIVE_PARTS
	return 1.0


func _place_at(flight: Dictionary, clock: float) -> Dictionary:
	var leg: Dictionary = _leg_at(flight, clock)
	var from: Vector2 = FieldSpot.of(leg["from"])
	var goal: Vector2 = FieldSpot.of(leg["goal"])
	var part: float = clampf((clock - leg["began"]) / leg["length"], 0.0, 1.0)
	var home: float = SHOULDER + flight["lift"]
	var top: float = TOP + flight["lift"]
	var body: float = BODY + leg["lift"]
	match leg["phase"]:
		Bird.Phase.CLIMB:
			return {"ground": from, "height": lerpf(home, top, 1.0 - pow(1.0 - part, 1.5))}
		Bird.Phase.HOVER:
			return {"ground": goal, "height": top + 4.0 * sin(PI * part)}
		Bird.Phase.DIVE:
			# 처음에는 가파르게 떨어지고, 적 앞에서 눕듯이 휘어 스쳐 지나간다
			var gone_along: float = _along_dive(goal - from, top - body, pow(part, DIVE_RUSH))
			return {"ground": from.lerp(goal, gone_along), "height": body + (top - body) * pow(1.0 - gone_along, 2.0)}
		Bird.Phase.HIT:
			return {"ground": goal, "height": body}
		Bird.Phase.RISE, Bird.Phase.PASS:
			# 포물선으로 지나가며 오른다
			var gone: float = 1.0 - pow(1.0 - part, 1.75)
			var end: float = top if leg["phase"] == Bird.Phase.RISE else body + MIDWAY
			return {"ground": from.lerp(goal, gone), "height": body + (end - body) * gone * gone}
	# 돌아오는 길: 지나가던 쪽으로 조금 더 떠올랐다가, 어깨 위로 크게 돌아 내려온다
	var start_height: float = top if leg["from_top"] else body + MIDWAY
	var side: float = signf(from.x - goal.x) if absf(from.x - goal.x) > 1.0 else 1.0
	var near: Vector2 = goal + Vector2(side * 68.0, 0.0)
	return {"ground": from.bezier_interpolate(from + Vector2(side * 30.0, 0.0), near, goal, part), "height": bezier_interpolate(start_height, start_height + 32.0, home + 26.0, home, part)}
